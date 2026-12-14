local getConf = CFCPowerups.Config.get

local BLACKLISTED_EFFECTS = {
    -- FullUpdate is bad in pvp, causes a several-second freeze once it ends
    EntJitter = true,
    EntMagnet = true,
    FreshPaint = true,
    ThanosSnap = true,

    -- Irrelevant in pvp
    NoclipSpam = true,
    DisableNoclip = true,
    TextScramble = true,
    SeeingDouble = true,

    -- Too short of a duration to matter
    ColorModifyContinuous = true,
    TextureShuffleContinuous = true,
    RollAimIncremental = true,
    Schizophrenia = true,

    -- Not fun or too unfair
    JumpExplode = true,
    SprintExplode = true,
    Respawn = true,
    Clumsy = true,
    TheFloorIsLava = true,
    Drunk = true,
    NoInteract = true,
    Lidar = true,
    Ball = true,
    Blindness = true,
    DoNoHarm = true,
    DoSomeHarm = true,
    RotatedAim = true,
    InvertedAim = true,
    Crouch = true,
    StaggeredAim = true,
    ViewPummel = true,
    TopDown = true,
    Trainfuck = true,

    -- Causes a big lagspike for the first time per session, and doesn't affect pvp a huge amount
    SoundShuffle = true,
    RandomSounds = true,

    -- Would be fun to include, but it'll end up causing accidental photos and toolgun clicks.
    WeaponIndecision = true,

    -- Allow FilmDevelopmentNoClear, but not the regular one.
    FilmDevelopment = true,

    -- Too much nausea
    SanFransisco = true,

    -- Too hard to notice or to realize what the source is
    NoHud = true,
    NoJump = true,
    InputDrop = true,
    Rubberband = true,
    SpineBreak = true,
    Butterfingers = true,
    HealthDrain = true,
    AimSensitivity = true,
    OffsetAim = true
}

util.AddNetworkString( "CFC_Powerups-Curse-Start" )
util.AddNetworkString( "CFC_Powerups-Curse-Stop" )
util.AddNetworkString( "CFC_Powerups-Curse-CurseHit" )

local function cursePlayer( powerup, ply )
    local effectData = CFCUlxCurse.GetRandomEffect( ply, BLACKLISTED_EFFECTS )
    if not effectData then return end -- No compatible effects at this time

    local rf = RecipientFilter()
    rf:AddPlayer( ply )

    for i = 0, 4 do
        local pitch = Lerp( i / 5, 80, 130 )
        ply:EmitSound( "buttons/button19.wav", 75, pitch, 0.65, CHAN_AUTO, 0, 0, rf )
    end

    ply:EmitSound( "ambient/levels/prison/radio_random9.wav", 75, 100, 0.5, CHAN_AUTO, 0, 0, rf )
    ply:EmitSound( "ambient/levels/prison/radio_random14.wav", 75, 100, 0.5, CHAN_AUTO, 0, 0, rf )

    local duration = math.Rand( powerup.durationMin, powerup.durationMax )
    powerup.nextCurseTimes[ply] = CurTime() + powerup.ratelimit

    local curses = powerup.cursesPerVictim[ply]
    if not curses then
        curses = {}
        powerup.cursesPerVictim[ply] = curses
    end

    curses[effectData.name] = CurTime() + duration

    ply:ChatPrint( "A Curse Powerup has afflicted you with " .. tostring( effectData.nameUpper ) .. " for damaging " .. tostring( powerup.owner:Nick() ) )

    CFCUlxCurse.ApplyCurseEffect( ply, effectData, duration )

    net.Start( "CFC_Powerups-Curse-CurseHit" )
    net.WritePlayer( powerup.owner )
    net.WritePlayer( ply )
    net.Broadcast()
end

local function clearCurses( powerup, ply )
    if not IsValid( ply ) then return end

    local curses = powerup.cursesPerVictim[ply]
    if not curses then return end

    local now = CurTime()

    for effectName, endTime in pairs( curses ) do
        -- Skip already expired effects, don't want to clear in case they got the effect from another source since then
        if not ( endTime < now ) then
            CFCUlxCurse.StopCurseEffect( ply, effectName )
        end
    end

    powerup.cursesPerVictim[ply] = nil
end

local function damageWatcher( powerup )
    return function( victim, damageInfo )
        if victim ~= powerup.owner then return end

        local attacker = damageInfo:GetAttacker()
        if attacker == victim then return end
        if not IsValid( attacker ) then return end
        if not attacker:IsPlayer() then return end

        local curEffects = CFCUlxCurse.GetCurrentEffects( attacker )
        local hasNoEffects = next( curEffects ) == nil

        if hasNoEffects then
            cursePlayer( powerup, attacker ) -- Always curse if they don't have one
        end

        -- Chance to give additional curses, with a ratelimit
        if not ( math.random() <= powerup.chance ) then return end

        local nextCurseTime = powerup.nextCurseTimes[attacker] or 0
        if CurTime() < nextCurseTime then return end

        cursePlayer( powerup, attacker )
    end
end

local function postDeathWatcher( powerup )
    return function( ply )
        clearCurses( powerup, ply )
    end
end


local POWERUP = {
    id = "powerup_curse",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    powerup.duration = getConf( "curse_duration" )
    powerup.durationMin = getConf( "curse_duration_min" )
    powerup.durationMax = getConf( "curse_duration_max" )
    powerup.chance = getConf( "curse_chance" )
    powerup.ratelimit = getConf( "curse_ratelimit" )

    powerup.nextCurseTimes = {} -- ply -> cooldownEndTime
    powerup.cursesPerVictim = {} -- ply -> {effectName -> endTime}
end

function POWERUP.ApplyEffect( powerup )
    powerup.ownerSteamID64 = powerup.owner:SteamID64()
    powerup.hookName = "CFC_Powerups-Curse-" .. tostring( powerup.ownerSteamID64 )
    hook.Add( "EntityTakeDamage", powerup.hookName, damageWatcher( powerup ) )
    hook.Add( "PostPlayerDeath", powerup.hookName, postDeathWatcher( powerup ) )
    timer.Create( powerup.hookName, powerup.duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    net.Start( "CFC_Powerups-Curse-Start" )
    net.WriteString( powerup.ownerSteamID64 )
    net.Broadcast()

    powerup.owner:ChatPrint( "You've gained " .. powerup.duration .. " seconds of the Curse Powerup" )
end

function POWERUP.Refresh( powerup )
    timer.Start( powerup.hookName )
    powerup.owner:ChatPrint( "You've refreshed the duration of the Curse Powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.hookName )
    hook.Remove( "EntityTakeDamage", powerup.hookName )
    -- BUG: PostPlayerDeath hook is never removed. See BUGS.md

    net.Start( "CFC_Powerups-Curse-Stop" )
    net.WriteString( powerup.ownerSteamID64 )
    net.Broadcast()

    -- Clear curses of all victims
    for victim in pairs( powerup.cursesPerVictim ) do
        clearCurses( powerup, victim )
    end

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Curse Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )


hook.Add( "CFC_Powerups_DisallowGetPowerup", "CFC_Powerups-Curse-CheckDependencies", function( _, powerupId )
    if powerupId ~= "powerup_curse" then return end
    if CFCUlxCurse then return end

    return true, "The server does not have CFC ULX Commands installed"
end )
