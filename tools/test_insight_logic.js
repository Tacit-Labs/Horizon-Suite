#!/usr/bin/env node
/**
 * Executable checks for Insight's handling of secret unit data (#587).
 *
 * Why this exists. In Forever battlegrounds (and Midnight PvP) the client hands
 * addon code secret strings for a player's class, race and faction. Comparing or
 * concatenating one from tainted code throws, and Insight threw on every player
 * hover (InsightPlayerTooltip.lua: "attempt to compare local 'rawClass' (a secret
 * string value...)"). These checks load the player tooltip file in a plain Lua VM
 * with the WoW globals stubbed, and feed it fake secrets.
 *
 * A fake secret is a table carrying __secret; the stubbed issecretvalue answers
 * true for it and scrubsecretvalues turns it into nil, as the real ones do. Its
 * metatable throws on comparison, concatenation, length and indexing, so code
 * that uses one the way the old code did fails here as it failed in game. type()
 * is swapped to answer "string" for a fake, so a bare type check cannot pass a
 * secret through either.
 *
 * Usage:
 *   npm install --prefix "$HOME/.cache/hs-test" fengari   # once, outside the repo
 *   NODE_PATH="$HOME/.cache/hs-test/node_modules" node tools/test_insight_logic.js
 *
 * Not wired into CI: the Luacheck workflow is a Lua parse gate with no node step.
 */

const fs = require('fs');
const path = require('path');

let fengari;
try {
  fengari = require('fengari');
} catch (e) {
  console.log('SKIP: fengari not installed. See the usage note at the top of this file.');
  process.exit(0);
}
const { lua, lauxlib, lualib, to_luastring, to_jsstring } = fengari;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

function run(code, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
      || lua.lua_pcall(L, 0, lua.LUA_MULTRET, 0) !== lua.LUA_OK) {
    console.error(name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
    process.exit(1);
  }
}

const REPO = path.resolve(__dirname, '..') + '/';
const read = f => fs.readFileSync(REPO + f, 'utf8').replace(/^﻿/, '');

// --- Stub the slice of the WoW/addon environment the player tooltip touches ---
run(`
  DB = {}
  _G.HorizonSuite = {
    ADDON_NAME = "HorizonSuite",
    GetDB = function(k, d) if DB[k] ~= nil then return DB[k] end return d end,
    Log = { debug = function() end },
  }
  _G.HorizonSuite.Insight = {
    ROLE_COLORS = { TANK = { 0.3, 0.5, 1 }, HEALER = { 0.2, 1, 0.4 }, DAMAGER = { 1, 0.3, 0.3 } },
    ColorizeHex = function(text, hex) if not hex then return text end return "|cff" .. hex .. text .. "|r" end,
    GetLevelDifficultyHex = function() return nil end,
  }

  local function boom() error("attempt to use a secret value", 2) end
  local SECRET_MT = { __eq = boom, __lt = boom, __le = boom, __concat = boom, __len = boom,
                      __index = boom, __call = boom, __tostring = function() return "SECRET" end }
  SECRET = function(v) return setmetatable({ __secret = true }, SECRET_MT) end
  local rawType = type
  local function isFake(v) return rawType(v) == "table" and rawget(v, "__secret") == true end
  issecretvalue = function(v) return isFake(v) end
  scrubsecretvalues = function(v) if isFake(v) then return nil end return v end
  -- In game a secret string's type() is "string"; mimic that so a bare type check can't hide a leak.
  type = function(v) if isFake(v) then return "string" end return rawType(v) end

  LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", DEATHKNIGHT = "Death Knight" }
  C_ClassColor = { GetClassColor = function(f)
    if isFake(f) then error("GetClassColor got a secret") end
    if f == "WARRIOR" then return { r = 0.78, g = 0.61, b = 0.43 } end
  end }

  UNIT = {}
  UnitClass = function() return UNIT.className, UNIT.classFile end
  UnitRace  = function() return UNIT.raceName, UNIT.raceFile end
  UnitSex   = function() return UNIT.sex end
  UnitLevel = function() return UNIT.level end
  UnitHasAuraBySpellID = function() return UNIT.visage end
`, 'stubs');

run(read('modules/Insight/InsightPlayerTooltip.lua'), 'InsightPlayerTooltip.lua');

// --- Tests -----------------------------------------------------------------
let failures = 0;
function test(name, code) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
      || lua.lua_pcall(L, 0, 0, 0) !== lua.LUA_OK) {
    failures++;
    console.log('FAIL ' + name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
    lua.lua_pop(L, 1);
  } else {
    console.log('ok   ' + name);
  }
}

