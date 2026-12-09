local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Effect = util.Effect
local Count = table.Count

util.AddNetworkString( "CFC_Powerups-ThornsDamage" )

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
ThornsPowerup, POWERUP = Class.Create( "ThornsPowerup", Parent )

ThornsPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.holo = self:MakeHolo()

    -- We batch up damage broadcasts to lessen the network load
    -- Interval is in seconds
    self.LastDamageBroadcast = CurTime()
    self.BroadcastQueue = {}
    self.BroadcastInterval = 0.5
    self.BroadcastQueueLimit = 75
    self.BroadcastQueueSize = function()
        local count = 0
        for _, targets in pairs( self.BroadcastQueue ) do
            count = count + Count( targets )
        end

        return count
    end

    self.passiveSoundPath = "ambient/energy/force_field_loop1.wav"
    self.passiveSound = CreateSound( self.holo, self.passiveSoundPath )
    self.passiveSound:SetSoundLevel( 100 )

    self.TimerName = "CFC-Powerups_Thorns-" .. tostring( ply:SteamID64() )
    self.HookName = self.TimerName
    self.ZapperName = self.TimerName .. "-Zapper"

    local damageInflictor = ents.Create( "cfc_powerup_thorns_inflictor" )
    self.damageInflictor = damageInflictor
    damageInflictor:SetOwner( self.owner )
    damageInflictor:Spawn()

    self:ApplyEffect()
end

function POWERUP:PlayAoeEffect()
    local effect = EffectData()
    effect:SetEntity( self.holo )
    effect:SetScale( 1 )
    effect:SetMagnitude( 12 )

    Effect( "TeslaHitboxes", effect, true, true )

    return effect
end

function POWERUP:MakeHolo()
    local holo = ents.Create( "base_anim" )

    -- Hip
    local parentAttachment = 6

    holo:SetModel( "models/hunter/blocks/cube025x025x025.mdl" )
    holo:SetPos( self.owner:GetPos() + Vector( 0, 0, 50 ) )
    holo:SetParent( self.owner, parentAttachment )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()
    holo:CallOnRemove( "CleanupOnRemove", function()
        self.passiveSound:Stop()
    end )

    return holo
end

function POWERUP:BroadcastDamage()
    net.Start( "CFC_Powerups-ThornsDamage" )
    net.WriteTable( self.BroadcastQueue )
    net.Broadcast()

    self.LastDamageBroadcast = CurTime()
    self.BroadcastQueue = {}
end

function POWERUP:QueueDamageForBroadcast( attacker, amount )
    self.BroadcastQueue[self.owner] = self.BroadcastQueue[self.owner] or {}
    local ownerToAttacker = self.BroadcastQueue[self.owner][attacker]

    if ownerToAttacker then
        self.BroadcastQueue[self.owner][attacker] = self.BroadcastQueue[self.owner][attacker] + amount
    else
        self.BroadcastQueue[self.owner][attacker] = amount
    end

    local now = CurTime()
    local diff = now - self.LastDamageBroadcast

    local overLimit = self:BroadcastQueueSize() > self.BroadcastQueueLimit
    local expired = diff >= self.BroadcastInterval

    if expired or overLimit then
        self:BroadcastDamage()
    end
end

function POWERUP:DamageWatcher()
    return function( ent, dmg, took )
        if ent ~= self.owner then return end
        if took == false then return end

        local attacker = dmg:GetAttacker()
        if not IsValid( attacker ) then return end
        if ent == attacker then return end

        local inflictor = dmg:GetInflictor()
        if IsValid( inflictor ) and inflictor:GetClass() == "cfc_powerup_thorns_inflictor" then return end

        local damageAmount = dmg:GetDamage()
        if not ( damageAmount > 0 ) then return end

        local damageScale = getConf( "thorns_return_percentage" )
        damageScale = damageScale / 100
        local reflectedAmount = math.ceil( damageAmount * damageScale )
        local thornsInflictor = self.damageInflictor

        -- CTakeDamageInfo is a singleton, need to deal damage in a timer otherwise it'll break other PED hook listeners
        timer.Simple( 0, function()
            if not IsValid( attacker ) then return end
            if not IsValid( ent ) then return end
            if not IsValid( thornsInflictor ) then return end

            local refDmg = DamageInfo()
            refDmg:SetAttacker( ent )
            refDmg:SetInflictor( thornsInflictor )
            refDmg:SetDamage( reflectedAmount )
            refDmg:SetDamageType( DMG_GENERIC )

            attacker:TakeDamageInfo( refDmg )
        end )

        self:QueueDamageForBroadcast( attacker, reflectedAmount )
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    self.duration = getConf( "thorns_duration" )

    local damageWatcher = self:DamageWatcher()
    hook.Add( "PostEntityTakeDamage", self.HookName, damageWatcher )
    hook.Add( "DoPlayerDeath", self.HookName, function( ply, _, dmg )
        damageWatcher( ply, dmg )
    end )

    timer.Create( self.TimerName, self.duration, 1, function()
        self:Remove()
    end )

    timer.Create( self.ZapperName, 0.1, self.duration * 10, function()
        self:PlayAoeEffect()
    end )

    self.passiveSound:Play()
    self.passiveSound:ChangeVolume( 0.1 )

    self.owner:SetNWBool( "CFC_Powerups-HasThorns", true )

    -- NOTE: This reads the global `duration` (normally nil), not self.duration. Kept as-is to preserve behavior.
    self.owner:ChatPrint( "You've gained " .. tostring( duration ) .. " seconds of the Thorns Powerup" )
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.TimerName )
    timer.Create( self.ZapperName, 0.1, self.duration * 10, function()
        self:PlayAoeEffect()
    end )

    self.owner:ChatPrint( "You've refreshed the duration of your Thorns Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )

    hook.Remove( "PostEntityTakeDamage", self.HookName )
    hook.Remove( "DoPlayerDeath", self.HookName )
    timer.Remove( self.TimerName )
    timer.Remove( self.ZapperName )

    self.passiveSound:Stop()
    local damageInflictor = self.damageInflictor

    if IsValid( self.holo ) then
        self.holo:Remove()
    end

    -- Remove damageInflictor after a decent delay to ensure all damage reflections finish first.
    -- There's no harm in having it exist for a little longer, and overlaps aren't a problem, so this is safe.
    timer.Simple( 0.5, function()
        if not IsValid( damageInflictor ) then return end

        damageInflictor:Remove()
    end )

    if not IsValid( self.owner ) then return end

    self.owner:SetNWBool( "CFC_Powerups-HasThorns", false )
    self.owner:ChatPrint( "You've lost the Thorns Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

ThornsPowerup.powerupID = "powerup_thorns"

ThornsPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( ThornsPowerup )

return ThornsPowerup
