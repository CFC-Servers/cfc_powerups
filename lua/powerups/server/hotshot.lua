local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get
local Clamp = math.Clamp
local Effect = util.Effect
local IsValid = _G.IsValid

local allowedToIgnite = {
    ["prop_physics"] = true,
    ["player"] = true
}

-- NOTE: Currently unused
local function playExplosionSound( pos )
    local explosionSound = "ambient/fire/gascan_ignite1.wav"
    local explosionPitch = 100
    local explosionVolume = 1

    sound.Play( explosionSound, pos, 100, explosionPitch, explosionVolume )
end

local function playExplosionEffect( pos )
    local effectName = "HelicopterMegaBomb"
    local effectData = EffectData()
    effectData:SetOrigin( pos )

    Effect( effectName, effectData, true, true )
end

local function explodeWatcher( ply )
    if not IsValid( ply ) then return end
    if not ply.affectedByHotshot then return end

    local powerup = ply.latestHotshotPowerup
    if not powerup then return end
    if powerup.expired then return end

    local burningDamage = ply.hotshotBurningDamage + ( ply.hotshotExplosionBurningDamage or 0 )

    local baseRadius = getConf( "hotshot_explosion_base_radius" )
    local baseDamage = getConf( "hotshot_explosion_base_damage" )

    local maxExplosionRadius = getConf( "hotshot_explosion_max_radius" )
    local maxExplosionDamage = getConf( "hotshot_explosion_max_damage" )

    local scaledRadius = Clamp( baseRadius * burningDamage, 1, maxExplosionRadius )
    local scaledDamage = Clamp( baseDamage * burningDamage, 10, maxExplosionDamage )

    playExplosionEffect( ply:GetPos() )
    CFCPowerups.Logger:info( "Exploding " .. tostring( ply:Nick() ) .. " with a radius of " .. scaledRadius .. " units. (" .. scaledDamage .. " extra burning damage)" )

    util.BlastDamage( powerup.damageInflictor, powerup.owner, ply:WorldSpaceCenter(), scaledRadius, scaledDamage )
end

hook.Add( "PostPlayerDeath", "CFC_Powerups_Hotshot_OnPlayerDeath", explodeWatcher )

local function fireDamageWatcher( ent, damageInfo )
    if not IsValid( ent ) then return end

    local powerup = ent.latestHotshotPowerup
    if not powerup then return end
    if powerup.expired then return end

    local inflictor = damageInfo:GetInflictor()
    if not IsValid( inflictor ) then return end

    local inflictorClass = inflictor:GetClass()
    if inflictorClass ~= "entityflame" then return end

    local burningDamage = ent.hotshotBurningDamage
    if not burningDamage then return end

    local addedDamage = burningDamage or 0

    -- if ent:IsPlayer() then
    --     ent:ChatPrint( "You took an extra " .. addedDamage .. " damage from fire damage due to Hotshot Stacks" )
    -- end

    -- Use our own inflictor for its custom killfeed icon, tracking the kill correctly, and bypassing anything that normally blocks fire damage.
    damageInfo:SetInflictor( powerup.damageInflictor )
    damageInfo:SetAttacker( powerup.owner )
    damageInfo:AddDamage( addedDamage )
end

hook.Add( "EntityTakeDamage", "CFC_Powerups_Hotshot_OnFireDamage", fireDamageWatcher, HOOK_HIGH ) -- HOOK_HIGH to change the inflictor before fire damage blockers see the hook

local function fireDamagePVPWatcher( ent )
    if not IsValid( ent ) then return end

    local powerup = ent.latestHotshotPowerup
    if not powerup then return end
    if powerup.expired then return end

    return false
end

hook.Add( "CFC_PvP_ShouldBlockFireDamage", "CFC_Powerups_Hotshot_OnFireDamage", fireDamagePVPWatcher )

