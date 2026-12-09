local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
SpeedPowerup, POWERUP = Class.Create( "SpeedPowerup", Parent )

SpeedPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.timerNameTick = "CFC_Powerups-Speed-Tick-" .. tostring( ply:SteamID64() )
    self.timerNameRemove = "CFC_Powerups-Speed-Remove-" .. tostring( ply:SteamID64() )

    local duration = getConf( "speed_duration" )
    local interval = getConf( "speed_interval" )

    local repetitions = duration / interval
    timer.Create( self.timerNameTick, interval, repetitions, self:PowerupTick() )
    timer.Create( self.timerNameRemove, duration, 1, function()
        self:Remove()
    end )

    self.baseDuckSpeed = self.owner:GetDuckSpeed()
    self.baseUnDuckSpeed = self.owner:GetUnDuckSpeed()
    self.baseCrouchedWalkSpeed = self.owner:GetCrouchedWalkSpeed()
    self.baseSlowWalkSpeed = self.owner:GetSlowWalkSpeed()
    self.baseWalkSpeed = self.owner:GetWalkSpeed()
    self.baseRunSpeed = self.owner:GetRunSpeed()
    self.baseLadderClimbSpeed = self.owner:GetLadderClimbSpeed()
    self.baseMaxSpeed = self.owner:GetMaxSpeed()

    self.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Speed Powerup" )

    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    local owner = self.owner
    local speedMultiplier = getConf( "speed_multiplier" )

    owner:SetDuckSpeed( self.baseDuckSpeed * speedMultiplier )
    owner:SetUnDuckSpeed( self.baseUnDuckSpeed * speedMultiplier )
    owner:SetCrouchedWalkSpeed( self.baseCrouchedWalkSpeed * speedMultiplier )
    owner:SetSlowWalkSpeed( self.baseSlowWalkSpeed * speedMultiplier )
    owner:SetWalkSpeed( self.baseWalkSpeed * speedMultiplier )
    owner:SetRunSpeed( self.baseRunSpeed * speedMultiplier )
    owner:SetLadderClimbSpeed( self.baseLadderClimbSpeed * speedMultiplier )
    owner:SetMaxSpeed( self.baseMaxSpeed * speedMultiplier )

    return owner
end

function POWERUP:PowerupTick()
    local powerup = self

    return function()
        -- If the player is back to their normal speed, then re-apply the speed boost
        -- This is to account for other addons that might change the player's speed (weapon weight, charge weapons, etc)
        if powerup.owner:GetRunSpeed() ~= powerup.baseRunSpeed then return end

        powerup:ApplyEffect()
    end
end

function POWERUP:Refresh()
    Super.Refresh( self )

    local duration = getConf( "speed_duration" )
    local interval = getConf( "speed_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( self.timerNameTick, interval, repetitions, self:PowerupTick() )
    timer.Start( self.timerNameRemove )

    self.owner:ChatPrint( "You've refreshed your duration of the Speed Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.timerNameTick )
    timer.Remove( self.timerNameRemove )

    if not IsValid( self.owner ) then return end

    local owner = self.owner
    owner:SetDuckSpeed( self.baseDuckSpeed )
    owner:SetUnDuckSpeed( self.baseUnDuckSpeed )
    owner:SetCrouchedWalkSpeed( self.baseCrouchedWalkSpeed )
    owner:SetSlowWalkSpeed( self.baseSlowWalkSpeed )
    owner:SetWalkSpeed( self.baseWalkSpeed )
    owner:SetRunSpeed( self.baseRunSpeed )
    owner:SetLadderClimbSpeed( self.baseLadderClimbSpeed )
    owner:SetMaxSpeed( self.baseMaxSpeed )

    owner:ChatPrint( "You've lost the Speed Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

SpeedPowerup.powerupID = "powerup_speed"

SpeedPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( SpeedPowerup )

return SpeedPowerup
