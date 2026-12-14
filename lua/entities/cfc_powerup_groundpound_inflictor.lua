AddCSLuaFile()

DEFINE_BASECLASS( "base_point" )

ENT.Type          = "point"
ENT.Spawnable     = false


function ENT:Initialize()
    -- Do nothing
end

function ENT.UpdateTransmitState()
    return TRANSMIT_NEVER
end
