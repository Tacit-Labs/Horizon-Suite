--[[ Horizon Suite — Custom colour picker (replaces Blizzard ColorPickerFrame). ]]
local addon = _G._HorizonSuite_Loading or _G.HorizonSuiteBeta or _G.HorizonSuite
if not addon then return end

local L = addon.L
local Def = addon.OptionsWidgetsDef  -- design tokens exported by OptionsWidgets.lua

-- Use the shared widget font setter so our text registers in the same font registry as every other
-- options widget — it then refreshes/shadows with the global dashboard font automatically.
-- Pass nil flags so it adopts Def.WidgetFontFlags and registers for OptionsWidgets_RefreshFonts.
local SafeFont = addon.OptionsWidgets_SetSafeFont or function(fs, path, size, flags)
    if fs and fs.SetFont then fs:SetFont(path, size, flags or "OUTLINE") end
end

-- The × symbols (window close + remove badge) are UI chrome, not text — keep them on a guaranteed
-- font (the game default includes the × glyph) so they render even when the user's font lacks it.
local GLYPH_FONT = (addon.GetDefaultFontPath and addon.GetDefaultFontPath()) or "Fonts\\FRIZQT__.TTF"

local PICKER_W, PICKER_H = 360, 312
local WHEEL_SIZE = 128
local VALUE_W = 24
local ALPHA_TRACK_H = 10
local ALPHA_THUMB = 14
local ALPHA_ROW_H = 32      -- opacity (label + slider) row height
local ALPHA_ROW_GAP = 16    -- gap between the value row and the opacity row
local ALPHA_SECTION_H = ALPHA_ROW_GAP + ALPHA_ROW_H  -- vertical space reclaimed when a colour has no alpha
local BODY_TOP = 40          -- wheel's offset from the frame top (below the title bar)
local SOURCE_ROW_H = 22      -- Custom / Class colour / Resource colour row
local SOURCE_SECTION_H = SOURCE_ROW_H + 8  -- extra height when the picker offers colour sources