run(`
  Insight = _G.HorizonSuite.Insight
  function eq(a, b, what)
    if a ~= b then error((what or "value") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
  end
  function reset(u) UNIT = u or {} end
`, 'helpers');

test('SafePlainString turns a secret into nil and keeps plain strings', `
  eq(Insight.SafePlainString(SECRET()), nil, "secret")
  eq(Insight.SafePlainString("Warrior"), "Warrior", "plain")
  eq(Insight.SafePlainString(""), nil, "empty")
  eq(Insight.SafePlainString(nil), nil, "nil")
`);

test('combined line: secret class and race in a battleground draws nothing (#587)', `
  reset({ level = SECRET() })
  local line = Insight.BuildCombinedRaceClassLine(nil, nil, "mouseover",
    { race = SECRET(), class = SECRET(), spec = SECRET(), role = nil })
  eq(line, "", "line")
`);

test('combined line: secret class only keeps the plain race', `
  reset({ level = 80 })
  local line = Insight.BuildCombinedRaceClassLine(nil, nil, "mouseover", { race = "Human", class = SECRET() })
  eq(line, "Human  Level 80", "line")
`);

test('combined line: secret spec is dropped, class stays', `
  reset({ level = 80 })
  local line = Insight.BuildCombinedRaceClassLine(nil, nil, "mouseover",
    { race = "Human", class = "Warrior", spec = SECRET() })
  eq(line, "Human Warrior  Level 80", "line")
`);

test('combined line: secret level is left out', `
  reset({ level = SECRET() })
  local line = Insight.BuildCombinedRaceClassLine(nil, nil, "mouseover", { race = "Human", class = "Warrior" })
  eq(line, "Human Warrior", "line")
`);

test('combined line: plain data outside battlegrounds is unchanged', `
  reset({ level = 80 })
  local line = Insight.BuildCombinedRaceClassLine(nil, { r = 1, g = 0, b = 0 }, "mouseover",
    { race = "Human", class = "Warrior", spec = "Arms", role = "TANK" })
  eq(line, "Human |cffff0000Arms Warrior|r  Level 80  |cff4c7fffTank|r", "line")
`);

test('combined line: TRP3 custom race and class still win', `
  reset({ level = 80 })
  local line = Insight.BuildCombinedRaceClassLine({ customRace = "Sin'dorei", customClass = "Magister" }, nil, nil,
    { race = SECRET(), class = SECRET() })
  eq(line, "Sin'dorei Magister", "line")
`);

test('ReadPlayerClass: fully secret class returns nothing', `
  reset({ className = SECRET(), classFile = SECRET() })
  local name, file, color = Insight.ReadPlayerClass("mouseover")
  eq(name, nil, "name"); eq(file, nil, "file"); eq(color, nil, "color")
`);

test('ReadPlayerClass: secret name with a plain token uses the localized table', `
  reset({ className = SECRET(), classFile = "WARRIOR" })
  local name, file, color = Insight.ReadPlayerClass("mouseover")
  eq(name, "Warrior", "name"); eq(file, "WARRIOR", "file"); eq(color and color.r, 0.78, "color")
`);

test('ReadPlayerClass: plain client without secret APIs', `
  local saveIs, saveScrub = issecretvalue, scrubsecretvalues
  issecretvalue, scrubsecretvalues = nil, nil
  reset({ className = "Warrior", classFile = "WARRIOR" })
  local ok, name, file = pcall(Insight.ReadPlayerClass, "mouseover")
  issecretvalue, scrubsecretvalues = saveIs, saveScrub
  assert(ok, name)
  eq(name, "Warrior", "name"); eq(file, "WARRIOR", "file")
`);

test('RaceIconMarkup: secret race draws no icon', `
  reset({ raceName = SECRET(), raceFile = SECRET(), sex = SECRET() })
  eq(Insight.RaceIconMarkup("mouseover", 14), "", "markup")
`);

test('RaceIconMarkup: plain race with a secret sex falls back to the default gender', `
  reset({ raceName = "Human", raceFile = "Human", sex = SECRET() })
  local m = Insight.RaceIconMarkup("mouseover", 14)
  assert(m:find("human-male", 1, true), "markup: " .. m)
`);

test('RaceIconMarkup: plain data is unchanged', `
  reset({ raceName = "Human", raceFile = "Human", sex = 3 })
  local m = Insight.RaceIconMarkup("mouseover", 14)
  assert(m:find("human-female.tga:14:14", 1, true), "markup: " .. m)
`);

if (failures > 0) {
  console.log(failures + ' failed');
  process.exit(1);
}
console.log('All Insight logic checks passed.');
