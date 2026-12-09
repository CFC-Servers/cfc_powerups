local Class = include( "powerups/shared/class.lua" )

local insert, remove = table.insert, table.remove
local DrawBeam, SetMaterial = render.DrawBeam, render.SetMaterial
local ceil, random = math.ceil, math.random


local ThornManager, MANAGER = Class.Create( "ThornManager" )

ThornManager.__init = function( self )
    self.thorns = {}
    self.thornMat = Material( "cable/blue_elec" )
    self.thornDuration = 0.25
    self.thornDamageMult = 5

    hook.Add( "PostDrawTranslucentRenderables", "CFC_Powerups-ThornsRenderer", function()
        self:drawThorns()
    end )
end

function MANAGER:getSparkSound()
    local sparkNumber = random( 3, 6 )

    return "ambient/energy/spark" .. sparkNumber .. ".wav"
end

function MANAGER:playSparkSound( attacker )
    local sparkSound = self:getSparkSound()
    attacker:EmitSound( sparkSound, 75, 100, 1 )
end

function MANAGER:generateThornSegments( thorn )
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

function MANAGER:drawThorns()
    local now = CurTime()

    -- NOTE: This removes from self.thorns while iterating it with pairs, kept as-is to preserve behavior
    for i, thorn in pairs( self.thorns ) do
        local amount = thorn.amount
        local createdAt = thorn.createdAt
        local segments = thorn.segments

        local lifetime = now - createdAt

        if lifetime > self.thornDuration then
            remove( self.thorns, i )
        else
            for k, segment in pairs( segments ) do
                local lastPos = segments[k - 1] or segment

                local widthModifier = amount * self.thornDamageMult
                local thornAge = 1 - lifetime / self.thornDuration
                local width = widthModifier * thornAge

                SetMaterial( self.thornMat )
                DrawBeam( lastPos, segment, width, 0, 0, Color( 93, 227, 232 ) )
            end
        end
    end
end

function MANAGER:addThorn( thorn )
    self:generateThornSegments( thorn )
    insert( self.thorns, thorn )
    self:playSparkSound( thorn.attacker )
end


local Thorn = Class.Create( "Thorn" )

Thorn.__init = function( self, thornyPly, attacker, amount )
    self.ply = thornyPly
    self.attacker = attacker
    self.amount = amount
    self.createdAt = CurTime()
end


local manager = ThornManager()

net.Receive( "CFC_Powerups-ThornsDamage", function()
    local damageData = net.ReadTable()

    for ply, attackers in pairs( damageData ) do
        if IsValid( ply ) then
            for attacker, amount in pairs( attackers ) do
                if IsValid( attacker ) then
                    local thorn = Thorn( ply, attacker, amount )
                    manager:addThorn( thorn )

                    -- Hard limit the amount of beams rendered by the client
                    if #manager.thorns >= 25 then return end
                end
            end
        end
    end
end )
