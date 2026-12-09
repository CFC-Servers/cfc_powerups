local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
AmmoPowerup, POWERUP = Class.Create( "AmmoPowerup", Parent )

AmmoPowerup.__init = function( self, ply )
    Parent.__init( self, ply )
    self:ApplyEffect()
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    local duration = getConf( "ammo_duration" )
    local refreshInterval = getConf( "ammo_refresh_interval" )

    self.ensureAmmoTimer = "CFC_Powerups-Ammo-EnsureAmmo-" .. tostring( self.owner:SteamID64() )
    timer.Create( self.ensureAmmoTimer, refreshInterval, 0, function()
        self:RefreshAmmo()
    end )

    self.durationTimer = "CFC_Powerups-Ammo-" .. tostring( self.owner:SteamID64() )
    timer.Create( self.durationTimer, duration, 1, function()
        self:Remove()
    end )

    self.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Ammo Powerup" )
end

function POWERUP:RefreshAmmo()
    if not IsValid( self.owner ) then return end
    if not self.owner:Alive() then return end

    local giveThreshold = getConf( "ammo_secondary_min" )
    local secondaryGiveAmount = getConf( "ammo_secondary_refresh_amount" )

    local ownerWeapon = self.owner:GetActiveWeapon()

    if not IsValid( ownerWeapon ) then return end

    local ammo2 = ownerWeapon:GetSecondaryAmmoType()
    local canSetAmmo2 = ammo2 and ammo2 ~= -1
    local shouldSetAmmo2 = canSetAmmo2 and self.owner:GetAmmoCount( ammo2 ) < giveThreshold

    if shouldSetAmmo2 then
        self.owner:GiveAmmo( secondaryGiveAmount, ammo2, false )
    end

    ownerWeapon:SetClip1( 100 )
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.ensureAmmoTimer )
    self.owner:ChatPrint( "You've refreshed the duration of the Ammo Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )
    timer.Remove( self.ensureAmmoTimer )
    timer.Remove( self.durationTimer )

    if not IsValid( self.owner ) then return end

    local weapons = self.owner:GetWeapons()

    for i = 1, #weapons do
        local wep = weapons[i]
        wep:SetClip1( wep:GetMaxClip1() )

        local ammo2 = wep:GetSecondaryAmmoType()

        if ammo2 ~= -1 then
            self.owner:SetAmmo( 0, ammo2 )
        end
    end

    self.owner:ChatPrint( "You've lost the Ammo Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

AmmoPowerup.powerupID = "powerup_ammo"

AmmoPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( AmmoPowerup )

return AmmoPowerup
