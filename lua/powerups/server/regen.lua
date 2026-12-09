local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
RegenPowerup, POWERUP = Class.Create( "RegenPowerup", Parent )

RegenPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.timerNameTick = "CFC_Powerups-Regen-Tick-" .. tostring( ply:SteamID64() )
    self.timerNameRemove = "CFC_Powerups-Regen-Remove-" .. tostring( ply:SteamID64() )

    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    local duration = getConf( "regen_duration" )
    local interval = getConf( "regen_interval" )

    local repetitions = duration / interval
    timer.Create( self.timerNameTick, interval, repetitions, self:PowerupTick() )
    timer.Create( self.timerNameRemove, duration, 1, function()
        self:Remove()
    end )

    self.RegenSound = CreateSound( self.owner, getConf( "regen_sound" ) )
    self.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Regen Powerup" )
end

function POWERUP:PowerupTick()
    local powerup = self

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

function POWERUP:Refresh()
    Super.Refresh( self )

    local duration = getConf( "regen_duration" )
    local interval = getConf( "regen_interval" )

    -- timer.Start() doesn't reset the repetitions to its original value, the tick timer has to be re-created.
    local repetitions = duration / interval
    timer.Create( self.timerNameTick, interval, repetitions, self:PowerupTick() )
    timer.Start( self.timerNameRemove )

    self.owner:ChatPrint( "You've refreshed the duration of the Regen Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )
    self.RegenSound:Stop()
    timer.Remove( self.timerNameTick )
    timer.Remove( self.timerNameRemove )

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Regen Powerup" )

    -- Make sure they don't have more 100 HP
    local plyHealth = self.owner:Health()
    if plyHealth > 100 then
        self.owner:SetHealth( 100 )
    end

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

RegenPowerup.powerupID = "powerup_regen"

RegenPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( RegenPowerup )

return RegenPowerup
