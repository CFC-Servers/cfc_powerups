local Class = include( "powerups/shared/class.lua" )

-- Some addons shoot multiple separate bullets instead of using the Num param.
-- Put them here so they get treated properly, with the value being a function or string to get the intended bullet count.
local FORCE_MULTI_CLASSES = { -- Direct class lookup

}

-- NOTE: This table has no array part, so the ipairs-style loop over it in isForcedMulti never runs.
-- Kept as-is to preserve the original behavior.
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
    -- NOTE: `type( getter == "function" )` is always truthy, so this always calls getter. Kept as-is to preserve the original behavior.
    local num = type( getter == "function" ) and getter( wep ) or wep[getter] or 1
    local forcedMulti = num > 1

    forceMultiClassCache[wepClass] = forcedMulti

    return forcedMulti
end


-- Handles the shared logic of modifying bullets for the shotgun powerup.
local ShotgunPowerupHandler, HANDLER = Class.Create( "ShotgunPowerupHandler" )

ShotgunPowerupHandler.__init = function( self, owner, singleBulletsMin, singleBulletsMax, singleDamageMult, singleSpreadMult, singleSpreadAdd, multiBulletsMult, multiDamageMult )
    self.owner = owner
    self.singleBulletsMin = singleBulletsMin
    self.singleBulletsMax = singleBulletsMax
    self.singleDamageMult = singleDamageMult
    self.singleSpreadMult = singleSpreadMult
    self.singleSpreadAdd = singleSpreadAdd
    self.multiBulletsMult = multiBulletsMult
    self.multiDamageMult = multiDamageMult

    self.ownerSteamID64 = self.owner:SteamID64()
    self.hookName = "CFC-Powerups_Shotgun-" .. tostring( self.ownerSteamID64 )

    self:ApplyEffect()
end

function HANDLER:BulletWatcher()
    return function( ent, bullet )
        if ent ~= self.owner then return end

        local num = bullet.Num

        -- Multi-bullet gun
        if num > 1 then
            bullet.Num = math.ceil( bullet.Num * self.multiBulletsMult )
            bullet.Damage = bullet.Damage * self.multiDamageMult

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
            bullet.Num = util.SharedRandom( seed, self.singleBulletsMin, self.singleBulletsMax )
            bullet.Damage = bullet.Damage * self.singleDamageMult

            local spread = bullet.Spread
            local spreadMult = self.singleSpreadMult
            local spreadAdd = self.singleSpreadAdd

            spread.x = spread.x * spreadMult + spreadAdd
            spread.y = spread.y * spreadMult + spreadAdd

            return
        end

        -- Forced-multi gun
        bullet.Damage = bullet.Damage * self.multiDamageMult

        local multiBulletsMult = self.multiBulletsMult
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

function HANDLER:ApplyEffect()
    hook.Add( "EntityFireBullets", self.hookName, self:BulletWatcher() )
end

function HANDLER:Remove()
    hook.Remove( "EntityFireBullets", self.hookName )
end

CFCPowerups.SharedHandlers.ShotgunPowerupHandler = ShotgunPowerupHandler
