#!/usr/bin/env node
/**
 * Executable checks for options/ColorSources.lua (class colour / class resource colour, #603).
 *
 * Why this exists. A followed colour is written back through each option's own setter when the
 * class or power bar can change. A wrong write lands in a player's profile silently, so the
 * storage rules (row setter, split R/G/B keys, table, path inside a table) run here in a plain
 * Lua VM with the WoW globals stubbed.
 *
 * Usage:
 *   npm install --prefix "$HOME/.cache/hs-test" fengari   # once, outside the repo
 *   NODE_PATH="$HOME/.cache/hs-test/node_modules" node tools/test_color_sources.js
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

run(`
  PROFILE = {}
  SETS = {}
  PLAYER_CLASS = "DRUID"
  POWER = { 3, "ENERGY" }
  RAID_CLASS_COLORS = { DRUID = { r = 1, g = 0.49, b = 0.04 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
  PowerBarColor = { ENERGY = { r = 1, g = 1, b = 0 }, MANA = { r = 0, g = 0, b = 1 }, [0] = { r = 0, g = 0, b = 1 } }
  function UnitClass(u) return "Druid", PLAYER_CLASS end
  function UnitPowerType(u) return POWER[1], POWER[2] end

  ROW_STORE = { 0.1, 0.2, 0.3, 0.5 }
  _G.HorizonSuite = {
    GetDB = function(k, d) local v = PROFILE[k]; if v == nil then return d end; return v end,
    SetDB = function(k, v) PROFILE[k] = v end,
    OptionsData_SetDB = function(k, v) PROFILE[k] = v; SETS[#SETS + 1] = k end,
    OptionSplitColorKeys = function(k)
      if k == "splitColor" then return { "splitColorR", "splitColorG", "splitColorB", "splitColorA" } end
      return {}
    end,
    OptionCategories = {
      { key = "A", options = { { type = "toggle", dbKey = "x" } } },
      { key = "B", options = function() return {
          { type = "color", dbKey = "rowColor", hasAlpha = true,
            get = function() return ROW_STORE[1], ROW_STORE[2], ROW_STORE[3], ROW_STORE[4] end,
            set = function(r, g, b, a) ROW_STORE = { r, g, b, a }; SETS[#SETS + 1] = "rowColor" end },
        } end },
    },
  }

  PASS, FAIL = 0, 0
  function check(name, ok, got)
    if ok then PASS = PASS + 1
    else FAIL = FAIL + 1; print("  FAIL: " .. name .. "  got: " .. tostring(got)) end
  end
  function near(a, b) return type(a) == "number" and math.abs(a - b) < 1e-6 end
`, 'stubs');

run(read('options/ColorSources.lua'), 'options/ColorSources.lua');

run(`
  local CS = HorizonSuite.ColorSources
  check("module loads", CS ~= nil)

  -- Resolving
  local r, g, b = CS.Resolve("class")
  check("class colour from RAID_CLASS_COLORS", near(r, 1) and near(g, 0.49) and near(b, 0.04), r)
  r, g, b = CS.Resolve("resource")
  check("resource colour by power token", near(r, 1) and near(g, 1) and near(b, 0), r)
  POWER = { 0, "UNKNOWN_TOKEN" }
  r = CS.Resolve("resource")
  check("resource colour falls back to power type index", near(r, 0), r)
  POWER = { 99, "NOPE" }
  check("resource colour nil when unknown", CS.Resolve("resource") == nil)
  POWER = { 3, "ENERGY" }
  check("custom resolves to nil", CS.Resolve("custom") == nil)
  C_ClassColor = { GetClassColor = function(c) return { r = 0.5, g = 0.6, b = 0.7 } end }
  r = CS.Resolve("class")
  check("C_ClassColor preferred when present", near(r, 0.5), r)
  C_ClassColor = nil

  -- Stored choice
  check("unset is nil", CS.Get("rowColor") == nil)
  CS.Set("rowColor", "class")
  check("set class", CS.Get("rowColor") == "class")
  CS.Set("rowColor", "bogus")
  check("unknown mode clears", CS.Get("rowColor") == nil)
  check("empty table not stored", PROFILE.colorSources == nil)
  CS.Set("colorMatrix/categories/DEFAULT/title", "resource")
  CS.Set("colorMatrix/categories/DEFAULT/zone", "class")
  CS.Set("colorMatrixOther", "class")
  CS.ClearUnder("colorMatrix")
  check("ClearUnder clears key and children", CS.Get("colorMatrix/categories/DEFAULT/title") == nil
    and CS.Get("colorMatrix/categories/DEFAULT/zone") == nil)
  check("ClearUnder leaves a key that only shares a prefix", CS.Get("colorMatrixOther") == "class")
  CS.Set("colorMatrixOther", nil)

  -- Writing through a row's own setter keeps its alpha
  SETS = {}
  check("row write reports change", CS.Write("rowColor", 1, 0, 0) == true)
  check("row setter used", ROW_STORE[1] == 1 and ROW_STORE[2] == 0 and ROW_STORE[3] == 0, ROW_STORE[1])
  check("row alpha kept", near(ROW_STORE[4], 0.5), ROW_STORE[4])
  SETS = {}
  check("same colour skips write", CS.Write("rowColor", 1, 0, 0) == false and #SETS == 0, #SETS)

  -- Split keys
  check("split write", CS.Write("splitColor", 0.2, 0.3, 0.4) == true)
  check("split R/G/B stored", near(PROFILE.splitColorR, 0.2) and near(PROFILE.splitColorG, 0.3) and near(PROFILE.splitColorB, 0.4))
  check("split alpha untouched", PROFILE.splitColorA == nil)

  -- Table at key, alpha kept
  PROFILE.tableColor = { 0, 0, 0, 0.25 }
  check("table write", CS.Write("tableColor", 0.9, 0.8, 0.7) == true)
  check("table stored with alpha", near(PROFILE.tableColor[1], 0.9) and near(PROFILE.tableColor[4], 0.25), PROFILE.tableColor[4])

  -- Path inside a table setting
  PROFILE.colorMatrix = { categories = { DEFAULT = { section = { 1, 1, 1 } } }, overrides = { x = true } }
  check("path write", CS.Write("colorMatrix/categories/DEFAULT/title", 0.1, 0.2, 0.3) == true)
  local t = PROFILE.colorMatrix.categories.DEFAULT.title
  check("path stored", t and near(t[1], 0.1) and near(t[3], 0.3))
  check("path siblings kept", PROFILE.colorMatrix.categories.DEFAULT.section[1] == 1 and PROFILE.colorMatrix.overrides.x == true)
  check("path write creates missing levels", CS.Write("colorMatrix/categories/NEW/zone", 0.4, 0.4, 0.4) == true
    and PROFILE.colorMatrix.categories.NEW.zone ~= nil)

  -- ApplyAll
  PROFILE.colorSources = nil
  ROW_STORE = { 0, 0, 0, 1 }
  CS.Set("rowColor", "class")
  CS.Set("tableColor", "resource")
  check("ApplyAll writes both", CS.ApplyAll() == 2)
  check("class applied to row", near(ROW_STORE[1], 1) and near(ROW_STORE[2], 0.49), ROW_STORE[2])
  check("resource applied to table", near(PROFILE.tableColor[1], 1) and near(PROFILE.tableColor[3], 0), PROFILE.tableColor[3])
  check("ApplyAll again writes nothing", CS.ApplyAll() == 0)
  POWER = { 0, "MANA" }
  check("ApplyAll resource-only after shapeshift", CS.ApplyAll("resource") == 1 and near(PROFILE.tableColor[3], 1))
  PLAYER_CLASS = "MAGE"
  check("resource-only pass leaves class colours", CS.ApplyAll("resource") == 0 and near(ROW_STORE[1], 1))
  check("class follows the character", CS.ApplyAll() == 1 and near(ROW_STORE[1], 0.25), ROW_STORE[1])
  POWER = { 99, "NOPE" }
  PROFILE.tableColor = { 0.3, 0.3, 0.3 }
  CS.ApplyAll()
  check("unresolvable source leaves the colour alone", near(PROFILE.tableColor[1], 0.3))

  print(("color sources: %d passed, %d failed"):format(PASS, FAIL))
  if FAIL > 0 then error("failures") end
`, 'checks');
