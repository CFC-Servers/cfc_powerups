local Class = include( "powerups/shared/class.lua" )

local POWERUP
BasePowerup, POWERUP = Class.Create( "BasePowerup" )

BasePowerup.__init = function( self, ply )
    self.owner = ply
    self.RemoveOnDeath = self.__class.RemoveOnDeath
    self.RequiresPvp = self.__class.RequiresPvp
    self.IsRefreshable = self.__class.IsRefreshable
end

-- NOTE: powerupID is a class static, so `self.powerupID` is nil on instances.
-- This matches the original behavior, and is intentionally left as-is.
function POWERUP:ApplyEffect()
    self.owner:SetNWBool( "HasPowerup", true )
    hook.Run( "CFC_Powerups_PowerupApplied", self.owner, self.powerupID )
end

function POWERUP:Refresh()
    hook.Run( "CFC_Powerups_PowerupRefreshed", self.owner, self.powerupID )
end

function POWERUP:Remove()
    self.owner:SetNWBool( "HasPowerup", false )
    hook.Run( "CFC_Powerups_PowerupRemoved", self.owner, self.powerupID )
end

BasePowerup.powerupList = {}

BasePowerup.powerupID = "base_cfc_powerup"

BasePowerup.powerupTotalWeights = {
    tier1 = 0,
    tier2 = 0,
    tier3 = 0,
    tier4 = 0
}

BasePowerup.powerupWeights = {
    tier1 = 0,
    tier2 = 0,
    tier3 = 0,
    tier4 = 0
}

BasePowerup.RemoveOnDeath = true
BasePowerup.RequiresPvp = true
BasePowerup.IsRefreshable = true

BasePowerup.__inherited = function( self, child )
    table.insert( self.powerupList, child )

    CFCPowerups[child.powerupID] = child

    for tier = 1, 4 do
        local tierName = "tier" .. tier

        self.powerupTotalWeights[tierName] = self.powerupTotalWeights[tierName] + child.powerupWeights[tierName]
    end
end

CFCPowerups[BasePowerup.powerupID] = BasePowerup
