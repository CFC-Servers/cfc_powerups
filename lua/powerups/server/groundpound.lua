local getConf = CFCPowerups.Config.get

local TERMINAL_VELOCITY = 3500
local EASE_FUNC = math.ease.InQuad

-- BUG: These keys are the literal strings "MOVETYPE_NONE", etc. (not the enum values), so the
-- BAD_MOVETYPES check in cantFastFall never matches. See BUGS.md
local BAD_MOVETYPES = {
    ["MOVETYPE_NONE"] = true,
    ["MOVETYPE_NOCLIP"] = true,
    ["MOVETYPE_LADDER"] = true,
    ["MOVETYPE_OBSERVER"] = true
}

local FALL_SOUND_FADE_IN = 0.75
local FALL_SOUND_FADE_OUT = 0.01

local RADIUS_PER_DAMAGE = 2.5

-- this is applied to whatever we land on, on top of the first blastdamage
local DIRECTHIT_DMG_MUL = 1 -- so 1, 2x damage  2, 3x damage, etc

local TERMINAL_EXTRABLAST_DMGMUL = 75
local TERMINAL_EXTRABLAST_RADIUS_MUL = 0.25

local TRAIL_ENABLED = true
local TRAIL_INTERVAL = 0.1
local TRAIL_LENGTH = 2
local TRAIL_SPEED = 2
local TRAIL_OFFSET_SPREAD = 30
local TRAIL_AMOUNT = 5

local UP_VECTOR = Vector( 0, 0, 1 )

local function createOwnerDamageWatcher( powerup )
    return function( victim, damageInfo )
        if victim ~= powerup.owner then return end
        if damageInfo:IsFallDamage() then return true end -- Block fall damage

        if damageInfo:GetAttacker() ~= victim then return end -- Only block groundpounds from the owner

        local inflictor = damageInfo:GetInflictor()
        if not IsValid( inflictor ) then return end
        if inflictor:GetClass() ~= "cfc_powerup_groundpound_inflictor" then return end

        -- Block damage from own shockwave
        return true
    end
end

local function createVictimDamageWatcher( powerup )
    return function( victim, damageInfo )
        if victim == powerup.owner then return end
        if damageInfo:GetAttacker() ~= powerup.owner then return end

        local inflictor = damageInfo:GetInflictor()
        if not IsValid( inflictor ) then return end
        if inflictor:GetClass() ~= "cfc_powerup_groundpound_inflictor" then return end

        local physObj = victim:GetPhysicsObject()
        if not ( victim:IsPlayer() or ( IsValid( physObj ) and physObj:IsMotionEnabled() ) ) then return end

        -- Apply knockback to victims
        local knockback = powerup.knockbackMult * damageInfo:GetDamage()
        local dir = victim:WorldSpaceCenter() - powerup.owner:GetPos()

        -- Force the direction to have a significant upwards angle
        -- Otherwise, it's a coin flip between barely any movement and way too much, because of Source shenanigans
        local ang = dir:Angle()
        local pitch = -math.Rand( 40, 60 )
        dir = Angle( pitch, ang.yaw, 0 ):Forward()

        if victim:IsPlayer() then
            -- BUG: clampedKnockback is unused (the unclamped knockback is applied). See BUGS.md
            local clampedKnockback = math.min( knockback, powerup.knockbackMax )
            local velToAdd = dir * knockback + Vector( 0, 0, 250 ) -- Still need to add some minumum upwards velocity to counteract ground stickiness

            victim:SetVelocity( velToAdd )
            damageInfo:SetDamageForce( velToAdd * 100 ) -- Apply forces to the death ragdoll, in case the player dies
        else
            local up = 5 * math.pow( physObj:GetMass(), 0.97 ) -- Added up strength, now with partial mass scaling so heavy objects still move a bit
            local force = dir * knockback + UP_VECTOR * up

            physObj:ApplyForceCenter( force )
        end

        -- Make hitmarkers correctly display at the victim's position
        damageInfo:SetDamagePosition( victim:WorldSpaceCenter() )
    end
end