local PRESET_COLS = 4
local PRESET_GAP = 6
local PALETTE_CAP = 6  -- max user-saved colours (class + 6 saved + "+" = 8 cells = 2 rows of 4)
-- Derived widths so the hex+RGB row and the preset grid each fill their column edge-to-edge.
local CONTENT_W = PICKER_W - 28                                            -- usable width (14px pad each side)
local FIELD_GAP = 8
-- The hex field shows 6 chars (#RRGGBB) while each R/G/B shows up to 3, so give hex a wider column
-- and split the remainder across the three number fields. This lets the value text sit comfortably
-- at a fixed compact size instead of forcing the hex font to shrink to fit an equal-quarter column.
local HEX_FIELD_W = math.floor(CONTENT_W * 0.31)
local NUM_FIELD_W = math.floor((CONTENT_W - HEX_FIELD_W - 3 * FIELD_GAP) / 3)
-- Value inputs (hex + R/G/B and their #/R/G/B labels) render at a fixed compact size, decoupled from
-- the dashboard font size, so a large dashboard font can't blow them out of their boxes. They still
-- follow the dashboard *typeface*: registering at this constant means the shared font refresh keeps
-- re-applying the current path at this size (rather than the scaled Def.LabelSize).
local VALUE_FONT_SIZE = 13
local RIGHTCOL_W = PICKER_W - 14 - (14 + (WHEEL_SIZE + VALUE_W + 24) + 14) -- right column (compare/presets) width
local PRESET_SIZE = math.floor((RIGHTCOL_W - (PRESET_COLS - 1) * PRESET_GAP) / PRESET_COLS)

local function Round(x) return math.floor(x * 255 + 0.5) end

-- A hidden FontString used purely to measure rendered text widths for the value-field auto-fit.
local measureFS
local function MeasuredWidth(path, size, flags, text)
    if not measureFS then
        measureFS = UIParent:CreateFontString(nil, "BACKGROUND")
        measureFS:Hide()
    end
    if not path or not measureFS:SetFont(path, size, flags or "") then return 0 end
    measureFS:SetText(text or "")
    return (measureFS.GetUnboundedStringWidth and measureFS:GetUnboundedStringWidth())
        or measureFS:GetStringWidth() or 0
end

-- Build a worst-case sample: `len` copies of the widest glyph in `charset` at this font/size, so the
-- fit below holds for *any* value the field can show (not just the colour currently displayed).
local function WorstCaseSample(path, size, flags, charset, len)
    local widest, widestW = charset:sub(1, 1), 0
    for i = 1, #charset do
        local c = charset:sub(i, i)
        local w = MeasuredWidth(path, size, flags, c)
        if w > widestW then widestW, widest = w, c end
    end
    return widest:rep(len)
end

-- Shrink editBox's font (down from baseSize, never below FIT_MIN_SIZE) until `sample` fits the box's
-- current text width. The options UI shares one dashboard typeface, and a wide font overflows these
-- narrow hex/RGB inputs at the base size — this keeps the value text inside its box at any font.
local FIT_MIN_SIZE = 8
local FIT_PAD = 4  -- px reserved inside the box for the EditBox cursor + a little border breathing room
local function FitEditBoxFont(editBox, sample, baseSize, widthOverride)
    if not editBox then return end
    local maxW = widthOverride or editBox:GetWidth()
    if not maxW or maxW <= 1 then return end
    maxW = maxW - FIT_PAD  -- so the glyph edge never kisses the border and the cursor stays visible
    local path, _, flags = editBox:GetFont()
    if not path then return end
    local size = baseSize or 13
    while size > FIT_MIN_SIZE and MeasuredWidth(path, size, flags, sample) > maxW do
        size = size - 1
    end
    editBox:SetFont(path, size, flags)
end

-- Wire a value EditBox so its font auto-fits its content both now and whenever its resolved width
-- changes — layout settling after the picker is shown, or the shared dashboard font swapping to a
-- wider/narrower face. OnSizeChanged hands us the new width directly, sidestepping GetWidth()
-- returning a stale (pre-layout) value in the same frame the picker is shown.
local function WireValueFit(editBox, charset, len)
    if not editBox then return end
    local function refit(_, w)
        local base = VALUE_FONT_SIZE
        local path, _, flags = editBox:GetFont()
        if not path then return end
        FitEditBoxFont(editBox, WorstCaseSample(path, base, flags, charset, len), base, w)
    end
    editBox.HorizonRefitFont = refit
    editBox:HookScript("OnSizeChanged", refit)  -- (self, width, height) → w is the resolved width
end

-- Parse a hex colour string ("ff0000", "#ff0000", "f00") to r,g,b in 0-1, or nil. (Moved here from
-- OptionsWidgets.lua; exported so anything else can reuse it.)
local function ParseHexColor(raw)
    if type(raw) ~= "string" then return nil end
    local hex = raw:gsub("^#", ""):gsub("%s+", "")
    if #hex < 3 then return nil end
    if #hex == 3 then hex = hex:gsub("(%x)(%x)(%x)", "%1%1%2%2%3%3") end
    hex = hex:sub(1, 6)
    while #hex < 6 do hex = hex .. "0" end
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)
    if not r or not g or not b then return nil end
    return r / 255, g / 255, b / 255
end
addon.ParseHexColor = ParseHexColor

-- Singleton state.
local P            -- the picker frame (built lazily)
local state = { spec = nil, r = 1, g = 1, b = 1, a = 1, hasAlpha = false, suppress = false, orig = {}, mode = "custom" }

-- Colour sources (class colour / class resource colour). A picker opened with spec.sourceKey
-- offers them; the choice is saved on OK and followed afterwards by ColorSources.lua.
local SOURCE_MODES = { "custom", "class", "resource" }
local function Sources() return addon.ColorSources end

-- Account-wide saved palette: an ordered list of hex strings at the SavedVariables root
-- (HorizonDB.customPalette), independent of profiles.
local function PaletteStore()
    local db = _G[addon.DATABASE]
    if not db then return nil end
    db.customPalette = db.customPalette or {}
    return db.customPalette
end

local function ToHex(r, g, b)
    return string.format("%02X%02X%02X", Round(r), Round(g), Round(b))
end

-- Returns an array of { r, g, b } from the stored hex list (skipping unparseable entries).
local function LoadPalette()
    local store, out = PaletteStore(), {}
    if store then
        for _, hex in ipairs(store) do
            local r, g, b = ParseHexColor(hex)
            if r then out[#out + 1] = { r, g, b } end
        end
    end
    return out
end

local function AddCurrentToPalette()
    addon.EnsureDB()
    local store = PaletteStore()
    if not store then return end
    if #store >= PALETTE_CAP then return end
    local hex = ToHex(state.r, state.g, state.b)
    for _, h in ipairs(store) do
        if type(h) == "string" and h:upper() == hex then return end  -- dedupe
    end
    store[#store + 1] = hex
    if P and P.BuildPalette then P:BuildPalette() end
end

local function RemoveFromPalette(i)
    local store = PaletteStore()
    if not store or not store[i] then return end
    table.remove(store, i)
    if P and P.BuildPalette then P:BuildPalette() end
end

-- Class swatch dismissal flag (account-wide, alongside the saved palette). When set, the
-- auto-derived class swatch is hidden from the palette row; the "+" cell offers a restore.
local function ClassSwatchHidden()
    local db = _G[addon.DATABASE]
    return db and db.hideClassColorSwatch == true
end

local function SetClassSwatchHidden(hidden)
    addon.EnsureDB()
    local db = _G[addon.DATABASE]
    if not db then return end
    db.hideClassColorSwatch = hidden or nil  -- store nil when shown to keep SV tidy
    if P and P.BuildPalette then P:BuildPalette() end
end

-- Persisted picker position (account-wide, alongside the saved palette), so a dragged picker reopens
-- where the user left it instead of recentring. Stored as a plain point/relPoint/offset table; always
-- restored relative to UIParent (the frame's parent and the space it's dragged within).
local function SavedPickerPoint()
    local db = _G[addon.DATABASE]
    return db and db.colorPickerPos
end

local function SavePickerPoint(frame)
    if not frame then return end
    addon.EnsureDB()
    local db = _G[addon.DATABASE]
    if not db then return end
    local point, _, relPoint, x, y = frame:GetPoint(1)
    if not point then return end
    db.colorPickerPos = { point = point, relPoint = relPoint or point, x = x or 0, y = y or 0 }
end

-- The player's class colour (ungated — always available as a quick-pick).
local function PlayerClassColor()
    local _, classFile = UnitClass("player")
    if not classFile then return nil end
    local cc = C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile)
    if cc then return cc.r, cc.g, cc.b end
    local rc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if rc then return rc.r, rc.g, rc.b end
    return nil
end

local function FireChange()
    local s = state.spec
    if s and s.onChange then s.onChange(state.r, state.g, state.b, state.a) end
end

local function ConfirmClose()
    if not P then return end
    state.confirmed = true
    addon._colorPickerLive = nil  -- commit: let the option's heavy refresh run now
    local s = state.spec
    -- Save the colour source first, so the option's refresh below already sees it.
    if s and s.sourceKey and Sources() then
        Sources().Set(s.sourceKey, state.mode ~= "custom" and state.mode or nil)
    end
    if s and s.onConfirm then s.onConfirm(state.r, state.g, state.b, state.a) end
    P:Hide()
end

local function CancelClose()
    if not P then return end
    P:Hide()   -- OnHide fires onCancel because confirmed is false
end

local function EnsurePicker()
    if P then return P end

    local f = CreateFrame("Frame", "HorizonColorPicker", UIParent, "BackdropTemplate")
    f:SetSize(PICKER_W, PICKER_H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)  -- keep on-screen while dragging (and guard a stale saved position)
    f:Hide()
    if f.SetBackdrop and addon.OptionsWidgetsSectionCardBackdrop then
        f:SetBackdrop(addon.OptionsWidgetsSectionCardBackdrop)
        f:SetBackdropColor(Def.SectionCardBg[1], Def.SectionCardBg[2], Def.SectionCardBg[3], Def.SectionCardBg[4] or 1)
        f:SetBackdropBorderColor(Def.SectionCardBorder[1], Def.SectionCardBorder[2], Def.SectionCardBorder[3], 1)
    end

    -- Title bar (drag handle) + close button.
    local titleText = f:CreateFontString(nil, "OVERLAY")
    SafeFont(titleText, Def.FontPath, Def.HeaderSize or 16, nil)
    titleText:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
    titleText:SetText((L and L["COLOR_PICKER_TITLE"]) or "Choose a colour")
    titleText:SetTextColor(Def.TextColorTitleBar[1], Def.TextColorTitleBar[2], Def.TextColorTitleBar[3], 1)

    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT", 0, 0); drag:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, 0); drag:SetHeight(34)
    drag:EnableMouse(true); drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() f:StartMoving() end)
    drag:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePickerPoint(f) end)

    local close = CreateFrame("Button", nil, f)
    close:SetSize(20, 20); close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
    close:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
    local cx = close:CreateFontString(nil, "OVERLAY")
    cx:SetFont(GLYPH_FONT, 16, "OUTLINE"); cx:SetPoint("CENTER"); cx:SetText("\195\151") -- ×
    cx:SetTextColor(Def.TextColorSection[1], Def.TextColorSection[2], Def.TextColorSection[3], 1)
    close:SetScript("OnClick", function() CancelClose() end)

    -- Divider under the title bar.
    local titleDivider = f:CreateTexture(nil, "ARTWORK")
    titleDivider:SetHeight(1)
    titleDivider:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -34)
    titleDivider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -34)
    titleDivider:SetColorTexture(Def.SectionCardBorder[1], Def.SectionCardBorder[2], Def.SectionCardBorder[3], 0.6)

    -- Esc closes (cancel). Registered as a special frame.
    f:SetScript("OnKeyDown", function(_, key) if key == "ESCAPE" then CancelClose() end end)
    f:SetPropagateKeyboardInput(true)
    tinsert(UISpecialFrames, "HorizonColorPicker")

    -- Colour source row: Custom / Class colour / Resource colour (only with spec.sourceKey).
    local sourceRow = CreateFrame("Frame", nil, f)
    sourceRow:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -BODY_TOP)
    sourceRow:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    sourceRow:SetHeight(SOURCE_ROW_H)
    sourceRow:Hide()
    f.sourceRow = sourceRow
    f.sourceButtons = {}
    local SOURCE_LABELS = {
        custom   = { "COLOR_SOURCE_CUSTOM",   "Custom",          "COLOR_SOURCE_CUSTOM_TIP",   "A fixed colour you choose." },
        class    = { "COLOR_SOURCE_CLASS",    "Class",    "COLOR_SOURCE_CLASS_TIP",    "Follows your class colour on every character that uses this profile." },
        resource = { "COLOR_SOURCE_RESOURCE", "Resource", "COLOR_SOURCE_RESOURCE_TIP", "Follows the colour of your current power bar (mana, rage, energy and so on), including shapeshifts and spec changes." },
    }
    local function Text(key, fallback)
        local v = L and rawget(L, key)
        if v == nil and L then
            local ok, got = pcall(function() return L[key] end)
            if ok and got ~= key then v = got end
        end
        return v or fallback
    end
    local SOURCE_GAP = 6
    local nSources = #SOURCE_MODES
    local srcW = math.floor((CONTENT_W - (nSources - 1) * SOURCE_GAP) / nSources)
    for i, mode in ipairs(SOURCE_MODES) do
        local lab = SOURCE_LABELS[mode]
        local b = CreateFrame("Button", nil, sourceRow)
        b:SetSize(srcW, SOURCE_ROW_H)
        b:SetPoint("TOPLEFT", sourceRow, "TOPLEFT", (i - 1) * (srcW + SOURCE_GAP), 0)
        local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(b); b.bg = bg
        if addon.CreateBorder then addon.CreateBorder(b, Def.InputBorder) end
        local hi = b:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(b); hi:SetColorTexture(1, 1, 1, 0.06)
        -- A dot of the colour the source gives now (class/resource only).
        if mode ~= "custom" then
            local dot = b:CreateTexture(nil, "ARTWORK")
            dot:SetSize(8, 8); dot:SetPoint("LEFT", b, "LEFT", 6, 0)
            b.dot = dot
        end
        local t = b:CreateFontString(nil, "OVERLAY")
        SafeFont(t, Def.FontPath, VALUE_FONT_SIZE, nil)
        t:SetPoint("LEFT", b, "LEFT", b.dot and 18 or 6, 0); t:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        t:SetJustifyH(b.dot and "LEFT" or "CENTER"); t:SetWordWrap(false)
        t:SetText(Text(lab[1], lab[2]))
        b.text = t
        b.mode = mode
        b:SetScript("OnClick", function() if f.SelectSource then f:SelectSource(mode) end end)
        b:SetScript("OnEnter", function()
            GameTooltip:SetOwner(b, "ANCHOR_TOP")
            GameTooltip:SetText(Text(lab[1], lab[2]), 1, 1, 1, 1, true)
            GameTooltip:AddLine(Text(lab[3], lab[4]), 0.8, 0.8, 0.8, true)
            if b.unavailable then
                GameTooltip:AddLine(Text("COLOR_SOURCE_UNAVAILABLE", "Not available for this character."), 1, 0.4, 0.4, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.sourceButtons[i] = b
    end

    -- Paint the source buttons: the chosen one in the accent, unavailable ones faded.
    function f:RefreshSources()
        if not sourceRow:IsShown() then return end
        local src = Sources()
        for _, b in ipairs(f.sourceButtons) do
            local selected = (state.mode == b.mode)
            local ac, ib = Def.AccentColor, Def.InputBg
            if selected then b.bg:SetColorTexture(ac[1] * 0.5, ac[2] * 0.5, ac[3] * 0.6, 1)
            else b.bg:SetColorTexture(ib[1], ib[2], ib[3], ib[4]) end
            local tc = selected and Def.TextColorTitleBar or Def.TextColorLabel
            b.text:SetTextColor(tc[1], tc[2], tc[3], 1)
            b.unavailable = false
            if b.dot then
                local r, g, bb
                if src then r, g, bb = src.Resolve(b.mode) end
                b.unavailable = (r == nil)
                if r then b.dot:SetColorTexture(r, g, bb, 1) else b.dot:SetColorTexture(0.3, 0.3, 0.3, 1) end
            end
            b:SetAlpha(b.unavailable and 0.45 or 1)
        end
    end

    -- Choose a colour source. Class/resource set the colour to what the source gives now.
    function f:SelectSource(mode)
        if mode == "custom" then
            state.mode = "custom"
            f:RefreshSources()
            return
        end
        local src = Sources()
        local r, g, b
        if src then r, g, b = src.Resolve(mode) end
        if not r then return end
        state.mode = mode
        state.r, state.g, state.b = r, g, b
        state.suppress = true  -- keep OnColorSelect from flipping the mode back to custom
        f.colorSelect:SetColorRGB(r, g, b)
        state.suppress = false
        f:Refresh()
        FireChange()
    end

    -- Lay the body out below the title bar, leaving room for the source row when it shows.
    function f:PlaceBody(showSources)
        sourceRow:SetShown(showSources and true or false)
        f.colorSelect:ClearAllPoints()
        f.colorSelect:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -(BODY_TOP + (showSources and SOURCE_SECTION_H or 0)))
    end

    -- ColorSelect: hue/sat wheel + value bar.
    local cs = CreateFrame("ColorSelect", nil, f)
    cs:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -BODY_TOP)  -- moved down by PlaceBody when sources show
    cs:SetSize(WHEEL_SIZE + VALUE_W + 24, WHEEL_SIZE)

    -- SPIKE: ColorSelect paints the wheel/value art itself; here we hand it created Texture objects.
    -- If the wheel/value renders blank in-game, the alternative is passing a texture *path string*
    -- to SetColorWheelTexture / SetColorValueTexture instead of a Texture object.
    local wheel = cs:CreateTexture(nil, "OVERLAY")
    wheel:SetSize(WHEEL_SIZE, WHEEL_SIZE)
    wheel:SetPoint("TOPLEFT", cs, "TOPLEFT", 0, -7)
    cs:SetColorWheelTexture(wheel)
    -- Circular mask softens the wheel's aliased rim.
    local wheelMask = cs:CreateMaskTexture(nil, "OVERLAY")
    wheelMask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    wheelMask:SetAllPoints(wheel)
    wheel:AddMaskTexture(wheelMask)

    -- Clean solid markers (the Blizzard UI-ColorPicker-Buttons sprite sheet drew a stray blob).
    local wheelThumb = cs:CreateTexture(nil, "OVERLAY")
    wheelThumb:SetSize(12, 12); wheelThumb:SetColorTexture(1, 1, 1, 0.95)
    cs:SetColorWheelThumbTexture(wheelThumb)
    -- Circular mask makes the wheel marker a clean circle (not a solid square).
    local wheelThumbMask = cs:CreateMaskTexture(nil, "OVERLAY")
    wheelThumbMask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    wheelThumbMask:SetAllPoints(wheelThumb)
    wheelThumb:AddMaskTexture(wheelThumbMask)

    local value = cs:CreateTexture(nil, "OVERLAY")
    value:SetSize(VALUE_W, WHEEL_SIZE)
    value:SetPoint("TOPLEFT", wheel, "TOPRIGHT", 16, 0)
    cs:SetColorValueTexture(value)

    local valueThumb = cs:CreateTexture(nil, "OVERLAY")
    valueThumb:SetSize(VALUE_W + 6, 4); valueThumb:SetColorTexture(1, 1, 1, 0.95)
    cs:SetColorValueThumbTexture(valueThumb)

    cs:SetScript("OnColorSelect", function(_, r, g, b)
        if state.suppress then return end
        state.r, state.g, state.b = r, g, b
        state.mode = "custom"  -- any hand-picked colour (wheel, hex, RGB, palette, Reset) is fixed
        if P and P.Refresh then P:Refresh() end
        FireChange()
    end)

    -- New (live) vs Current (original) comparison.
    local cmp = CreateFrame("Frame", nil, f)
    cmp:SetPoint("TOPLEFT", cs, "TOPRIGHT", 14, -2)
    cmp:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    cmp:SetHeight(26)
    local newSw = cmp:CreateTexture(nil, "ARTWORK")
    newSw:SetPoint("TOPLEFT", cmp, "TOPLEFT", 0, 0)
    newSw:SetPoint("BOTTOM", cmp, "BOTTOM", 0, 0)
    newSw:SetPoint("RIGHT", cmp, "CENTER", 0, 0)
    local oldSw = cmp:CreateTexture(nil, "ARTWORK")
    oldSw:SetPoint("TOPLEFT", newSw, "TOPRIGHT", 0, 0)
    oldSw:SetPoint("BOTTOMRIGHT", cmp, "BOTTOMRIGHT", 0, 0)
    if addon.CreateBorder then addon.CreateBorder(cmp, Def.InputBorder) end
    f.newSwatch = newSw
    f.oldSwatch = oldSw

    -- Hex input.
    local hexWrap = CreateFrame("Frame", nil, f)
    hexWrap:SetSize(HEX_FIELD_W, 22)
    hexWrap:SetPoint("TOPLEFT", cs, "BOTTOMLEFT", 0, -16)  -- combined hex + R/G/B row below the wheel
    local hexBg = hexWrap:CreateTexture(nil, "BACKGROUND")
    hexBg:SetAllPoints(hexWrap)
    hexBg:SetColorTexture(Def.InputBg[1], Def.InputBg[2], Def.InputBg[3], Def.InputBg[4])
    if addon.CreateBorder then addon.CreateBorder(hexWrap, Def.InputBorder) end
    local hexHash = hexWrap:CreateFontString(nil, "OVERLAY")
    SafeFont(hexHash, Def.FontPath, VALUE_FONT_SIZE, nil)
    hexHash:SetPoint("LEFT", hexWrap, "LEFT", 6, 0); hexHash:SetText("#")
    hexHash:SetTextColor(Def.TextColorSection[1], Def.TextColorSection[2], Def.TextColorSection[3], 1)
    local hex = CreateFrame("EditBox", nil, hexWrap)
    hex:SetPoint("LEFT", hexHash, "RIGHT", 4, 0); hex:SetPoint("RIGHT", hexWrap, "RIGHT", -4, 0)
    hex:SetHeight(20); hex:SetAutoFocus(false); hex:SetMaxLetters(6)
    SafeFont(hex, Def.FontPath, VALUE_FONT_SIZE, nil)
    hex:SetTextColor(Def.TextColorLabel[1], Def.TextColorLabel[2], Def.TextColorLabel[3], 1)
    local function commitHex(self)
        local r, g, b = ParseHexColor(self:GetText())
        if r then f.colorSelect:SetColorRGB(r, g, b) end  -- OnColorSelect refreshes + fires change
        self:ClearFocus()
    end
    hex:SetScript("OnEnterPressed", commitHex)
    hex:SetScript("OnEditFocusLost", commitHex)
    hex:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Refresh() end)
    f.hex = hex

    -- R/G/B 0-255 fields.
    local function makeNumField(labelText, anchorTo)
        local wrap = CreateFrame("Frame", nil, f)
        wrap:SetSize(NUM_FIELD_W, 22)
        if anchorTo then wrap:SetPoint("LEFT", anchorTo, "RIGHT", FIELD_GAP, 0)
        else wrap:SetPoint("LEFT", hexWrap, "RIGHT", FIELD_GAP, 0) end  -- R right of hex, same line
        local lab = wrap:CreateFontString(nil, "OVERLAY")
        SafeFont(lab, Def.FontPath, VALUE_FONT_SIZE, nil)
        lab:SetPoint("LEFT", wrap, "LEFT", 0, 0); lab:SetText(labelText)
        lab:SetTextColor(Def.TextColorSection[1], Def.TextColorSection[2], Def.TextColorSection[3], 1)
        local boxWrap = CreateFrame("Frame", nil, wrap)
        boxWrap:SetPoint("LEFT", lab, "RIGHT", 4, 0); boxWrap:SetPoint("RIGHT", wrap, "RIGHT", 0, 0)
        boxWrap:SetHeight(20)
        local bg = boxWrap:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(boxWrap)
        bg:SetColorTexture(Def.InputBg[1], Def.InputBg[2], Def.InputBg[3], Def.InputBg[4])
        if addon.CreateBorder then addon.CreateBorder(boxWrap, Def.InputBorder) end
        local box = CreateFrame("EditBox", nil, boxWrap)
        box:SetPoint("TOPLEFT", 4, 0); box:SetPoint("BOTTOMRIGHT", -4, 0)
        box:SetAutoFocus(false); box:SetNumeric(true); box:SetMaxLetters(3); box:SetJustifyH("CENTER")
        SafeFont(box, Def.FontPath, VALUE_FONT_SIZE, nil)
        box:SetTextColor(Def.TextColorLabel[1], Def.TextColorLabel[2], Def.TextColorLabel[3], 1)
        return box
    end
    local rBox = makeNumField("R", nil)
    local gBox = makeNumField("G", rBox:GetParent():GetParent())
    local bBox = makeNumField("B", gBox:GetParent():GetParent())

    local function commitRGB()
        local r = math.min(255, math.max(0, tonumber(rBox:GetText()) or Round(state.r)))
        local g = math.min(255, math.max(0, tonumber(gBox:GetText()) or Round(state.g)))
        local b = math.min(255, math.max(0, tonumber(bBox:GetText()) or Round(state.b)))
        f.colorSelect:SetColorRGB(r / 255, g / 255, b / 255)  -- OnColorSelect refreshes + fires change
    end
    for _, box in ipairs({ rBox, gBox, bBox }) do
        box:SetScript("OnEnterPressed", function(self) commitRGB(); self:ClearFocus() end)
        box:SetScript("OnEditFocusLost", function() commitRGB() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Refresh() end)
    end
    f.rBox, f.gBox, f.bBox = rBox, gBox, bBox

    -- Auto-fit the value fonts to their boxes (hex shows 6 chars, R/G/B up to 3) so a wide dashboard
    -- font never overflows. Driven by OnSizeChanged so it uses the real resolved width, not a stale one.
    WireValueFit(f.hex, "0123456789ABCDEF", 6)
    WireValueFit(f.rBox, "0123456789", 3)
    WireValueFit(f.gBox, "0123456789", 3)
    WireValueFit(f.bBox, "0123456789", 3)

    -- Alpha row (shown only when hasAlpha).
    local alphaRow = CreateFrame("Frame", nil, f)
    alphaRow:SetPoint("TOPLEFT", hexWrap, "BOTTOMLEFT", 0, -ALPHA_ROW_GAP)
    alphaRow:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    alphaRow:SetHeight(ALPHA_ROW_H)
    local alphaLbl = alphaRow:CreateFontString(nil, "OVERLAY")
    SafeFont(alphaLbl, Def.FontPath, Def.LabelSize, nil)
    alphaLbl:SetPoint("TOPLEFT", alphaRow, "TOPLEFT", 0, 0); alphaLbl:SetText((L and L["OPACITY"]) or "Opacity")
    alphaLbl:SetTextColor(Def.TextColorSection[1], Def.TextColorSection[2], Def.TextColorSection[3], 1)
    local alphaPct = alphaRow:CreateFontString(nil, "OVERLAY")
    SafeFont(alphaPct, Def.FontPath, Def.LabelSize, nil)
    alphaPct:SetPoint("TOPRIGHT", alphaRow, "TOPRIGHT", 0, 0)
    alphaPct:SetTextColor(Def.TextColorLabel[1], Def.TextColorLabel[2], Def.TextColorLabel[3], 1)
    local aTrack = CreateFrame("Frame", nil, alphaRow)
    aTrack:SetPoint("BOTTOMLEFT", alphaRow, "BOTTOMLEFT", 0, 0)
    aTrack:SetPoint("BOTTOMRIGHT", alphaRow, "BOTTOMRIGHT", 0, 0)
    aTrack:SetHeight(ALPHA_TRACK_H)
    local aFill = aTrack:CreateTexture(nil, "ARTWORK")
    aFill:SetAllPoints(aTrack)
    local aThumb = CreateFrame("Button", nil, aTrack)
    aThumb:SetSize(ALPHA_THUMB, ALPHA_THUMB)
    local aThumbTex = aThumb:CreateTexture(nil, "OVERLAY")
    aThumbTex:SetAllPoints(aThumb); aThumbTex:SetColorTexture(1, 1, 1, 0.98)

    local function alphaTravel() return aTrack:GetWidth() - ALPHA_THUMB end
    local function placeAlpha()
        aThumb:ClearAllPoints()
        aThumb:SetPoint("CENTER", aTrack, "LEFT", ALPHA_THUMB / 2 + state.a * alphaTravel(), 0)
        aFill:SetColorTexture(state.r, state.g, state.b, 0.85)
        alphaPct:SetText(math.floor(state.a * 100 + 0.5) .. "%")
    end
    aThumb:SetScript("OnMouseDown", function()
        aThumb:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then aThumb:SetScript("OnUpdate", nil) return end
            local scale = aTrack:GetEffectiveScale()
            local x = (GetCursorPosition() / scale) - aTrack:GetLeft()
            local n = math.max(0, math.min(1, (x - ALPHA_THUMB / 2) / alphaTravel()))
            state.a = n
            placeAlpha()
            f.newSwatch:SetColorTexture(state.r, state.g, state.b, state.a)
            FireChange()
        end)
    end)
    f.alphaRow = alphaRow
    f.placeAlpha = placeAlpha

    -- Palette grid beside the wheel: class colour (auto) + saved colours (hover-× to remove) + "+".
    local paletteRow = CreateFrame("Frame", nil, f)
    paletteRow:SetPoint("TOPLEFT", cmp, "BOTTOMLEFT", 0, -10)
    paletteRow:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    paletteRow:SetHeight(PRESET_SIZE * 2 + PRESET_GAP)
    f.paletteRow = paletteRow
    f.paletteButtons = {}
    local function paletteButton(i)
        local b = f.paletteButtons[i]
        if b then return b end
        b = CreateFrame("Button", nil, paletteRow)
        b:SetSize(PRESET_SIZE, PRESET_SIZE)
        local col = (i - 1) % PRESET_COLS
        local row = math.floor((i - 1) / PRESET_COLS)
        b:SetPoint("TOPLEFT", paletteRow, "TOPLEFT", col * (PRESET_SIZE + PRESET_GAP), -row * (PRESET_SIZE + PRESET_GAP))
        local tex = b:CreateTexture(nil, "ARTWORK"); tex:SetAllPoints(b); b.tex = tex
        if addon.CreateBorder then addon.CreateBorder(b, Def.InputBorder) end
        -- "+" glyph (shown on the add cell only).
        local plus = b:CreateFontString(nil, "OVERLAY")
        SafeFont(plus, Def.FontPath, 16, nil)
        plus:SetPoint("CENTER", b, "CENTER", 0, 0); plus:SetText("+")
        plus:SetTextColor(Def.TextColorSection[1], Def.TextColorSection[2], Def.TextColorSection[3], 1)
        plus:Hide(); b.plus = plus
        -- × remove badge (saved cells only); a child button inside the swatch corner.
        local xbadge = CreateFrame("Button", nil, b)
        xbadge:SetSize(13, 13)
        xbadge:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
        xbadge:SetFrameLevel(b:GetFrameLevel() + 5)
        local xbg = xbadge:CreateTexture(nil, "BACKGROUND"); xbg:SetAllPoints(xbadge)
        xbg:SetColorTexture(0.75, 0.22, 0.17, 1)
        local xtx = xbadge:CreateFontString(nil, "OVERLAY")
        xtx:SetFont(GLYPH_FONT, 10, "OUTLINE")
        xtx:SetAllPoints(xbadge)
        xtx:SetJustifyH("CENTER"); xtx:SetJustifyV("MIDDLE")
        xtx:SetText("\195\151")
        xtx:SetTextColor(1, 1, 1, 1)
        xbadge:Hide(); b.xbadge = xbadge
        local function hideBadgeIfAway()
            if not (b:IsMouseOver() or xbadge:IsMouseOver()) then xbadge:Hide() end
        end
        xbadge:SetScript("OnClick", function()
            if b._kind == "class" then
                SetClassSwatchHidden(true)        -- hide the auto class swatch (restorable via "+")
            elseif b._index then
                RemoveFromPalette(b._index)
            end
        end)
        xbadge:SetScript("OnLeave", hideBadgeIfAway)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, mouseButton)
            if b._kind == "add" then
                if mouseButton == "RightButton" then
                    if ClassSwatchHidden() then SetClassSwatchHidden(false) end  -- restore class swatch
                else
                    AddCurrentToPalette()
                end
            elseif b._color then
                f.colorSelect:SetColorRGB(b._color[1], b._color[2], b._color[3])  -- OnColorSelect refreshes + fires
            end
        end)
        b:SetScript("OnEnter", function()
            if b._kind == "saved" or b._kind == "class" then
                xbadge:Show()
            elseif b._kind == "add" then
                GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
                GameTooltip:SetText((L and L["COLOR_SAVE_CURRENT"]) or "Save current colour", 1, 1, 1, 1, true)
                if ClassSwatchHidden() then
                    GameTooltip:AddLine((L and L["COLOR_RESTORE_CLASS"]) or "Right-click: restore class colour", 0.7, 0.7, 0.7, true)
                end
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide(); hideBadgeIfAway() end)
        f.paletteButtons[i] = b
        return b
    end
    function f:BuildPalette()
        local cells = {}
        local classHidden = ClassSwatchHidden()
        local cr, cg, cb = PlayerClassColor()
        if cr and not classHidden then cells[#cells + 1] = { kind = "class", color = { cr, cg, cb } } end
        local saved = LoadPalette()
        for idx = 1, #saved do
            cells[#cells + 1] = { kind = "saved", color = saved[idx], index = idx }
        end
        -- Keep the "+" cell when the class swatch is hidden (with a class colour to restore), so the
        -- restore right-click stays reachable even once the saved palette is at its cap.
        if #saved < PALETTE_CAP or (classHidden and cr) then cells[#cells + 1] = { kind = "add" } end
        for i = 1, #cells do
            local cell = cells[i]
            local b = paletteButton(i)
            b._kind = cell.kind
            b._index = cell.index
            b._color = cell.color
            b.xbadge:Hide()
            if cell.kind == "add" then
                b.tex:SetColorTexture(Def.InputBg[1], Def.InputBg[2], Def.InputBg[3], Def.InputBg[4])
                b.plus:Show()
            else
                b.tex:SetColorTexture(cell.color[1], cell.color[2], cell.color[3], 1)
                b.plus:Hide()
            end
            b:Show()
        end
        for i = #cells + 1, #f.paletteButtons do f.paletteButtons[i]:Hide() end
    end

    -- Footer buttons.
    local function makeButton(text, primary)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(72, 24)
        local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(b)
        if primary then bg:SetColorTexture(Def.AccentColor[1] * 0.5, Def.AccentColor[2] * 0.5, Def.AccentColor[3] * 0.6, 1)
        else bg:SetColorTexture(Def.InputBg[1], Def.InputBg[2], Def.InputBg[3], Def.InputBg[4]) end
        if addon.CreateBorder then addon.CreateBorder(b, primary and Def.AccentColor or Def.InputBorder) end
        local hi = b:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints(b); hi:SetColorTexture(1, 1, 1, 0.08)
        local t = b:CreateFontString(nil, "OVERLAY")
        SafeFont(t, Def.FontPath, Def.LabelSize, nil); t:SetPoint("CENTER"); t:SetText(text)
        t:SetTextColor(Def.TextColorLabel[1], Def.TextColorLabel[2], Def.TextColorLabel[3], 1)
        return b
    end

    local okBtn = makeButton((OKAY) or "OK", true)
    okBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
    okBtn:SetScript("OnClick", function() ConfirmClose() end)
    local cancelBtn = makeButton((CANCEL) or "Cancel", false)
    cancelBtn:SetPoint("RIGHT", okBtn, "LEFT", -8, 0)
    cancelBtn:SetScript("OnClick", function() CancelClose() end)
    local resetBtn = makeButton((RESET) or "Reset", false)
    resetBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
    resetBtn:SetScript("OnClick", function()
        local d = state.spec and state.spec.default
        if not d then return end
        if state.hasAlpha and type(d[4]) == "number" then
            state.a = d[4]
            if f.placeAlpha then f.placeAlpha() end
        end
        f.colorSelect:SetColorRGB(d[1], d[2], d[3])  -- OnColorSelect refreshes + fires change
    end)

    -- Fire onCancel when hidden without an explicit confirm (Cancel / ✕ / Esc). Placed after the
    -- initial f:Hide() above so it never fires during construction.
    f:SetScript("OnHide", function()
        addon._colorPickerLive = nil  -- leave live mode; the cancel restore below gets a full refresh
        if not state.confirmed then
            local s = state.spec
            if s and s.onCancel then s.onCancel() end
        end
    end)

    f.colorSelect = cs
    function f:Refresh()
        local a = state.hasAlpha and state.a or 1
        f.newSwatch:SetColorTexture(state.r, state.g, state.b, a)
        if f.hex and not f.hex:HasFocus() then
            f.hex:SetText(string.format("%02X%02X%02X", Round(state.r), Round(state.g), Round(state.b)))
        end
        if f.rBox and not f.rBox:HasFocus() then f.rBox:SetText(Round(state.r)) end
        if f.gBox and not f.gBox:HasFocus() then f.gBox:SetText(Round(state.g)) end
        if f.bBox and not f.bBox:HasFocus() then f.bBox:SetText(Round(state.b)) end
        if state.hasAlpha and f.placeAlpha then f.placeAlpha() end
        if f.RefreshSources then f:RefreshSources() end
    end

    -- Re-fit the hex + R/G/B value fonts so their widest possible content always fits the box. Run
    -- after the shared font refresh has applied the current dashboard typeface (see OpenColorPicker);
    -- OnSizeChanged then corrects it once the boxes resolve their real width.
    function f:FitValueFonts()
        for _, box in ipairs({ f.hex, f.rBox, f.gBox, f.bBox }) do
            if box.HorizonRefitFont then box.HorizonRefitFont() end
        end
    end

    -- The value fonts are pinned to a fixed size, but the shared font refresh re-applies that size
    -- (at the new typeface) whenever the dashboard font changes — re-fit afterwards, while the picker
    -- is open, so a wide face still shrinks to fit instead of being left blown up until the next open.
    -- EnsurePicker runs once (singleton), so this installs the hook a single time.
    if _G.OptionsWidgets_RefreshFonts then
        hooksecurefunc("OptionsWidgets_RefreshFonts", function()
            if P and P:IsShown() then P:FitValueFonts() end
        end)
    end
    P = f
    return P
end

function addon.OpenColorPicker(spec)
    local f = EnsurePicker()
    state.spec = spec or {}
    state.confirmed = false
    addon._colorPickerLive = true  -- live mode: option setters skip the heavy refresh while dragging
    state.hasAlpha = spec.hasAlpha and true or false
    state.r, state.g, state.b = spec.r or 1, spec.g or 1, spec.b or 1
    state.a = state.hasAlpha and (spec.a or 1) or 1
    state.orig = { r = state.r, g = state.g, b = state.b, a = state.a }
    -- Colour source: offered when the caller names where the choice is kept (spec.sourceKey).
    local showSources = (type(spec.sourceKey) == "string" and Sources() ~= nil)
    state.mode = (showSources and Sources().Get(spec.sourceKey)) or "custom"
    f:PlaceBody(showSources)
    f.oldSwatch:SetColorTexture(state.r, state.g, state.b, state.a)
    state.suppress = true
    f.colorSelect:SetColorRGB(state.r, state.g, state.b)
    state.suppress = false
    if f.Refresh then f:Refresh() end
    f.alphaRow:SetShown(state.hasAlpha)
    -- Collapse the frame when there's no opacity slider so the footer sits just below the value row,
    -- instead of leaving the (hidden) alpha row's space as dead air.
    f:SetHeight((state.hasAlpha and PICKER_H or (PICKER_H - ALPHA_SECTION_H)) + (showSources and SOURCE_SECTION_H or 0))
    if state.hasAlpha and f.placeAlpha then f.placeAlpha() end
    f:BuildPalette()
    -- The picker is a singleton (built once), so unlike per-open widgets it won't have picked up a
    -- font change since it was built. Re-apply the current dashboard font via the shared refresh so
    -- our registered fontstrings match the rest of the options UI every time it opens.
    if _G.OptionsWidgets_RefreshFonts then _G.OptionsWidgets_RefreshFonts() end
    -- Restore the last dragged position if the user moved the picker before; otherwise centre it.
    f:ClearAllPoints()
    local pos = SavedPickerPoint()
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    f:Show(); f:Raise()
    -- After the dashboard typeface is applied and the frame is laid out, shrink the value fonts so
    -- the hex/RGB text always fits inside its box (a wide custom font overflows at the base size).
    if f.FitValueFonts then f:FitValueFonts() end
end
