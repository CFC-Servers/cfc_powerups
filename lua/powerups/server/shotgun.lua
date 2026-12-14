local getConf = CFCPowerups.Config.get

local ShotgunHandler = CFCPowerups.SharedHandlers.Shotgun

util.AddNetworkString( "CFC_Powerups-Shotgun-Start" )
util.AddNetworkString( "CFC_Powerups-Shotgun-Stop" )

local POWERUP = {
    id = "powerup_shotgun",

    weights = {
        tier1 = 1,
        tier2 = 1,
        tier3 = 1,
        tier4 = 1
    }
}

function POWERUP.Init( powerup, ply )
    powerup.ownerSteamID64 = powerup.owner:SteamID64()

    powerup.duration = getConf( "shotgun_duration" )
    powerup.singleBulletsMin = getConf( "shotgun_single_bullets_min" )
    powerup.singleBulletsMax = getConf( "shotgun_single_bullets_max" )
    powerup.singleDamageMult = getConf( "shotgun_single_damage_multiplier" )
    powerup.singleSpreadMult = getConf( "shotgun_single_spread_multiplier" )
    powerup.singleSpreadAdd = getConf( "shotgun_single_spread_add" )
    powerup.multiBulletsMult = getConf( "shotgun_multi_bullets_multiplier" )
    powerup.multiDamageMult = getConf( "shotgun_multi_damage_multiplier" )

    powerup.timerName = "CFC-Powerups_Shotgun-" .. tostring( powerup.ownerSteamID64 )
    powerup.handler = ShotgunHandler.Create(
        ply,
        powerup.singleBulletsMin,
        powerup.singleBulletsMax,
        powerup.singleDamageMult,
        powerup.singleSpreadMult,
        powerup.singleSpreadAdd,
        powerup.multiBulletsMult,
        powerup.multiDamageMult
    )
end

function POWERUP.ApplyEffect( powerup )
    timer.Create( powerup.timerName, powerup.duration, 1, function()
        PowerupManager.remove( powerup )
    end )

    -- Need to network to all clients so they can predict the new bullets correctly.
    -- However, this isn't using NW or NW2, so players who join after won't see it correctly.
    -- But that is preferable to using NW/NW2 slots, a permanent EFB hook listener, and needing to re-check the convars on client.
    net.Start( "CFC_Powerups-Shotgun-Start" )
    net.WriteString( powerup.ownerSteamID64 )
    net.WriteUInt( powerup.singleBulletsMin, 7 )
    net.WriteUInt( powerup.singleBulletsMax, 7 )
    net.WriteFloat( powerup.singleDamageMult )
    net.WriteFloat( powerup.singleSpreadMult )
    net.WriteFloat( powerup.singleSpreadAdd )
    net.WriteFloat( powerup.multiBulletsMult )
    net.WriteFloat( powerup.multiDamageMult )
    net.Broadcast()

    powerup.owner:ChatPrint( "You've gained " .. powerup.duration .. " seconds of the Shotgun powerup" )
end

function POWERUP.Remove( powerup )
    timer.Remove( powerup.timerName )

    ShotgunHandler.Remove( powerup.handler )
    powerup.handler = nil

    net.Start( "CFC_Powerups-Shotgun-Stop" )
    net.WriteString( powerup.ownerSteamID64 )
    net.Broadcast()

    if not IsValid( powerup.owner ) then return end

    powerup.owner:ChatPrint( "You've lost the Shotgun powerup" )
end

CFCPowerups.RegisterPowerup( POWERUP )
