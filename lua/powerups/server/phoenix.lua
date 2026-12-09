local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

-- Inflictors that use damage to check for hittability, rather than actually dealing damage.
-- Makes the Phoenix powerup not try to revive on these.
local IGNORED_INFLICTORS = {
    cfc_simple_ent_antigrav_grenade = true,
    cfc_simple_ent_bubble_grenade = true,
    cfc_simple_ent_curse_grenade = true
}

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
PhoenixPowerup, POWERUP = Class.Create( "PhoenixPowerup", Parent )

PhoenixPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.UsesRemaining = getConf( "phoenix_uses" )
    self.reviveHealth = getConf( "phoenix_revive_health" )
    self.reviveArmor = getConf( "phoenix_revive_armor" )
    self.immunityDamageMult = getConf( "phoenix_immunity_damage_multiplier" )
    self.immunityDuration = getConf( "phoenix_immunity_duration" )

    self.setModel = FindMetaTable( "Entity" ).SetModel -- CFC blocks skeleton and charple by wrapping Player:SetModel()

    self:ApplyEffect()
end

function POWERUP:Revive()
    self.UsesRemaining = self.UsesRemaining - 1
    self.immune = true
    self.ownerModel = self.owner:GetModel()

    local maxRegenHealth = math.min( self.reviveHealth, self.owner:GetMaxHealth() )
    local maxRegenArmor = math.min( self.reviveArmor, self.owner:GetMaxArmor() )

    do
        local owner = self.owner
        owner:SetHealth( 1 )
        owner:SetArmor( maxRegenArmor == 0 and 0 or 1 )
        owner:ChatPrint( "Like a phoenix, you rise from the ashes! (" .. self.UsesRemaining .. " uses remaining)" )

        local splodePitch = math.random( 80, 90 )
        owner:EmitSound( "ambient/levels/labs/electric_explosion4.wav", 75, splodePitch, 1 )
        owner:ScreenFade( SCREENFADE.IN, Color( 255, 240, 230, 150 ), 2, 0.1 )

        util.ScreenShake( owner:GetPos(), 10, 20, 2.5, 1500 )
        util.ScreenShake( owner:GetPos(), 40, 40, 0.5, 500 )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( self.owner:GetPos() )
        eff:SetNormal( Vector( 0, 0, 1 ) )

        util.Effect( "VortDispel", eff, true, true )
        util.Effect( "HL1GaussWallImpact2", eff, true, true )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( self.owner:WorldSpaceCenter() )
        eff:SetNormal( Vector( 0, 0, -1 ) )
        eff:SetMagnitude( 50 )

        util.Effect( "HL1GaussWallPunchExit", eff, true, true )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( self.owner:GetPos() )
        eff:SetMagnitude( 1 )
        eff:SetScale( 1 )

        util.Effect( "cball_explode", eff, true, true )
    end

    self.setModel( self.owner, "models/player/charple.mdl" )

    do
        local holyMusic = CreateSound( self.owner, "music/hl2_song10.mp3" )
        self.holyMusic = holyMusic

        local songPitch = math.random( 140, 160 )
        holyMusic:PlayEx( 1, songPitch )
        holyMusic:FadeOut( self.immunityDuration )
    end

    do
        local heartbeatSound = CreateSound( self.owner, "player/heartbeat1.wav" )
        self.heartbeatSound = heartbeatSound

        heartbeatSound:Play( 75, 80 )
    end

    -- slowly regen health + armor from 0
    timer.Create( self.regenTimerName, 0.1, 0, function()
        local good = self.immune and IsValid( self.owner )
        if not good then return timer.Remove( self.regenTimerName ) end

        local owner = self.owner

        local health = owner:Health()
        if health < maxRegenHealth then
            local addHealth = math.random( 1, 5 )
            local newHealth = math.Clamp( health + addHealth, 0, maxRegenHealth )

            owner:SetHealth( newHealth )
        end

        local armor = owner:Armor()
        if armor < maxRegenArmor then
            local addArmor = math.random( 1, 5 )
            local newArmor = math.Clamp( armor + addArmor, 0, maxRegenArmor )

            owner:SetArmor( newArmor )
        end
    end )

    timer.Create( self.timerName, self.immunityDuration, 1, function()
        self.immune = false
        timer.Remove( self.regenTimerName )

        if IsValid( self.owner ) then
            self.holyMusic:Stop()
            self.holyMusic = nil
            self.heartbeatSound:Stop()
            self.heartbeatSound = nil

            self.setModel( self.owner, self.ownerModel )
            self.ownerModel = nil

            for i = 1, 5 do
                local pitch = Lerp( i / 5, 80, 140 )
                self.owner:EmitSound( "ambient/machines/thumper_hit.wav", 75, pitch, 0.5 )
            end
        end

        if not ( self.UsesRemaining > 0 ) then
            self:Remove()
        end
    end )
end

