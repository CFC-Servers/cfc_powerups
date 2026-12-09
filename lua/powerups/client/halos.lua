local function drawHalos()
    -- NOTE: Powerup halos are currently disabled, everything below this return is unreachable.
    do return end

    local me = LocalPlayer()

    if not me:IsInPvp() then return end

    local activeWeapon = me:GetActiveWeapon()
    local hasWeapon = IsValid( activeWeapon )
    local hasCameraOut = hasWeapon and activeWeapon:GetClass() == "gmod_camera"

    if hasCameraOut then return end

    -- TODO: Have clients keep track of this as players gain/lose powerups
    local playersWithPowerups = {}

    for _, ply in ipairs( player.GetAll() ) do
        if ply:GetNWBool( "HasPowerup", false ) then
            table.insert( playersWithPowerups, ply )
        end
    end

    halo.Add( playersWithPowerups, Color( 255, 0, 0 ), 2, 1, 1, false, true )
end
hook.Add( "PreDrawHalos", "DrawPowerupHalos", drawHalos )

local function stopPvpHalos( ply )
    if ply:GetNWBool( "HasPowerup", false ) then
        return false
    end
end
hook.Add( "CFC_PvP_SetPlayerHalo", "PreventPvPHalosForPowerups", stopPvpHalos )
