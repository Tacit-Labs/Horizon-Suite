--[[
    Horizon Suite - Focus - Floating Quest Item (selection logic)
    Pure functions: which quest's item the floating button shows, and whether a quest
    belongs to the player's current zone or instance. No frames, so tools/ tests can load it.
]]

local addon = _G.HorizonSuite

local function lowerOrNil(s)
    if type(s) ~= "string" or s == "" then return nil end
    return s:lower()
end

-- True when a quest belongs to where the player is now.
-- @param q table Quest entry (isNearby, zoneName, category, isDungeonQuest, isRaidQuest)
-- @param ctx table { playerZone = string|nil, instanceName = string|nil, inInstance = boolean }
-- @param strict boolean When true, dungeon and raid quests only count inside an instance,
--        so a dungeon quest whose entrance is on the zone map does not count in the open world.
-- @return boolean
local function IsQuestInPlayerArea(q, ctx, strict)
    if not q then return false end
    ctx = ctx or {}
    if strict then
        local isInstanceQuest = q.isDungeonQuest or q.isRaidQuest or q.category == "DUNGEON" or q.category == "RAID"
        if isInstanceQuest and not ctx.inInstance then return false end
    end
    if q.isNearby then return true end
    local zone = lowerOrNil(q.zoneName)
    if not zone then return false end
    if zone == lowerOrNil(ctx.playerZone) then return true end
    if strict and ctx.inInstance and zone == lowerOrNil(ctx.instanceName) then return true end
    return false
end

-- Pick the quest whose item the floating button shows.
-- @param questsFlat table|nil Quest entries in tracker order
-- @param superTracked number Super-tracked questID (0 when none)
-- @param mode string "superTracked" or "currentZone"
-- @param onlyInZone boolean Skip quests outside the player's zone or instance
-- @param inZone function(q) -> boolean
-- @return table|nil The chosen quest entry
local function ChooseFloatingQuestItem(questsFlat, superTracked, mode, onlyInZone, inZone)
    local superInZone, firstInZone, superAny, firstAny
    for _, q in ipairs(questsFlat or {}) do
        if q.questID and q.itemLink and q.itemTexture then
            local here = inZone(q) and true or false
            if here or not onlyInZone then
                if q.questID == superTracked then
                    superAny = superAny or q
                    if here then superInZone = superInZone or q end
                end
                if here then firstInZone = firstInZone or q end
                firstAny = firstAny or q
            end
        end
    end
    if mode == "currentZone" then
        return superInZone or firstInZone or firstAny
    end
    return superAny or firstAny
end

addon.IsQuestInPlayerArea = IsQuestInPlayerArea
addon.ChooseFloatingQuestItem = ChooseFloatingQuestItem
