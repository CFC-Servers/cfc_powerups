local getConf = CFCPowerups.Config.get

local Clamp = math.Clamp

util.AddNetworkString( "CFC_Powerups-FluxShield-Start" )
util.AddNetworkString( "CFC_Powerups-FluxShield-Stop" )

local function createHolo( powerup )
    local holo = ents.Create( "base_anim" )
    holo:SetPos( powerup.owner:GetPos() )
    holo:SetParent( powerup.owner )
    holo:SetModel( "" )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()

    holo:CallOnRemove( "StopSoundBeforeRemove", function()
        powerup.shieldSound:Stop()
    end )

    return holo
end

local function startScreenEffect( powerup )
    net.Start( "CFC_Powerups-FluxShield-Start" )
    net.WriteUInt( powerup.duration, 10 )
    net.WriteUInt( powerup.maxReduction, 7 )
    net.WriteFloat( powerup.tickInterval )
    net.Send( powerup.owner )
end

local function stopScreenEffect( powerup )
    net.Start( "CFC_Powerups-FluxShield-Stop" )
    net.Send( powerup.owner )
end

local function updateSound( powerup )
    powerup.shieldSound:ChangeVolume( powerup.peakPercent, powerup.tickInterval )
end

local function updatePlayerColor( powerup )
    local minColor = 80
    local diff = 255 - minColor
    local newColor = 255 - ( diff * powerup.peakPercent )

    powerup.owner:SetColor( Color( newColor, newColor, newColor ) )
end

local function powerupTick( powerup )
    if powerup.scaleDirection == "increasing" then
        powerup.damageScale = powerup.damageScale - powerup.changePerTick
    else
        powerup.damageScale = powerup.damageScale + powerup.changePerTick
    end

    powerup.damageScale = Clamp( powerup.damageScale, 0, 1 )

    powerup.peakPercent = ( 1 - powerup.damageScale ) / ( powerup.maxReduction / 100 )

    updateSound( powerup )
    updatePlayerColor( powerup )

    print( "New Damage scale: " .. powerup.damageScale )
end

local function damageWatcher( powerup )
    return function( ent, dmg )
        if ent ~= powerup.owner then return end

        -- powerup.owner:ChatPrint( "Reducing " .. math.Round( dmg:GetDamage() ) .. " damage by " .. ( 100 - math.Round( powerup.damageScale * 100 ) ) .. "%" )
        dmg:ScaleDamage( powerup.damageScale )
    end
end


local POWERUP = {
    id = "powerup_flux_shield",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    },

    IsRefreshable = false
}

function POWERUP.Init( powerup )
    powerup.damageScale = 1
    powerup.scaleDirection = "increasing"
    powerup.peakPercent = 0

    powerup.holo = createHolo( powerup )
    powerup.soundPath = "ambient/atmosphere/city_beacon_loop1.wav"
    powerup.shieldSound = CreateSound( powerup.holo, powerup.soundPath )
    powerup.shieldSound:SetSoundLevel( getConf( "flux_shield_active_sound_level" ) )

    powerup.duration = getConf( "flux_shield_duration" )
    powerup.maxReduction = getConf( "flux_shield_max_reduction" )
    powerup.tickInterval = getConf( "flux_shield_tick_interval" )
    powerup.totalTicks = powerup.duration / powerup.tickInterval
    powerup.changePerTick = ( powerup.maxReduction / ( powerup.totalTicks / 2 ) ) / 100

    powerup.durationTimer = "CFC-Powerups_FluxShield-" .. tostring( powerup.owner:SteamID64() )
    powerup.tickTimer = powerup.durationTimer .. "-tick"
    powerup.flipTimer = powerup.durationTimer .. "-flipper"
    powerup.hookName = powerup.durationTimer
end

function POWERUP.ApplyEffect( powerup )
    timer.Create( powerup.durationTimer, powerup.duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    timer.Create( powerup.tickTimer, powerup.tickInterval, powerup.totalTicks, function()
        powerupTick( powerup )
    end )

    timer.Create( powerup.flipTimer, powerup.duration / 2, 1, function()
        powerup.scaleDirection = "decreasing"
    end )

    hook.Add( "EntityTakeDamage", powerup.hookName, damageWatcher( powerup ) )

    powerup.owner:SetSubMaterial( 3, "models/props_combine/com_shield001a" )

    powerup.shieldSound:Play()
    powerup.shieldSound:ChangeVolume( 0 )

    startScreenEffect( powerup )

    powerup.owner:ChatPrint( "You've gained " .. powerup.duration .. " seconds of the Flux Armor powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.durationTimer )
    timer.Remove( powerup.tickTimer )
    timer.Remove( powerup.flipTimer )
    hook.Remove( "EntityTakeDamage", powerup.hookName )

    powerup.shieldSound:Stop()
    powerup.holo:Remove()

    if not IsValid( powerup.owner ) then return end

    stopScreenEffect( powerup )

    powerup.owner:SetSubMaterial( 3, nil )
    powerup.owner:SetColor( Color( 255, 255, 255 ) )

    powerup.owner:ChatPrint( "You've lost the Flux Armor powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
