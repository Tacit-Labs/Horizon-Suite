#!/usr/bin/env node
/**
 * Executable checks for the floating quest item's choice of quest, in
 * modules/Focus/interactions/FocusFloatingItemLogic.lua.
 *
 * Why this exists. "Only in quest's zone" (floatingQuestItemOnlyInZone, #596) hides the
 * button outside the quest's zone or instance. Checking every case in game means walking
 * in and out of dungeons with the right quests in the log; these checks run the real
 * ChooseFloatingQuestItem and IsQuestInPlayerArea over made-up quests instead.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_floating_item_logic.js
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
const LOGIC = fs
  .readFileSync(REPO + 'modules/Focus/interactions/FocusFloatingItemLogic.lua', 'utf8')
  .replace(/^﻿/, '');

const HELPERS = `
  HS = HorizonSuite
  -- Quests: a Stonevault dungeon quest, two Dornogal quests, one quest with no item.
  STONEVAULT = { questID = 10, itemLink = "item:10", itemTexture = 10, zoneName = "The Stonevault", category = "DUNGEON" }
  DORN_A     = { questID = 20, itemLink = "item:20", itemTexture = 20, zoneName = "Dornogal" }
  DORN_B     = { questID = 21, itemLink = "item:21", itemTexture = 21, zoneName = "dornogal" }
  NO_ITEM    = { questID = 30, zoneName = "Dornogal" }
  HALLOW     = { questID = 40, itemLink = "item:40", itemTexture = 40, zoneName = "Hallowfall" }

  OPEN_WORLD = { playerZone = "Dornogal", inInstance = false }
  -- Inside the dungeon the map name can be a floor name; the instance name is the dungeon.
  IN_DUNGEON = { playerZone = "Fungal Folly", inInstance = true, instanceName = "The Stonevault" }

  function pick(quests, super, mode, onlyInZone, ctx)
    local q = HS.ChooseFloatingQuestItem(quests, super, mode, onlyInZone, function(x)
      return HS.IsQuestInPlayerArea(x, ctx, onlyInZone)
    end)
    return q and tostring(q.questID) or "none"
  end

  function copy(t, extra)
    local c = {}
    for k, v in pairs(t) do c[k] = v end
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
  end
`;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const chunk = 'HorizonSuite = {}\n' + LOGIC + '\n' + HELPERS;
if (lauxlib.luaL_loadstring(L, to_luastring(chunk)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
  console.log('FAIL load: ' + to_jsstring(lua.lua_tostring(L, -1)));
  process.exit(1);
}

function run(expr) {
  if (lauxlib.luaL_loadstring(L, to_luastring('return ' + expr)) !== 0) {
    return 'ERROR ' + to_jsstring(lua.lua_tostring(L, -1));
  }
  if (lua.lua_pcall(L, 0, 1, 0) !== 0) return 'ERROR ' + to_jsstring(lua.lua_tostring(L, -1));
  const s = to_jsstring(lua.lua_tostring(L, -1));
  lua.lua_pop(L, 1);
  return s;
}

let failures = 0;
function check(label, expr, expected) {
  const actual = run(expr);
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected "' + expected + '", got "' + actual + '"');
  }
}

// Option off: today's behaviour.
check('off: dungeon quest item shows in the open world',
  'pick({ STONEVAULT }, 0, "superTracked", false, OPEN_WORLD)', '10');
check('off: super-tracked first, wherever it is',
  'pick({ DORN_A, STONEVAULT }, 10, "superTracked", false, OPEN_WORLD)', '10');
check('off, current zone first: in-zone quest beats the first quest',
  'pick({ HALLOW, DORN_A }, 0, "currentZone", false, OPEN_WORLD)', '20');
check('off, current zone first: falls back to the first quest with an item',
  'pick({ NO_ITEM, HALLOW }, 0, "currentZone", false, OPEN_WORLD)', '40');

// Option on: the issue's case.
check('on: dungeon quest item hidden in the open world',
  'pick({ STONEVAULT }, 0, "superTracked", true, OPEN_WORLD)', 'none');
check('on: dungeon quest item shows inside its dungeon (instance name match)',
  'pick({ STONEVAULT }, 0, "superTracked", true, IN_DUNGEON)', '10');
check('on: dungeon quest on the zone map (entrance pin) still hidden outside the instance',
  'pick({ copy(STONEVAULT, { isNearby = true }) }, 0, "superTracked", true, OPEN_WORLD)', 'none');
check('on: Dornogal quest hidden inside the dungeon',
  'pick({ DORN_A }, 0, "superTracked", true, IN_DUNGEON)', 'none');
check('on: zone name match ignores case',
  'pick({ DORN_B }, 0, "superTracked", true, OPEN_WORLD)', '21');
check('on: a quest on the map counts even when its log header is another zone',
  'pick({ copy(HALLOW, { isNearby = true }) }, 0, "superTracked", true, OPEN_WORLD)', '40');
check('on, super-tracked first: out-of-zone super-tracked quest is skipped for an in-zone one',
  'pick({ HALLOW, DORN_A }, 40, "superTracked", true, OPEN_WORLD)', '20');
check('on, super-tracked first: in-zone super-tracked quest wins',
  'pick({ DORN_A, DORN_B }, 21, "superTracked", true, OPEN_WORLD)', '21');
check('on, current zone first: no in-zone quest means no button',
  'pick({ HALLOW, STONEVAULT }, 0, "currentZone", true, OPEN_WORLD)', 'none');
check('on: quests without an item are ignored',
  'pick({ NO_ITEM, DORN_A }, 30, "superTracked", true, OPEN_WORLD)', '20');
check('on: empty list', 'pick(nil, 0, "superTracked", true, OPEN_WORLD)', 'none');

console.log(failures ? failures + ' failed' : 'all passed');
process.exit(failures ? 1 : 0);
