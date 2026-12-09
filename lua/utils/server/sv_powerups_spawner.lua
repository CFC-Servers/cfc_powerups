local getConf = CFCPowerups.Config.get

local FindByClass = ents.FindByClass

PowerupSpawner = {
    spawnIntervalTimerName = "CFC_Powerups_SpawnInterval",
    pickupWatcherName = "CFC_Powerups_PickupWatcher",

    findAllPowerups = function()
        return FindByClass( "powerup_*" )
    end,

    removeAllPowerups = function()
        local powerups = PowerupSpawner.findAllPowerups()

        for i = 1, #powerups do
            local ent = powerups[i]

            if ent.spawnedAutomatically then
                ent:Remove()
            end
        end
    end,

    getRandomPowerup = function( tier )
        local CFCBasePowerup = CFCPowerups["base_cfc_powerup"]

        local sumOfWeights = CFCBasePowerup.powerupTotalWeights[tier] - 1
        local randomIndex = math.random( 0, sumOfWeights )

        local powerupList = CFCBasePowerup.powerupList

        for i = 1, #powerupList do
            local powerup = powerupList[i]

            if randomIndex < powerup.powerupWeights[tier] then
                return powerup
            end

            randomIndex = randomIndex - powerup.powerupWeights[tier]
        end
    end,

    getShuffledSpawnLocations = function( tier )
        local spawnLocations = table.Copy( CFCPowerups.spawnLocations[tier] )

        for i = #spawnLocations, 2, -1 do
            local j = math.random( i )
            spawnLocations[i], spawnLocations[j] = spawnLocations[j], spawnLocations[i]
        end

        return spawnLocations
    end,

    getRandomSpawnLocations = function( tier )
        local tierSpawnDivider = {
            tier1 = 2,
            tier2 = 3,
            tier3 = 4,
            tier4 = 5
        }

        local allSpawnLocations = PowerupSpawner.getShuffledSpawnLocations( tier )
        local spawnCount = math.floor( #allSpawnLocations / tierSpawnDivider[tier] )

        local spawnLocations = {}

        for i = 1, spawnCount do
            table.insert( spawnLocations, allSpawnLocations[i] )
        end

        return spawnLocations
    end,

    spawnPowerup = function( powerupClass, position )
        local powerup = ents.Create( powerupClass )
        powerup.spawnedAutomatically = true
        powerup.originalPos = position
        powerup:SetPos( position + Vector( 0, 0, getConf( "spawn_height" ) ) )
        powerup:Spawn()

        -- NOTE: The 90 is passed to getConf (and ignored), not to EmitSound. Kept as-is to preserve behavior.
        powerup:EmitSound( getConf( "spawn_sound", 90 ) )

        hook.Run( "CFC_Powerups_PowerupSpawned", powerup )

        return powerup
    end,

    spawnRandomPowerups = function()
        PowerupSpawner.removeAllPowerups()

        for tier = 1, 4 do
            local tierName = "tier" .. tier

            local spawnLocations = PowerupSpawner.getRandomSpawnLocations( tierName )

            for i = 1, #spawnLocations do
                local location = spawnLocations[i]
                local powerupClass = PowerupSpawner.getRandomPowerup( tierName ).powerupID

                PowerupSpawner.spawnPowerup( powerupClass, location )
            end
        end
    end,

    watchForPickup = function()
        local plys = player.GetAll()

        for i = 1, #plys do
            local ply = plys[i]
            local powerups = PowerupSpawner.findAllPowerups()

            for j = 1, #powerups do
                local powerup = powerups[j]
                local distance = powerup:GetPos():DistToSqr( ply:GetPos() )
                local threshold = powerup.PickupDistance * powerup.PickupDistance

                if distance < threshold then
                    powerup:GivePowerup( ply )
                end
            end
        end
    end,

    stop = function( self )
        timer.Remove( self.spawnIntervalTimerName )
    end,

    start = function( self, forceSpawner )
        if forceSpawner == nil then
            forceSpawner = false
        end

        local spawnDelay = getConf( "spawn_delay" )
        local shouldStartSpawner = forceSpawner or GetConVar( "cfc_powerups_spawner_enabled" ):GetBool()

        if shouldStartSpawner then
            timer.Create( self.spawnIntervalTimerName, spawnDelay, 0, PowerupSpawner.spawnRandomPowerups )
        end

        timer.Create( self.pickupWatcherName, 0.25, 0, PowerupSpawner.watchForPickup )
    end
}

concommand.Add( "cfc_powerups_enable_spawner", function()
    PowerupSpawner:start( true )
end )

concommand.Add( "cfc_powerups_disable_spawner", function()
    PowerupSpawner:stop()
end )

CreateConVar( "cfc_powerups_spawner_enabled", 1, FCVAR_ARCHIVE, "Whether or not powerups automatically spawn on the map", 0, 1 )
PowerupSpawner:start()
