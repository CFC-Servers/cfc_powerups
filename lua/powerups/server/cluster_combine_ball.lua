local Class = include( "powerups/shared/class.lua" )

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


local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
ClusterBallPowerup, POWERUP = Class.Create( "ClusterBallPowerup", Parent )

ClusterBallPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    local ownerSteamID = self.owner:SteamID64()

    self.PowerupHookName = "CFC_Powerups_ClusterBalls-" .. tostring( ownerSteamID )
    self.RemainingClusterBalls = getConf( "cball_uses" )

    self:ApplyEffect()
end

function POWERUP:GiveAmmo( count )
    -- NOTE: This gives count + 1 ammo, kept as-is to preserve behavior
    for _ = 1, count + 1 do
        self.owner:Give( "item_ammo_ar2_altfire" )
    end
end

-- Is the given ball a cluster created by owner?
function POWERUP:IsClusteredByOwner( ball )
    -- The ball keeps a reference to the spawner that made it
    if ball:GetOwner() == self.owner then return true end

    local spawner = ball:GetSaveTable()["m_hSpawner"]
    if not IsValid( spawner ) then return false end

    if spawner:GetOwner() == self.owner then return true end
end

function POWERUP:MakeClusterFor( parent )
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
    spawner:SetOwner( self.owner )

    for _ = 0, getConf( "cball_balls_per_cluster" ) do
        spawner:Fire( "LaunchBall" )
    end

    -- Small delay so we can reference the spawner later
    timer.Simple( 0.15, function()
        spawner:Fire( "kill", "", 0 )
    end )

    if self.RemainingClusterBalls <= 0 then
        -- TODO: How to tell PowerupManager to also remove?
        -- whose responsibility is it?
        timer.Simple( 0.15, function()
            self:Remove()
        end )
    end
end

-- Passed into OnEntityCreated
function POWERUP:ClusterBallWatcher()
    return function( thing )
        if thing:GetClass() ~= "prop_combine_ball" then return end
        if thing.IsClusteredBall then return end

        -- Small delay to wait for owner to be set
        timer.Simple( 0, function()
            if self:IsClusteredByOwner( thing ) then
                setClusterVelocity( thing, self.ParentBallVelocity )
                thing:SetOwner( self.owner )

                return configureClusterBall( thing )
            end

            -- FiredBy implemented by CFC PvP
            local ballOwner = thing.FiredBy or thing:GetOwner()

            if ballOwner ~= self.owner then return end

            local clusterDelay = getConf( "cball_cluster_delay" )

            timer.Simple( clusterDelay, function()
                -- Always hold on to the last parent ball's velocity
                self.ParentBallVelocity = thing:GetPhysicsObject():GetVelocity()

                self:MakeClusterFor( thing )
            end )

            self.RemainingClusterBalls = self.RemainingClusterBalls - 1
        end )
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    local ballsToCluster = getConf( "cball_uses" )

    hook.Remove( "OnEntityCreated", self.PowerupHookName )

    local watcher = self:ClusterBallWatcher()
    hook.Add( "OnEntityCreated", self.PowerupHookName, watcher )

    local ar2 = "weapon_ar2"
    local ar2Ammo = 2

    local owner = self.owner
    owner:Give( ar2 )
    owner:GiveAmmo( ballsToCluster, ar2Ammo, true )
    owner:SelectWeapon( ar2 )
    owner:ChatPrint( "You've gained " .. ballsToCluster .. " uses of the Cluster Combine balls." )

    return owner
end

function POWERUP:Refresh()
    Super.Refresh( self )
    local ballsToCluster = getConf( "cball_uses" )

    self.RemainingClusterBalls = self.RemainingClusterBalls + ballsToCluster

    self:GiveAmmo( ballsToCluster )
    self.owner:ChatPrint( "You've gained " .. ballsToCluster .. " more uses of the Cluster Combine balls. (Total: " .. self.RemainingClusterBalls .. ")" )
end

function POWERUP:Remove()
    Super.Remove( self )
    hook.Remove( "OnEntityCreated", self.PowerupHookName )

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Cluster Combine balls Powerup" )
    self.owner.Powerups[self.__class.powerupID] = nil
end

ClusterBallPowerup.powerupID = "powerup_cluster_balls"

ClusterBallPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( ClusterBallPowerup )

return ClusterBallPowerup
