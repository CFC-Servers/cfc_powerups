local getConf = CFCPowerups.Config.get

local function powerupTick( powerup )
    return function()
        -- If the player is back to their normal super_speed, then re-apply the super_speed boost
        -- This is to account for other addons that might change the player's super_speed (weapon weight, charge weapons, etc)
        if powerup.owner:GetRunSpeed() ~= powerup.baseRunSpeed then return end

        PowerupManager.apply( powerup )
    end
end


local POWERUP = {
    id = "powerup_super_speed",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    -- Super Speed overtake Speed
    local speedPowerup = ply.Powerups.powerup_speed
    if speedPowerup then
        PowerupManager.remove( speedPowerup )
    end

    powerup.timerNameTick = "CFC_Powerups-SuperSpeed-Tick-" .. tostring( ply:SteamID64() )
    powerup.timerNameRemove = "CFC_Powerups-SuperSpeed-Remove-" .. tostring( ply:SteamID64() )

    local duration = getConf( "super_speed_duration" )
    local interval = getConf( "super_speed_interval" )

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

    owner:ChatPrint( "You've gained " .. duration .. " seconds of the Super Speed Powerup" )
end

function POWERUP.ApplyEffect( powerup )
    local owner = powerup.owner
    local superSpeedMultiplier = getConf( "super_speed_multiplier" )

    owner:SetDuckSpeed( powerup.baseDuckSpeed * superSpeedMultiplier )
    owner:SetUnDuckSpeed( powerup.baseUnDuckSpeed * superSpeedMultiplier )
    owner:SetCrouchedWalkSpeed( powerup.baseCrouchedWalkSpeed * superSpeedMultiplier )
    owner:SetSlowWalkSpeed( powerup.baseSlowWalkSpeed * superSpeedMultiplier )
    owner:SetWalkSpeed( powerup.baseWalkSpeed * superSpeedMultiplier )
    owner:SetRunSpeed( powerup.baseRunSpeed * superSpeedMultiplier )
    owner:SetLadderClimbSpeed( powerup.baseLadderClimbSpeed * superSpeedMultiplier )
    owner:SetMaxSpeed( powerup.baseMaxSpeed * superSpeedMultiplier )
end

function POWERUP.Refresh( powerup )
    local duration = getConf( "super_speed_duration" )
    local interval = getConf( "super_speed_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( powerup.timerNameTick, interval, repetitions, powerupTick( powerup ) )
    timer.Start( powerup.timerNameRemove )

    powerup.owner:ChatPrint( "You've refreshed your duration of the Super Speed Powerup" )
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

    owner:ChatPrint( "You've lost the Super Speed Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )


hook.Add( "CFC_Powerups_DisallowGetPowerup", "CFC_Powerups-SuperSpeed-BlockSpeed", function( ply, powerupId )
    if powerupId ~= "powerup_speed" then return end
    local superSpeedPowerup = ply.Powerups.powerup_super_speed
    if not superSpeedPowerup then return end

    return true, "Super Speed cannot be replaced with Speed"
end )
