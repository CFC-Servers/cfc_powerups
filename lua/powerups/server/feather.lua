local getConf = CFCPowerups.Config.get

local function createDamageWatcher( powerup )
    return function( ply, damageInfo )
        if ply ~= powerup.owner then return end
        if not damageInfo:IsFallDamage() then return end

        -- Blocks fall damage
        return true
    end
end


local POWERUP = {
    id = "powerup_feather",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.timerName = "CFC_Powerups-Feather-" .. tostring( ply:SteamID64() )

    local duration = getConf( "feather_duration" )

    timer.Create( powerup.timerName, duration, 1, function()
        -- BUG: This never removes the powerup, so Feather doesn't expire on its own. See BUGS.md
    end )
end

function POWERUP.ApplyEffect( powerup )
    local gravityMult = getConf( "feather_gravity_multiplier" )
    local baseGravity = powerup.owner:GetGravity()

    local newGravity = baseGravity * gravityMult

    hook.Add( "EntityTakeDamage", powerup.timerName, createDamageWatcher( powerup ) )

    local owner = powerup.owner
    owner.baseGravity = baseGravity
    owner:SetGravity( newGravity )
    owner:ChatPrint( "You've gained " .. getConf( "feather_duration" ) .. " seconds of the Feather Powerup" )
end

function POWERUP.Refresh( powerup )
    timer.Start( powerup.timerName )
    powerup.owner:ChatPrint( "You've refreshed your duration of the Feather Powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.timerName )
    hook.Remove( "EntityTakeDamage", powerup.timerName )

    if not IsValid( powerup.owner ) then return end

    local owner = powerup.owner
    owner:SetGravity( owner.baseGravity )
    owner:ChatPrint( "You've lost the Feather Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
