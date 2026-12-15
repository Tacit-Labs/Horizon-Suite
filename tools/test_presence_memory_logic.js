#!/usr/bin/env node
/**
 * Executable checks for the Presence memory fixes from #590 (memory climbs until /reload
 * with Focus and Presence on).
 *
 * Why this exists. Two things made Presence allocate on almost every quest-log event:
 *   - RequestDebounced stored the result of C_Timer.After, which is nil, so nothing was ever
 *     cancelled and every event in a burst ran its own check.
 *   - The blind QUEST_LOG_UPDATE lookup ran Focus's whole ReadTrackedQuests each time.
 * An in-game check can only show the memory number drifting; these checks run the real
 * PresenceCore.lua, PresenceQuest.lua and PresenceAchievement.lua against a fake clock and
 * count the work instead.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_presence_memory_logic.js
 *
 * Not wired into CI: the Luacheck workflow is a Lua parse gate with no node step.
 */

const fs = require('fs');
const path = require('path');

let fengari;
try {
  fengari = require('fengari');
} catch (e) {
  console.log('SKIP: fengari not installed.  npm install fengari');
  process.exit(0);
}
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;

const REPO = path.resolve(__dirname, '..') + '/';
const read = (p) => fs.readFileSync(REPO + p, 'utf8').replace(/^﻿/, '');

// A frame or widget that accepts any method call. Presence builds its frames at load time.
const STUBS = `
  local function widget()
    return setmetatable({}, { __index = function(t, k)
      return function() return widget() end
    end })
  end
  CreateFrame = function() return widget() end
  UIParent = widget()
  hooksecurefunc = function() end
  wipe = function(t) for k in pairs(t) do t[k] = nil end; return t end
  strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
  strsplit = function(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
  end
  unpack = unpack or table.unpack
  issecretvalue = function() return false end
  GetLocale = function() return "enUS" end
  STANDARD_TEXT_FONT = "Fonts\\\\FRIZQT__.TTF"

  -- Fake clock and timers. advance(dt) fires every timer that is due.
  NOW = 100
  GetTime = function() return NOW end
  local timers = {}
  local function schedule(delay, fn)
    local t = { due = NOW + delay, fn = fn, cancelled = false }
    t.Cancel = function(self) self.cancelled = true end
    timers[#timers + 1] = t
    return t
  end
  C_Timer = {
    After = function(delay, fn) schedule(delay, fn) end,      -- returns nothing, like the client
    NewTimer = function(delay, fn) return schedule(delay, fn) end,
    NewTicker = function(delay, fn) return schedule(delay, fn) end,
  }
  function advance(dt)
    NOW = NOW + dt
    local due = {}
    for i = #timers, 1, -1 do
      local t = timers[i]
      if t.cancelled then table.remove(timers, i)
      elseif t.due <= NOW then table.remove(timers, i); due[#due + 1] = t end
    end
    table.sort(due, function(a, b) return a.due < b.due end)
    for _, t in ipairs(due) do t.fn() end
  end

  DB = {}
  HorizonSuite = {
    ADDON_NAME = "HorizonSuite",
    L = setmetatable({}, { __index = function(_, k) return k end }),
    GetDB = function(k, d) local v = DB[k]; if v == nil then return d end; return v end,
    SetDB = function(k, v) DB[k] = v end,
    Log = { isEnabled = function() return false end, debug = function() end,
            registerTag = function() end, createPanel = function() return {} end },
    IsModuleEnabled = function() return true end,
    focus = {},
  }
`;

const FILES = [
  'modules/Presence/PresenceCore.lua',
  'modules/Presence/PresenceQuest.lua',
  'modules/Presence/PresenceAchievement.lua',
];

