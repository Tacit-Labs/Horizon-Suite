#!/usr/bin/env node
/**
 * Executable checks for options/dashboard/DashboardIntegrationsLogic.lua: the
 * status the Integrations page shows for an addon and its Horizon bridge.
 *
 * Why this exists. Issue #591: on WoW Forever the RareScanner card said the
 * bridge was off. The bridge has no Forever build, so there was nothing to
 * switch on; the card now says that in words. These checks pin each client
 * answer (loaded, disabled, out of date, absent) to what the card must say on
 * Retail and on Forever.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_integrations_logic.js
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
const LOGIC = fs.readFileSync(REPO + 'options/dashboard/DashboardIntegrationsLogic.lua', 'utf8').replace(/^﻿/, '');
const FEED = fs.readFileSync(REPO + 'options/dashboard/DashboardIntegrationsFeedData.lua', 'utf8').replace(/^﻿/, '');

let failures = 0;
function check(label, actual, expected) {
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected ' + expected + ', got ' + actual);
  }
}

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
function run(code, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
      || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
    console.error(name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
    process.exit(1);
  }
  const out = lua.lua_tostring(L, -1);
  lua.lua_pop(L, 1);
  return out ? to_jsstring(out) : null;
}

run('_G.HorizonSuite = {}', 'setup');
run(LOGIC, 'DashboardIntegrationsLogic.lua');
run(FEED, 'DashboardIntegrationsFeedData.lua');

// A stand-in for C_AddOns answering for one addon. loaded: IsAddOnLoaded;
// loadable/reason: GetAddOnInfo's 4th and 5th returns (nil when not on disk).
function state(loaded, loadable, reason) {
  return run(`
    local api = {
      IsAddOnLoaded = function() return ${loaded} end,
      GetAddOnInfo  = function(n) return n, n, "", ${loadable}, ${reason === null ? 'nil' : JSON.stringify(reason)} end,
    }
    return _G.HorizonSuite.DashboardIntegrationsLogic.GetIntegrationState("Horizon-RareScanner", api)
  `, 'state');
}

function companion(feedId, st, isForever) {
  return run(`
    local entry
    for _, e in ipairs(_G.HorizonSuite.DashboardIntegrationsFeed) do
      if e.id == ${JSON.stringify(feedId)} then entry = e end
    end
    local s, key = _G.HorizonSuite.DashboardIntegrationsLogic.GetCompanionStatus(entry, ${JSON.stringify(st)}, ${isForever})
    return s .. "|" .. key
  `, 'companion');
}

// GetIntegrationState: unchanged mapping, now testable.
check('loaded addon is enabled', state(true, 'true', null), 'enabled');
check('DISABLED is disabled', state(false, 'false', 'DISABLED'), 'disabled');
check('INTERFACE_VERSION is outdated', state(false, 'false', 'INTERFACE_VERSION'), 'outdated');
check('DEMAND_LOADED counts as enabled', state(false, 'false', 'DEMAND_LOADED'), 'enabled');
check('not on disk is missing', state(false, 'false', 'MISSING'), 'missing');
check('no C_AddOns is missing',
  run('return _G.HorizonSuite.DashboardIntegrationsLogic.GetIntegrationState("X", nil)', 'nil-api'), 'missing');

// RareScanner bridge on Forever (#591): never "Off" or "Outdated", always "Retail only".
for (const st of ['disabled', 'outdated', 'missing']) {
  check(`Forever, RS bridge ${st} -> unsupported`, companion('rarescanner', st, true),
    'unsupported|DASH_INT_COMPANION_UNSUPPORTED');
}
check('Forever, RS bridge loaded anyway -> active', companion('rarescanner', 'enabled', true),
  'enabled|DASH_INT_COMPANION_ENABLED');
check('Forever, SilverDragon bridge disabled -> unsupported', companion('silverdragon', 'disabled', true),
  'unsupported|DASH_INT_COMPANION_UNSUPPORTED');

// Retail keeps today's labels.
check('Retail, RS bridge disabled -> Off', companion('rarescanner', 'disabled', false),
  'disabled|DASH_INT_COMPANION_DISABLED');
check('Retail, RS bridge outdated -> Outdated', companion('rarescanner', 'outdated', false),
  'outdated|DASH_INT_COMPANION_OUTDATED');
check('Retail, RS bridge missing -> Missing', companion('rarescanner', 'missing', false),
  'missing|DASH_INT_COMPANION_MISSING');
check('Retail, RS bridge enabled -> Active', companion('rarescanner', 'enabled', false),
  'enabled|DASH_INT_COMPANION_ENABLED');

// An entry without the flag is unaffected on Forever.
check('Forever, entry without companionForever=false keeps Off',
  run(`local s = _G.HorizonSuite.DashboardIntegrationsLogic.GetCompanionStatus({ companionAddon = "X" }, "disabled", true) return s`, 'noflag'),
  'disabled');

// Every label key the logic can return exists in enUS.
const ENUS = fs.readFileSync(REPO + 'locales/horizon/enUS.lua', 'utf8');
for (const key of ['DASH_INT_COMPANION_ENABLED', 'DASH_INT_COMPANION_DISABLED', 'DASH_INT_COMPANION_OUTDATED',
                   'DASH_INT_COMPANION_MISSING', 'DASH_INT_COMPANION_UNSUPPORTED', 'DASH_INT_COMPANION_UNSUPPORTED_BODY']) {
  check('enUS has ' + key, new RegExp('^L\\["' + key + '"\\]', 'm').test(ENUS), true);
}

console.log(failures === 0 ? '\nAll checks passed.' : `\n${failures} check(s) failed.`);
process.exit(failures === 0 ? 0 : 1);
