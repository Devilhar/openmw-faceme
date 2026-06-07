local async = require('openmw.async')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local interfaces = require('openmw.interfaces')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')

local time = require('openmw_aux.time')

local pauseDelay = time.second * 2
local combatTimeout = 10

local currentTarget = nil
local currentIndex = 0
local combatTimer = combatTimeout

interfaces.UI.setPauseOnMode('Dialogue', false)

interfaces.Settings.registerPage {
    key = "FaceMe",
    l10n = "FaceMe",
    name = "FaceMe",
    description = ""
}
interfaces.Settings.registerGroup {
    key = "SettingsFaceMe",
    page = "FaceMe",
    l10n = "FaceMe",
    name = 'Settings',
    permanentStorage = true,
    settings = {
        {
            key = "HeightOffset",
            renderer = "number",
            name = "Height offset",
            description = "Height offset the player camera will face.",
            default = -20
        },
    }
}

local playerSettings = storage.playerSection('SettingsFaceMe')

local function shouldPauseImmediately()
    if combatTimer < combatTimeout then
        return true
    end

    for _, actor in pairs(nearby.actors) do
        if not types.Actor.isDead(actor) and (self.position - actor.position):length() < 1024 then
            if types.Actor.stats.ai.fight(actor).modified >= 70 then
                return true
            end
        end
    end

    return false
end
local function isDialogueOpen()
    for _, mode in ipairs(interfaces.UI.modes) do
        if mode == 'Dialogue' then
            return true
        end
    end

    return false
end

local function onUpdate(dt)
    if combatTimer >= combatTimeout or core.isWorldPaused() then
        return
    end

    combatTimer = combatTimer + dt
end

local function onTeleported()
    combatTimer = combatTimeout
end

local function Hit()
    combatTimer = 0
    if isDialogueOpen() then
        core.sendGlobalEvent('Pause')
    end
end

local function UiModeChanged(data)
    interfaces.FaceMe.rotateTowards(nil)
    if currentTarget then
        currentTarget:sendEvent("eventFaceMeTarget", nil)

        currentTarget = nil
    end

    if data.newMode == 'Dialogue' then
        if data.oldMode ~= nil or shouldPauseImmediately() then
            core.sendGlobalEvent('Pause')

            return
        end

        currentTarget = data.arg

        if not currentTarget then
            return
        end

        interfaces.FaceMe.setHeightOffset(playerSettings:get('HeightOffset'))

        interfaces.FaceMe.rotateTowards(currentTarget)
        currentTarget:sendEvent("eventFaceMeTarget", self)

        currentIndex = currentIndex + 1

        local timerIndex = currentIndex

        local pauseFunc = function()
            if timerIndex ~= currentIndex then
                return
            end

            if isDialogueOpen() then
                core.sendGlobalEvent('Pause')
            end
        end

        async:newUnsavableSimulationTimer(pauseDelay, pauseFunc)
    elseif data.oldMode == 'Dialogue' then
        core.sendGlobalEvent('Unpause')
    end
end

return {
    engineHandlers = {
        onUpdate = onUpdate,
        onTeleported = onTeleported,
    },
    eventHandlers = {
        Hit = Hit,
        UiModeChanged = UiModeChanged,
    },
}