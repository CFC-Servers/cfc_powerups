local getConf = CFCPowerups.Config.get

local IsValid = _G.IsValid
local SpriteTrail = util.SpriteTrail
local cos, rad = math.cos, math.rad
local FindInCone = ents.FindInCone
local insert, SortByMember = table.insert, table.SortByMember


-- Tracked bolts ==========================================================

local function createBoltHolo( tracked )
    local holo = ents.Create( "base_anim" )
    holo:SetPos( tracked.bolt:GetPos() )
    holo:SetModel( "" )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:SetMoveType( MOVETYPE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()
    holo:SetParent( tracked.bolt )

    return holo
end

local function stopBoltSound( tracked )
    if not tracked.soundId then return end
    tracked.holo:StopLoopingSound( tracked.soundId )
end

local function addBoltTrail( tracked )
    local lingerTime = getConf( "magnetic_crossbow_effect_linger_time" )
    local color = Color( 255, 0, 0 )
    local texture = "trails/plasma"

    local attachmentId = 0
    local additive = false
    local startWidth = 15
    local endWidth = 1
    local textureRes = 1 / ( startWidth + endWidth ) * 0.5

    SpriteTrail(
        tracked.holo,
        attachmentId,
        color,
        additive,
        startWidth,
        endWidth,
        lingerTime,
        textureRes,
        texture
    )
end

local function pointBoltTowardsTarget( tracked, target )
    local targetPos = target:GetPos() + tracked.targetOffset

    local newVel = targetPos - tracked.bolt:GetPos()
    -- We can either modify the current velocity with the difference, or halt it and start it again
    -- local velDiff = newVel - tracked.bolt:GetVelocity()

    -- Halt the velocity
    tracked.bolt:SetVelocity( tracked.bolt:GetVelocity() * -1 )

    -- Reset the velocity a short delay after
    timer.Simple( 0.01, function()
        tracked.bolt:SetVelocity( newVel * getConf( "magnetic_crossbow_speed_multiplier" ) )
    end )
end

local function canTargetPlayer( tracked, ply )
    if ply == tracked.boltShooter then return false end
    if not ply:IsPlayer() then return false end
    if not ply:Alive() then return false end
    if not ply:IsInPvp() then return false end
    if not tracked.bolt:TestPVS( ply ) then return false end

    return true
end

local function canTargetEnt( tracked, ent )
    if not IsValid( ent ) then return false end

    local isValidNPC = ent:IsNPC() and ent:Health() > 0
    local isValidPlayer = canTargetPlayer( tracked, ent )

    return isValidNPC or isValidPlayer
end

-- Sorted by distance
local function getPotentialTargets( tracked )
    local origin = tracked.bolt:GetPos()
    -- TODO: Get normalized?
    local normal = tracked.bolt:GetVelocity()
    local range = getConf( "magnetic_crossbow_cone_range" )
    local angle = cos( rad( getConf( "magnetic_crossbow_cone_arc" ) ) )

    -- TODO: Figure out if we can use range and angle in here
    local potentialTargets = FindInCone( origin, normal, 300, tracked.findAngle )
    local eligableTargets = {}

    for i = 1, #potentialTargets do
        local target = potentialTargets[i]

        if canTargetEnt( tracked, target ) then
            insert( eligableTargets, {
                target = target,
                distanceSqr = tracked.bolt:GetPos():DistToSqr( target:WorldSpaceCenter() )
            } )
        end
    end

    SortByMember( eligableTargets, "distanceSqr" )

    return eligableTargets
end

local function handleBoltMovement( tracked )
    if not IsValid( tracked.bolt ) then return end
    tracked.holo:SetPos( tracked.bolt:GetPos() )

    local targets = getPotentialTargets( tracked )
    if not ( targets and #targets > 0 ) then return end

    local closestTarget = targets[1].target
    if not IsValid( closestTarget ) then return end

    timer.Remove( tracked.movementHandler )

    local function point()
        if not IsValid( tracked.bolt ) then return end
        if not IsValid( closestTarget ) then return end
        pointBoltTowardsTarget( tracked, closestTarget )
    end

    point()

    -- Do a second adjustment slightly after the initial adjustment
    timer.Simple( 0.1, point )
end

local function cleanupBolt( tracked )
    stopBoltSound( tracked )

    -- We delay the removal of our holo until the trails dissipate
    local lingerTime = getConf( "magnetic_crossbow_effect_linger_time" )
    timer.Simple( lingerTime, function()
        tracked.holo:Remove()
    end )
end

local function trackBolt( bolt )
    local tracked = {}
    tracked.bolt = bolt
    tracked.boltShooter = bolt:GetSaveTable()["m_hOwnerEntity"]
    tracked.holo = createBoltHolo( tracked )

    tracked.movementHandler = "CFC-Powerups-TrackedBolt-" .. tostring( bolt:EntIndex() )
    tracked.soundPath = getConf( "magnetic_crossbow_magnet_sound" )
    tracked.soundId = nil

    -- A player's center of mass is ~36 units above their position
    tracked.targetOffset = Vector( 0, 0, 36 )
    tracked.findAngle = cos( rad( 35 ) )

    addBoltTrail( tracked )

    timer.Create( tracked.movementHandler, 0, 0, function()
        handleBoltMovement( tracked )
    end )

    bolt:CallOnRemove( "CFC-Powerups-Remove-Handler", function()
        cleanupBolt( tracked )
    end )
end

-- =======================================================================


local function createWatchedBolt( powerup, bolt )
    powerup.UsesRemaining = powerup.UsesRemaining - 1

    trackBolt( bolt )

    if powerup.UsesRemaining == 0 then
        PowerupManager.remove( powerup )
    end
end

local function crossbowWatcher( powerup )
    return function( ent )
        if not IsValid( ent ) then return end
        if ent:GetClass() ~= "crossbow_bolt" then return end

        -- Wait for it to initialize fully
        timer.Simple( 0, function()
            if not IsValid( ent ) then return end
            if ent:GetSaveTable()["m_hOwnerEntity"] ~= powerup.owner then return end

            createWatchedBolt( powerup, ent )
        end )
    end
end


local POWERUP = {
    id = "powerup_magnetic_crossbow",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    powerup.PowerupHookName = "CFC-Powerups_MagneticCrossbow-" .. tostring( powerup.owner:SteamID64() )
    powerup.UsesRemaining = getConf( "magnetic_crossbow_uses" )
end

function POWERUP.ApplyEffect( powerup )
    hook.Add( "OnEntityCreated", powerup.PowerupHookName, crossbowWatcher( powerup ) )

    powerup.owner:ChatPrint( "You've gained " .. powerup.UsesRemaining .. " Magnetic Crossbow Bolts" )
end

function POWERUP.Refresh( powerup )
    local usesGained = getConf( "magnetic_crossbow_uses" )

    powerup.UsesRemaining = powerup.UsesRemaining + usesGained
    powerup.owner:ChatPrint( "You've gained " .. usesGained .. " extra Magnetic Crossbow Bolts (total: " .. powerup.UsesRemaining .. ")" )
end

function POWERUP.Remove( powerup )
    hook.Remove( "OnEntityCreated", powerup.PowerupHookName )

    powerup.owner:ChatPrint( "You've lost the Magnetic Crossbow Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
