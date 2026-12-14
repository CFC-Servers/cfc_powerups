--[[
    Powerup registry and lifecycle.

    A powerup is defined by a plain table passed to CFCPowerups.RegisterPowerup:

        local POWERUP = {
            id = "powerup_example",
            weights = { tier1 = 1, tier2 = 1, tier3 = 1, tier4 = 1 },

            -- Optional, default to true
            RemoveOnDeath = true,
            RequiresPvp = true,
            IsRefreshable = true,
        }

        function POWERUP.Init( powerup, ply ) end    -- Optional, runs once when the powerup is given (before ApplyEffect)
        function POWERUP.ApplyEffect( powerup ) end  -- Optional
        function POWERUP.Refresh( powerup ) end      -- Optional, runs when picked up again
        function POWERUP.Remove( powerup ) end       -- Optional

        CFCPowerups.RegisterPowerup( POWERUP )

    Each player's active powerups are plain state tables stored in ply.Powerups[id].
    Every state table has `owner`, `id`, `RemoveOnDeath`, `RequiresPvp` and `IsRefreshable`,
    and the definition's functions are free to store anything else on it.

    Use PowerupManager.apply/refresh/remove to run a powerup's lifecycle functions, these also
    handle the logic that is shared by all powerups.
]]

local FLAGS = { "RemoveOnDeath", "RequiresPvp", "IsRefreshable" }

CFCPowerups.Powerups = {} -- id -> definition
CFCPowerups.PowerupList = {} -- Definitions in registration order
CFCPowerups.PowerupTotalWeights = {
    tier1 = 0,
    tier2 = 0,
    tier3 = 0,
    tier4 = 0
}

function CFCPowerups.RegisterPowerup( definition )
    for _, flag in ipairs( FLAGS ) do
        if definition[flag] == nil then
            definition[flag] = true
        end
    end

    table.insert( CFCPowerups.PowerupList, definition )

    CFCPowerups.Powerups[definition.id] = definition

    local totalWeights = CFCPowerups.PowerupTotalWeights

    for tier = 1, 4 do
        local tierName = "tier" .. tier

        totalWeights[tierName] = totalWeights[tierName] + definition.weights[tierName]
    end
end

local function getDefinition( powerup )
    return CFCPowerups.Powerups[powerup.id]
end

PowerupManager = {
    hasPowerup = function( ply, powerupId )
        return ply.Powerups[powerupId] ~= nil
    end,

    -- Creates a new powerup state for the player, without storing it in ply.Powerups
    create = function( ply, powerupId )
        local definition = CFCPowerups.Powerups[powerupId]

        local powerup = {
            owner = ply,
            id = powerupId,
            RemoveOnDeath = definition.RemoveOnDeath,
            RequiresPvp = definition.RequiresPvp,
            IsRefreshable = definition.IsRefreshable
        }

        if definition.Init then
            definition.Init( powerup, ply )
        end

        PowerupManager.apply( powerup )

        return powerup
    end,

    -- (Re)applies the powerup's effect
    apply = function( powerup )
        powerup.owner:SetNWBool( "HasPowerup", true )

        -- BUG: The powerup id is always nil here. See BUGS.md
        hook.Run( "CFC_Powerups_PowerupApplied", powerup.owner, nil )

        local definition = getDefinition( powerup )
        if definition.ApplyEffect then
            definition.ApplyEffect( powerup )
        end
    end,

    refresh = function( powerup )
        -- BUG: The powerup id is always nil here. See BUGS.md
        hook.Run( "CFC_Powerups_PowerupRefreshed", powerup.owner, nil )

        local definition = getDefinition( powerup )
        if definition.Refresh then
            definition.Refresh( powerup )
        end
    end,

    remove = function( powerup )
        powerup.owner:SetNWBool( "HasPowerup", false )

        -- BUG: The powerup id is always nil here. See BUGS.md
        hook.Run( "CFC_Powerups_PowerupRemoved", powerup.owner, nil )

        local definition = getDefinition( powerup )
        if definition.Remove then
            definition.Remove( powerup )
        end

        if not IsValid( powerup.owner ) then return end

        powerup.owner.Powerups[powerup.id] = nil
    end,

    givePowerup = function( ply, powerupId )
        local existingPowerup = ply.Powerups[powerupId]

        if existingPowerup then
            PowerupManager.refresh( existingPowerup )

            return
        end

        ply.Powerups[powerupId] = PowerupManager.create( ply, powerupId )
    end,

    plyCanGetPowerup = function( ply, powerupId )
        local definition = CFCPowerups.Powerups[powerupId]
        local existingPowerup = ply.Powerups[powerupId]

        -- Note that existingPowerup may or may not be nil
        local blocked, denyReason = hook.Run( "CFC_Powerups_DisallowGetPowerup", ply, powerupId, existingPowerup )
        if blocked == true then return false, denyReason end

        if existingPowerup then
            local refreshable = existingPowerup.IsRefreshable

            if refreshable then return true end

            return false, "This powerup cannot be refreshed"
        end

        if not CFCPvp then return true end

        local requiresPvp = definition.RequiresPvp

        if not requiresPvp then return true end
        if ply:IsInPvp() then return true end

        return false, "This powerup requires PvP mode"
    end,

    refreshPowerup = function( ply, powerupId )
        local existingPowerup = ply.Powerups[powerupId]

        if not existingPowerup then return end

        PowerupManager.refresh( existingPowerup )
    end,

    removePowerup = function( ply, powerupId )
        local existingPowerup = ply.Powerups[powerupId]

        if not existingPowerup then return end

        PowerupManager.remove( existingPowerup )
    end
}