local function createFallDamageWatcher( powerup )
    return function( ply, speed )
        if ply ~= powerup.owner then return end
        if not ( speed >= powerup.minSpeed ) then return end
        if not powerup.owner:KeyDown( IN_DUCK ) then return end -- Only trigger when crouched

        powerup.nextUpToSpeedSound = 0
        powerup.nextUpToTerminalSpeedSound = 0

        local speedClamped = math.min( speed, TERMINAL_VELOCITY )
        local speedZeroToOne = speedClamped / TERMINAL_VELOCITY
        local speedOneToZero = 1 - speedZeroToOne

        speedOneToZero = EASE_FUNC( speedOneToZero )
        speedZeroToOne = EASE_FUNC( speedZeroToOne )

        local speedAbove = speedClamped - powerup.minSpeed
        local damage = powerup.baseDamage
        local damageAdd = speedAbove * powerup.addedDamage
        damage = damage + damageAdd

        local radius = damage * RADIUS_PER_DAMAGE

        local ownersPos = powerup.owner:WorldSpaceCenter()

        util.BlastDamage( powerup.damageInflictor, powerup.owner, ownersPos, radius, damage )

        powerup.UsesRemaining = powerup.UsesRemaining - 1
        powerup.owner:ChatPrint( "You have " .. math.max( powerup.UsesRemaining, 0 ) .. " Groundpound uses remaining" )

        util.ScreenShake( ownersPos, speedZeroToOne * 40, 4, 2, 1000 ) -- big shake close
        util.ScreenShake( ownersPos, 1, 5, 5, damage * 2 ) -- small shake far away

        local owner = powerup.owner

        -- double damage for whatever we directly land on
        local groundEntity = owner:GetGroundEntity()
        if IsValid( groundEntity ) then
            local damageInfo = DamageInfo()
            damageInfo:SetAttacker( owner )
            damageInfo:SetInflictor( powerup.damageInflictor )
            damageInfo:SetDamage( damage * DIRECTHIT_DMG_MUL )
            damageInfo:SetDamageType( DMG_BLAST )
            damageInfo:SetDamageForce( Vector( 0, 0, -damage * 10 ) )
            damageInfo:SetDamagePosition( ownersPos )

            groundEntity:TakeDamageInfo( damageInfo )
        end

        local thumpPitch = 110 + -( speedZeroToOne * 20 )
        local thumpLvl = 75 + ( speedZeroToOne * 60 )
        owner:EmitSound( "ambient/machines/thumper_hit.wav", thumpLvl, thumpPitch, 0.5, CHAN_STATIC )

        if speedClamped < TERMINAL_VELOCITY * 0.35 then -- low speed hit
            owner:EmitSound( "ambient/machines/thumper_dust.wav", 90, 62, 1, CHAN_STATIC )
        end

        if speedClamped > TERMINAL_VELOCITY * 0.35 then -- medium speed hit
            local hitPitch = 175 + -( speedZeroToOne * 125 )
            local hitLvl = 90 + ( speedZeroToOne * 50 )
            owner:EmitSound( "weapons/mortar/mortar_explode2.wav", hitLvl, hitPitch )
        end

        if speedClamped > TERMINAL_VELOCITY * 0.65 then -- high speed hit
            local crashPitch = 110 + -( speedZeroToOne * 40 )
            local crashLvl = 85 + ( speedZeroToOne * 60 )
            owner:EmitSound( "ambient/machines/wall_crash1.wav", crashLvl, crashPitch, 0.5 )
        end

        if speedClamped > TERMINAL_VELOCITY * 0.9 then -- all powerful hit!
            owner:EmitSound( "ambient/explosions/exp2.wav", 110, 30, 0.5 ) -- echo
            util.BlastDamage( powerup.damageInflictor, owner, ownersPos, radius * TERMINAL_EXTRABLAST_RADIUS_MUL, damage * TERMINAL_EXTRABLAST_DMGMUL ) -- OP blastdamage in a tiny, tiny radius
        end

        timer.Simple( 0, function() -- prediction...
            if not IsValid( powerup.owner ) then return end

            if speedClamped > TERMINAL_VELOCITY * 0.9 then
                local effDat = EffectData()
                effDat:SetOrigin( ownersPos )
                effDat:SetEntity( powerup.owner )

                effDat:SetScale( 1 )
                util.Effect( "powerups_groundpound_shockwave", effDat )

                effDat:SetScale( 4 )
                effDat:SetNormal( UP_VECTOR )
                util.Effect( "powerups_groundpound_shockwave_huge", effDat )
            else
                local effDat = EffectData()
                local effScale = speedZeroToOne * 0.5
                effScale = effScale + 0.2

                effDat:SetOrigin( ownersPos )
                effDat:SetNormal( UP_VECTOR )
                effDat:SetScale( effScale )
                util.Effect( "powerups_groundpound_shockwave", effDat )
            end
        end )

        if not ( powerup.UsesRemaining > 0 ) then
            PowerupManager.remove( powerup )
        end

        return 0
    end
