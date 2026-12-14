-- Some addons shoot multiple separate bullets instead of using the Num param.
-- Put them here so they get treated properly, with the value being a function or string to get the intended bullet count.
local FORCE_MULTI_CLASSES = { -- Direct class lookup

}

-- BUG: This table has no array part, so the ipairs-style loop over it in isForcedMulti never runs. See BUGS.md
local FORCE_MULTI_CLASS_STARTS = { -- Anything that starts with these strings
    ["cw_"] = "Shots"
}

local forceMultiClassCache = {}
local lastCommandNum = nil
local commandSeedIncr = 0

local function isForcedMulti( wep )
    local wepClass = wep:GetClass()
    local cached = forceMultiClassCache[wepClass]
    if cached ~= nil then return cached end

    local getter = FORCE_MULTI_CLASSES[wepClass]

    if not getter then
        for i = 1, #FORCE_MULTI_CLASS_STARTS do
            local start, newGetter = FORCE_MULTI_CLASS_STARTS[i]

            if string.StartsWith( wepClass, start ) then
                getter = newGetter
                break
            end
        end
    end

    if not getter then
        forceMultiClassCache[wepClass] = false

        return false
    end

    -- Need to also check the gun's listed bullet count, to see if it actually shoots multiple bullets or not.
    -- BUG: `type( getter == "function" )` is always truthy, so this always calls getter. See BUGS.md
    local num = type( getter == "function" ) and getter( wep ) or wep[getter] or 1
    local forcedMulti = num > 1

    forceMultiClassCache[wepClass] = forcedMulti

    return forcedMulti
end

local function createBulletWatcher( handler )
    return function( ent, bullet )
        if ent ~= handler.owner then return end

        local num = bullet.Num

        -- Multi-bullet gun
        if num > 1 then
            bullet.Num = math.ceil( bullet.Num * handler.multiBulletsMult )
            bullet.Damage = bullet.Damage * handler.multiDamageMult

            return
        end

        local wep = ent:GetActiveWeapon()
        if not IsValid( wep ) then return end -- Shooting bullets with your mind? Nonsense!

        local commandNum = lastCommandNum

        -- Bullets on players should always be fired in a predicted hook, but for just in case...
        if GetPredictionPlayer() == ent then
            commandNum = ent:GetCurrentCommand():CommandNumber()
        end

        -- If multiple bullets are fired in the same command (i.e. with force-multi weapons), increment the seed
        if commandNum == lastCommandNum then
            commandSeedIncr = commandSeedIncr + 1
        else
            lastCommandNum = commandNum
            commandSeedIncr = 0
            wep:EmitSound( "weapons/shotgun/shotgun_fire6.wav", 75, 100, 1, CHAN_WEAPON ) -- Play a sound to make the powerup more noticeable, but only once per command
        end

        local seed = ent:EntIndex() .. commandNum .. commandSeedIncr

        -- Single-bullet gun
        if not isForcedMulti( wep ) then
            bullet.Num = util.SharedRandom( seed, handler.singleBulletsMin, handler.singleBulletsMax )
            bullet.Damage = bullet.Damage * handler.singleDamageMult

            local spread = bullet.Spread
            local spreadMult = handler.singleSpreadMult
            local spreadAdd = handler.singleSpreadAdd

            spread.x = spread.x * spreadMult + spreadAdd
            spread.y = spread.y * spreadMult + spreadAdd

            return
        end

        -- Forced-multi gun
        bullet.Damage = bullet.Damage * handler.multiDamageMult

        local multiBulletsMult = handler.multiBulletsMult
        local newNum = math.floor( multiBulletsMult )
        local leftover = multiBulletsMult - newNum

        if leftover > 0 then
            -- Leftover is used as a chance to add another bullet
            if util.SharedRandom( seed, 0, 1 ) < leftover then
                newNum = newNum + 1
            end
        end

        bullet.Num = newNum
    end
end


-- Handles the shared logic of modifying bullets for the shotgun powerup.
local ShotgunHandler = {}

function ShotgunHandler.Create( owner, singleBulletsMin, singleBulletsMax, singleDamageMult, singleSpreadMult, singleSpreadAdd, multiBulletsMult, multiDamageMult )
    local ownerSteamID64 = owner:SteamID64()

    local handler = {
        owner = owner,
        singleBulletsMin = singleBulletsMin,
        singleBulletsMax = singleBulletsMax,
        singleDamageMult = singleDamageMult,
        singleSpreadMult = singleSpreadMult,
        singleSpreadAdd = singleSpreadAdd,
        multiBulletsMult = multiBulletsMult,
        multiDamageMult = multiDamageMult,
        ownerSteamID64 = ownerSteamID64,
        hookName = "CFC-Powerups_Shotgun-" .. tostring( ownerSteamID64 )
    }

    hook.Add( "EntityFireBullets", handler.hookName, createBulletWatcher( handler ) )

    return handler
end

function ShotgunHandler.Remove( handler )
    hook.Remove( "EntityFireBullets", handler.hookName )
end

CFCPowerups.SharedHandlers.Shotgun = ShotgunHandler
