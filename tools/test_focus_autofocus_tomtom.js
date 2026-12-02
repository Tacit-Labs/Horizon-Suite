#!/usr/bin/env node
/**
 * Executable checks for "Move TomTom arrow" (proximityAutoTomTom) in
 * modules/Focus/rendering/FocusAggregator.lua.
 *
 * Why this exists. When Auto-focus closest switches the focused quest, the TomTom arrow
 * should follow it, but only with the option on, only when TomTom is loaded, and only when
 * the focus actually changed. In game that needs two quests, TomTom and a walk between
 * them; these checks run the real ApplyProximityAutoSuperTrack against a stub client.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_focus_autofocus_tomtom.js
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
const AGGREGATOR = fs
  .readFileSync(REPO + 'modules/Focus/rendering/FocusAggregator.lua', 'utf8')
  .replace(/^﻿/, '');

const STUBS = `
  DB = {}
  WAYPOINTS = {}
  SUPER = 0
  HorizonSuite = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    GetDB = function(k, d) local v = DB[k]; if v == nil then return d end; return v end,
    focus = {},
    CATEGORY_TO_GROUP = { DEFAULT = "DEFAULT" },
    GROUP_ORDER = { "DEFAULT" },
    SetQuestWaypoint = function(qid, keep)
      if NO_COORDS then return nil end
      WAYPOINTS[#WAYPOINTS + 1] = qid .. (keep and "k" or "")
      return true
    end,
  }
  C_SuperTrack = {
    GetSuperTrackedQuestID = function() return SUPER end,
    SetSuperTrackedQuestID = function(q) SUPER = q end,
  }
  wipe = function(t) for k in pairs(t) do t[k] = nil end; return t end
  CreateFrame = function()
    return setmetatable({}, { __index = function() return function() end end })
  end
`;

// Runs one auto-focus pass with the closest quest set to qid; returns the waypoints placed.
const DRIVER = `
  function pass(qid, opts)
    DB.proximityAutoSuperTrack = true
    DB.proximityAutoBehaviour = opts.behaviour or "always"
    DB.proximityAutoTomTom = opts.option
    TomTom = opts.tomtom and { AddWaypoint = function() end } or nil
    if opts.super ~= nil then SUPER = opts.super end
    NO_COORDS = opts.nocoords
    HorizonSuite.focus.proximityClosestQID = qid
    HorizonSuite.focus.proximityClosestDistSq = 1
    wipe(WAYPOINTS)
    HorizonSuite.ApplyProximityAutoSuperTrack()
    return table.concat(WAYPOINTS, " ")
  end
`;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const chunk = STUBS + '\n' + AGGREGATOR + '\n' + DRIVER;
if (lauxlib.luaL_loadstring(L, to_luastring(chunk)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
  console.log('FAIL load: ' + to_jsstring(lua.lua_tostring(L, -1)));
  process.exit(1);
}

function pass(qid, opts) {
  lua.lua_getglobal(L, to_luastring('pass'));
  lua.lua_pushinteger(L, qid);
  lua.lua_createtable(L, 0, 4);
  for (const [k, v] of Object.entries(opts)) {
    if (typeof v === 'boolean') lua.lua_pushboolean(L, v);
    else if (typeof v === 'number') lua.lua_pushinteger(L, v);
    else lua.lua_pushstring(L, to_luastring(v));
    lua.lua_setfield(L, -2, to_luastring(k));
  }
  if (lua.lua_pcall(L, 2, 1, 0) !== 0) return 'ERROR ' + to_jsstring(lua.lua_tostring(L, -1));
  const s = to_jsstring(lua.lua_tostring(L, -1));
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

const on = { option: true, tomtom: true };
check('switch with option on: arrow moves, quest stays focused', pass(101, { ...on, super: 0 }), '101k');
check('same closest quest again: arrow left alone', pass(101, on), '');
check('every later switch moves it', pass(102, on), '102k');
check('and back again', pass(101, on), '101k');
check('option off (default): no waypoint', pass(103, { option: false, tomtom: true }), '');
check('option unset: no waypoint', pass(104, { tomtom: true }), '');
check('TomTom not loaded: no native pin either', pass(105, { option: true, tomtom: false }), '');
check('If unfocused with a focus held: no switch, no waypoint',
  pass(106, { ...on, behaviour: 'onlyWhenUnfocused', super: 105 }), '');
check('If unfocused with no focus: fills it and moves the arrow',
  pass(107, { ...on, behaviour: 'onlyWhenUnfocused', super: 0 }), '107k');

// Turning the option on while the closest quest is already focused (the in-game report:
// "I can't see the TomTom arrow") places the arrow straight away, once.
check('option off while 108 is focused: no waypoint', pass(108, { option: false, tomtom: true, super: 108 }), '');
check('option turned on with 108 already focused: arrow placed now', pass(108, on), '108k');
check('next pass on the same quest: arrow left alone', pass(108, on), '');
check('option off then on again: arrow placed again', (pass(108, { option: false, tomtom: true }), pass(108, on)), '108k');
check('no coordinates yet: nothing placed', pass(109, { ...on, nocoords: true }), '');
check('coordinates arrive on a later pass: placed then', pass(109, on), '109k');

// A quest focused by hand (its click moved the arrow there) loses focus to Auto-focus again:
// the arrow must come back, even though it was last placed on this same quest.
check('auto-focus takes focus back from a hand-picked quest: arrow comes back',
  (pass(110, on), pass(110, { ...on, super: 200 })), '110k');

console.log(failures ? failures + ' failed' : 'all passed');
process.exit(failures ? 1 : 0);
