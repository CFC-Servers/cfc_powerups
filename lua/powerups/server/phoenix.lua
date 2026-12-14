local getConf = CFCPowerups.Config.get

-- Inflictors that use damage to check for hittability, rather than actually dealing damage.
-- Makes the Phoenix powerup not try to revive on these.
local IGNORED_INFLICTORS = {
    cfc_simple_ent_antigrav_grenade = true,
    cfc_simple_ent_bubble_grenade = true,
    cfc_simple_ent_curse_grenade = true
}

local function revive( powerup )
    powerup.UsesRemaining = powerup.UsesRemaining - 1
    powerup.immune = true
    powerup.ownerModel = powerup.owner:GetModel()

    local maxRegenHealth = math.min( powerup.reviveHealth, powerup.owner:GetMaxHealth() )
    local maxRegenArmor = math.min( powerup.reviveArmor, powerup.owner:GetMaxArmor() )

    do
        local owner = powerup.owner
        owner:SetHealth( 1 )
        owner:SetArmor( maxRegenArmor == 0 and 0 or 1 )
        owner:ChatPrint( "Like a phoenix, you rise from the ashes! (" .. powerup.UsesRemaining .. " uses remaining)" )

        local splodePitch = math.random( 80, 90 )
        owner:EmitSound( "ambient/levels/labs/electric_explosion4.wav", 75, splodePitch, 1 )
        owner:ScreenFade( SCREENFADE.IN, Color( 255, 240, 230, 150 ), 2, 0.1 )

        util.ScreenShake( owner:GetPos(), 10, 20, 2.5, 1500 )
        util.ScreenShake( owner:GetPos(), 40, 40, 0.5, 500 )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( powerup.owner:GetPos() )
        eff:SetNormal( Vector( 0, 0, 1 ) )

        util.Effect( "VortDispel", eff, true, true )
        util.Effect( "HL1GaussWallImpact2", eff, true, true )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( powerup.owner:WorldSpaceCenter() )
        eff:SetNormal( Vector( 0, 0, -1 ) )
        eff:SetMagnitude( 50 )

        util.Effect( "HL1GaussWallPunchExit", eff, true, true )
    end

    do
        local eff = EffectData()
        eff:SetOrigin( powerup.owner:GetPos() )
        eff:SetMagnitude( 1 )
        eff:SetScale( 1 )

        util.Effect( "cball_explode", eff, true, true )
    end

    powerup.setModel( powerup.owner, "models/player/charple.mdl" )

    do
        local holyMusic = CreateSound( powerup.owner, "music/hl2_song10.mp3" )
        powerup.holyMusic = holyMusic

        local songPitch = math.random( 140, 160 )
        holyMusic:PlayEx( 1, songPitch )
        holyMusic:FadeOut( powerup.immunityDuration )
    end

    do
        local heartbeatSound = CreateSound( powerup.owner, "player/heartbeat1.wav" )
        powerup.heartbeatSound = heartbeatSound

        heartbeatSound:Play( 75, 80 )
    end

    -- slowly regen health + armor from 0
    timer.Create( powerup.regenTimerName, 0.1, 0, function()
        local good = powerup.immune and IsValid( powerup.owner )
        if not good then return timer.Remove( powerup.regenTimerName ) end

        local owner = powerup.owner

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

    timer.Create( powerup.timerName, powerup.immunityDuration, 1, function()
        powerup.immune = false
        timer.Remove( powerup.regenTimerName )

        if IsValid( powerup.owner ) then
            powerup.holyMusic:Stop()
            powerup.holyMusic = nil
            powerup.heartbeatSound:Stop()
            powerup.heartbeatSound = nil

            powerup.setModel( powerup.owner, powerup.ownerModel )
            powerup.ownerModel = nil

            for i = 1, 5 do
                local pitch = Lerp( i / 5, 80, 140 )
                powerup.owner:EmitSound( "ambient/machines/thumper_hit.wav", 75, pitch, 0.5 )
            end
        end

        if not ( powerup.UsesRemaining > 0 ) then
            PowerupManager.remove( powerup )
        end
    end )
end

local function damageWatcher( powerup )
    return function( victim, damageInfo )
        if victim ~= powerup.owner then return end
        if powerup.immune then return true end
        if not victim:Alive() then return end

        local newHealth = math.floor( victim:Health() - damageInfo:GetDamage() )
        if not ( newHealth <= 0 ) then return end

        -- In case another addon intentionally blocks the damage in HOOK_LOW after us
        -- (e.g. cfc_pvp_weapons using damage events to check if a grenade's special effect can be applied)
        local shouldIgnore = hook.Run( "CFC_Powerups-Phoenix-ShouldIgnoreDamage", victim, damageInfo )
        if shouldIgnore == true then return end

        revive( powerup )

        return true
    end
end

local function damageVictimWatcher( powerup )
    return function( victim, damageInfo )
        if victim == powerup.owner then return end
        if not powerup.immune then return end

        -- Multiplier of outgoing damage while the owner is immune
        damageInfo:ScaleDamage( powerup.immunityDamageMult )
    end
end

-- We need EF_NO_DISSOLVE to prevent combine balls from bypassing the revive,
--  but it also makes them not create a damage event, so we need a collision listener
--  to deduct uses when the player is hit by a combine ball.
local function collisionListener( powerup )
    return function( _, colData )
        local otherEnt = colData.HitEntity
        if not IsValid( otherEnt ) then return end
        if otherEnt:GetClass() ~= "prop_combine_ball" then return end
        if otherEnt._cfcPowerups_phoenix_alreadyHit then return end

        -- Remove the combine ball, and add a flag to account for multiple collisions happening in the same tick.
        otherEnt._cfcPowerups_phoenix_alreadyHit = true
        otherEnt:Remove()

        if not powerup.immune then
            revive( powerup )
        end
    end
end


local POWERUP = {
    id = "powerup_phoenix",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    powerup.UsesRemaining = getConf( "phoenix_uses" )
    powerup.reviveHealth = getConf( "phoenix_revive_health" )
    powerup.reviveArmor = getConf( "phoenix_revive_armor" )
    powerup.immunityDamageMult = getConf( "phoenix_immunity_damage_multiplier" )
    powerup.immunityDuration = getConf( "phoenix_immunity_duration" )

    powerup.setModel = FindMetaTable( "Entity" ).SetModel -- CFC blocks skeleton and charple by wrapping Player:SetModel()
end

function POWERUP.ApplyEffect( powerup )
    local steamID = powerup.owner:SteamID64()

    powerup.damageWatcherName = "CFC_Powerups-Phoenix-DamageWatcher-" .. tostring( steamID )
    powerup.damageVictimWatcherName = "CFC_Powerups-Phoenix-DamageVictimWatcher-" .. tostring( steamID )
    powerup.timerName = "CFC_Powerups-Phoenix-Timer-" .. tostring( steamID )
    powerup.regenTimerName = "CFC_Powerups-Phoenix-Regen-Timer-" .. tostring( steamID )
    powerup.collisionListenerID = powerup.owner:AddCallback( "PhysicsCollide", collisionListener( powerup ) )

    hook.Add( "EntityTakeDamage", powerup.damageWatcherName, damageWatcher( powerup ), HOOK_LOW ) -- Low so we go after any other damage modifiers or blockers
    hook.Add( "EntityTakeDamage", powerup.damageVictimWatcherName, damageVictimWatcher( powerup ) ) -- Normal priority

    powerup.hadNoDissolve = powerup.owner:IsEFlagSet( EFL_NO_DISSOLVE )

    powerup.owner:AddEFlags( EFL_NO_DISSOLVE ) -- Prevent combine balls from bypassing the revive
    powerup.owner:ChatPrint( "You've gained " .. powerup.UsesRemaining .. " Phoenix round(s)" )
end

function POWERUP.Refresh( powerup )
    local usesGained = getConf( "phoenix_uses" )
    local maxUses = getConf( "phoenix_max_uses" )
    local oldUses = powerup.UsesRemaining
    local newUses = math.min( oldUses + usesGained, maxUses )

    powerup.UsesRemaining = newUses
    powerup.owner:ChatPrint( "You've gained " .. ( newUses - oldUses ) .. " extra Phoenix round(s) (total: " .. powerup.UsesRemaining .. ")" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.timerName )
    timer.Remove( powerup.regenTimerName )
    hook.Remove( "EntityTakeDamage", powerup.damageWatcherName )
    hook.Remove( "EntityTakeDamage", powerup.damageVictimWatcherName )

    if not IsValid( powerup.owner ) then return end

    if powerup.holyMusic then
        powerup.holyMusic:Stop()
    end

    if powerup.heartbeatSound then
        powerup.heartbeatSound:Stop()
    end

    powerup.owner:RemoveCallback( "PhysicsCollide", powerup.collisionListenerID )

    if not powerup.hadNoDissolve then
        powerup.owner:RemoveEFlags( EFL_NO_DISSOLVE )
    end

    if powerup.ownerModel then
        powerup.setModel( powerup.owner, powerup.ownerModel )
    end

    if powerup.UsesRemaining == 0 then
        powerup.owner:ChatPrint( "You've lost the Phoenix Powerup" )
    else
        -- The owner died directly from :Kill() or something else
        powerup.owner:ChatPrint( "The Phoenix spirit tried, but your body was unrecoverable..." )
    end
end

CFCPowerups.RegisterPowerup( POWERUP )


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