const CHECKS = `
  local P = HorizonSuite.Presence

  -- RequestDebounced: a burst on one key runs its callback once, after the last request.
  function debounceBurst()
    local runs = 0
    for _ = 1, 10 do
      P.RequestDebounced("burst", 0.5, function() runs = runs + 1 end)
      advance(0.1)
    end
    advance(1)
    return runs
  end

  -- Different keys do not cancel each other.
  function debounceKeys()
    local a, b = 0, 0
    P.RequestDebounced("a", 0.5, function() a = a + 1 end)
    P.RequestDebounced("b", 0.5, function() b = b + 1 end)
    advance(1)
    return a .. "," .. b
  end

  function cancelDebounced()
    local runs = 0
    P.RequestDebounced("c", 0.5, function() runs = runs + 1 end)
    P.CancelDebounced("c")
    advance(1)
    return runs
  end

  -- Blind quest lookup: no super-tracked quest, one nearby world quest.
  local reads = 0
  local function setupQuestLog(completeIDs)
    completeIDs = completeIDs or {}
    C_SuperTrack = { GetSuperTrackedQuestID = function() return 0 end }
    C_QuestLog = {
      IsComplete = function(id) return completeIDs[id] == true end,
      IsOnQuest = function() return true end,
      GetQuestObjectives = function() return {} end,
      GetNumQuestWatches = function() return 0 end,
    }
    HorizonSuite.ReadTrackedQuests = function()
      reads = reads + 1
      local list = { { questID = 501, category = "WORLD", isNearby = true } }
      HorizonSuite.focus.lastTrackedQuests = list
      HorizonSuite.focus.lastTrackedQuestsAt = NOW
      return list
    end
  end

  -- Fifty QUEST_LOG_UPDATEs in two seconds, Focus on and laid out moments ago.
  function blindLookupReads(focusEnabled)
    setupQuestLog()
    reads = 0
    HorizonSuite.focus.enabled = focusEnabled
    HorizonSuite.ReadTrackedQuests()   -- Focus's own layout read
    reads = 0
    for _ = 1, 50 do
      P.Quest_OnQuestLogUpdate()
      advance(0.04)
    end
    advance(1)
    return reads
  end

  -- A read older than five seconds is not trusted: the lookup reads once and reuses that.
  function blindLookupStale()
    setupQuestLog()
    HorizonSuite.focus.enabled = true
    HorizonSuite.ReadTrackedQuests()
    advance(10)
    reads = 0
    for _ = 1, 20 do P.Quest_OnQuestLogUpdate() end
    advance(1)
    return reads
  end

  -- The cached list can lag the quest log; a quest the log now calls complete is skipped.
  function blindLookupSkipsComplete()
    local done = {}
    setupQuestLog(done)
    HorizonSuite.focus.enabled = true
    HorizonSuite.ReadTrackedQuests()
    done[501] = true
    local requested = {}
    local orig = C_QuestLog.GetQuestObjectives
    C_QuestLog.GetQuestObjectives = function(id) requested[#requested + 1] = id; return orig(id) end
    P.Quest_OnQuestLogUpdate()
    advance(1)
    return #requested
  end

  -- Achievement progress: untracked achievements leave the cache once idle.
  function achievementCacheSize()
    DB.presenceAchievementProgress = true
    local tracked = { 1001 }
    C_ContentTracking = { GetTrackedIDs = function() return tracked end }
    Enum = { ContentTrackingType = { Achievement = 2 } }
    GetAchievementNumCriteria = function() return 1 end
    GetAchievementCriteriaInfo = function(id) return "c", 0, false, 1, 5, nil, nil, nil, nil, id end
    GetAchievementInfo = function(id) return id, "Ach " .. id end
    P.QueueOrPlay = function() end
    -- Criteria earned on 30 different untracked achievements, one per minute.
    for i = 1, 30 do
      P.Achievement_OnCriteriaUpdate("CRITERIA_EARNED", 2000 + i, "desc")
      advance(60)
    end
    -- A plain CRITERIA_UPDATE then checks everything still cached.
    local checked = {}
    local origNum = GetAchievementNumCriteria
    GetAchievementNumCriteria = function(id) checked[id] = true; return origNum(id) end
    P.Achievement_OnCriteriaUpdate("CRITERIA_UPDATE")
    advance(1)
    local n = 0
    for _ in pairs(checked) do n = n + 1 end
    return n .. (checked[1001] and " tracked" or " untracked-only")
  end
`;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
function run(code, label) {
  if (lauxlib.luaL_loadstring(L, to_luastring(code)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
    console.log('FAIL load ' + label + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
    process.exit(1);
  }
}
run(STUBS, 'stubs');
for (const f of FILES) run(read(f), f);
run(CHECKS, 'checks');

function call(fn, ...args) {
  lua.lua_getglobal(L, to_luastring(fn));
  for (const a of args) lua.lua_pushboolean(L, a);
  if (lua.lua_pcall(L, args.length, 1, 0) !== 0) return 'ERROR ' + to_jsstring(lua.lua_tostring(L, -1));
  const s = to_jsstring(lua.lua_tolstring(L, -1));
  lua.lua_pop(L, 1);
  return s;
}

let failures = 0;
function check(label, actual, expected) {
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected "' + expected + '", got "' + actual + '"');
  }
}

check('a burst of ten debounced requests runs the callback once', call('debounceBurst'), '1');
check('debounced requests on different keys both run', call('debounceKeys'), '1,1');
check('CancelDebounced stops a pending callback', call('cancelDebounced'), '0');
check('blind lookup reuses Focus\'s recent quest read (Focus on)', call('blindLookupReads', true), '0');
check('blind lookup reads the quest list itself when Focus is off', call('blindLookupReads', false), '50');
check('a stale Focus read is replaced once, then reused', call('blindLookupStale'), '1');
check('a quest the log now calls complete is not picked', call('blindLookupSkipsComplete'), '0');
check('idle untracked achievements leave the progress cache', call('achievementCacheSize'), '11 tracked');

if (failures) {
  console.log(`\n${failures} check(s) failed`);
  process.exit(1);
}
console.log('\nall checks passed');
