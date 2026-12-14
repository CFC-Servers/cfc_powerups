local getConf = CFCPowerups.Config.get

local Rand, cos, sin = math.Rand, math.cos, math.sin
local Create = ents.Create
local SpriteTrail = util.SpriteTrail

local function altFireAdjustor( powerup )
    local altFireDelay = getConf( "grenadier_alt_fire_delay" )

    local activeWeapon = powerup.owner:GetActiveWeapon()
    if not IsValid( activeWeapon ) then return end
    if activeWeapon:GetClass() ~= "weapon_smg1" then return end
    if not ( activeWeapon:GetNextSecondaryFire() > CurTime() + altFireDelay ) then return end
    if powerup.UsesRemaining < 1 then return end

    activeWeapon:SetNextSecondaryFire( CurTime() + altFireDelay )

    powerup.UsesRemaining = powerup.UsesRemaining - 1
end

local function newAltFireWatcher( powerup )
    return function( ent )
        if ent:GetClass() ~= "grenade_ar2" then return end
        if ent:GetOwner() ~= powerup.owner then return end
        if ent.isClustered then return end
        -- TODO: Apply a trail and maybe a sound
    end
end

local function newExplosionWatcher( powerup )
    return function( ent )
        if ent:GetClass() ~= "grenade_ar2" then return end
        if ent:GetOwner() ~= powerup.owner then return end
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
                cluster:SetOwner( powerup.owner )

                SpriteTrail( cluster, 0, Color( 255, 0, 0 ), true, 5, 1, 1, 0.8, "smoke" )

                timer.Simple( 0.01, function()
                    cluster.isClustered = true
                end )

                cluster:SetPos( entPos )
                cluster:SetVelocity( ( newPos - entPos ) * 5 )
            end
        end )

        if powerup.UsesRemaining < 1 then
            PowerupManager.remove( powerup )
        end
    end
end


local POWERUP = {
    id = "powerup_grenadier",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup )
    powerup.UsesRemaining = getConf( "grenadier_uses" )
end

function POWERUP.ApplyEffect( powerup )
    -- Watch for new smgalts and set trail + properties
    -- Watch for smgalt explosions, create cluster nades
    -- Create timer to reduce smg's altfire delay

    local steamID = powerup.owner:SteamID64()

    powerup.explosionWatcher = "CFC_Powerups-Grenadier-ExplosionWatcher-" .. tostring( steamID )
    hook.Add( "EntityRemoved", powerup.explosionWatcher, newExplosionWatcher( powerup ) )

    powerup.altFireWatcher = "CFC_Powerups-Grenadier-AltFireWatcher-" .. tostring( steamID )
    hook.Add( "OnEntityCreated", powerup.altFireWatcher, newAltFireWatcher( powerup ) )

    powerup.adjustorTimer = "CFC_Powerups-Grenadier-AltFireAdjustor-" .. tostring( steamID )
    timer.Create( powerup.adjustorTimer, 0.1, 0, function()
        altFireAdjustor( powerup )
    end )

    local smg1 = "weapon_smg1"
    local smg1ammo = 9

    local owner = powerup.owner
    owner:Give( smg1 )
    owner:GiveAmmo( 15, smg1ammo, true )
    owner:SelectWeapon( smg1 )
    owner:ChatPrint( "You've gained " .. powerup.UsesRemaining .. " Grenadier rounds" )
end

function POWERUP.Refresh( powerup )
    local usesGained = getConf( "grenadier_uses" )

    powerup.UsesRemaining = powerup.UsesRemaining + usesGained
    powerup.owner:ChatPrint( "You've gained " .. usesGained .. " extra Grenadier rounds (total: " .. powerup.UsesRemaining .. ")" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.adjustorTimer )
    hook.Remove( "EntityRemoved", powerup.explosionWatcher )
    hook.Remove( "OnEntityCreated", powerup.altFireWatcher )

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Grenadier Powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )


hook.Add( "EntityTakeDamage", "CFC_Powerups-Grenadier-PreventChainExplosion", function( ent, damageInfo )
    if ent:GetClass() ~= "grenade_ar2" then return end
    if not ent.isClustered then return end

    local inflictorClass = damageInfo:GetInflictor():GetClass()
    if inflictorClass == "grenade_ar2" then return true end
end )
