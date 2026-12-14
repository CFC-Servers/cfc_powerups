local getConf = CFCPowerups.Config.get

local CLUSTER_BALL_COLOR = Color( 255, 0, 0 )

local CLUSTER_LAUNCH_SOUND = "cfc/seismic-charge-bass.wav"
local CLUSTER_LAUNCH_VOLUME = 500 -- 0-511

local TIGHTNESS         = 100
local HORIZONTAL_SPREAD = 20
local VERTICAL_SPREAD   = 10

local function getRandomizedVelocity( original )
    local x = TIGHTNESS
    local y = math.random( -HORIZONTAL_SPREAD, HORIZONTAL_SPREAD )
    local z = math.random( -VERTICAL_SPREAD, VERTICAL_SPREAD )

    local newVel = Vector( x, y, z )

    newVel:Rotate( original:Angle() )
    newVel:Normalize()

    return newVel
end

local function setClusterVelocity( ball, parentVel )
    local newVel = getRandomizedVelocity( parentVel )
    local maxSpeed = getConf( "cball_speed" )

    ball:GetPhysicsObject():SetVelocity( newVel * maxSpeed )
end

local function configureClusterBall( ball )
    ball:SetSaveValue( "m_bHeld", true ) -- Visual effects won't apply unless the ball is "held"
    ball:SetColor( CLUSTER_BALL_COLOR )

    util.SpriteTrail( ball, 0, CLUSTER_BALL_COLOR, true, 10, 1, 1, 1, "trails/laser" )

    ball.IsClusteredBall = true

    ball:EmitSound( CLUSTER_LAUNCH_SOUND, CLUSTER_LAUNCH_VOLUME )
end

local function giveAmmo( powerup, count )
    -- BUG: This gives count + 1 ammo. See BUGS.md
    for _ = 1, count + 1 do
        powerup.owner:Give( "item_ammo_ar2_altfire" )
    end
end

-- Is the given ball a cluster created by owner?
local function isClusteredByOwner( powerup, ball )
    -- The ball keeps a reference to the spawner that made it
    if ball:GetOwner() == powerup.owner then return true end

    local spawner = ball:GetSaveTable()["m_hSpawner"]
    if not IsValid( spawner ) then return false end

    if spawner:GetOwner() == powerup.owner then return true end
end

local function makeClusterFor( powerup, parent )
    local spawner = ents.Create( "point_combine_ball_launcher" )

    local speed = getConf( "cball_speed" )
    local maxBounces = getConf( "cball_bounces" )

    spawner:SetPos( parent:GetPos() )
    spawner:SetKeyValue( "minspeed", speed )
    spawner:SetKeyValue( "maxspeed", speed )
    spawner:SetKeyValue( "ballradius", "15" )
    spawner:SetKeyValue( "ballcount", "0" ) -- Disable auto-spawning of balls
    spawner:SetKeyValue( "maxballbounces", tostring( maxBounces ) )
    spawner:SetKeyValue( "launchconenoise", 360 )

    spawner:Spawn()
    spawner:SetOwner( powerup.owner )

    for _ = 0, getConf( "cball_balls_per_cluster" ) do
        spawner:Fire( "LaunchBall" )
    end

    -- Small delay so we can reference the spawner later
    timer.Simple( 0.15, function()
        spawner:Fire( "kill", "", 0 )
    end )

    if powerup.RemainingClusterBalls <= 0 then
        timer.Simple( 0.15, function()
            PowerupManager.remove( powerup )
        end )
    end
end

-- Passed into OnEntityCreated
local function clusterBallWatcher( powerup )
    return function( thing )
        if thing:GetClass() ~= "prop_combine_ball" then return end
        if thing.IsClusteredBall then return end

        -- Small delay to wait for owner to be set
        timer.Simple( 0, function()
            if isClusteredByOwner( powerup, thing ) then
                setClusterVelocity( thing, powerup.ParentBallVelocity )
                thing:SetOwner( powerup.owner )

                return configureClusterBall( thing )
            end

            -- FiredBy implemented by CFC PvP
            local ballOwner = thing.FiredBy or thing:GetOwner()

            if ballOwner ~= powerup.owner then return end

            local clusterDelay = getConf( "cball_cluster_delay" )

            timer.Simple( clusterDelay, function()
                -- Always hold on to the last parent ball's velocity
                powerup.ParentBallVelocity = thing:GetPhysicsObject():GetVelocity()

                makeClusterFor( powerup, thing )
            end )

            powerup.RemainingClusterBalls = powerup.RemainingClusterBalls - 1
        end )
    end
end


local POWERUP = {
    id = "powerup_cluster_balls",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    local ownerSteamID = powerup.owner:SteamID64()

    powerup.PowerupHookName = "CFC_Powerups_ClusterBalls-" .. tostring( ownerSteamID )
    powerup.RemainingClusterBalls = getConf( "cball_uses" )
end

function POWERUP.ApplyEffect( powerup )
    local ballsToCluster = getConf( "cball_uses" )

    hook.Remove( "OnEntityCreated", powerup.PowerupHookName )

    local watcher = clusterBallWatcher( powerup )
    hook.Add( "OnEntityCreated", powerup.PowerupHookName, watcher )

    local ar2 = "weapon_ar2"
    local ar2Ammo = 2

    local owner = powerup.owner
    owner:Give( ar2 )
    owner:GiveAmmo( ballsToCluster, ar2Ammo, true )
    owner:SelectWeapon( ar2 )
    owner:ChatPrint( "You've gained " .. ballsToCluster .. " uses of the Cluster Combine balls." )
end

function POWERUP.Refresh( powerup )
    local ballsToCluster = getConf( "cball_uses" )

    powerup.RemainingClusterBalls = powerup.RemainingClusterBalls + ballsToCluster

    giveAmmo( powerup, ballsToCluster )
    powerup.owner:ChatPrint( "You've gained " .. ballsToCluster .. " more uses of the Cluster Combine balls. (Total: " .. powerup.RemainingClusterBalls .. ")" )
end

function POWERUP.Remove( powerup )
    hook.Remove( "OnEntityCreated", powerup.PowerupHookName )

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Cluster Combine balls Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
