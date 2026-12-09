hook.Add( "PlayerInitialSpawn", "FullLoadSetup", function( ply )
    hook.Add( "SetupMove", ply, function( self, setupPly, _, cmd )
        if self ~= setupPly then return end
        if not cmd:IsForced() then return end

        hook.Run( "PlayerFullLoad", self )
        hook.Remove( "SetupMove", self )
    end )
end )
