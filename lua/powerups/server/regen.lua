local getConf = CFCPowerups.Config.get

local function powerupTick( powerup )
    return function()
        local plyHealth = powerup.owner:Health()
        local maxHP = getConf( "regen_max_hp" )

        if plyHealth < maxHP then
            if not powerup.PlayingRegenSound then
                powerup.RegenSound:Play()
                powerup.PlayingRegenSound = true
            end

            local amount = getConf( "regen_amount" )
            local newHP = plyHealth + amount

            local newHealth = math.Clamp( newHP, 0, maxHP )

            powerup.owner:SetHealth( newHealth )
        else
            if not powerup.PlayingRegenSound then return end

            powerup.RegenSound:Stop()
            powerup.PlayingRegenSound = false
        end
    end
end


local POWERUP = {
    id = "powerup_regen",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.timerNameTick = "CFC_Powerups-Regen-Tick-" .. tostring( ply:SteamID64() )
    powerup.timerNameRemove = "CFC_Powerups-Regen-Remove-" .. tostring( ply:SteamID64() )
end

function POWERUP.ApplyEffect( powerup )
    local duration = getConf( "regen_duration" )
    local interval = getConf( "regen_interval" )

    local repetitions = duration / interval
    timer.Create( powerup.timerNameTick, interval, repetitions, powerupTick( powerup ) )
    timer.Create( powerup.timerNameRemove, duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    powerup.RegenSound = CreateSound( powerup.owner, getConf( "regen_sound" ) )
    powerup.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Regen Powerup" )
end

function POWERUP.Refresh( powerup )
    local duration = getConf( "regen_duration" )
    local interval = getConf( "regen_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( powerup.timerNameTick, interval, repetitions, powerupTick( powerup ) )
    timer.Start( powerup.timerNameRemove )

    powerup.owner:ChatPrint( "You've refreshed the duration of the Regen Powerup" )
end

function POWERUP.Remove( powerup )
    powerup.RegenSound:Stop()
    timer.Remove( powerup.timerNameTick )
    timer.Remove( powerup.timerNameRemove )

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Regen Powerup" )

    -- Make sure they don't have more 100 HP
    local plyHealth = powerup.owner:Health()
    if plyHealth > 100 then
        powerup.owner:SetHealth( 100 )
    end
end

CFCPowerups.RegisterPowerup( POWERUP )
