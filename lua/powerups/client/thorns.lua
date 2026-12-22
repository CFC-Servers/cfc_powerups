local insert, remove = table.insert, table.remove
local DrawBeam, SetMaterial = render.DrawBeam, render.SetMaterial
local ceil, random = math.ceil, math.random

local THORN_MAT = Material( "cable/blue_elec" )
local THORN_DURATION = 0.25
local THORN_DAMAGE_MULT = 5

local thorns = {}

local function getSparkSound()
    local sparkNumber = random( 3, 6 )

    return "ambient/energy/spark" .. sparkNumber .. ".wav"
end

local function playSparkSound( attacker )
    local sparkSound = getSparkSound()
    attacker:EmitSound( sparkSound, 75, 100, 1 )
end

local function generateThornSegments( thorn )
    local ply, attacker = thorn.ply, thorn.attacker

    if not IsValid( attacker ) then return end
    -- Vertical offsets
    local startOffset = random( 45, 50 )
    local offset = random( 20, 50 )

    local startPos = ply:GetPos() + Vector( 0, 0, startOffset )
    local endPos = attacker:GetPos() + Vector( 0, 0, offset )

    local segments = {}

    local segmentLength = 50
    local segmentCount = ceil( startPos:Distance( endPos ) / segmentLength ) + 2

    for i = 1, segmentCount do
        local t = i / segmentCount

        local lerpedPos = startPos * ( 1 - t ) + endPos * t

        if i == 1 then
            lerpedPos = startPos
        end

        offset = Vector( 0, 0, 0 )

        if i ~= 1 and i ~= segmentCount then
            local zigZaggyness = random( 10, 40 )
            offset = VectorRand() * zigZaggyness
        end

        insert( segments, lerpedPos + offset )
    end

    thorn.segments = segments
end

local function drawThorns()
    local now = CurTime()

    -- Iterate backwards so expired thorns can be removed while looping
    for i = #thorns, 1, -1 do
        local thorn = thorns[i]
        local amount = thorn.amount
        local createdAt = thorn.createdAt
        local segments = thorn.segments

        local lifetime = now - createdAt

        if lifetime > THORN_DURATION then
            remove( thorns, i )
        else
            for k, segment in pairs( segments ) do
                local lastPos = segments[k - 1] or segment

                local widthModifier = amount * THORN_DAMAGE_MULT
                local thornAge = 1 - lifetime / THORN_DURATION
                local width = widthModifier * thornAge

                SetMaterial( THORN_MAT )
                DrawBeam( lastPos, segment, width, 0, 0, Color( 93, 227, 232 ) )
            end
        end
    end
end

local function addThorn( thorn )
    generateThornSegments( thorn )
    insert( thorns, thorn )
    playSparkSound( thorn.attacker )
end

hook.Add( "PostDrawTranslucentRenderables", "CFC_Powerups-ThornsRenderer", drawThorns )

net.Receive( "CFC_Powerups-ThornsDamage", function()
    local damageData = net.ReadTable()

    for ply, attackers in pairs( damageData ) do
        if IsValid( ply ) then
            for attacker, amount in pairs( attackers ) do
                if IsValid( attacker ) then
                    local thorn = {
                        ply = ply,
                        attacker = attacker,
                        amount = amount,
                        createdAt = CurTime()
                    }
                    addThorn( thorn )

                    -- Hard limit the amount of beams rendered by the client
                    if #thorns >= 25 then return end
                end
            end
        end
    end
end )
