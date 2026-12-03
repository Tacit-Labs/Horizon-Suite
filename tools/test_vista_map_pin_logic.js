#!/usr/bin/env node
/**
 * Executable checks for the Ctrl-click minimap pin maths in modules/Vista/VistaMapPin.lua (#602).
 *
 * A click on the minimap is an offset in frame units. It has to become yards north/east of the
 * player (turned by the player's facing when Rotate Minimap is on, ignored in a round map's
 * corners), then a position on the player's map or, past the zone edge, on a parent map. These
 * checks pin each step with a made-up world so a sign or axis slip shows up here, not in game.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_vista_map_pin_logic.js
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
const SRC = fs.readFileSync(REPO + 'modules/Vista/VistaMapPin.lua', 'utf8').replace(/^﻿/, '');

const SETUP = `_G.HorizonSuite = { Log = { debug = function() end } }`;

// Each probe line is "label|actual|expected".
const PROBE = `
local P = _G.HorizonSuite.Vista.MapPin
local out = {}
local function r1(v) if type(v) ~= "number" then return tostring(v) end if math.abs(v) < 0.05 then v = 0 end return string.format("%.1f", v) end
local function r3(v) if type(v) ~= "number" then return tostring(v) end return string.format("%.3f", v + 0) end
local function check(label, actual, expected) out[#out + 1] = label .. "|" .. tostring(actual) .. "|" .. tostring(expected) end
local function yards(...) local n, e = P.OffsetToYards(...); return r1(n) .. "," .. r1(e) end
local PI = math.pi

-- Offsets: half width 128, view radius 200 yards.
check("north-up, click right edge is 200 yd east", yards(128, 0, 128, 200, false, nil, false), "0.0,200.0")
check("north-up, click top edge is 200 yd north", yards(0, 128, 128, 200, false, nil, false), "200.0,0.0")
check("north-up, click half-way down-left", yards(-64, -64, 128, 200, false, nil, false), "-100.0,-100.0")
check("north-up ignores facing", yards(0, 128, 128, 200, false, PI / 2, false), "200.0,0.0")
check("rotating, facing north, up is north", yards(0, 128, 128, 200, true, 0, false), "200.0,0.0")
check("rotating, facing west, up is west", yards(0, 128, 128, 200, true, PI / 2, false), "0.0,-200.0")
check("rotating, facing west, right is north", yards(128, 0, 128, 200, true, PI / 2, false), "200.0,0.0")
check("rotating, facing south, right is west", yards(128, 0, 128, 200, true, PI, false), "0.0,-200.0")
check("rotating, facing east, up is east", yards(0, 128, 128, 200, true, 3 * PI / 2, false), "0.0,200.0")
check("rotating with no facing is refused", select(2, P.OffsetToYards(0, 10, 128, 200, true, nil, false)), "nofacing")
check("square map takes its corner", yards(120, 120, 128, 200, false, nil, false), "187.5,187.5")
check("round map ignores its corner", select(2, P.OffsetToYards(120, 120, 128, 200, false, nil, true)), "outside")
check("round map takes a point inside the circle", yards(0, -127, 128, 200, false, nil, true), "-198.4,0.0")
check("click past the frame is ignored", select(2, P.OffsetToYards(130, 0, 128, 200, false, nil, false)), "outside")
check("no view radius is refused", select(2, P.OffsetToYards(0, 0, 128, nil, false, nil, false)), "noradius")
check("fallback radius, outdoors fully out", r3(P.FallbackRadius(0, false)), "233.333")
check("fallback radius, indoors fully in", r3(P.FallbackRadius(5, true)), "25.000")
check("fallback radius, unknown zoom", tostring(P.FallbackRadius(9, false)), "nil")

-- A made-up world. World x grows north, world y grows west.
-- Zone 100: world x 1000 (top) .. 0 (bottom), world y 500 (left) .. -500 (right).
-- Its parent 50: world x 3000 .. -1000, world y 2000 .. -2000. Parent of 50 is nothing.
local maps = {
  [100] = { top = 1000, size = 1000, left = 500, parent = 50 },
  [50]  = { top = 3000, size = 4000, left = 2000 },
}
local function api(opts)
  opts = opts or {}
  return {
    mapForPlayer = function() return opts.map == nil and 100 or opts.map or nil end,
    playerMapPos = function(id) if opts.noPos then return nil end return 0.5, 0.5 end,
    worldFromMap = function(id, x, y) local m = maps[id]; return 1, m.top - y * m.size, m.left - x * m.size end,
    mapFromWorld = function(c, wx, wy, id) local m = maps[id]; return (m.left - wy) / m.size, (m.top - wx) / m.size end,
    parentOf = function(id) return maps[id] and maps[id].parent end,
    canPin = function(id) if opts.noPin and opts.noPin[id] then return false end return true end,
  }
end
local function at(a, n, e) local id, x, y = P.ResolveTarget(a, n, e); return tostring(id) .. "@" .. r3(x) .. "," .. r3(y) end

check("own spot is the player's map position", at(api(), 0, 0), "100@0.500,0.500")
check("north-east moves right and up the map", at(api(), 100, 100), "100@0.600,0.400")
check("south-west moves left and down the map", at(api(), -250, -250), "100@0.250,0.750")
check("past the zone's east edge goes to the parent map", at(api(), 0, 700), "50@0.675,0.625")
check("a map that takes no pins goes to the parent map", at(api({ noPin = { [100] = true } }), 0, 0), "50@0.500,0.625")
check("past every map is refused", select(2, P.ResolveTarget(api(), 0, 99999)), "offmap")
check("no player position is refused", select(2, P.ResolveTarget(api({ noPos = true }), 0, 0)), "noposition")
check("no player map is refused", select(2, P.ResolveTarget(api({ map = false }), 0, 0)), "nomap")

-- Pin on the minimap (Shift-click to link, #627): yards back to an offset, and the player-to-pin yards.
local function off(...) local x, y, rim = P.YardsToOffset(...); return r1(x) .. "," .. r1(y) .. "," .. tostring(rim) end
check("pin 100 yd east shows half-way right", off(0, 100, 128, 200, false, nil, false), "64.0,0.0,false")
check("pin 200 yd north shows at the top edge", off(200, 0, 128, 200, false, nil, false), "0.0,128.0,false")
check("rotating, facing west, pin to the west shows up", off(0, -100, 128, 200, true, PI / 2, false), "0.0,64.0,false")
check("rotating, facing west, pin to the north shows right", off(100, 0, 128, 200, true, PI / 2, false), "64.0,0.0,false")
check("rotating, facing south, pin to the west shows right", off(0, -100, 128, 200, true, PI, false), "64.0,0.0,false")
check("square map: far pin sits on the edge", off(0, 1000, 128, 200, false, nil, false), "128.0,0.0,true")
check("square map: far corner pin sits in the corner", off(1000, 1000, 128, 200, false, nil, false), "128.0,128.0,true")
check("round map: far diagonal pin sits on the circle", off(1000, 1000, 128, 200, false, nil, true), "90.5,90.5,true")
check("round map: corner pin inside the square but past the circle is pulled in", off(180, 180, 128, 200, false, nil, true), "90.5,90.5,true")
check("rotating with no facing is refused", select(2, P.YardsToOffset(0, 10, 128, 200, true, nil, false)), "nofacing")
local function roundtrip(dx, dy, rot, face, circ)
  local n, e = P.OffsetToYards(dx, dy, 128, 200, rot, face, circ)
  local x, y = P.YardsToOffset(n, e, 128, 200, rot, face, circ)
  return r1(x) .. "," .. r1(y)
end
check("click to yards and back lands on the click", roundtrip(37, -81, true, 2.1, false), "37.0,-81.0")
check("click to yards and back, north-up round map", roundtrip(-50, 60, false, nil, true), "-50.0,60.0")
local function yto(a, id, x, y) local n, e = P.YardsTo(a, id, x, y); return r1(n) .. "," .. r1(e) end
check("pin north-east of the player", yto(api(), 100, 0.6, 0.4), "100.0,100.0")
check("pin on the parent map", yto(api(), 50, 0.675, 0.625), "0.0,700.0")
check("pin south-west of the player", yto(api(), 100, 0.25, 0.75), "-250.0,-250.0")
check("no pin position is refused", select(2, P.YardsTo(api(), 100, nil, 0.5)), "nopin")
local other = api(); local wf = other.worldFromMap
other.worldFromMap = function(id, x, y) local c, wx, wy = wf(id, x, y); if id == 50 then c = 2 end return c, wx, wy end
check("pin on another continent is refused", select(2, P.YardsTo(other, 50, 0.5, 0.5)), "elsewhere")

return table.concat(out, "\\n")
`;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
for (const [code, name] of [[SETUP, 'setup'], [SRC, 'VistaMapPin.lua'], [PROBE, 'probe']]) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
      || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
    console.error(name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
    process.exit(1);
  }
}

let failures = 0;
const lines = to_jsstring(lua.lua_tostring(L, -1)).split('\n');
for (const line of lines) {
  const [label, actual, expected] = line.split('|');
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected ' + expected + ', got ' + actual);
  }
}

if (failures > 0) {
  console.log(`\n${failures} of ${lines.length} check(s) failed`);
  process.exit(1);
}
console.log(`\nall ${lines.length} map pin checks passed`);
