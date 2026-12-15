#!/usr/bin/env node
/**
 * Executable checks for the Spoken integration in modules/Focus/integrations/SpokenFocus.lua.
 *
 * Why this exists. Spoken runs only on WoW Forever and Classic clients and needs a voice pack
 * before it voices anything, so an in-game check covers one install at a time. These checks run
 * the real file against a fake Spoken that follows its Public story API (docs/spoken/API.md in
 * rusty-key/spoken-wow): HasStory / PlayStory / IsPlayingStory / StopStory, API_VERSION 1.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_focus_spoken_logic.js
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
const SPOKEN_FOCUS = read('modules/Focus/integrations/SpokenFocus.lua');

const STUBS = `
  DB = {}
  HorizonSuite = {
    L = setmetatable({}, { __index = function(_, k) return k end }),
    GetDB = function(k, d) local v = DB[k]; if v == nil then return d end; return v end,
  }
  calls = {}

  -- A Spoken that voices quest 100 only, following the Public contract.
  function makeSpoken(opts)
    opts = opts or {}
    local s = { API_VERSION = opts.major or 1, playing = {} }
    function s:IsCompatible(required) return type(required) == "number" and required <= self.API_VERSION end
    function s:HasStory(kind, id)
      if opts.throws then error("boom") end
      return kind == "quest" and id == 100
    end
    function s:PlayStory(kind, id)
      calls[#calls + 1] = "play " .. kind .. " " .. tostring(id)
      if not self:HasStory(kind, id) then return false end
      self.playing[id] = true
      return true
    end
    function s:IsPlayingStory(kind, id) return kind == "quest" and self.playing[id] == true end
    function s:StopStory(kind, id)
      calls[#calls + 1] = "stop " .. kind .. " " .. tostring(id)
      local was = self.playing[id] == true
      self.playing[id] = nil
      return was
    end
    if opts.noStories then s.HasStory, s.PlayStory, s.IsPlayingStory, s.StopStory = nil, nil, nil, nil end
    return s
  end

  function entryText(questID)
    local e = HorizonSuite.focus.spoken.MenuEntry(questID)
    return e and e.text or "none"
  end

  function clickEntry(questID)
    local e = HorizonSuite.focus.spoken.MenuEntry(questID)
    if not e then return "none" end
    e.func()
    return table.concat(calls, ",")
  end

  function reset(spoken, db)
    Spoken = spoken
    DB = db or {}
    calls = {}
  end
`;

const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const chunk = STUBS + '\n' + SPOKEN_FOCUS;
if (lauxlib.luaL_loadstring(L, to_luastring(chunk)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
  console.log('FAIL load: ' + to_jsstring(lua.lua_tostring(L, -1)));
  process.exit(1);
}

function run(code) {
  if (lauxlib.luaL_loadstring(L, to_luastring('return tostring(' + code + ')')) !== 0
      || lua.lua_pcall(L, 0, 1, 0) !== 0) {
    const err = 'ERROR ' + to_jsstring(lua.lua_tostring(L, -1));
    lua.lua_pop(L, 1);
    return err;
  }
  const s = to_jsstring(lua.lua_tostring(L, -1));
  lua.lua_pop(L, 1);
  return s;
}

function exec(code) {
  if (lauxlib.luaL_loadstring(L, to_luastring(code)) !== 0 || lua.lua_pcall(L, 0, 0, 0) !== 0) {
    const err = to_jsstring(lua.lua_tostring(L, -1));
    lua.lua_pop(L, 1);
    throw new Error(err);
  }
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

exec('reset(nil)');
check('no Spoken: not loaded', run('HorizonSuite.focus.spoken.IsLoaded()'), 'false');
check('no Spoken: no menu entry', run('entryText(100)'), 'none');

exec('reset(makeSpoken({ noStories = true }))');
check('Spoken without the story API: not loaded', run('HorizonSuite.focus.spoken.IsLoaded()'), 'false');
check('Spoken without the story API: no menu entry', run('entryText(100)'), 'none');

exec('reset(makeSpoken({ major = 0 }))');
check('Spoken older than API 1: no menu entry', run('entryText(100)'), 'none');

exec('reset(makeSpoken())');
check('Spoken loaded', run('HorizonSuite.focus.spoken.IsLoaded()'), 'true');
check('voiced quest: Read aloud', run('entryText(100)'), 'FOCUS_SPOKEN_READ_ALOUD');
check('unvoiced quest: no entry', run('entryText(200)'), 'none');
check('bad quest id: no entry', run('entryText(nil)'), 'none');
check('Read aloud plays that quest', run('clickEntry(100)'), 'play quest 100');
check('while reading: Stop reading', run('entryText(100)'), 'FOCUS_SPOKEN_STOP_READING');
exec('calls = {}');
check('Stop reading stops that quest', run('clickEntry(100)'), 'stop quest 100');
check('after stopping: Read aloud again', run('entryText(100)'), 'FOCUS_SPOKEN_READ_ALOUD');

exec('reset(makeSpoken(), { focusSpokenQuestMenu = false })');
check('setting off: no entry', run('entryText(100)'), 'none');

exec('reset(makeSpoken({ throws = true }))');
check('Spoken raising an error: no entry, no error', run('entryText(100)'), 'none');

// Wiring the logic checks above cannot see.
const toc = read('HorizonSuite.toc');
check('TOC loads SpokenFocus.lua', /modules\/Focus\/integrations\/SpokenFocus\.lua/.test(toc), true);
const interactions = read('modules/Focus/interactions/FocusInteractions.lua');
check('quest context menu asks for the Spoken entry',
  /addon\.focus\.spoken\.MenuEntry\(questID\)/.test(interactions), true);
const enUS = read('locales/horizon/enUS.lua');
for (const key of ['FOCUS_SPOKEN_READ_ALOUD', 'FOCUS_SPOKEN_STOP_READING', 'FOCUS_INTEGRATION_SPOKEN',
  'FOCUS_INTEGRATION_SPOKEN_DESC', 'FOCUS_INTEGRATION_SPOKEN_COMPANION',
  'FOCUS_INTEGRATION_SPOKEN_QUEST_MENU', 'FOCUS_INTEGRATION_SPOKEN_QUEST_MENU_DESC']) {
  check('enUS has ' + key, enUS.includes('L["' + key + '"]'), true);
}
const defaults = read('options/modules/defaults/OptionsDefaultsFocus.lua');
check('default for focusSpokenQuestMenu is on', /focusSpokenQuestMenu\s*=\s*true/.test(defaults), true);

console.log(failures ? failures + ' failed' : 'all passed');
process.exit(failures ? 1 : 0);
