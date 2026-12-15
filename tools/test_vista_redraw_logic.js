#!/usr/bin/env node
/**
 * Executable checks for the Vista minimap redraw in modules/Vista/VistaRedraw.lua.
 *
 * Why this exists (#589). The minimap terrain went black whenever the map's size,
 * scale or mask changed, until the player zoomed. Vista "refreshed" it with
 * SetZoom(GetZoom()), which the game ignores because the zoom has not changed.
 * The redrawer steps one zoom level away and back instead. These checks pin that
 * the zoom really changes, always ends where it started, and that a burst of
 * triggers in one frame costs one redraw.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_vista_redraw_logic.js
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
const REDRAW = fs.readFileSync(REPO + 'modules/Vista/VistaRedraw.lua', 'utf8').replace(/^﻿/, '');

let failures = 0;
function check(label, actual, expected) {
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected ' + expected + ', got ' + actual);
  }
}

// Run a Lua probe after loading VistaRedraw.lua with a fake minimap. The fake
// records every SetZoom; `queue` holds deferred callbacks until flush() runs them.
function run(probe) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  const setup = `
    _G.HorizonSuite = {}
    function NewMap(zoom, levels)
      local m = { zoom = zoom, levels = levels, calls = {} }
      function m:GetZoom() return self.zoom end
      if levels then function m:GetZoomLevels() return self.levels end end
      function m:SetZoom(z) self.calls[#self.calls + 1] = z; self.zoom = z end
      return m
    end
    queue = {}
    function defer(fn) queue[#queue + 1] = fn end
    function flush() local q = queue; queue = {}; for i = 1, #q do q[i]() end end
    logs = {}
    function log(msg) logs[#logs + 1] = msg end
  `;
  for (const [code, name] of [[setup, 'setup'], [REDRAW, 'VistaRedraw.lua'], [probe, 'probe']]) {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
        || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
      console.error(name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
      process.exit(1);
    }
  }
  return to_jsstring(lua.lua_tostring(L, -1));
}

const V = 'local V = _G.HorizonSuite.Vista\n';

// Zoomed out (0): steps in to 1 and back to 0.
check('zoom 0 steps to 1 and back',
  run(V + `local m = NewMap(0, 6); V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return table.concat(m.calls, ",") .. "|" .. m.zoom`),
  '1,0|0');

// Zoomed in (3): steps out to 2 and back to 3.
check('zoom 3 steps to 2 and back',
  run(V + `local m = NewMap(3, 6); V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return table.concat(m.calls, ",") .. "|" .. m.zoom`),
  '2,3|3');

// Fully zoomed in: steps out, never past the last level.
check('max zoom steps out, not past the end',
  run(V + `local m = NewMap(5, 6); V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return table.concat(m.calls, ",") .. "|" .. m.zoom`),
  '4,5|5');

// The old fix, SetZoom(GetZoom()), never changes the zoom; the redraw must.
check('the zoom really changes between the two calls',
  run(V + `local m = NewMap(2, 6); V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return tostring(m.calls[1] ~= m.calls[2])`),
  'true');

// A map with one zoom level has nowhere to step: leave it alone.
check('single zoom level is left alone',
  run(V + `local m = NewMap(0, 1); local r = V.CreateMinimapRedrawer(m, defer, log)
           return tostring(r.Now("t")) .. "|" .. #m.calls`),
  'false|0');

// No GetZoomLevels (older clients): zoom 0 still steps to 1.
check('works without GetZoomLevels',
  run(V + `local m = NewMap(0, nil); V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return table.concat(m.calls, ",")`),
  '1,0');

// Request coalesces: size, mask and scale in one frame give one redraw, after the frame.
check('requests wait for the next frame',
  run(V + `local m = NewMap(1, 6); local r = V.CreateMinimapRedrawer(m, defer, log)
           r.Request("size"); r.Request("mask"); r.Request("scale")
           return #m.calls .. "|" .. #queue`),
  '0|1');
check('a burst of requests gives one redraw',
  run(V + `local m = NewMap(1, 6); local r = V.CreateMinimapRedrawer(m, defer, log)
           r.Request("size"); r.Request("mask"); r.Request("scale"); flush()
           return #m.calls .. "|" .. m.zoom .. "|" .. logs[1]`),
  '2|1|Minimap redraw (size, mask, scale)');
check('a later request after the redraw is served again',
  run(V + `local m = NewMap(1, 6); local r = V.CreateMinimapRedrawer(m, defer, log)
           r.Request("a"); flush(); r.Request("b"); flush()
           return #m.calls .. "|" .. logs[2]`),
  '4|Minimap redraw (b)');

// A SetZoom that triggers another redraw (an event handler, a hook) must not recurse.
check('no recursion from inside SetZoom',
  run(V + `local m = NewMap(2, 6); local r
           local set = m.SetZoom
           function m:SetZoom(z) set(self, z); r.Now("inner") end
           r = V.CreateMinimapRedrawer(m, defer, log); r.Now("outer")
           return #m.calls .. "|" .. m.zoom .. "|" .. #logs`),
  '2|2|1');

// If the game errors on the first step, the map is put back on its own zoom.
check('an error mid-redraw restores the zoom',
  run(V + `local m = NewMap(2, 6); local n = 0
           local set = m.SetZoom
           function m:SetZoom(z) n = n + 1; set(self, z); if n == 1 then error("boom") end end
           local ok = V.CreateMinimapRedrawer(m, defer, log).Now("t")
           return tostring(ok) .. "|" .. m.zoom`),
  'false|2');

// RequestMinimapRedraw is safe before Init has built the redrawer.
check('RequestMinimapRedraw before Init does nothing',
  run(V + `V.RequestMinimapRedraw("early"); return "ok"`),
  'ok');

if (failures > 0) {
  console.log(`\n${failures} check(s) failed`);
  process.exit(1);
}
console.log('\nall Vista redraw checks passed');
