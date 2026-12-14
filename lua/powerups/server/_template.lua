local getConf = CFCPowerups.Config.get

local POWERUP = {
    id = "powerup_template",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    },

    -- These default to true, so you can omit them unless you need them to be false
    RemoveOnDeath = true,
    RequiresPvp = true,
    IsRefreshable = true
}

-- Runs once when the powerup is given, before ApplyEffect
-- Set up any state you need on the `powerup` table here
function POWERUP.Init( powerup, ply )
end

-- What happens when they pick up the powerup
function POWERUP.ApplyEffect( powerup )
end

-- What happens when they pick up the powerup while already having it
function POWERUP.Refresh( powerup )
end

-- What happens when the powerup is removed
-- (Call PowerupManager.remove( powerup ) to remove it, the manager clears it from ply.Powerups for you)
function POWERUP.Remove( powerup )
end

CFCPowerups.RegisterPowerup( POWERUP )
