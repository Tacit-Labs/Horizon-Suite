#!/usr/bin/env node
/**
 * Executable checks for the global "Remove outlines and shadows everywhere" switch (#604).
 *
 * Why this exists. No single place draws text outlines and shadows: every module passes
 * its own font flags and draws its own shadows. The switch works only if each of them
 * asks addon.ResolveTextFlags / ResolveShadowAlpha / ApplyTextShadow (core/Config.lua).
 * These checks run the helpers in a plain Lua VM, and scan the module sources for a
 * hard-coded outline flag that skips them.
 *
 * Usage:
 *   npm install --prefix "$HOME/.cache/hs-test" fengari   # once, outside the repo
 *   NODE_PATH="$HOME/.cache/hs-test/node_modules" node tools/test_text_effects_logic.js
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
const read = f => fs.readFileSync(REPO + f, 'utf8').replace(/^﻿/, '').replace(/\r\n/g, '\n');

let jsPass = 0, jsFail = 0;
function jsCheck(name, ok, got) {
  if (ok) jsPass++;
  else { jsFail++; console.log('  FAIL: ' + name + (got !== undefined ? '  got: ' + got : '')); }
}

// --- The helpers, cut out of core/Config.lua (the rest of the file builds fonts) ------
const config = read('core/Config.lua');
const start = config.indexOf('function addon.TextEffectsRemoved()');
const end = config.indexOf('addon.FONT_PATH = addon.GetDefaultFontPath()');
if (start < 0 || end < 0 || end < start) {
  console.error('core/Config.lua: could not find the text-effects helpers');
  process.exit(1);
}

run(`
  DB = {}
  addon = { GetDB = function(k, d) if DB[k] ~= nil then return DB[k] end return d end }
  PASS, FAIL = 0, 0
  function check(name, ok, got)
    if ok then PASS = PASS + 1
    else FAIL = FAIL + 1; print("  FAIL: " .. name .. "  got: " .. tostring(got)) end
  end
  -- A FontString with just the shadow methods.
  function NewFS(ox, oy, r, g, b, a)
    local fs = { ox = ox or 0, oy = oy or 0, c = { r or 0, g or 0, b or 0, a or 1 } }
    function fs:SetShadowOffset(x, y) self.ox, self.oy = x, y end
    function fs:GetShadowOffset() return self.ox, self.oy end
    function fs:SetShadowColor(r, g, b, a) self.c = { r, g, b, a } end
    function fs:GetShadowColor() return self.c[1], self.c[2], self.c[3], self.c[4] end
    return fs
  end
`, 'stubs');
run(config.slice(start, end), 'core/Config.lua (text-effects helpers)');

run(`
  -- Switch off: everything passes through.
  DB.removeTextOutlinesShadows = nil
  check("off by default", addon.TextEffectsRemoved() == false)
  check("off: OUTLINE kept", addon.ResolveTextFlags("OUTLINE") == "OUTLINE")
  check("off: THICKOUTLINE kept", addon.ResolveTextFlags("THICKOUTLINE") == "THICKOUTLINE")
  check("off: empty kept", addon.ResolveTextFlags("") == "")
  check("off: nil kept nil, so callers' own fallbacks still apply", addon.ResolveTextFlags(nil) == nil)
  check("off: shadow alpha kept", addon.ResolveShadowAlpha(0.8) == 0.8)
  check("off: nil shadow alpha is 0", addon.ResolveShadowAlpha(nil) == 0)

  local fs = NewFS()
  addon.ApplyTextShadow(fs, 1, -1, 0, 0, 0, 1)
  check("off: explicit shadow applied", fs.ox == 1 and fs.oy == -1 and fs.c[4] == 1, fs.ox)

  local tmpl = NewFS(1, -1, 0, 0, 0, 0.75)
  addon.ApplyTextShadow(tmpl)
  check("off: no-arg call leaves a template shadow alone", tmpl.ox == 1 and tmpl.oy == -1 and tmpl.c[4] == 0.75)

  -- Switch on.
  DB.removeTextOutlinesShadows = true
  check("on", addon.TextEffectsRemoved() == true)
  check("on: OUTLINE dropped", addon.ResolveTextFlags("OUTLINE") == "")
  check("on: THICKOUTLINE dropped", addon.ResolveTextFlags("THICKOUTLINE") == "")
  check("on: nil becomes empty, so wrappers do not fall back to OUTLINE", addon.ResolveTextFlags(nil) == "")
  check("on: MONOCHROME kept", addon.ResolveTextFlags("OUTLINE, MONOCHROME") == "MONOCHROME")
  check("on: lower-case monochrome kept", addon.ResolveTextFlags("monochrome") == "MONOCHROME")
  check("on: SLUG kept from OUTLINE, SLUG", addon.ResolveTextFlags("OUTLINE, SLUG") == "SLUG", addon.ResolveTextFlags("OUTLINE, SLUG"))
  check("on: SLUG kept from THICKOUTLINE, SLUG", addon.ResolveTextFlags("THICKOUTLINE, SLUG") == "SLUG")
  check("on: SLUG alone kept", addon.ResolveTextFlags("SLUG") == "SLUG")
  check("on: MONOCHROME, OUTLINE kept order", addon.ResolveTextFlags("MONOCHROME, THICKOUTLINE") == "MONOCHROME")
  check("on: empty stays empty", addon.ResolveTextFlags("") == "")
  check("on: NONE (Augment flight) becomes empty", addon.ResolveTextFlags("NONE") == "")
  check("on: shadow alpha 0", addon.ResolveShadowAlpha(0.8) == 0)

  addon.ApplyTextShadow(fs, 1, -1, 0, 0, 0, 1)
  check("on: explicit shadow cleared", fs.ox == 0 and fs.oy == 0 and fs.c[4] == 0)

  addon.ApplyTextShadow(tmpl)
  check("on: template shadow cleared", tmpl.ox == 0 and tmpl.oy == 0 and tmpl.c[4] == 0)
  addon.ApplyTextShadow(tmpl)
  check("on twice: saved shadow not overwritten by the cleared one", tmpl._hsSavedShadow and tmpl._hsSavedShadow[1] == 1)

  -- Switch off again: the template shadow comes back.
  DB.removeTextOutlinesShadows = false
  addon.ApplyTextShadow(tmpl)
  check("off again: template shadow restored", tmpl.ox == 1 and tmpl.oy == -1 and tmpl.c[4] == 0.75, tmpl.ox)
  check("off again: saved copy dropped", tmpl._hsSavedShadow == nil)

  addon.ApplyTextShadow(fs, 2, -2, 0, 0, 0, 0.5)
  check("off again: explicit shadow applied", fs.ox == 2 and fs.oy == -2 and fs.c[4] == 0.5)

  -- Offset only (TalkingHead): the colour is left alone, and comes back after a clear.
  local th = NewFS(0, 0, 0.1, 0.1, 0.1, 0.9)
  addon.ApplyTextShadow(th, 1, -1)
  check("off: offset only keeps the colour", th.ox == 1 and th.c[1] == 0.1 and th.c[4] == 0.9)
  DB.removeTextOutlinesShadows = true
  addon.ApplyTextShadow(th, 1, -1)
  check("on: offset-only call clears", th.ox == 0 and th.c[4] == 0)
  DB.removeTextOutlinesShadows = false
  addon.ApplyTextShadow(th, 1, -1)
  check("off again: offset-only call restores the old colour", th.ox == 1 and th.c[1] == 0.1 and th.c[4] == 0.9, th.c[4])

  check("nil fs is ignored", pcall(addon.ApplyTextShadow, nil) == true)
`, 'helpers');

// --- Settings wiring -------------------------------------------------------------------
const axisDefaults = read('options/modules/defaults/OptionsDefaultsAxis.lua');
jsCheck('default is off in AXIS_DEFAULTS', /removeTextOutlinesShadows\s*=\s*false/.test(axisDefaults));
const typo = read('options/OptionsDefaults.lua');
jsCheck('key re-applies Focus fonts (TYPOGRAPHY_KEYS)', /removeTextOutlinesShadows\s*=\s*true/.test(typo));
const focusDefaults = read('options/modules/defaults/OptionsDefaultsFocus.lua');
jsCheck('key re-applies the M+ and dungeon run blocks', (focusDefaults.match(/removeTextOutlinesShadows\s*=\s*true/g) || []).length === 2);
const optionsData = read('options/OptionsData.lua');
jsCheck('key re-applies every module like useGlobalFont', /key == "useGlobalFont" or key == "removeTextOutlinesShadows"/.test(optionsData));
const enUS = read('locales/horizon/enUS.lua');
jsCheck('enUS name', /L\["AXIS_REMOVE_TEXT_EFFECTS"\]/.test(enUS));
jsCheck('enUS description', /L\["AXIS_REMOVE_TEXT_EFFECTS_DESC"\]/.test(enUS));
jsCheck('toggle on the Axis global font card', /dbKey = "removeTextOutlinesShadows"/.test(read('options/modules/OptionsGlobal.lua')));

// --- No module passes an outline flag straight to SetFont -------------------------------
// Every SetFont in modules/ must take its flags from a variable or through
// ResolveTextFlags, never a literal "OUTLINE"/"THICKOUTLINE", and every drop
// shadow goes through addon.ApplyTextShadow.
function walk(dir, out) {
  for (const name of fs.readdirSync(REPO + dir)) {
    const rel = dir + '/' + name;
    if (fs.statSync(REPO + rel).isDirectory()) walk(rel, out);
    else if (name.endsWith('.lua')) out.push(rel);
  }
  return out;
}
const MODULE_FILES = (process.env.HS_TEXT_EFFECTS_SCAN || 'modules').split(',');
for (const root of MODULE_FILES) {
  for (const file of walk(root, [])) {
    const lines = read(file).split('\n');
    lines.forEach((line, i) => {
      const code = line.replace(/--.*$/, '');
      if (/SetFont\b[^\n]*"(THICK)?OUTLINE"/.test(code) && !/ResolveTextFlags/.test(code)) {
        jsCheck(`${file}:${i + 1} passes a raw outline flag to SetFont`, false, code.trim());
      }
      if (/and "(THICK)?OUTLINE" or/.test(code)) {
        jsCheck(`${file}:${i + 1} picks a raw outline flag`, false, code.trim());
      }
      if (/:SetShadow(Offset|Color)\(/.test(code)) {
        jsCheck(`${file}:${i + 1} sets a shadow outside addon.ApplyTextShadow`, false, code.trim());
      }
    });
  }
}

run(`
  print(string.format("text effects (lua): %d passed, %d failed", PASS, FAIL))
  if FAIL > 0 then os.exit(1) end
`, 'summary');
console.log(`text effects (wiring): ${jsPass} passed, ${jsFail} failed`);
process.exit(jsFail > 0 ? 1 : 0);
