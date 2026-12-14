local getConf = CFCPowerups.Config.get

local function powerupTick( powerup )
    return function()
        -- If the player is back to their normal speed, then re-apply the speed boost
        -- This is to account for other addons that might change the player's speed (weapon weight, charge weapons, etc)
        if powerup.owner:GetRunSpeed() ~= powerup.baseRunSpeed then return end

        PowerupManager.apply( powerup )
    end
end


local POWERUP = {
    id = "powerup_speed",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.timerNameTick = "CFC_Powerups-Speed-Tick-" .. tostring( ply:SteamID64() )
    powerup.timerNameRemove = "CFC_Powerups-Speed-Remove-" .. tostring( ply:SteamID64() )

    local duration = getConf( "speed_duration" )
    local interval = getConf( "speed_interval" )

    local repetitions = duration / interval
    timer.Create( powerup.timerNameTick, interval, repetitions, powerupTick( powerup ) )
    timer.Create( powerup.timerNameRemove, duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    local owner = powerup.owner
    powerup.baseDuckSpeed = owner:GetDuckSpeed()
    powerup.baseUnDuckSpeed = owner:GetUnDuckSpeed()
    powerup.baseCrouchedWalkSpeed = owner:GetCrouchedWalkSpeed()
    powerup.baseSlowWalkSpeed = owner:GetSlowWalkSpeed()
    powerup.baseWalkSpeed = owner:GetWalkSpeed()
    powerup.baseRunSpeed = owner:GetRunSpeed()
    powerup.baseLadderClimbSpeed = owner:GetLadderClimbSpeed()
    powerup.baseMaxSpeed = owner:GetMaxSpeed()

    owner:ChatPrint( "You've gained " .. duration .. " seconds of the Speed Powerup" )
end

function POWERUP.ApplyEffect( powerup )
    local owner = powerup.owner
    local speedMultiplier = getConf( "speed_multiplier" )

    owner:SetDuckSpeed( powerup.baseDuckSpeed * speedMultiplier )
    owner:SetUnDuckSpeed( powerup.baseUnDuckSpeed * speedMultiplier )
    owner:SetCrouchedWalkSpeed( powerup.baseCrouchedWalkSpeed * speedMultiplier )
    owner:SetSlowWalkSpeed( powerup.baseSlowWalkSpeed * speedMultiplier )
    owner:SetWalkSpeed( powerup.baseWalkSpeed * speedMultiplier )
    owner:SetRunSpeed( powerup.baseRunSpeed * speedMultiplier )
    owner:SetLadderClimbSpeed( powerup.baseLadderClimbSpeed * speedMultiplier )
    owner:SetMaxSpeed( powerup.baseMaxSpeed * speedMultiplier )
end

function POWERUP.Refresh( powerup )
    local duration = getConf( "speed_duration" )
    local interval = getConf( "speed_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( powerup.timerNameTick, interval, repetitions, powerupTick( powerup ) )
    timer.Start( powerup.timerNameRemove )

    powerup.owner:ChatPrint( "You've refreshed your duration of the Speed Powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.timerNameTick )
    timer.Remove( powerup.timerNameRemove )

    if not IsValid( powerup.owner ) then return end

    local owner = powerup.owner
    owner:SetDuckSpeed( powerup.baseDuckSpeed )
    owner:SetUnDuckSpeed( powerup.baseUnDuckSpeed )
    owner:SetCrouchedWalkSpeed( powerup.baseCrouchedWalkSpeed )
    owner:SetSlowWalkSpeed( powerup.baseSlowWalkSpeed )
    owner:SetWalkSpeed( powerup.baseWalkSpeed )
    owner:SetRunSpeed( powerup.baseRunSpeed )
    owner:SetLadderClimbSpeed( powerup.baseLadderClimbSpeed )
    owner:SetMaxSpeed( powerup.baseMaxSpeed )

    owner:ChatPrint( "You've lost the Speed Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
