local Class = include( "powerups/shared/class.lua" )

local getConf = CFCPowerups.Config.get

local Rand, cos, sin = math.Rand, math.cos, math.sin
local Create = ents.Create
local SpriteTrail = util.SpriteTrail

local Parent = BasePowerup
local Super = Parent.__base

local POWERUP
GrenadierPowerup, POWERUP = Class.Create( "GrenadierPowerup", Parent )

GrenadierPowerup.__init = function( self, ply )
    Parent.__init( self, ply )

    self.UsesRemaining = getConf( "grenadier_uses" )

    self:ApplyEffect()
end

function POWERUP:AltFireAdjustor()
    local altFireDelay = getConf( "grenadier_alt_fire_delay" )

    local activeWeapon = self.owner:GetActiveWeapon()
    if not IsValid( activeWeapon ) then return end
    if activeWeapon:GetClass() ~= "weapon_smg1" then return end
    if not ( activeWeapon:GetNextSecondaryFire() > CurTime() + altFireDelay ) then return end
    if self.UsesRemaining < 1 then return end

    activeWeapon:SetNextSecondaryFire( CurTime() + altFireDelay )

    self.UsesRemaining = self.UsesRemaining - 1
end

function POWERUP:NewAltFireWatcher()
    return function( ent )
        if ent:GetClass() ~= "grenade_ar2" then return end
        if ent:GetOwner() ~= self.owner then return end
        if ent.isClustered then return end
        -- TODO: Apply a trail and maybe a sound
    end
end

function POWERUP:NewExplosionWatcher()
    return function( ent )
        if ent:GetClass() ~= "grenade_ar2" then return end
        if ent:GetOwner() ~= self.owner then return end
        if ent.isClustered then return end

        local distanceMin = getConf( "grenadier_cluster_min_distance" )
        local distanceMax = getConf( "grenadier_cluster_max_distance" )

        local heightMin = getConf( "grenadier_cluster_min_height" )
        local heightMax = getConf( "grenadier_cluster_max_height" )

        local clusterDelay = getConf( "grenadier_cluster_delay" )
        local clusterCount = getConf( "grenadier_cluster_count" )

        local impactSound = getConf( "grenadier_cluster_impact_sound" )
        ent:EmitSound( impactSound, 150 )

        local theta = ( math.pi * 2 ) / clusterCount
        local entPos = ent:GetPos()

        timer.Simple( clusterDelay, function()
            if ent.isClustered then return end

            for i = 1, clusterCount do
                local height = Rand( heightMin, heightMax )
                local ang = theta * i

                local xDistance = Rand( distanceMin, distanceMax )
                local x = cos( ang ) * xDistance

                local yDistance = Rand( distanceMin, distanceMax )
                local y = sin( ang ) * yDistance

                local offset = Vector( x, y, height )
                local newPos = entPos + offset

                local cluster = Create( "grenade_ar2" )
                cluster.isClustered = true
                cluster:Spawn()
                cluster:SetOwner( self.owner )

                SpriteTrail( cluster, 0, Color( 255, 0, 0 ), true, 5, 1, 1, 0.8, "smoke" )

                timer.Simple( 0.01, function()
                    cluster.isClustered = true
                end )

                cluster:SetPos( entPos )
                cluster:SetVelocity( ( newPos - entPos ) * 5 )
            end
        end )

        if self.UsesRemaining < 1 then
            self:Remove()
        end
    end
end

function POWERUP:ApplyEffect()
    Super.ApplyEffect( self )
    -- Watch for new smgalts and set trail + properties
    -- Watch for smgalt explosions, create cluster nades
    -- Create timer to reduce smg's altfire delay

    local steamID = self.owner:SteamID64()

    self.explosionWatcher = "CFC_Powerups-Grenadier-ExplosionWatcher-" .. tostring( steamID )
    hook.Add( "EntityRemoved", self.explosionWatcher, self:NewExplosionWatcher() )

    self.altFireWatcher = "CFC_Powerups-Grenadier-AltFireWatcher-" .. tostring( steamID )
    hook.Add( "OnEntityCreated", self.altFireWatcher, self:NewAltFireWatcher() )

    self.adjustorTimer = "CFC_Powerups-Grenadier-AltFireAdjustor-" .. tostring( steamID )
    timer.Create( self.adjustorTimer, 0.1, 0, function()
        self:AltFireAdjustor()
    end )

    local smg1 = "weapon_smg1"
    local smg1ammo = 9

    local owner = self.owner
    owner:Give( smg1 )
    owner:GiveAmmo( 15, smg1ammo, true )
    owner:SelectWeapon( smg1 )
    owner:ChatPrint( "You've gained " .. self.UsesRemaining .. " Grenadier rounds" )

    return owner
end

function POWERUP:Refresh()
    Super.Refresh( self )

    local usesGained = getConf( "grenadier_uses" )

    self.UsesRemaining = self.UsesRemaining + usesGained
    self.owner:ChatPrint( "You've gained " .. usesGained .. " extra Grenadier rounds (total: " .. self.UsesRemaining .. ")" )
end

function POWERUP:Remove()
    Super.Remove( self )

    timer.Remove( self.adjustorTimer )
    hook.Remove( "EntityRemoved", self.explosionWatcher )
    hook.Remove( "OnEntityCreated", self.altFireWatcher )

    if not IsValid( self.owner ) then return end

    self.owner:ChatPrint( "You've lost the Grenadier Powerup" )

    -- TODO: Should the PowerupManager do this?
    self.owner.Powerups[self.__class.powerupID] = nil
end

GrenadierPowerup.powerupID = "powerup_grenadier"

GrenadierPowerup.powerupWeights = {
    tier1 = 1,
    tier2 = 1,
    tier3 = 1,
    tier4 = 1
}

Class.Finalize( GrenadierPowerup )


hook.Add( "EntityTakeDamage", "CFC_Powerups-Grenadier-PreventChainExplosion", function( ent, damageInfo )
    if ent:GetClass() ~= "grenade_ar2" then return end
    if not ent.isClustered then return end

    local inflictorClass = damageInfo:GetInflictor():GetClass()
    if inflictorClass == "grenade_ar2" then return true end
end )
