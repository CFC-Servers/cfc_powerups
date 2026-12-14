local getConf = CFCPowerups.Config.get

local function refreshAmmo( powerup )
    if not IsValid( powerup.owner ) then return end
    if not powerup.owner:Alive() then return end

    local giveThreshold = getConf( "ammo_secondary_min" )
    local secondaryGiveAmount = getConf( "ammo_secondary_refresh_amount" )

    local ownerWeapon = powerup.owner:GetActiveWeapon()

    if not IsValid( ownerWeapon ) then return end

    local ammo2 = ownerWeapon:GetSecondaryAmmoType()
    local canSetAmmo2 = ammo2 and ammo2 ~= -1
    local shouldSetAmmo2 = canSetAmmo2 and powerup.owner:GetAmmoCount( ammo2 ) < giveThreshold

    if shouldSetAmmo2 then
        powerup.owner:GiveAmmo( secondaryGiveAmount, ammo2, false )
    end

    ownerWeapon:SetClip1( 100 )
end


local POWERUP = {
    id = "powerup_ammo",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.ApplyEffect( powerup )
    local duration = getConf( "ammo_duration" )
    local refreshInterval = getConf( "ammo_refresh_interval" )

    powerup.ensureAmmoTimer = "CFC_Powerups-Ammo-EnsureAmmo-" .. tostring( powerup.owner:SteamID64() )
    timer.Create( powerup.ensureAmmoTimer, refreshInterval, 0, function()
        refreshAmmo( powerup )
    end )

    powerup.durationTimer = "CFC_Powerups-Ammo-" .. tostring( powerup.owner:SteamID64() )
    timer.Create( powerup.durationTimer, duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    powerup.owner:ChatPrint( "You've gained " .. duration .. " seconds of the Ammo Powerup" )
end

function POWERUP.Refresh( powerup )
    -- BUG: This restarts the ammo refresh timer instead of the duration timer. See BUGS.md
    timer.Start( powerup.ensureAmmoTimer )
    powerup.owner:ChatPrint( "You've refreshed the duration of the Ammo Powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.ensureAmmoTimer )
    timer.Remove( powerup.durationTimer )

    if not IsValid( powerup.owner ) then return end

    local weapons = powerup.owner:GetWeapons()

    for i = 1, #weapons do
        local wep = weapons[i]
        wep:SetClip1( wep:GetMaxClip1() )

        local ammo2 = wep:GetSecondaryAmmoType()

        if ammo2 ~= -1 then
            powerup.owner:SetAmmo( 0, ammo2 )
        end
    end

    powerup.owner:ChatPrint( "You've lost the Ammo Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