end

local function cantFastFall( powerup )
    local owner = powerup.owner

    if not owner:Alive() then return true end
    if owner:InVehicle() then return true end
    if owner:IsOnGround() then return true end
    if BAD_MOVETYPES[owner:GetMoveType()] then return true end
    if not owner:KeyDown( IN_DUCK ) then return true end

    return false
end

local function handleFastFallChange( powerup, isBlocked )
    if isBlocked ~= powerup.fastFalling then return end -- No change

    if powerup.fastFalling then -- Stop fast-falling
        powerup.fastFalling = false
        powerup.upToSpeedSound = false
        powerup.upToTerminalSpeedSound = false
        powerup.fallSound:ChangeVolume( 0, FALL_SOUND_FADE_OUT )
    else -- Start fast-falling
        powerup.fastFalling = true
        powerup.fallSound:ChangeVolume( 1, FALL_SOUND_FADE_IN )

        local now = CurTime()

        if powerup.nextCrouchSound <= now then -- sound when starting the groundpound
            powerup.owner:EmitSound( "ambient/machines/thumper_top.wav", 78, 110, 1 )
            powerup.nextCrouchSound = now + 0.75 -- cooldown
        end
    end
end

local function doWindTrail( powerup )
    if not TRAIL_ENABLED then return end

    local now = CurTime()
    if now < powerup.nextTrailTime then return end

    powerup.nextTrailTime = now + TRAIL_INTERVAL

    local vel = powerup.owner:GetVelocity()
    local startPos = powerup.owner:GetPos() + powerup.owner:OBBCenter()
    local endPos = startPos + vel * TRAIL_INTERVAL * TRAIL_LENGTH

    local eff = EffectData()
    eff:SetScale( vel:Length() * TRAIL_SPEED )
    eff:SetFlags( 0 )

    for _ = 1, TRAIL_AMOUNT do
        local offset = VectorRand( -TRAIL_OFFSET_SPREAD, TRAIL_OFFSET_SPREAD )

        eff:SetStart( startPos + offset )
        eff:SetOrigin( endPos + offset )

        util.Effect( "GaussTracer", eff, true, true )
    end
end

local function doSpeedSounds( powerup, speed )
    if not powerup.upToSpeedSound then -- sound when starting to deal damage
        powerup.upToSpeedSound = true
        if powerup.nextUpToSpeedSound < CurTime() then -- block spamming this sound
            powerup.owner:EmitSound( "weapons/mortar/mortar_shell_incomming1.wav", 120, 100, 0.5 )
        end

        powerup.nextUpToSpeedSound = CurTime() + 15
    end

    if speed >= TERMINAL_VELOCITY and not powerup.upToTerminalSpeedSound then -- sound when hitting terminal velocity
        powerup.upToTerminalSpeedSound = true
        if powerup.nextUpToTerminalSpeedSound < CurTime() then
            local filter = RecipientFilter()
            filter:AddAllPlayers()
            powerup.owner:EmitSound( "weapons/mortar/mortar_shell_incomming1.wav", 150, 60, 0.5, CHAN_AUTO, 0, 0, filter )
        end

        -- BUG: This sets nextUpToSpeedSound instead of nextUpToTerminalSpeedSound. See BUGS.md
        powerup.nextUpToSpeedSound = CurTime() + 15
    end
end

