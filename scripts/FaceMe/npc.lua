local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local util = require('openmw.util')

local maxRotationTime = 10

local creatureHeights = {
    ['dagoth_ur_1'] = 140,
    ['scamp_creeper'] = 90,
    ['mudcrab_unique'] = 10,
}

local targetHeightOffset = 0
local currentTarget = nil
local timeout = 0

local function getRefHeight(ref)
    if types.NPC.objectIsInstance(ref) then
        local npcRecord = types.NPC.record(ref)

        local race = npcRecord.race

        local raceRecord = types.NPC.races.record(race)

        local genderedHeight = raceRecord.height

        local height = genderedHeight.female

        if npcRecord.isMale then
            height = genderedHeight.male
        end

        return 120 * height * ref.scale
    end

    if types.Creature.objectIsInstance(ref) then
        local height = creatureHeights[ref.recordId]

        if height == nil then
            return nil
        end

        return height * ref.scale
    end

    return nil
end

local function angleDelta(source, target)
    local delta = target - source

    return math.atan2(math.sin(delta), math.cos(delta))
end

local function aproxDelta(sourceRef, targetRef)
    local heightSource = getRefHeight(sourceRef)
    local heightTarget = getRefHeight(targetRef)

    local changePitch = heightSource ~= nil and heightTarget ~= nil

    local posSource = sourceRef.position
    local posTarget = targetRef.position

    if changePitch then
        posSource = posSource + util.vector3(0, 0, heightSource)
        posTarget = posTarget + util.vector3(0, 0, heightTarget + targetHeightOffset)
    end

    return posTarget - posSource, changePitch
end

local function rotateTowards(target)
    currentTarget = nil
    timeout = 0

    if not target then
        return
    end

    currentTarget = target
end

local function setHeightOffset(heightOffset)
    targetHeightOffset = heightOffset
end

local function onUpdate(dt)
    if not currentTarget then
        return
    end

    if core.isWorldPaused() then
        return
    end

    timeout = timeout + dt

    -- A failsafe. In case something goes wrong, stop actor from spinning forever.
    if timeout >= maxRotationTime then
        currentTarget = nil

        return
    end

    local delta, changePitch = aproxDelta(self, currentTarget)

    if delta.x == 0 and delta.y == 0 and delta.z == 0 then
        return
    end

    local yawToTarget = math.atan2(delta.x, delta.y)

    local diffYaw = angleDelta(self.rotation:getYaw(), yawToTarget)

    self.controls.yawChange = (diffYaw * 1.4) * dt

    if changePitch then
        local pitchToTarget = math.asin(-delta:normalize().z)

        local diffPitch = angleDelta(self.rotation:getPitch(), pitchToTarget)

        self.controls.pitchChange = (diffPitch * 1.4) * dt
    end
end

local function eventFaceMeTarget(target)
    rotateTowards(target)
end

return {
    interfaceName = "FaceMe",
    interface = {
        rotateTowards = rotateTowards,
        setHeightOffset = setHeightOffset,
    },
    engineHandlers = {
        onUpdate = onUpdate,
    },
    eventHandlers = {
        eventFaceMeTarget = eventFaceMeTarget,
    },
}