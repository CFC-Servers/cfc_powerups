local getConf = CFCPowerups.Config.get

local Effect = util.Effect
local Count = table.Count

util.AddNetworkString( "CFC_Powerups-ThornsDamage" )

-- We batch up damage broadcasts to lessen the network load
local BROADCAST_INTERVAL = 0.5 -- Seconds
local BROADCAST_QUEUE_LIMIT = 75

local function playAoeEffect( powerup )
    local effect = EffectData()
    effect:SetEntity( powerup.holo )
    effect:SetScale( 1 )
    effect:SetMagnitude( 12 )

    Effect( "TeslaHitboxes", effect, true, true )
end

local function makeHolo( powerup )
    local holo = ents.Create( "base_anim" )

    -- Hip
    local parentAttachment = 6

    holo:SetModel( "models/hunter/blocks/cube025x025x025.mdl" )
    holo:SetPos( powerup.owner:GetPos() + Vector( 0, 0, 50 ) )
    holo:SetParent( powerup.owner, parentAttachment )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()
    holo:CallOnRemove( "CleanupOnRemove", function()
        powerup.passiveSound:Stop()
    end )

    return holo
end

local function broadcastQueueSize( powerup )
    local count = 0
    for _, targets in pairs( powerup.BroadcastQueue ) do
        count = count + Count( targets )
    end

    return count
end

local function broadcastDamage( powerup )
    net.Start( "CFC_Powerups-ThornsDamage" )
    net.WriteTable( powerup.BroadcastQueue )
    net.Broadcast()

    powerup.LastDamageBroadcast = CurTime()
    powerup.BroadcastQueue = {}
end

local function queueDamageForBroadcast( powerup, attacker, amount )
    local queue = powerup.BroadcastQueue
    queue[powerup.owner] = queue[powerup.owner] or {}
    local ownerToAttacker = queue[powerup.owner][attacker]

    if ownerToAttacker then
        queue[powerup.owner][attacker] = queue[powerup.owner][attacker] + amount
    else
        queue[powerup.owner][attacker] = amount
    end

    local now = CurTime()
    local diff = now - powerup.LastDamageBroadcast

    local overLimit = broadcastQueueSize( powerup ) > BROADCAST_QUEUE_LIMIT
    local expired = diff >= BROADCAST_INTERVAL

    if expired or overLimit then
        broadcastDamage( powerup )
    end
end

local function damageWatcher( powerup )
    return function( ent, dmg, took )
        if ent ~= powerup.owner then return end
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
        local thornsInflictor = powerup.damageInflictor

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

        queueDamageForBroadcast( powerup, attacker, reflectedAmount )
    end
end


local POWERUP = {
    id = "powerup_thorns",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.holo = makeHolo( powerup )

    powerup.LastDamageBroadcast = CurTime()
    powerup.BroadcastQueue = {}

    powerup.passiveSoundPath = "ambient/energy/force_field_loop1.wav"
    powerup.passiveSound = CreateSound( powerup.holo, powerup.passiveSoundPath )
    powerup.passiveSound:SetSoundLevel( 100 )

    powerup.TimerName = "CFC-Powerups_Thorns-" .. tostring( ply:SteamID64() )
    powerup.HookName = powerup.TimerName
    powerup.ZapperName = powerup.TimerName .. "-Zapper"

    local damageInflictor = ents.Create( "cfc_powerup_thorns_inflictor" )
    powerup.damageInflictor = damageInflictor
    damageInflictor:SetOwner( powerup.owner )
    damageInflictor:Spawn()
end

function POWERUP.ApplyEffect( powerup )
    powerup.duration = getConf( "thorns_duration" )

    local watcher = damageWatcher( powerup )
    hook.Add( "PostEntityTakeDamage", powerup.HookName, watcher )
    hook.Add( "DoPlayerDeath", powerup.HookName, function( ply, _, dmg )
        watcher( ply, dmg )
    end )

    timer.Create( powerup.TimerName, powerup.duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    timer.Create( powerup.ZapperName, 0.1, powerup.duration * 10, function()
        playAoeEffect( powerup )
    end )

    powerup.passiveSound:Play()
    powerup.passiveSound:ChangeVolume( 0.1 )

    powerup.owner:SetNWBool( "CFC_Powerups-HasThorns", true )

    -- BUG: This reads the global `duration` (normally nil) instead of powerup.duration. See BUGS.md
    powerup.owner:ChatPrint( "You've gained " .. tostring( duration ) .. " seconds of the Thorns Powerup" )
end

function POWERUP.Refresh( powerup )
    timer.Start( powerup.TimerName )
    timer.Create( powerup.ZapperName, 0.1, powerup.duration * 10, function()
        playAoeEffect( powerup )
    end )

    powerup.owner:ChatPrint( "You've refreshed the duration of your Thorns Powerup" )
end

function POWERUP.Remove( powerup )
    hook.Remove( "PostEntityTakeDamage", powerup.HookName )
    hook.Remove( "DoPlayerDeath", powerup.HookName )
    timer.Remove( powerup.TimerName )
    timer.Remove( powerup.ZapperName )

    powerup.passiveSound:Stop()
    local damageInflictor = powerup.damageInflictor

    if IsValid( powerup.holo ) then
        powerup.holo:Remove()
    end

    -- Remove damageInflictor after a decent delay to ensure all damage reflections finish first.
    -- There's no harm in having it exist for a little longer, and overlaps aren't a problem, so this is safe.
    timer.Simple( 0.5, function()
        if not IsValid( damageInflictor ) then return end

        damageInflictor:Remove()
    end )

    if not IsValid( powerup.owner ) then return end

    powerup.owner:SetNWBool( "CFC_Powerups-HasThorns", false )
    powerup.owner:ChatPrint( "You've lost the Thorns Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
