#!/usr/bin/env node
/**
 * Executable checks for the inline quest item button's side and spacing, in
 * modules/Focus/rendering/FocusItemButtonLayout.lua.
 *
 * Why this exists. "Item button side" (questItemButtonSide, #597) moves the tracker's quest
 * item button from the right gutter to the left of the title. These checks run the real
 * ComputeQuestItemButtonLayout so the right-side layout stays exactly as it was and the
 * left-side space adds up, without a WoW client.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_item_button_layout.js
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
  .readFileSync(REPO + 'modules/Focus/rendering/FocusItemButtonLayout.lua', 'utf8')
  .replace(/^﻿/, '');

// Sizes as the renderer passes them at scale 1: item 26, LFG 26, AH 22, gap 4, icon column 22.
const HELPERS = `
  HS = HorizonSuite
  function lay(o)
    o.itemSize, o.lfgSize, o.ahSize, o.gap = 26, 26, 22, 4
    if o.leftStartX == nil then o.leftStartX = 22 end
    local r = HS.ComputeQuestItemButtonLayout(o)
    return table.concat({ r.side, r.rightGutterW, r.leftPadW, r.itemPoint, r.itemX }, " ")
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

// Side setting.
check('side: "left" stays left', 'HS.NormalizeQuestItemButtonSide("left")', 'left');
check('side: unset means right (old layout)', 'HS.NormalizeQuestItemButtonSide(nil)', 'right');
check('side: unknown value means right', 'HS.NormalizeQuestItemButtonSide("middle")', 'right');

// Right side: the same numbers the renderer used before this change.
check('right: item only, rightmost, gutter = item + gap',
  'lay({ showItem = true, side = "right" })', 'right 30 0 TOPRIGHT 0');
check('right: item and LFG, item left of LFG, gutter holds both',
  'lay({ showItem = true, showLfg = true, side = "right" })', 'right 60 0 TOPRIGHT -30');
check('right: LFG only', 'lay({ showLfg = true, side = "right" })', 'right 30 0 TOPRIGHT 0');
check('right: nothing, no gutter', 'lay({ side = "right" })', 'right 0 0 TOPRIGHT 0');
check('right: AH button owns the gutter', 'lay({ showAh = true, side = "right" })', 'right 26 0 TOPRIGHT 0');
check('unset side behaves as right',
  'lay({ showItem = true, showLfg = true })', 'right 60 0 TOPRIGHT -30');

// Left side.
check('left: item only, no right gutter, title moves by item + gap, button after icon column',
  'lay({ showItem = true, side = "left" })', 'left 0 30 TOPLEFT 22');
check('left: icons off, button at the entry edge',
  'lay({ showItem = true, side = "left", leftStartX = 0 })', 'left 0 30 TOPLEFT 0');
check('left: with LFG, LFG keeps a right gutter of its own',
  'lay({ showItem = true, showLfg = true, side = "left" })', 'left 30 30 TOPLEFT 22');
check('left: no item, nothing reserved on the left',
  'lay({ showLfg = true, side = "left" })', 'left 30 0 TOPRIGHT 0');
check('left: total width taken equals the right-side total',
  '(function() local a = HS.ComputeQuestItemButtonLayout({ showItem = true, showLfg = true, side = "left", itemSize = 26, lfgSize = 26, gap = 4 }); local b = HS.ComputeQuestItemButtonLayout({ showItem = true, showLfg = true, side = "right", itemSize = 26, lfgSize = 26, gap = 4 }); return tostring(a.rightGutterW + a.leftPadW == b.rightGutterW + b.leftPadW) end)()', 'true');

console.log(failures ? failures + ' failed' : 'all passed');
process.exit(failures ? 1 : 0);
