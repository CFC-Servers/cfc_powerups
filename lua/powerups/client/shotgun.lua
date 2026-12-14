local ShotgunHandler = CFCPowerups.SharedHandlers.Shotgun

local shotguns = {}

local function removeShotgun( ownerSteamID64 )
    local shotgun = shotguns[ownerSteamID64]
    if not shotgun then return end

    ShotgunHandler.Remove( shotgun )
    shotguns[ownerSteamID64] = nil
end

net.Receive( "CFC_Powerups-Shotgun-Start", function()
    local ownerSteamID64 = net.ReadString()
    local singleBulletsMin = net.ReadUInt( 7 )
    local singleBulletsMax = net.ReadUInt( 7 )
    local singleDamageMult = net.ReadFloat()
    local singleSpreadMult = net.ReadFloat()
    local singleSpreadAdd = net.ReadFloat()
    local multiBulletsMult = net.ReadFloat()
    local multiDamageMult = net.ReadFloat()

    removeShotgun( ownerSteamID64 ) -- Just in case

    local owner = player.GetBySteamID64( ownerSteamID64 )
    if not IsValid( owner ) then return end

    shotguns[ownerSteamID64] = ShotgunHandler.Create(
        owner,
        singleBulletsMin,
        singleBulletsMax,
        singleDamageMult,
        singleSpreadMult,
        singleSpreadAdd,
        multiBulletsMult,
        multiDamageMult
    )
end )

net.Receive( "CFC_Powerups-Shotgun-Stop", function()
    local ownerSteamID64 = net.ReadString()

    removeShotgun( ownerSteamID64 )
end )
