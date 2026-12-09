local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Clamp = math.Clamp

util.AddNetworkString( "CFC_Powerups-FluxShield-Start" )
util.AddNetworkString( "CFC_Powerups-FluxShield-Stop" )

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
FluxShieldPowerup, POWERUP = Class.Create( "FluxShieldPowerup", Parent )

FluxShieldPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.damageScale = 1
    self.scaleDirection = "increasing"
    self.peakPercent = 0

    self.holo = self:createHolo()
    self.soundPath = "ambient/atmosphere/city_beacon_loop1.wav"
    self.shieldSound = CreateSound( self.holo, self.soundPath )
    self.shieldSound:SetSoundLevel( 130 )

    self.duration = getConf( "flux_shield_duration" )
    self.maxReduction = getConf( "flux_shield_max_reduction" )
    self.tickInterval = getConf( "flux_shield_tick_interval" )
    self.totalTicks = self.duration / self.tickInterval
    self.changePerTick = ( self.maxReduction / ( self.totalTicks / 2 ) ) / 100

    self.durationTimer = "CFC-Powerups_FluxShield-" .. tostring( self.owner:SteamID64() )
    self.tickTimer = self.durationTimer .. "-tick"
    self.flipTimer = self.durationTimer .. "-flipper"
    self.hookName = self.durationTimer

    self:ApplyEffect()
end

function POWERUP:createHolo()
    local holo = ents.Create( "base_anim" )
    holo:SetPos( self.owner:GetPos() )
    holo:SetParent( self.owner )
    holo:SetModel( "" )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()

    holo:CallOnRemove( "StopSoundBeforeRemove", function()
        self.shieldSound:Stop()
    end )

    return holo
end

function POWERUP:StartScreenEffect()
    net.Start( "CFC_Powerups-FluxShield-Start" )
    net.WriteUInt( self.duration, 10 )
    net.WriteUInt( self.maxReduction, 7 )
    net.WriteFloat( self.tickInterval )
    net.Send( self.owner )
end

function POWERUP:StopScreenEffect()
    net.Start( "CFC_Powerups-FluxShield-Stop" )
    net.Send( self.owner )
end

function POWERUP:UpdateSound()
    self.shieldSound:ChangeVolume( self.peakPercent, self.tickInterval )
end

function POWERUP:UpdatePlayerColor()
    local minColor = 80
    local diff = 255 - minColor
    local newColor = 255 - ( diff * self.peakPercent )

    self.owner:SetColor( Color( newColor, newColor, newColor ) )
end

function POWERUP:PowerupTick()
    if self.scaleDirection == "increasing" then
        self.damageScale = self.damageScale - self.changePerTick
    else
        self.damageScale = self.damageScale + self.changePerTick
    end

    self.damageScale = Clamp( self.damageScale, 0, 1 )

    self.peakPercent = ( 1 - self.damageScale ) / ( self.maxReduction / 100 )

    self:UpdateSound()
    self:UpdatePlayerColor()

    print( "New Damage scale: " .. self.damageScale )
end

function POWERUP:DamageWatcher()
    return function( ent, dmg )
        if ent ~= self.owner then return end

        -- self.owner:ChatPrint( "Reducing " .. math.Round( dmg:GetDamage() ) .. " damage by " .. ( 100 - math.Round( self.damageScale * 100 ) ) .. "%" )
        dmg:ScaleDamage( self.damageScale )
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    timer.Create( self.durationTimer, self.duration, 1, function()
        self:Remove()
    end )

    timer.Create( self.tickTimer, self.tickInterval, self.totalTicks, function()
        self:PowerupTick()
    end )

    timer.Create( self.flipTimer, self.duration / 2, 1, function()
        self.scaleDirection = "decreasing"
    end )

    hook.Add( "EntityTakeDamage", self.hookName, self:DamageWatcher() )

    self.owner:SetSubMaterial( 3, "models/props_combine/com_shield001a" )

    self.shieldSound:Play()
    self.shieldSound:ChangeVolume( 0 )

    self:StartScreenEffect()

    self.owner:ChatPrint( "You've gained " .. self.duration .. " seconds of the Flux Armor powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.durationTimer )
    timer.Remove( self.tickTimer )
    timer.Remove( self.flipTimer )
    hook.Remove( "EntityTakeDamage", self.hookName )

    self.shieldSound:Stop()
    self.holo:Remove()

    if not IsValid( self.owner ) then return end

    self:StopScreenEffect()

    self.owner:SetSubMaterial( 3, nil )
    self.owner:SetColor( Color( 255, 255, 255 ) )

    self.owner:ChatPrint( "You've lost the Flux Armor powerup" )
    self.owner.Powerups[self.__class.powerupID] = nil
end

FluxShieldPowerup.powerupID = "powerup_flux_shield"

FluxShieldPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

FluxShieldPowerup.IsRefreshable = false

Class.Finalize( FluxShieldPowerup )

return FluxShieldPowerup