-- Prevents hotshot users from receiving damage from hotshot death explosions
local function explosionImmunityWatcher( ent, damageInfo )
    if not IsValid( ent ) then return end
    if not damageInfo:IsExplosionDamage() then return end

    local inflictor = damageInfo:GetInflictor()
    if not IsValid( inflictor ) then return end

    local inflictorClass = inflictor:GetClass()
    if inflictorClass ~= "cfc_powerup_hotshot_inflictor" then return end
    if not ( ent.Powerups and ent.Powerups.powerup_hotshot ) then return end

    return true
end

hook.Add( "EntityTakeDamage", "CFC_Powerups_Hotshot_DeathExplosionImmunity", explosionImmunityWatcher, HOOK_HIGH ) -- HOOK_HIGH to ensure we block damage before auto-rocket-jump addons see the explosion

local function calculateBurnDamage( damageInfo )
    return damageInfo:GetDamage() * getConf( "hotshot_ignite_multiplier" )
end


local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
HotshotPowerup, POWERUP = Class.Create( "HotshotPowerup", Parent )

HotshotPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.timerName = "CFC_Powerups-Hotshot-" .. tostring( ply:SteamID64() )
    local timerDuration = getConf( "hotshot_duration" )

    timer.Create( self.timerName, timerDuration, 1, function()
        self:Remove()
    end )

    self.owner:ChatPrint( "You've gained " .. timerDuration .. " seconds of the Hotshot Powerup" )

    local damageInflictor = ents.Create( "cfc_powerup_hotshot_inflictor" )
    self.damageInflictor = damageInflictor
    damageInflictor:SetOwner( self.owner )
    damageInflictor:Spawn()

    self:ApplyEffect()
end

function POWERUP:IgniteWatcher()
    return function( ent, damageInfo, tookDamage )
        if not IsValid( ent ) then return end
        if not tookDamage then return end
        if ent == self.owner then return end
        if damageInfo:GetAttacker() ~= self.owner then return end
        if not allowedToIgnite[ent:GetClass()] then return end

        -- Only allow if it's from the owner shooting directly with a SWEP, or if it's from the hotshot death explosion
        local inflictor = damageInfo:GetInflictor()
        local isFromOwner = inflictor == self.owner
        if not ( isFromOwner or ( damageInfo:IsExplosionDamage() and inflictor:GetClass() == "cfc_powerup_hotshot_inflictor" ) ) then return end

        local shouldIgnite = hook.Run( "CFC_Powerups_Hotshot_ShouldIgnite" )
        if shouldIgnite == false then return end

        local igniteDuration = getConf( "hotshot_ignite_duration" )
        ent:Ignite( igniteDuration )

        local addedFireDamage = calculateBurnDamage( damageInfo )

        ent.affectedByHotshot = true
        ent.latestHotshotPowerup = self
        ent.hotshotBurningDamage = ent.hotshotBurningDamage or 0
        ent.hotshotBurningDamage = ent.hotshotBurningDamage + addedFireDamage

        local timerIndex = ent:IsPlayer() and ent:SteamID64() or ent:EntIndex()
        local timerName = "CFC_Powerups-Hotshot-OnExtinguish-" .. tostring( timerIndex )

        timer.Create( timerName, igniteDuration + 0.5, 1, function()
            ent.affectedByHotshot = nil
            ent.latestHotshotPowerup = nil
            ent.hotshotBurningDamage = nil
            timer.Remove( timerName )
        end )
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    -- Timer name is appropriate for our hook name
    hook.Add( "PostEntityTakeDamage", self.timerName, self:IgniteWatcher() )
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.timerName )
    self.owner:ChatPrint( "You've refreshed the duration of the Hotshot Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )
    timer.Remove( self.timerName )
    hook.Remove( "PostEntityTakeDamage", self.timerName )

    self.expired = true

    if IsValid( self.damageInflictor ) then
        self.damageInflictor:Remove()
    end

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Hotshot Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

HotshotPowerup.powerupID = "powerup_hotshot"

HotshotPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( HotshotPowerup )

return HotshotPowerup
