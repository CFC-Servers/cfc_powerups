local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local IsValid = _G.IsValid
local SpriteTrail = util.SpriteTrail
local cos, rad = math.cos, math.rad
local FindInCone = ents.FindInCone
local insert, SortByMember = table.insert, table.SortByMember


local WatchedBolt, BOLT = Class.Create( "WatchedBolt" )

WatchedBolt.__init = function( self, bolt )
    self.bolt = bolt
    self.boltShooter = self.bolt:GetSaveTable()["m_hOwnerEntity"]
    self.holo = self:createHolo()

    self.movementHandler = "CFC-Powerups-TrackedBolt-" .. tostring( bolt:EntIndex() )
    self.soundPath = getConf( "magnetic_crossbow_magnet_sound" )
    self.soundId = nil

    -- A player's center of mass is ~36 units above their position
    self.targetOffset = Vector( 0, 0, 36 )
    self.findAngle = cos( rad( 35 ) )

    self:addTrail()

    timer.Create( self.movementHandler, 0, 0, function()
        self:handleMovement()
    end )

    self.bolt:CallOnRemove( "CFC-Powerups-Remove-Handler", function()
        self:cleanup()
    end )
end

function BOLT:createHolo()
    local holo = ents.Create( "base_anim" )
    holo:SetPos( self.bolt:GetPos() )
    holo:SetModel( "" )
    holo:SetRenderMode( RENDERMODE_NONE )
    holo:SetMoveType( MOVETYPE_NONE )
    holo:DrawShadow( false )
    holo:Spawn()
    holo:SetParent( self.bolt )

    return holo
end

function BOLT:startSound()
    if self.soundId then return end
    self.soundId = self.holo:StartLoopingSound( self.soundPath )
end

function BOLT:stopSound()
    if not self.soundId then return end
    self.holo:StopLoopingSound( self.soundId )
end

function BOLT:addTrail()
    local lingerTime = getConf( "magnetic_crossbow_effect_linger_time" )
    local color = Color( 255, 0, 0 )
    local texture = "trails/plasma"

    local attachmentId = 0
    local additive = false
    local startWidth = 15
    local endWidth = 1
    local textureRes = 1 / ( startWidth + endWidth ) * 0.5

    return SpriteTrail(
        self.holo,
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

function BOLT:pointTowardsTarget( target )
    local targetPos = target:GetPos() + self.targetOffset

    local newVel = targetPos - self.bolt:GetPos()
    -- We can either modify the current velocity with the difference, or halt it and start it again
    -- local velDiff = newVel - self.bolt:GetVelocity()

    -- Halt the velocity
    self.bolt:SetVelocity( self.bolt:GetVelocity() * -1 )

    -- Reset the velocity a short delay after
    timer.Simple( 0.01, function()
        self.bolt:SetVelocity( newVel * getConf( "magnetic_crossbow_speed_multiplier" ) )
    end )
end

function BOLT:canTargetPlayer( ply )
    if ply == self.boltShooter then return false end
    if not ply:IsPlayer() then return false end
    if not ply:Alive() then return false end
    if not ply:IsInPvp() then return false end
    if not self.bolt:TestPVS( ply ) then return false end

    return true
end

function BOLT:canTargetEnt( ent )
    if not IsValid( ent ) then return false end

    local isValidNPC = ent:IsNPC() and ent:Health() > 0
    local isValidPlayer = self:canTargetPlayer( ent )

    return isValidNPC or isValidPlayer
end

-- Sorted by distance
function BOLT:getPotentialTargets()
    local origin = self.bolt:GetPos()
    -- TODO: Get normalized?
    local normal = self.bolt:GetVelocity()
    local range = getConf( "magnetic_crossbow_cone_range" )
    local angle = cos( rad( getConf( "magnetic_crossbow_cone_arc" ) ) )

    -- TODO: Figure out if we can use range and angle in here
    local potentialTargets = FindInCone( origin, normal, 300, self.findAngle )
    local eligableTargets = {}

    for i = 1, #potentialTargets do
        local target = potentialTargets[i]

        if self:canTargetEnt( target ) then
            insert( eligableTargets, {
                target = target,
                distanceSqr = self.bolt:GetPos():DistToSqr( target:WorldSpaceCenter() )
            } )
        end
    end

    SortByMember( eligableTargets, "distanceSqr" )

    return eligableTargets
end

function BOLT:handleMovement()
    if not IsValid( self.bolt ) then return end
    self.holo:SetPos( self.bolt:GetPos() )

    local targets = self:getPotentialTargets()
    if not ( targets and #targets > 0 ) then return end

    local closestTarget = targets[1].target
    if not IsValid( closestTarget ) then return end

    timer.Remove( self.movementHandler )
    -- self:startSound()

    local function point()
        if not IsValid( self.bolt ) then return end
        if not IsValid( closestTarget ) then return end
        self:pointTowardsTarget( closestTarget )
    end

    point()

    -- Do a second adjustment slightly after the initial adjustment
    timer.Simple( 0.1, point )
end

function BOLT:cleanup()
    self:stopSound()

    -- We delay the removal of our holo until the trails dissipate
    local lingerTime = getConf( "magnetic_crossbow_effect_linger_time" )
    timer.Simple( lingerTime, function()
        self.holo:Remove()
    end )
end


local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
MagneticCrossbowPowerup, POWERUP = Class.Create( "MagneticCrossbowPowerup", Parent )

MagneticCrossbowPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.PowerupHookName = "CFC-Powerups_MagneticCrossbow-" .. tostring( self.owner:SteamID64() )
    self.UsesRemaining = getConf( "magnetic_crossbow_uses" )

    self:ApplyEffect()
end

function POWERUP:CreateWatchedBolt( bolt )
    self.UsesRemaining = self.UsesRemaining - 1

    WatchedBolt( bolt )

    if self.UsesRemaining == 0 then
        self:Remove()
    end
end

function POWERUP:CrossbowWatcher()
    return function( ent )
        if not IsValid( ent ) then return end
        if ent:GetClass() ~= "crossbow_bolt" then return end

        -- Wait for it to initialize fully
        timer.Simple( 0, function()
            if not IsValid( ent ) then return end
            if ent:GetSaveTable()["m_hOwnerEntity"] ~= self.owner then return end

            self:CreateWatchedBolt( ent )
        end )
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )

    hook.Add( "OnEntityCreated", self.PowerupHookName, self:CrossbowWatcher() )

    self.owner:ChatPrint( "You've gained " .. self.UsesRemaining .. " Magnetic Crossbow Bolts" )
end

function POWERUP:Refresh()
    Super.Refresh( self )

    local usesGained = getConf( "magnetic_crossbow_uses" )

    self.UsesRemaining = self.UsesRemaining + usesGained
    self.owner:ChatPrint( "You've gained " .. usesGained .. " extra Magnetic Crossbow Bolts (total: " .. self.UsesRemaining .. ")" )
end

function POWERUP:Remove()
    Super.Remove( self )

    hook.Remove( "OnEntityCreated", self.PowerupHookName )

    self.owner:ChatPrint( "You've lost the Magnetic Crossbow Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

MagneticCrossbowPowerup.powerupID = "powerup_magnetic_crossbow"

MagneticCrossbowPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( MagneticCrossbowPowerup )

return MagneticCrossbowPowerup
