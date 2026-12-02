#!/usr/bin/env node
/**
 * Executable checks for modules/Insight/InsightTooltipFader.lua (#601 / PR #607).
 *
 * Why this exists. The client hides GameTooltip itself the moment the mouse
 * leaves a world unit, so Insight's fade-out works on a copy taken at OnHide.
 * These checks run the real fader against fake frames: what gets copied and
 * where, what is skipped, how the fade runs out, and that it never touches the
 * source tooltip.
 *
 * Usage:
 *   npm install fengari     # one dependency, not vendored
 *   node tools/test_insight_fader_logic.js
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
const FADER = fs.readFileSync(REPO + 'modules/Insight/InsightTooltipFader.lua', 'utf8').replace(/^﻿/, '');

// Minimal frame/region fakes. Rects are in each object's own units; effective
// scale multiplies them to screen pixels, as in the client.
const FAKES = `
  unpack = unpack or table.unpack
  local function Region(kind, t)
    t = t or {}
    local r = { kind = kind, shown = t.shown ~= false, alpha = t.alpha or 1, l = t.l or 0, top = t.top or 0,
                w = t.w or 10, h = t.h or 10, scale = t.scale or 1, text = t.text, tex = t.tex, atlas = t.atlas,
                setCalls = 0 }
    function r:GetObjectType() return self.kind end
    function r:IsShown() return self.shown end
    function r:Show() self.shown = true end
    function r:Hide() self.shown = false end
    function r:GetAlpha() return self.alpha end
    function r:SetAlpha(a) self.alpha = a end
    function r:GetLeft() return self.l end
    function r:GetTop() return self.top end
    function r:GetWidth() return self.w end
    function r:GetHeight() return self.h end
    function r:GetEffectiveScale() return self.scale end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:ClearAllPoints() self.point = nil end
    function r:SetPoint(p, rel, rp, x, y) self.point = { p = p, rel = rel, rp = rp, x = x, y = y } end
    -- font strings
    function r:GetFont() return "Fonts\\\\FRIZQT__.TTF", t.size or 12, "" end
    function r:SetFont(f, s, fl) self.font, self.size = f, s end
    function r:GetText() return self.text end
    function r:SetText(s) self.setCalls = self.setCalls + 1; self.text = s end
    function r:GetTextColor() return 1, 0.8, 0, 1 end
    function r:SetTextColor(...) self.color = { ... } end
    function r:GetShadowOffset() return 1, -1 end
    function r:SetShadowOffset() end
    function r:GetShadowColor() return 0, 0, 0, 1 end
    function r:SetShadowColor() end
    function r:GetJustifyH() return "LEFT" end
    function r:SetJustifyH() end
    function r:GetJustifyV() return "MIDDLE" end
    function r:SetJustifyV() end
    function r:CanWordWrap() return true end
    function r:SetWordWrap() end
    function r:GetSpacing() return 2 end
    function r:SetSpacing() end
    -- textures
    function r:GetAtlas() return self.atlas end
    function r:SetAtlas(a) self.atlas = a end
    function r:GetTexture() return self.tex end
    function r:SetTexture(x) self.tex = x end
    function r:GetTexCoord() return 0, 0, 0, 1, 1, 0, 1, 1 end
    function r:SetTexCoord() end
    function r:GetVertexColor() return 0.1, 0.1, 0.1, 0.75 end
    function r:SetVertexColor(...) self.vertex = { ... } end
    function r:GetBlendMode() return "BLEND" end
    function r:SetBlendMode() end
    function r:IsDesaturated() return false end
    function r:SetDesaturated() end
    function r:GetHorizTile() return false end
    function r:SetHorizTile() end
    function r:GetVertTile() return false end
    function r:SetVertTile() end
    function r:GetDrawLayer() return "BACKGROUND", 0 end
    function r:SetDrawLayer() end
    return r
  end
  _G.Region = Region

  local function Frame(t)
    local f = Region("Frame", t)
    f.regions, f.children, f.scripts = {}, {}, {}
    f.created = { FontString = {}, Texture = {} }
    function f:GetRegions() return unpack(self.regions) end
    function f:GetChildren() return unpack(self.children) end
    function f:IsForbidden() return false end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:EnableMouse() end
    function f:SetFrameStrata(s) self.strata = s end
    function f:GetFrameStrata() return "TOOLTIP" end
    function f:SetFrameLevel(l) self.level = l end
    function f:GetFrameLevel() return 5 end
    function f:SetScale(s) self.ownScale = s end
    function f:CreateFontString() local r = Region("FontString", { shown = false }); table.insert(self.created.FontString, r); return r end
    function f:CreateTexture() local r = Region("Texture", { shown = false }); table.insert(self.created.Texture, r); return r end
    function f:GetOwner() return self.owner end
    function f:IsVisible() return self.shown end
    function f:IsMouseOver() return self.mouseOver == true end
    function f:SetBackdrop(b) self.backdrop = b end
    function f:GetBackdrop() return self.backdrop end
    function f:SetBackdropColor(...) self.bgColor = { ... } end
    function f:GetBackdropColor() return unpack(self.bgColor or { 0, 0, 0, 1 }) end
    function f:SetBackdropBorderColor(...) self.borderColor = { ... } end
    function f:GetBackdropBorderColor() return unpack(self.borderColor or { 1, 1, 1, 1 }) end
    return f
  end
  _G.Frame = Frame

  NOW = 100
  function GetTime() return NOW end
  IN_COMBAT = false
  function InCombatLockdown() return IN_COMBAT end
  SECRETS = setmetatable({}, { __mode = "k" })
  function issecretvalue(v) return SECRETS[v] == true end

  UIParent = Frame({ scale = 0.5 })
  function CreateFrame() local f = Frame(); f.shown = true; _G.LAST_FRAME = f; return f end
  _G.HorizonSuite = { Insight = {} }
`;

let failures = 0;
function check(label, actual, expected) {
  if (actual === expected) {
    console.log('ok   ' + label);
  } else {
    failures++;
    console.log('FAIL ' + label + ': expected ' + expected + ', got ' + actual);
  }
}

function run(probe) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const [code, name] of [[FAKES, 'fakes'], [FADER, 'InsightTooltipFader.lua'], [probe, 'probe']]) {
    if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK
        || lua.lua_pcall(L, 0, 1, 0) !== lua.LUA_OK) {
      console.error(name + ': ' + to_jsstring(lua.lua_tostring(L, -1)));
      process.exit(1);
    }
  }
  return to_jsstring(lua.lua_tostring(L, -1));
}

// A tooltip at (100, 400), 200x80, effective scale 0.6: a backdrop texture, two
// lines, a hidden line, a see-through child (NineSlice) and a visible child icon.
const SETUP = `
  local Insight = _G.HorizonSuite.Insight
  local tip = Frame({ l = 100, top = 400, w = 200, h = 80, scale = 0.6 })
  local bg = Region("Texture", { l = 100, top = 400, w = 200, h = 80, scale = 0.6, tex = 12345 })
  local name = Region("FontString", { l = 110, top = 390, w = 150, h = 14, scale = 0.6, text = "Thrall", size = 14 })
  local line2 = Region("FontString", { l = 110, top = 370, w = 120, h = 12, scale = 0.6, text = "Level 80 Orc Shaman" })
  local gone = Region("FontString", { l = 110, top = 350, shown = false, text = "hidden line" })
  tip.regions = { bg, name, line2, gone }
  local nine = Frame({ alpha = 0 }); nine.regions = { Region("Texture", { tex = 999 }) }
  local iconHolder = Frame({ scale = 1.2 })
  iconHolder.regions = { Region("Texture", { l = 60, top = 330, w = 10, h = 10, scale = 1.2, atlas = "raceicon-orc-male" }) }
  tip.children = { nine, iconHolder }
  tip.owner = UIParent
  local fader = Insight.CreateTooltipFader(tip, UIParent)
  local ghost = fader.frame
  fader:Shown()
  NOW = NOW + 0.5
`;

// --- copy ------------------------------------------------------------------
check('starts a fade for a tooltip with text', run(SETUP + `return tostring(fader:Start(1.5))`), 'true');
check('copy is shown at full opacity',
  run(SETUP + `fader:Start(1.5) return tostring(ghost.shown) .. "|" .. ghost.alpha`), 'true|1');
check('copy sits where the tooltip was, scaled like it',
  run(SETUP + `fader:Start(1.5) local p = ghost.point
    return p.p .. "|" .. p.rp .. "|" .. p.x .. "|" .. p.y .. "|" .. ghost.ownScale .. "|" .. ghost.w .. "x" .. ghost.h`),
  'TOPLEFT|BOTTOMLEFT|100|400|1.2|200x80');
check('copies only the visible lines',
  run(SETUP + `fader:Start(1.5) local n = 0
    for _, fs in ipairs(ghost.created.FontString) do if fs.shown then n = n + 1 end end return n`), '2');
check('line text, offset and font size are kept',
  run(SETUP + `fader:Start(1.5) local fs = ghost.created.FontString[1]
    return fs.text .. "|" .. string.format("%g|%g|%g", fs.point.x, fs.point.y, fs.size)`), 'Thrall|10|-10|14');
check('textures copied: backdrop and the child icon, not the see-through NineSlice',
  run(SETUP + `fader:Start(1.5) local out = {}
    for _, tx in ipairs(ghost.created.Texture) do if tx.shown then out[#out + 1] = tostring(tx.tex or tx.atlas) end end
    return table.concat(out, ",")`), '12345,raceicon-orc-male');
check('a child with its own scale lands in the right place',
  // icon at 60*1.2/0.6 = 120 -> x 20; top 330*2 = 660 -> y 260 (source units); 10 wide -> 20
  run(SETUP + `fader:Start(1.5) local tx = ghost.created.Texture[2]
    return string.format("%g|%g|%g", tx.point.x, tx.point.y, tx.w)`), '20|260|20');
check('the source tooltip is never written to',
  run(SETUP + `fader:Start(1.5) return name.setCalls .. "|" .. tip.alpha .. "|" .. tostring(tip.shown)`), '0|1|true');

// --- fade --------------------------------------------------------------------
check('alpha falls with time',
  run(SETUP + `fader:Start(2) ghost.scripts.OnUpdate(ghost, 0.5) return ghost.alpha`), '0.75');
check('copy hides once the time is up, and alpha is reset',
  run(SETUP + `fader:Start(1) ghost.scripts.OnUpdate(ghost, 0.6) ghost.scripts.OnUpdate(ghost, 0.6)
    return tostring(ghost.shown) .. "|" .. ghost.alpha .. "|" .. tostring(fader:IsFading())`), 'false|1|false');
check('Stop hides the copy at once',
  run(SETUP + `fader:Start(3) fader:Stop() return tostring(ghost.shown) .. "|" .. tostring(ghost.created.FontString[1].shown)`),
  'false|false');
check('a new Start reuses pooled font strings',
  run(SETUP + `fader:Start(1) fader:Start(1) return #ghost.created.FontString`), '2');
check('a second Start restarts at full opacity',
  run(SETUP + `fader:Start(1) ghost.scripts.OnUpdate(ghost, 0.5) fader:Start(1) return ghost.alpha`), '1');

// --- refusals ------------------------------------------------------------------
check('no fade at 0 seconds', run(SETUP + `return tostring(fader:Start(0))`), 'false');
check('no fade when nothing has text',
  run(SETUP + `name.text = nil line2.text = nil return tostring(fader:Start(1)) .. "|" .. tostring(ghost.shown)`), 'false|false');
check('no fade when the tooltip has no position',
  run(SETUP + `tip.l = nil return tostring(fader:Start(1))`), 'false');
check('a secret size (not a plain number) drops that line, keeps the rest',
  run(SETUP + `local secret = setmetatable({}, { __add = function() error("secret") end })
    function name:GetFont() return "f", secret, "" end
    fader:Start(1) local n = 0
    for _, fs in ipairs(ghost.created.FontString) do if fs.shown then n = n + 1 end end
    return n .. "|" .. tostring(ghost.shown)`), '1|true');
check('a line whose text cannot be read means no copy at all',
  run(SETUP + `function line2:GetText() error("forbidden") end return tostring(fader:Start(1)) .. "|" .. tostring(ghost.shown)`), 'false|false');
check('a texture whose getter errors is skipped without breaking the copy',
  run(SETUP + `function bg:GetTexture() error("forbidden") end return tostring(fader:Start(1))`), 'true');

// --- when there is no fade ---------------------------------------------------
check('no fade in combat', run(SETUP + `IN_COMBAT = true return tostring(fader:Start(1))`), 'false');
check('no fade when shown and hidden in the same frame',
  run(SETUP + `fader:Shown() return tostring(fader:Start(1))`), 'false');
check('no fade while the owner frame is still under the mouse (a refill)',
  run(SETUP + `local owner = Frame() owner.mouseOver = true tip.owner = owner return tostring(fader:Start(1))`), 'false');
check('fades when the owner frame is no longer under the mouse',
  run(SETUP + `local owner = Frame() owner.mouseOver = false tip.owner = owner return tostring(fader:Start(1))`), 'true');
check('the world as owner never counts as a refill',
  run(SETUP + `tip.owner = UIParent UIParent.mouseOver = true return tostring(fader:Start(1))`), 'true');
check('a secret line means no copy at all',
  run(SETUP + `local s = {} SECRETS[s] = true line2.text = s
    return tostring(fader:Start(1)) .. "|" .. tostring(ghost.shown) .. "|" .. tostring(ghost.created.FontString[1].shown)`),
  'false|false|false');
check('a line with text whose spot is secret means no copy at all',
  run(SETUP + `line2.l = setmetatable({}, {}) return tostring(fader:Start(1))`), 'false');
check('a nearly invisible tooltip gets no copy',
  run(SETUP + `tip.alpha = 0.01 return tostring(fader:Start(1))`), 'false');

// --- placement details ------------------------------------------------------------
check('the copy goes where the tooltip was last drawn, not where it shrank to',
  run(SETUP + `tip.w, tip.h = 200, 80 fader:Note() tip.w, tip.h, tip.l, tip.top = 50, 20, 120, 380
    fader:Start(1) return string.format("%g|%g|%gx%g", ghost.point.x, ghost.point.y, ghost.w, ghost.h)`),
  '100|400|200x80');
check('a note from before the tooltip last showed is ignored',
  run(SETUP + `fader:Note() NOW = NOW + 1 fader:Shown() NOW = NOW + 1 tip.w = 150
    fader:Start(1) return string.format("%g", ghost.w)`), '150');
check('lines are a hair wider so they never wrap once more',
  run(SETUP + `fader:Start(1) return string.format("%g", ghost.created.FontString[1].w)`), '151');
check('right-aligned text keeps its right edge',
  run(SETUP + `function line2:GetJustifyH() return "RIGHT" end fader:Start(1)
    local p = ghost.created.FontString[2].point return p.p .. "|" .. string.format("%g", p.x)`), 'TOPRIGHT|130');
check('fade starts from the tooltip\'s own alpha',
  run(SETUP + `tip.alpha = 0.8 fader:Start(2) local a0 = ghost.alpha ghost.scripts.OnUpdate(ghost, 1)
    return string.format("%g|%g", a0, ghost.alpha)`), '0.8|0.4');
check('the backdrop is copied whole (and its pieces not as textures)',
  run(SETUP + `tip.backdrop = { bgFile = "x" } tip.bgColor = { 0.1, 0.2, 0.3, 0.75 } tip.Center = bg
    fader:Start(1) local n = 0 for _, tx in ipairs(ghost.created.Texture) do if tx.shown then n = n + 1 end end
    return tostring(ghost.backdrop == tip.backdrop) .. "|" .. ghost.bgColor[4] .. "|" .. n`), 'true|0.75|1');
check('textures that fail to copy do not pile up',
  run(SETUP + `bg.tex = nil fader:Start(1) fader:Start(1) fader:Start(1) return #ghost.created.Texture`), '1');

if (failures) {
  console.log('\n' + failures + ' check(s) failed');
  process.exit(1);
}
console.log('\nAll checks passed');
