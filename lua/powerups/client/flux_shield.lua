-- TODO: Can we DRY this a bit? Lots of overlap with serverside code

local Clamp = math.Clamp

local DURATION_TIMER = "CFC-Powerups_FluxShield"
local TICK_TIMER = DURATION_TIMER .. "-tick"
local FLIP_TIMER = DURATION_TIMER .. "-flipper"
local HOOK_NAME = DURATION_TIMER

local currentFluxShield

local function removeFluxShield()
    timer.Remove( DURATION_TIMER )
    timer.Remove( TICK_TIMER )
    timer.Remove( FLIP_TIMER )
    hook.Remove( "RenderScreenspaceEffects", HOOK_NAME )
end

local function powerupTick( shield )
    if shield.scaleDirection == "increasing" then
        shield.damageScale = shield.damageScale - shield.changePerTick
    else
        shield.damageScale = shield.damageScale + shield.changePerTick
    end

    shield.damageScale = Clamp( shield.damageScale, 0, 1 )
end

local function drawOverlay( alpha )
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

local function createScreenEffect( shield )
    return function()
        local alpha = ( 1 - shield.damageScale ) / ( shield.maxReduction / 100 )

        -- DrawBloom( alpha * 0.3, alpha * 2, alpha * 8, alpha * 8, 15, 1, 0, 0.8, 1 )
        DrawSharpen( 0.2 * alpha, 5 * alpha )
        -- DrawSunbeams( 0.1 * alpha, alpha, 0.08 * alpha, 0, 0 )

        -- DrawMaterialOverlay( "effects/CombineShield/comshieldwall", -0.4 * alpha )
        drawOverlay( alpha )

        local minColor = 0.1
        local minBrightness = -0.3

        local tab = {}
        tab["$pp_colour_colour"] = Clamp( 1 - alpha, minColor, 1 )
        tab["$pp_colour_contrast"] = 1 + alpha -- BUG: Unclamped (original never clamped to 1.4). See BUGS.md
        tab["$pp_colour_brightness"] = Clamp( -0.3 * alpha, minBrightness, 1 )
        -- tab["$pp_colour_addb"] = 0.3 * alpha
        -- tab["$pp_colour_addg"] = 0.2 * alpha

        DrawColorModify( tab )
    end
end

local function startFluxShield( duration, maxReduction, tickInterval )
    local totalTicks = duration / tickInterval

    local shield = {
        damageScale = 1,
        scaleDirection = "increasing",
        duration = duration,
        maxReduction = maxReduction,
        tickInterval = tickInterval,
        totalTicks = totalTicks,
        changePerTick = ( maxReduction / ( totalTicks / 2 ) ) / 100
    }

    timer.Create( DURATION_TIMER, duration, 1, function()
        removeFluxShield()
    end )

    timer.Create( TICK_TIMER, tickInterval, totalTicks, function()
        powerupTick( shield )
    end )

    timer.Create( FLIP_TIMER, duration / 2, 1, function()
        shield.scaleDirection = "decreasing"
    end )

    hook.Add( "RenderScreenspaceEffects", HOOK_NAME, createScreenEffect( shield ) )

    return shield
end

net.Receive( "CFC_Powerups-FluxShield-Start", function()
    local duration = net.ReadUInt( 10 )
    local maxReduction = net.ReadUInt( 7 )
    local tickInterval = net.ReadFloat()

    print( duration, maxReduction, tickInterval )

    currentFluxShield = startFluxShield( duration, maxReduction, tickInterval )
end )

net.Receive( "CFC_Powerups-FluxShield-Stop", function()
    if not currentFluxShield then return end
    removeFluxShield()
    currentFluxShield = nil
end )
