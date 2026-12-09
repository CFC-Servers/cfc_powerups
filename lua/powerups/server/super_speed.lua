local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
SuperSpeedPowerup, POWERUP = Class.Create( "SuperSpeedPowerup", Parent )

SuperSpeedPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    -- Super Speed overtake Speed
    local speedPowerup = ply.Powerups.powerup_speed
    if speedPowerup then
        speedPowerup:Remove()
    end

    self.timerNameTick = "CFC_Powerups-SuperSpeed-Tick-" .. tostring( ply:SteamID64() )
    self.timerNameRemove = "CFC_Powerups-SuperSpeed-Remove-" .. tostring( ply:SteamID64() )

    local duration = getConf( "super_speed_duration" )
    local interval = getConf( "super_speed_interval" )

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

    self.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Super Speed Powerup" )

    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    local owner = self.owner
    local super_speedMultiplier = getConf( "super_speed_multiplier" )

    owner:SetDuckSpeed( self.baseDuckSpeed * super_speedMultiplier )
    owner:SetUnDuckSpeed( self.baseUnDuckSpeed * super_speedMultiplier )
    owner:SetCrouchedWalkSpeed( self.baseCrouchedWalkSpeed * super_speedMultiplier )
    owner:SetSlowWalkSpeed( self.baseSlowWalkSpeed * super_speedMultiplier )
    owner:SetWalkSpeed( self.baseWalkSpeed * super_speedMultiplier )
    owner:SetRunSpeed( self.baseRunSpeed * super_speedMultiplier )
    owner:SetLadderClimbSpeed( self.baseLadderClimbSpeed * super_speedMultiplier )
    owner:SetMaxSpeed( self.baseMaxSpeed * super_speedMultiplier )

    return owner
end

function POWERUP:PowerupTick()
    local powerup = self

    return function()
        -- If the player is back to their normal super_speed, then re-apply the super_speed boost
        -- This is to account for other addons that might change the player's super_speed (weapon weight, charge weapons, etc)
        if powerup.owner:GetRunSpeed() ~= powerup.baseRunSpeed then return end

        powerup:ApplyEffect()
    end
end

function POWERUP:Refresh()
    Super.Refresh( self )

    local duration = getConf( "super_speed_duration" )
    local interval = getConf( "super_speed_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( self.timerNameTick, interval, repetitions, self:PowerupTick() )
    timer.Start( self.timerNameRemove )

    self.owner:ChatPrint( "You've refreshed your duration of the Super Speed Powerup" )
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

    owner:ChatPrint( "You've lost the Super Speed Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

SuperSpeedPowerup.powerupID = "powerup_super_speed"

SuperSpeedPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( SuperSpeedPowerup )


hook.Add( "CFC_Powerups_DisallowGetPowerup", "CFC_Powerups-SuperSpeed-BlockSpeed", function( ply, powerupId )
    if powerupId ~= "powerup_speed" then return end
    local superSpeedPowerup = ply.Powerups.powerup_super_speed
    if not superSpeedPowerup then return end

    return true, "Super Speed cannot be replaced with Speed"
end )
