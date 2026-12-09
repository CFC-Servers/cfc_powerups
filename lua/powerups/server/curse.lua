local Class = include( "powerups/shared/class.lua" )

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

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
CursePowerup, POWERUP = Class.Create( "CursePowerup", Parent )

CursePowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.duration = getConf( "curse_duration" )
    self.durationMin = getConf( "curse_duration_min" )
    self.durationMax = getConf( "curse_duration_max" )
    self.chance = getConf( "curse_chance" )
    self.ratelimit = getConf( "curse_ratelimit" )

    self.nextCurseTimes = {} -- ply -> cooldownEndTime
    self.cursesPerVictim = {} -- ply -> {effectName -> endTime}

    self:ApplyEffect()
end

function POWERUP:DamageWatcher()
    return function( victim, damageInfo )
        if victim ~= self.owner then return end

        local attacker = damageInfo:GetAttacker()
        if attacker == victim then return end
        if not IsValid( attacker ) then return end
        if not attacker:IsPlayer() then return end

        local curEffects = CFCUlxCurse.GetCurrentEffects( attacker )
        local hasNoEffects = next( curEffects ) == nil

        if hasNoEffects then
            self:Curse( attacker ) -- Always curse if they don't have one
        end

        -- Chance to give additional curses, with a ratelimit
        if not ( math.random() <= self.chance ) then return end

        local nextCurseTime = self.nextCurseTimes[attacker] or 0
        if CurTime() < nextCurseTime then return end

        self:Curse( attacker )
    end
end

function POWERUP:PostDeathWatcher()
    return function( ply )
        self:ClearCurses( ply )
    end
end

function POWERUP:Curse( ply )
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

    local duration = math.Rand( self.durationMin, self.durationMax )
    self.nextCurseTimes[ply] = CurTime() + self.ratelimit

    local curses = self.cursesPerVictim[ply]
    if not curses then
        curses = {}
        self.cursesPerVictim[ply] = curses
    end

    curses[effectData.name] = CurTime() + duration

    ply:ChatPrint( "A Curse Powerup has afflicted you with " .. tostring( effectData.nameUpper ) .. " for damaging " .. tostring( self.owner:Nick() ) )

    CFCUlxCurse.ApplyCurseEffect( ply, effectData, duration )

    net.Start( "CFC_Powerups-Curse-CurseHit" )
    net.WritePlayer( self.owner )
    net.WritePlayer( ply )
    net.Broadcast()
end

function POWERUP:ClearCurses( ply )
    if not IsValid( ply ) then return end

    local curses = self.cursesPerVictim[ply]
    if not curses then return end

    local now = CurTime()

    for effectName, endTime in pairs( curses ) do
        -- Skip already expired effects, don't want to clear in case they got the effect from another source since then
        if not ( endTime < now ) then
            CFCUlxCurse.StopCurseEffect( ply, effectName )
        end
    end

    self.cursesPerVictim[ply] = nil
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    self.ownerSteamID64 = self.owner:SteamID64()
    self.hookName = "CFC_Powerups-Curse-" .. tostring( self.ownerSteamID64 )
    hook.Add( "EntityTakeDamage", self.hookName, self:DamageWatcher() )
    hook.Add( "PostPlayerDeath", self.hookName, self:PostDeathWatcher() )
    timer.Create( self.hookName, self.duration, 1, function()
        self:Remove()
    end )

    net.Start( "CFC_Powerups-Curse-Start" )
    net.WriteString( self.ownerSteamID64 )
    net.Broadcast()

    self.owner:ChatPrint( "You've gained " .. self.duration .. " seconds of the Curse Powerup" )
end

function POWERUP:Refresh()
    Super.Refresh( self )
    timer.Start( self.hookName )
    self.owner:ChatPrint( "You've refreshed the duration of the Curse Powerup" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.hookName )
    hook.Remove( "EntityTakeDamage", self.hookName )

    net.Start( "CFC_Powerups-Curse-Stop" )
    net.WriteString( self.ownerSteamID64 )
    net.Broadcast()

    -- Clear curses of all victims
    for victim in pairs( self.cursesPerVictim ) do
        self:ClearCurses( victim )
    end

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Curse Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

CursePowerup.powerupID = "powerup_curse"

CursePowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( CursePowerup )


hook.Add( "CFC_Powerups_DisallowGetPowerup", "CFC_Powerups-Curse-CheckDependencies", function( _, powerupId )
    if powerupId ~= "powerup_curse" then return end
    if CFCUlxCurse then return end

    return true, "The server does not have CFC ULX Commands installed"
end )
