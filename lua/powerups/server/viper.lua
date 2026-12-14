local getConf = CFCPowerups.Config.get

local Logger = CFCPowerups.Logger

local MELEE_WEAPONS = {
    ["m9k_knife"] = true,
    ["m9k_damascus"] = true,
    ["m9k_machete"] = true,
    ["m9k_thrown_knife"] = true,
    ["m9k_harpoon"] = true,
    ["m9k_fists"] = true,
    ["cw_ws_pamachete"] = true,
    ["weapon_fists"] = true,
    ["weapon_crowbar"] = true,
    ["weapon_stunstick"] = true,
    ["cw_extrema_ratio_official"] = true,
    ["tfa_l4d2mw_bat"] = true,
    ["tfa_l4d2mw_baton"] = true,
    ["tfa_l4d2mw_crowbar"] = true,
    ["tfa_l4d2mw_etool"] = true,
    ["tfa_l4d2mw_fireaxe"] = true,
    ["tfa_l4d2mw_golfclub"] = true,
    ["tfa_l4d2mw_katana"] = true,
    ["tfa_l4d2mw_knife"] = true,
    ["tfa_l4d2mw_machete"] = true,
    ["tfa_l4d2mw_metalbat"] = true,
    ["tfa_l4d2mw_pitchfork"] = true,
    ["tfa_l4d2mw_shovel"] = true,
    -- ["tfa_l4d2mw_riotshield"] = true, -- riot shield is stinky and lame
    ["tfa_l4d2mw_sledgehammer"] = true,
    ["cfc_slappers"] = true,
    ["cfc_super_slappers"] = true
}

local function createDamageWatcher( powerup )
    return function( recipient, dmg )
        if not ( IsValid( recipient ) and recipient:IsPlayer() ) then return end

        local attacker = dmg:GetAttacker()

        if not ( IsValid( attacker ) and attacker:IsPlayer() ) then return end
        if attacker ~= powerup.owner then return end

        local attackerWeapon = attacker:GetActiveWeapon()

        if not IsValid( attackerWeapon ) then return end

        attackerWeapon = attackerWeapon:GetClass()

        if not MELEE_WEAPONS[attackerWeapon] then return end

        local multiplier = getConf( "viper_multiplier" )
        Logger:info( "Scaling damage by: " .. multiplier )
        dmg:ScaleDamage( multiplier )
    end
end

local function createWeaponChangeWatcher( powerup )
    local viperMaterial = getConf( "viper_material" )

    return function( ply, oldWeapon, newWeapon )
        if not IsValid( newWeapon ) then return end
        if ply ~= powerup.owner then return end

        local newClass = newWeapon:GetClass()
        local owner = powerup.owner

        if MELEE_WEAPONS[newClass] then
            owner:SetMaterialForced( viperMaterial )
            owner:DrawShadow( false )

            newWeapon:SetMaterial( viperMaterial )
        else
            owner:SetMaterialForced( "" )
            owner:DrawShadow( true )

            if not IsValid( oldWeapon ) then return end

            oldWeapon:SetMaterial( "" )
        end
    end
end


local POWERUP = {
    id = "powerup_viper",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    powerup.timerName = "CFC_Powerups_Viper-" .. tostring( powerup.owner:SteamID64() )
    powerup.hookName = powerup.timerName
end

function POWERUP.ApplyEffect( powerup )
    local duration = getConf( "viper_duration" )
    timer.Create( powerup.timerName, duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    local damageWatcher = createDamageWatcher( powerup )
    hook.Add( "EntityTakeDamage", powerup.hookName, damageWatcher )

    local weaponChangeWatcher = createWeaponChangeWatcher( powerup )
    hook.Add( "PlayerSwitchWeapon", powerup.hookName, weaponChangeWatcher )

    powerup.owner:ChatPrint( "You've gained the Viper Powerup" )
end

function POWERUP.Refresh( powerup )
    timer.Start( powerup.timerName )

    powerup.owner:ChatPrint( "You've refreshed the duration of the Viper Powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.timerName )
    hook.Remove( "EntityTakeDamage", powerup.hookName )
    hook.Remove( "PlayerSwitchWeapon", powerup.hookName )

    if not IsValid( powerup.owner ) then return end

    local owner = powerup.owner
    owner:SetMaterialForced( "" )
    owner:DrawShadow( true )
    owner:ChatPrint( "You've lost the Viper Powerup" )

    local weapons = owner:GetWeapons()
    for i = 1, #weapons do
        weapons[i]:SetMaterial( "" )
    end
end

CFCPowerups.RegisterPowerup( POWERUP )