function POWERUP:DamageWatcher()
    return function( victim, damageInfo )
        if victim ~= self.owner then return end
        if self.immune then return true end
        if not victim:Alive() then return end

        local newHealth = math.floor( victim:Health() - damageInfo:GetDamage() )
        if not ( newHealth <= 0 ) then return end

        -- In case another addon intentionally blocks the damage in HOOK_LOW after us
        -- (e.g. cfc_pvp_weapons using damage events to check if a grenade's special effect can be applied)
        local shouldIgnore = hook.Run( "CFC_Powerups-Phoenix-ShouldIgnoreDamage", victim, damageInfo )
        if shouldIgnore == true then return end

        self:Revive()

        return true
    end
end

function POWERUP:DamageVictimWatcher()
    return function( victim, damageInfo )
        if victim == self.owner then return end
        if not self.immune then return end

        -- Multiplier of outgoing damage while the owner is immune
        damageInfo:ScaleDamage( self.immunityDamageMult )
    end
end

-- We need EF_NO_DISSOLVE to prevent combine balls from bypassing the revive,
--  but it also makes them not create a damage event, so we need a collision listener
--  to deduct uses when the player is hit by a combine ball.
function POWERUP:CollisionListener()
    return function( _, colData )
        local otherEnt = colData.HitEntity
        if not IsValid( otherEnt ) then return end
        if otherEnt:GetClass() ~= "prop_combine_ball" then return end
        if otherEnt._cfcPowerups_phoenix_alreadyHit then return end

        -- Remove the combine ball, and add a flag to account for multiple collisions happening in the same tick.
        otherEnt._cfcPowerups_phoenix_alreadyHit = true
        otherEnt:Remove()

        if not self.immune then
            self:Revive()
        end
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    local steamID = self.owner:SteamID64()

    self.damageWatcherName = "CFC_Powerups-Phoenix-DamageWatcher-" .. tostring( steamID )
    self.damageVictimWatcherName = "CFC_Powerups-Phoenix-DamageVictimWatcher-" .. tostring( steamID )
    self.timerName = "CFC_Powerups-Phoenix-Timer-" .. tostring( steamID )
    self.regenTimerName = "CFC_Powerups-Phoenix-Regen-Timer-" .. tostring( steamID )
    self.collisionListenerID = self.owner:AddCallback( "PhysicsCollide", self:CollisionListener() )

    hook.Add( "EntityTakeDamage", self.damageWatcherName, self:DamageWatcher(), HOOK_LOW ) -- Low so we go after any other damage modifiers or blockers
    hook.Add( "EntityTakeDamage", self.damageVictimWatcherName, self:DamageVictimWatcher() ) -- Normal priority

    self.hadNoDissolve = self.owner:IsEFlagSet( EFL_NO_DISSOLVE )

    self.owner:AddEFlags( EFL_NO_DISSOLVE ) -- Prevent combine balls from bypassing the revive
    self.owner:ChatPrint( "You've gained " .. self.UsesRemaining .. " Phoenix round(s)" )
end

function POWERUP:Refresh()
    Super.Refresh( self )

    local usesGained = getConf( "phoenix_uses" )
    local maxUses = getConf( "phoenix_max_uses" )
    local oldUses = self.UsesRemaining
    local newUses = math.min( oldUses + usesGained, maxUses )

    self.UsesRemaining = newUses
    self.owner:ChatPrint( "You've gained " .. ( newUses - oldUses ) .. " extra Phoenix round(s) (total: " .. self.UsesRemaining .. ")" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.timerName )
    timer.Remove( self.regenTimerName )
    hook.Remove( "EntityTakeDamage", self.damageWatcherName )
    hook.Remove( "EntityTakeDamage", self.damageVictimWatcherName )

    if not IsValid( self.owner ) then return end

    if self.holyMusic then
        self.holyMusic:Stop()
    end

    if self.heartbeatSound then
        self.heartbeatSound:Stop()
    end

    self.owner:RemoveCallback( "PhysicsCollide", self.collisionListenerID )

    if not self.hadNoDissolve then
        self.owner:RemoveEFlags( EFL_NO_DISSOLVE )
    end

    if self.ownerModel then
        self.setModel( self.owner, self.ownerModel )
    end

    if self.UsesRemaining == 0 then
        self.owner:ChatPrint( "You've lost the Phoenix Powerup" )
    else
        -- The owner died directly from :Kill() or something else
        self.owner:ChatPrint( "The Phoenix spirit tried, but your body was unrecoverable..." )
    end

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

PhoenixPowerup.powerupID = "powerup_phoenix"

PhoenixPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( PhoenixPowerup )


hook.Add( "CFC_Powerups_DisallowGetPowerup", "CFC_Powerups-Phoenix-EnforceUseLimit", function( _, powerupId, existingPowerup )
    if powerupId ~= "powerup_phoenix" then return end
    if not existingPowerup then return end

    local maxUses = getConf( "phoenix_max_uses" )
    if not ( existingPowerup.UsesRemaining >= maxUses ) then return end

    return true, "You're maxed out on Phoenix uses"
end )

hook.Add( "CFC_Powerups-Phoenix-ShouldIgnoreDamage", "CFC_Powerups-Phoenix-IgnoredInflictors", function( _, damageInfo )
    local inflictor = damageInfo:GetInflictor()
    if not IsValid( inflictor ) then return end
    if not IGNORED_INFLICTORS[inflictor:GetClass()] then return end

    return true
end )
