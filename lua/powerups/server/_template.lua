local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
TemplatePowerup, POWERUP = Class.Create( "TemplatePowerup", Parent )

TemplatePowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    -- What happens when they pick up the powerup
end

function POWERUP:Refresh()
    Super.Refresh( self )
    -- What happens when they pick up the powerup while already having it
end

function POWERUP:Remove()
    Super.Remove( self )
    -- What happens when the powerup is removed

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

TemplatePowerup.powerupID = "powerup_template"

TemplatePowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

-- These default to true, so you can omit them unless you need them to be false
TemplatePowerup.RemoveOnDeath = true
TemplatePowerup.RequiresPvp = true
TemplatePowerup.IsRefreshable = true

Class.Finalize( TemplatePowerup )

return TemplatePowerup