local function createThinkWatcher( powerup )
    return function()
        local isBlocked = cantFastFall( powerup )
        handleFastFallChange( powerup, isBlocked )

        if isBlocked then return end

        local dt = FrameTime()
        local vel = powerup.owner:GetVelocity()

        -- Downwards acceleration
        local change = -powerup.accel * dt
        vel.z = vel.z + change
        local velToAdd = Vector( 0, 0, change )

        local speedFrac = math.max( -vel.z / TERMINAL_VELOCITY, 0 ) -- 0 to 1 based on how close to terminal velocity we are
        local fallSoundPitch = Lerp( speedFrac, 100, 200 )
        local fallSoundLevel = Lerp( speedFrac, 75, 150 )

        powerup.owner:SetVelocity( velToAdd )
        powerup.fallSound:ChangePitch( fallSoundPitch, dt )
        powerup.fallSound:SetSoundLevel( fallSoundLevel )

        if vel.z > -powerup.minSpeed then return end

        doSpeedSounds( powerup, -vel.z )
        doWindTrail( powerup )
    end
end


local POWERUP = {
    id = "powerup_groundpound",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.hookName = "CFC_Powerups-Groundpound-" .. tostring( ply:SteamID64() )
    powerup.hookNameVictim = "CFC_Powerups-Groundpound-Victim-" .. tostring( ply:SteamID64() )
    powerup.nextTrailTime = 0
    powerup.nextUpToSpeedSound = 0
    powerup.nextUpToTerminalSpeedSound = 0
    powerup.nextCrouchSound = 0
    powerup.fastFalling = false
    powerup.upToSpeedSound = false

    powerup.UsesRemaining = getConf( "groundpound_uses" )
    powerup.accel = getConf( "groundpound_acceleration" )
    powerup.minSpeed = getConf( "groundpound_min_speed" )
    powerup.baseDamage = getConf( "groundpound_base_damage" )
    powerup.addedDamage = getConf( "groundpound_added_damage" )
    powerup.knockbackMult = getConf( "groundpound_knockback_multiplier" )
    powerup.knockbackMax = getConf( "groundpound_knockback_max" )

    local rf = RecipientFilter()
    rf:AddAllPlayers()

    local damageInflictor = ents.Create( "cfc_powerup_groundpound_inflictor" )
    powerup.damageInflictor = damageInflictor
    damageInflictor:SetOwner( ply )
    damageInflictor:Spawn()

    local fallSound = CreateSound( ply, "weapons/physcannon/superphys_hold_loop.wav", rf )
    powerup.fallSound = fallSound
    fallSound:PlayEx( 0, 100 )
end

function POWERUP.ApplyEffect( powerup )
    hook.Add( "EntityTakeDamage", powerup.hookName, createOwnerDamageWatcher( powerup ), HOOK_HIGH ) -- Need to block self-damage before rocket jump addons detect the shockwave explosion
    hook.Add( "EntityTakeDamage", powerup.hookNameVictim, createVictimDamageWatcher( powerup ) ) -- Keep victim listener on normal priority, so we don't run before pvp damage blockers, etc
    hook.Add( "GetFallDamage", powerup.hookName, createFallDamageWatcher( powerup ), HOOK_HIGH ) -- Handle shockwave before any addons mess with fall damage values and end the hook chain
    hook.Add( "Think", powerup.hookName, createThinkWatcher( powerup ) )

    powerup.owner:ChatPrint( "You've gained " .. powerup.UsesRemaining .. " Groundpound uses, crouch in the air to activate" )
end

function POWERUP.Refresh( powerup )
    local usesGained = getConf( "groundpound_uses" )

    powerup.UsesRemaining = powerup.UsesRemaining + usesGained
    powerup.owner:ChatPrint( "You've gained " .. usesGained .. " extra Groundpound uses (total: " .. powerup.UsesRemaining .. ")" )
end

function POWERUP.Remove( powerup )
    hook.Remove( "EntityTakeDamage", powerup.hookName )
    hook.Remove( "EntityTakeDamage", powerup.hookNameVictim )
    hook.Remove( "GetFallDamage", powerup.hookName )
    hook.Remove( "Think", powerup.hookName )

    if IsValid( powerup.damageInflictor ) then
        powerup.damageInflictor:Remove()
    end

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Groundpound Powerup" )
    powerup.fallSound:Stop()
end

CFCPowerups.RegisterPowerup( POWERUP )
