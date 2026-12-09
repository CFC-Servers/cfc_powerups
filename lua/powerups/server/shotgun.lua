local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local ShotgunPowerupHandler = CFCPowerups.SharedHandlers.ShotgunPowerupHandler

util.AddNetworkString( "CFC_Powerups-Shotgun-Start" )
util.AddNetworkString( "CFC_Powerups-Shotgun-Stop" )

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
ShotgunPowerup, POWERUP = Class.Create( "ShotgunPowerup", Parent )

ShotgunPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.ownerSteamID64 = self.owner:SteamID64()

    self.duration = getConf( "shotgun_duration" )
    self.singleBulletsMin = getConf( "shotgun_single_bullets_min" )
    self.singleBulletsMax = getConf( "shotgun_single_bullets_max" )
    self.singleDamageMult = getConf( "shotgun_single_damage_multiplier" )
    self.singleSpreadMult = getConf( "shotgun_single_spread_multiplier" )
    self.singleSpreadAdd = getConf( "shotgun_single_spread_add" )
    self.multiBulletsMult = getConf( "shotgun_multi_bullets_multiplier" )
    self.multiDamageMult = getConf( "shotgun_multi_damage_multiplier" )

    self.timerName = "CFC-Powerups_Shotgun-" .. tostring( self.ownerSteamID64 )
    self.handler = ShotgunPowerupHandler( ply, self.singleBulletsMin, self.singleBulletsMax, self.singleDamageMult, self.singleSpreadMult, self.singleSpreadAdd, self.multiBulletsMult, self.multiDamageMult )

    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    timer.Create( self.timerName, self.duration, 1, function()
        self:Remove()
    end )

    -- Need to network to all clients so they can predict the new bullets correctly.
    -- However, this isn't using NW or NW2, so players who join after won't see it correctly.
    -- But that is preferable to using NW/NW2 slots, a permanent EFB hook listener, and needing to re-check the convars on client.
    net.Start( "CFC_Powerups-Shotgun-Start" )
    net.WriteString( self.ownerSteamID64 )
    net.WriteUInt( self.singleBulletsMin, 7 )
    net.WriteUInt( self.singleBulletsMax, 7 )
    net.WriteFloat( self.singleDamageMult )
    net.WriteFloat( self.singleSpreadMult )
    net.WriteFloat( self.singleSpreadAdd )
    net.WriteFloat( self.multiBulletsMult )
    net.WriteFloat( self.multiDamageMult )
    net.Broadcast()

    self.owner:ChatPrint( "You've gained " .. self.duration .. " seconds of the Shotgun powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.timerName )

    self.handler:Remove()
    self.handler = nil

    net.Start( "CFC_Powerups-Shotgun-Stop" )
    net.WriteString( self.ownerSteamID64 )
    net.Broadcast()

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Shotgun powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

ShotgunPowerup.powerupID = "powerup_shotgun"

ShotgunPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( ShotgunPowerup )

return ShotgunPowerup
