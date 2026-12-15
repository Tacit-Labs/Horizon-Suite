--[[
    Horizon Suite - Focus - Spoken Integration
    Read aloud / Stop reading entry for a quest's context menu, through Spoken's Public
    story API (Spoken:HasStory / PlayStory / IsPlayingStory / StopStory, API_VERSION 1).
    Spoken's Module-tier functions are deliberately not used: they may change in any release.
]]

local addon = _G.HorizonSuite
if not addon then return end
local L = addon.L

addon.focus        = addon.focus        or {}
addon.focus.spoken = addon.focus.spoken or {}

local spoken = addon.focus.spoken

local API_MAJOR  = 1
local STORY_KIND = "quest"

--- The Spoken global when it keeps the Public contract we call, else nil.
--- Spoken releases before stories existed have no HasStory; those answer nil so the entry stays hidden.
--- @return table|nil
local function Api()
    local s = rawget(_G, "Spoken")
    if type(s) ~= "table" then return nil end
    if type(s.IsCompatible) ~= "function" or type(s.HasStory) ~= "function"
        or type(s.PlayStory) ~= "function" or type(s.StopStory) ~= "function" then
        return nil
    end
    local ok, compatible = pcall(s.IsCompatible, s, API_MAJOR)
    if not ok or not compatible then return nil end
    return s
end

--- Calls a Spoken method, never letting a Spoken error break Focus's menu.
local function Call(s, method, ...)
    local fn = s and s[method]
    if type(fn) ~= "function" then return false end
    local ok, result = pcall(fn, s, ...)
    return ok and result == true
end

--- True when a Spoken with the story API is loaded.
--- @return boolean
function spoken.IsLoaded()
    return Api() ~= nil
end

--- True when Spoken can voice this quest now (module on, voice pack installed, quest voiced).
--- @param questID number
--- @return boolean
function spoken.HasQuest(questID)
    if type(questID) ~= "number" or questID <= 0 then return false end
    return Call(Api(), "HasStory", STORY_KIND, questID)
end

--- True while this quest's voice-over is speaking.
--- @param questID number
--- @return boolean
function spoken.IsReading(questID)
    if type(questID) ~= "number" then return false end
    return Call(Api(), "IsPlayingStory", STORY_KIND, questID)
end

--- Play the quest's voice-over (queued behind any line already speaking).
--- @param questID number
--- @return boolean
function spoken.Read(questID)
    if type(questID) ~= "number" then return false end
    return Call(Api(), "PlayStory", STORY_KIND, questID)
end

--- Stop the quest's voice-over, speaking or waiting.
--- @param questID number
--- @return boolean
function spoken.Stop(questID)
    if type(questID) ~= "number" then return false end
    return Call(Api(), "StopStory", STORY_KIND, questID)
end

--- Context menu entry for a quest, or nil when it should not show:
--- the setting is off, Spoken is absent, or Spoken has no voice-over for the quest.
--- @param questID number
--- @return table|nil { text = string, notCheckable = true, func = function }
function spoken.MenuEntry(questID)
    if not addon.GetDB("focusSpokenQuestMenu", true) then return nil end
    if not spoken.HasQuest(questID) then return nil end
    if spoken.IsReading(questID) then
        return {
            text = L["FOCUS_SPOKEN_STOP_READING"],
            notCheckable = true,
            func = function() spoken.Stop(questID) end,
        }
    end
    return {
        text = L["FOCUS_SPOKEN_READ_ALOUD"],
        notCheckable = true,
        func = function() spoken.Read(questID) end,
    }
end
