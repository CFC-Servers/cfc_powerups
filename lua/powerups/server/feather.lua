local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
FeatherPowerup, POWERUP = Class.Create( "FeatherPowerup", Parent )

FeatherPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.timerName = "CFC_Powerups-Feather-" .. tostring( ply:SteamID64() )

    local duration = getConf( "feather_duration" )

    -- NOTE: This timer only references self.Remove and never calls it, so Feather does not expire on its own.
    -- Kept as-is to preserve the original behavior.
    timer.Create( self.timerName, duration, 1, function()
        return self.Remove
    end )

    self:ApplyEffect()
end

function POWERUP:CreateDamageWatcher()
    return function( ply, damageInfo )
        if ply ~= self.owner then return end
        if not damageInfo:IsFallDamage() then return end

        -- Blocks fall damage
        return true
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    local gravityMult = getConf( "feather_gravity_multiplier" )
    local baseGravity = self.owner:GetGravity()

    local newGravity = baseGravity * gravityMult

    hook.Add( "EntityTakeDamage", self.timerName, self:CreateDamageWatcher() )

    local owner = self.owner
    owner.baseGravity = baseGravity
    owner:SetGravity( newGravity )
    owner:ChatPrint( "You've gained " .. getConf( "feather_duration" ) .. " seconds of the Feather Powerup" )

    return owner
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.timerName )
    self.owner:ChatPrint( "You've refreshed your duration of the Feather Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )
    timer.Remove( self.timerName )
    hook.Remove( "EntityTakeDamage", self.timerName )

    if not IsValid( self.owner ) then return end

    local owner = self.owner
    owner:SetGravity( owner.baseGravity )

    self.owner:ChatPrint( "You've lost the Feather Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

FeatherPowerup.powerupID = "powerup_feather"

FeatherPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( FeatherPowerup )

return FeatherPowerup
