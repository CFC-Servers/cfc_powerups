local Class = include( "powerups/shared/class.lua" )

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

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
ViperPowerup, POWERUP = Class.Create( "ViperPowerup", Parent )

ViperPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.timerName = "CFC_Powerups_Viper-" .. tostring( self.owner:SteamID64() )
    self.hookName = self.timerName

    self:ApplyEffect()
end

function POWERUP:CreateDamageWatcher()
    return function( recipient, dmg )
        if not ( IsValid( recipient ) and recipient:IsPlayer() ) then return end

        local attacker = dmg:GetAttacker()

        if not ( IsValid( attacker ) and attacker:IsPlayer() ) then return end
        if attacker ~= self.owner then return end

        local attackerWeapon = attacker:GetActiveWeapon()

        if not IsValid( attackerWeapon ) then return end

        attackerWeapon = attackerWeapon:GetClass()

        if not MELEE_WEAPONS[attackerWeapon] then return end

        local multiplier = getConf( "viper_multiplier" )
        Logger:info( "Scaling damage by: " .. multiplier )
        dmg:ScaleDamage( multiplier )
    end
end

function POWERUP:CreateWeaponChangeWatcher()
    local viperMaterial = getConf( "viper_material" )

    return function( ply, oldWeapon, newWeapon )
        if not IsValid( newWeapon ) then return end
        if ply ~= self.owner then return end

        local newClass = newWeapon:GetClass()

        if MELEE_WEAPONS[newClass] then
            local owner = self.owner
            owner:SetMaterialForced( viperMaterial )
            owner:DrawShadow( false )

            newWeapon:SetMaterial( viperMaterial )
        else
            local owner = self.owner
            owner:SetMaterialForced( "" )
            owner:DrawShadow( true )

            if not IsValid( oldWeapon ) then return end

            oldWeapon:SetMaterial( "" )
        end
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    local duration = getConf( "viper_duration" )
    timer.Create( self.timerName, duration, 1, function()
        self:Remove()
    end )

    local damageWatcher = self:CreateDamageWatcher()
    hook.Add( "EntityTakeDamage", self.hookName, damageWatcher )

    local weaponChangeWatcher = self:CreateWeaponChangeWatcher()
    hook.Add( "PlayerSwitchWeapon", self.hookName, weaponChangeWatcher )

    self.owner:ChatPrint( "You've gained the Viper Powerup" )
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.timerName )

    self.owner:ChatPrint( "You've refreshed the duration of the Viper Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )
    timer.Remove( self.timerName )
    hook.Remove( "EntityTakeDamage", self.hookName )
    hook.Remove( "PlayerSwitchWeapon", self.hookName )

    if not IsValid( self.owner ) then return end

    local owner = self.owner
    owner:SetMaterialForced( "" )
    owner:DrawShadow( true )
    owner:ChatPrint( "You've lost the Viper Powerup" )

    local weapons = self.owner:GetWeapons()
    for i = 1, #weapons do
        weapons[i]:SetMaterial( "" )
    end

    self.owner.Powerups[self.__class.powerupID] = nil
end

ViperPowerup.powerupID = "powerup_viper"

ViperPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( ViperPowerup )

return ViperPowerup
