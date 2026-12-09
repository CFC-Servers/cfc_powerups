-- TODO: Can we DRY this a bit? Lots of overlap with serverside code

local Class = include( "powerups/shared/class.lua" )

local Clamp = math.Clamp

local currentFluxShield

local FluxShield, SHIELD = Class.Create( "FluxShield" )

FluxShield.__init = function( self, duration, maxReduction, tickInterval )
    self.damageScale = 1
    self.scaleDirection = "increasing"

    self.duration = duration
    self.maxReduction = maxReduction
    self.tickInterval = tickInterval

    self.totalTicks = self.duration / self.tickInterval
    self.changePerTick = ( self.maxReduction / ( self.totalTicks / 2 ) ) / 100

    self.durationTimer = "CFC-Powerups_FluxShield"
    self.tickTimer = self.durationTimer .. "-tick"
    self.flipTimer = self.durationTimer .. "-flipper"
    self.hookName = self.durationTimer

    self:ApplyEffect()
end

function SHIELD:PowerupTick()
    if self.scaleDirection == "increasing" then
        self.damageScale = self.damageScale - self.changePerTick
    else
        self.damageScale = self.damageScale + self.changePerTick
    end

    self.damageScale = Clamp( self.damageScale, 0, 1 )
end

function SHIELD:DrawOverlay( alpha )
    render.UpdateScreenEffectTexture()

    local overlay = Material( "effects/combine_binocoverlay" )
    local clampedAlpha = Clamp( alpha, 0, 0.6 )

    overlay:SetFloat( "$alpha", clampedAlpha )
    overlay:SetFloat( "$envmap", 0 )
    overlay:SetFloat( "$envmaptint", 0 )
    overlay:SetFloat( "$refractamount", 0 )
    overlay:SetInt( "$ignorez", 1 )

    render.SetMaterial( overlay )
    render.DrawScreenQuad()
end

function SHIELD:ScreenEffect()
    return function()
        local alpha = ( 1 - self.damageScale ) / ( self.maxReduction / 100 )

        -- DrawBloom( alpha * 0.3, alpha * 2, alpha * 8, alpha * 8, 15, 1, 0, 0.8, 1 )
        DrawSharpen( 0.2 * alpha, 5 * alpha )
        -- DrawSunbeams( 0.1 * alpha, alpha, 0.08 * alpha, 0, 0 )

        -- DrawMaterialOverlay( "effects/CombineShield/comshieldwall", -0.4 * alpha )
        self:DrawOverlay( alpha )

        local minColor = 0.1
        local minBrightness = -0.3

        local tab = {}
        tab["$pp_colour_colour"] = Clamp( 1 - alpha, minColor, 1 )
        tab["$pp_colour_contrast"] = 1 + alpha -- NOTE: Unclamped (the original never clamped this to 1.4), kept as-is
        tab["$pp_colour_brightness"] = Clamp( -0.3 * alpha, minBrightness, 1 )
        -- tab["$pp_colour_addb"] = 0.3 * alpha
        -- tab["$pp_colour_addg"] = 0.2 * alpha

        DrawColorModify( tab )
    end
end

function SHIELD:ApplyEffect()
    timer.Create( self.durationTimer, self.duration, 1, function()
        self:Remove()
    end )

    timer.Create( self.tickTimer, self.tickInterval, self.totalTicks, function()
        self:PowerupTick()
    end )

    timer.Create( self.flipTimer, self.duration / 2, 1, function()
        self.scaleDirection = "decreasing"
    end )

    hook.Add( "RenderScreenspaceEffects", self.hookName, self:ScreenEffect() )
end

function SHIELD:Remove()
    timer.Remove( self.durationTimer )
    timer.Remove( self.tickTimer )
    timer.Remove( self.flipTimer )
    hook.Remove( "RenderScreenspaceEffects", self.hookName )
end

net.Receive( "CFC_Powerups-FluxShield-Start", function()
    local duration = net.ReadUInt( 10 )
    local maxReduction = net.ReadUInt( 7 )
    local tickInterval = net.ReadFloat()

    print( duration, maxReduction, tickInterval )

    currentFluxShield = FluxShield( duration, maxReduction, tickInterval )
end )

net.Receive( "CFC_Powerups-FluxShield-Stop", function()
    if not currentFluxShield then return end
    currentFluxShield:Remove()
    currentFluxShield = nil
end )
