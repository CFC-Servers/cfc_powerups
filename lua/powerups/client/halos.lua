-- Powerup halos were disabled in 46a0369 ("Disable holos"), so only the PvP halo suppression remains.

local function stopPvpHalos( ply )
    if ply:GetNWBool( "HasPowerup", false ) then
        return false
    end
end
hook.Add( "CFC_PvP_SetPlayerHalo", "PreventPvPHalosForPowerups", stopPvpHalos )
