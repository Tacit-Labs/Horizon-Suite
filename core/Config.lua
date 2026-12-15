--[[
    Horizon Suite — Config
    Constants, colors, fonts, labels, and group order. Loaded after Utilities, before Core.
]]

local addon = _G.HorizonSuite
if not addon then return end
local L = addon.L
-- ============================================================================
-- CONFIGURATION (constants, colors, fonts, labels, group order)
-- ============================================================================
addon.ICON_PATH = "Interface\\AddOns\\HorizonSuite\\Docs\\Branding\\HorizonLogo"
addon.ICON_PATH_FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"

addon.HEADER_SIZE     = 16
addon.TITLE_SIZE      = 13
addon.OBJ_SIZE        = 11

addon.POOL_SIZE       = 50
-- Objective lines per tracker row (FontString pool). Recipes can exceed the old cap of 7 when
-- choice-slot headers + variants, optional/finishing sections, and prefix lines (craft count, quality) stack.
addon.MAX_OBJECTIVES  = 16

addon.PANEL_WIDTH     = 260
addon.PANEL_X         = -40
addon.PANEL_Y         = -100
addon.PADDING              = 14
addon.CONTENT_RIGHT_PADDING = 1
addon.HEADER_HEIGHT         = 28
addon.MINIMAL_HEADER_HEIGHT = 24  -- Super-minimal mode bar height (chevron + O)
addon.DIVIDER_HEIGHT  = 2
addon.TITLE_SPACING   = 10
addon.OBJ_SPACING     = 2
-- Objective indent is relative to the title's left padding.
-- With a 4px title pad, OBJ_INDENT=8 yields objectives at +12px from entry left.
addon.OBJ_INDENT      = 8
addon.COMPACT_TITLE_SPACING = 4
addon.COMPACT_OBJ_SPACING   = 1
addon.COMPACT_OBJ_INDENT    = 8
addon.SPACED_TITLE_SPACING  = 12
addon.SPACED_OBJ_SPACING    = 3

-- Single source of truth for spacing presets. All spacing getters resolve from here when not in Custom mode.
addon.SPACING_PRESETS = {
    default = {
        titleSpacing = 8,
        objSpacing = 2,
        titleToContentSpacing = 2,
        sectionSpacing = 10,
        sectionToEntryGap = 6,
        headerToContentGap = 6,
    },
    compact = {
        titleSpacing = 4,
        objSpacing = 1,
        titleToContentSpacing = 1,
        sectionSpacing = 8,
        sectionToEntryGap = 4,
        headerToContentGap = 6,
    },
    spaced = {
        titleSpacing = 12,
        objSpacing = 3,
        titleToContentSpacing = 3,
        sectionSpacing = 12,
        sectionToEntryGap = 8,
        headerToContentGap = 8,
    },
}
-- Delve-specific spacing (slightly more room between entries and objectives).
addon.DELVE_ENTRY_SPACING   = 12
addon.DELVE_OBJ_SPACING     = 4
addon.MIN_HEIGHT      = 50

-- Frame strata the Focus panel may be assigned to, lowest first. The list stops
-- at HIGH on purpose: DIALOG and above would draw the tracker over static
-- popups, the Axis dashboard and tooltips, so a player could end up with a
-- confirmation dialog they cannot read hidden behind their quest list.
addon.FOCUS_STRATA_DEFAULT = "MEDIUM"
addon.FOCUS_STRATA_ORDER   = { "BACKGROUND", "LOW", "MEDIUM", "HIGH" }
addon.FOCUS_STRATA_VALID   = { BACKGROUND = true, LOW = true, MEDIUM = true, HIGH = true }

addon.MAX_CONTENT_HEIGHT = 480
addon.SCROLL_STEP        = 30

addon.ITEM_BTN_SIZE   = 26
addon.ITEM_BTN_OFFSET = 4

addon.QUEST_TYPE_ICON_SIZE = 16
addon.QUEST_TYPE_ICON_GAP  = 4
addon.ICON_COLUMN_WIDTH    = addon.QUEST_TYPE_ICON_SIZE + addon.QUEST_TYPE_ICON_GAP
addon.BAR_LEFT_OFFSET      = 9
addon.TRACKED_OTHER_ZONE_ICON_SIZE = 12
addon.WQ_TIMER_BAR_HEIGHT = 6
addon.SCENARIO_TIMER_BAR_SLOTS = 5
addon.LFG_BTN_SIZE        = 26   -- Join Group button size (right-side column for group quests)
addon.LFG_BTN_GAP         = 4    -- gap between text content and LFG button column
addon.AH_BTN_SIZE         = 18   -- Auctionator search button (right-side gutter, recipe entries)
addon.DELVE_TIER_ATLAS = "delves-scenario-flag"  -- Blizzard atlas for Delve tier/flag (TierFrame.Flag)
addon.DELVE_LIFE_EMBED_SIZE = 13                 -- |T icon :H:W|t size for delve lives strip in tracker title row

-- Runtime values overwritten in Focus ApplyTypography from saved shadow settings.
addon.SHADOW_OX       = 2
addon.SHADOW_OY       = -2
addon.SHADOW_A        = 0.8
addon.DUNGEON_UNTRACKED_DIM = 0.65   -- dim factor for untracked dungeon quests (single source)

-- Single source of truth for Focus fade/transition. All animation code reads from here.
addon.FOCUS_ANIM = {
    dur          = 0.4,
    stagger      = 0.05,
    slideInX     = 20,
    slideOutX    = 20,
    driftOutY    = 10,
    hoverTitleDur = 0.15,
    minimapFadeIn  = 0.2,
    minimapFadeOut = 0.3,
}
addon.COMPLETE_HOLD   = 0.50
addon.HEIGHT_SPEED    = 8
addon.FLASH_DUR       = 0.55

-- Backward-compatible aliases (derived from FOCUS_ANIM).
addon.FOCUS_ANIM_DUR  = addon.FOCUS_ANIM.dur
addon.FADE_IN_DUR     = addon.FOCUS_ANIM.dur
addon.FADE_OUT_DUR    = addon.FOCUS_ANIM.dur
addon.COLLAPSE_DUR    = addon.FOCUS_ANIM.dur
addon.COMBAT_FADE_DUR = addon.FOCUS_ANIM.dur
addon.ENTRY_STAGGER   = addon.FOCUS_ANIM.stagger
addon.SLIDE_IN_X      = addon.FOCUS_ANIM.slideInX
addon.SLIDE_OUT_X     = addon.FOCUS_ANIM.slideOutX
addon.DRIFT_OUT_Y     = addon.FOCUS_ANIM.driftOutY

addon.HEADER_COLOR    = { 1, 1, 1 }
addon.DIVIDER_COLOR   = { 1, 1, 1, 0.5 }
addon.OBJ_COLOR       = { 0.78, 0.78, 0.78 }
addon.OBJ_DONE_COLOR  = { 0.30, 0.80, 0.30 }
-- Timer urgency (absolute): green (>=12h left), yellow (<12h), red (<3h)
addon.TIMER_URGENCY_RED_SECONDS    = 3 * 3600   -- 3 hours
addon.TIMER_URGENCY_YELLOW_SECONDS = 12 * 3600 -- 12 hours
addon.TIMER_URGENCY_COLORS = {
    plenty = { 0.35, 0.90, 0.45 },  -- green
    low    = { 1.00, 0.85, 0.25 },  -- yellow
    critical = { 1.00, 0.35, 0.35 }, -- red
}
addon.ZONE_SIZE       = 10
addon.ZONE_COLOR      = { 0.55, 0.65, 0.75 }

-- WoW color systems (for distinctness): Item quality (Poor grey, Common white, Uncommon green, Rare blue 0070dd,
-- Epic purple a335ee, Legendary orange ff8000, Artifact gold e6cc80); quest icons (Campaign gold, Recurring cyan,
-- Important pink); quest difficulty (green/yellow/orange/red). We align where meaningful and avoid collisions.
addon.QUEST_COLORS = {
    DEFAULT   = { 0.90, 0.90, 0.90 },
    CURRENT   = { 0.95, 0.55, 0.45 },  -- coral, matches SECTION_COLORS.CURRENT (Current Quest)
    AVAILABLE     = { 0.28, 0.48, 0.88 },  -- deep blue (Events in Zone; distinct from WEEKLY/DAILY cyan)
    CURRENT_EVENT = { 0.28, 0.48, 0.88 },  -- deep blue (continuity with Events in Zone)
    NEARBY    = { 0.35, 0.75, 0.98 },  -- sky blue, matches SECTION_COLORS.NEARBY (Current Zone)
    CAMPAIGN  = { 1.00, 0.82, 0.20 },
    IMPORTANT = { 1.00, 0.45, 0.80 },  -- pink to match importantavailablequesticon
    LEGENDARY = { 1.00, 0.50, 0.00 },
    DUNGEON   = { 0.64, 0.21, 0.93 },  -- WoW Epic purple (a335ee); instanced content
    RAID      = { 0.85, 0.25, 0.25 },  -- red: raid quests
    DELVES    = { 0.32, 0.72, 0.68 },  -- teal/seafoam: Delve steps (distinct from all other categories)
    SCENARIO  = { 0.38, 0.52, 0.88 },  -- deep blue: event/scenario steps (Twilight's Call etc.)
    SCENARIO_STAGE = { 0.55, 0.65, 0.75 },  -- matches ZONE_COLOR: scenario stage line (customizable in options)
    WORLD     = { 0.78, 0.42, 0.95 },  -- purple-violet (slightly more purple; distinct from DUNGEON)
    WEEKLY    = { 0.25, 0.88, 0.92 },  -- match quest-recurring-available icon (cyan)
    PREY      = { 0.72, 0.22, 0.22 },  -- dark crimson (Midnight Prey; distinct from RAID red)
    DAILY     = { 0.25, 0.88, 0.92 },  -- match quest-recurring-available icon (cyan)
    CALLING   = { 0.20, 0.60, 1.00 },
    COMPLETE  = { 0.20, 1.00, 0.40 },
    RARESCANNER  = { 0.20, 0.85, 0.75 },  -- teal (RareScanner integration)
    SILVERDRAGON = { 0.78, 0.87, 1.00 },  -- silver-blue (SilverDragon integration)
    RARE      = { 0.96, 0.56, 0.08 },  -- warm orange (distinct from CURRENT coral, LEGENDARY)
    RARE_LOOT = { 0.96, 0.56, 0.08 },  -- warm orange (same as Rare Bosses)
    ACHIEVEMENT = { 0.78, 0.48, 0.22 },  -- bronze, trophy feel
    ENDEAVOR   = { 0.45, 0.95, 0.75 },  -- mint green (housing/endeavor)
    ENDEAVORS  = { 0.45, 0.95, 0.75 },  -- mint green (color matrix group default)
    DECOR      = { 0.65, 0.55, 0.45 },  -- warm brown (housing decor)
    APPEARANCE = { 135/255, 96/255, 1 },  -- #8760FF (transmog / tracked appearances)
    APPEARANCES = { 135/255, 96/255, 1 },  -- group default (color matrix)
    RECIPE     = { 0.55, 0.75, 0.45 },  -- sage green (profession recipes)
    RECIPES    = { 0.55, 0.75, 0.45 },  -- sage green (group default)
    ADVENTURE  = { 0.90, 0.80, 0.50 },  -- artifact gold (WoW e6cc80; distinct from CAMPAIGN)
}

-- Title colour for a failed quest (e.g. an escort whose NPC died). Overrides every category
-- and highlight colour so the failure stands out; Blizzard's RED_FONT_COLOR.
addon.QUEST_FAILED_COLOR = { 1.00, 0.125, 0.125 }

-- ============================================================================
-- CORE-OWNED DB KEYS
-- ============================================================================
-- DB key convention: per-module settings are prefixed <module><Setting> in
-- camelCase (e.g. focusShowWorldQuests, augmentMaxVisible). The keys below are
-- the exceptions — legitimately global/core-owned, not tied to one module:
--   - Every key in addon.AXIS_DEFAULTS (options/modules/defaults/OptionsDefaultsAxis.lua):
--     dashboard chrome/theme, classColor<Module> tinting, <module>UIScale,
--     globalUIScale, perModuleScaling, minimapButton*, sidebarCollapseMode,
--     moduleNameDisplay, autoShowPatchNotesOnLogin, useGlobalFont,
--     removeTextOutlinesShadows.
--   - rsColor / sdColor (below) — RareScanner / SilverDragon integration accent colors.
-- fontPath is NOT in this list and is NOT a convention violation to fix later —
-- it is an intentionally-kept legacy root-level compatibility key documented in
-- options/OptionsData.lua, doubling as the cross-module "Global Font" fallback
-- sentinel for Augment/Vista/Presence/Insight.
-- This is not an exhaustive registry of all DB keys — per-module keys live in
-- their own *_DEFAULTS table (FOCUS_DEFAULTS, AUGMENT_DEFAULTS, etc.) and are
-- the source of truth for who owns a given key. See options/OptionsData.lua
-- for the convention rule.
-- ============================================================================

-- Returns the effective quest color for a category, checking DB overrides first.
-- RS and SD support user-defined colors stored as {r,g,b} tables in the DB.
function addon.GetQuestColor(cat)
    if cat == "RARESCANNER" then
        local c = addon.GetDB("rsColor")
        if type(c) == "table" and c[1] then return c end
    elseif cat == "SILVERDRAGON" then
        local c = addon.GetDB("sdColor")
        if type(c) == "table" and c[1] then return c end
    end
    return addon.QUEST_COLORS and addon.QUEST_COLORS[cat]
end

-- Presence-only (no Focus category): boss emote alert, discovery line
addon.PRESENCE_BOSS_EMOTE_COLOR = { 1, 0.2, 0.2 }
addon.PRESENCE_DISCOVERY_COLOR  = { 0.4, 1, 0.5 }

addon.SECTION_SIZE      = 10
addon.SECTION_SPACING   = 10
addon.SECTION_COLOR_A   = 1
-- Room for one header per zone when quests are grouped by zone, on top of the fixed categories.
addon.SECTION_POOL_SIZE = 30

function addon.GetDefaultFontPath()
    local path = GameFontNormal and GameFontNormal:GetFont()
    if path and path ~= "" then return path end
    return "Fonts\\FRIZQT__.TTF"
end

-- Returns the resolved global font path when useGlobalFont is on, or nil when off.
-- Module font getters check this first; a non-nil result means skip the per-module key.
function addon.GetActiveGlobalFont()
    if not (addon.GetDB and addon.GetDB("useGlobalFont", false)) then return nil end
    local raw = addon.GetDB("globalOverrideFontPath", nil)
    -- If no override key is saved yet, fall back to the regular global font.
    if not raw or raw == "" then raw = addon.GetDB("fontPath", nil) end
    if not raw or raw == "" then return addon.GetDefaultFontPath() end
    if addon.ResolveFontPath then
        local resolved = addon.ResolveFontPath(raw)
        if resolved and resolved ~= "" then return resolved end
    end
    return raw
end

-- ============================================================================
-- GLOBAL "NO OUTLINES OR SHADOWS" SWITCH (Axis > Global font)
-- ============================================================================
-- One setting, removeTextOutlinesShadows, strips text outlines and shadows in
-- every module. Like useGlobalFont, modules ask these helpers instead of reading
-- the key: with the switch off they return what the module asked for, so each
-- module's own outline and shadow settings keep working.

-- True when the global switch is on.
function addon.TextEffectsRemoved()
    return (addon.GetDB and addon.GetDB("removeTextOutlinesShadows", false)) and true or false
end

-- Font flags a module should hand to SetFont. With the switch on, OUTLINE and
-- THICKOUTLINE are dropped; other flags the module asked for (MONOCHROME, SLUG)
-- are kept.
-- @param flags string|nil  e.g. "OUTLINE", "THICKOUTLINE, SLUG", "" or nil
-- @return string|nil       flags unchanged when the switch is off
function addon.ResolveTextFlags(flags)
    if not addon.TextEffectsRemoved() then return flags end
    if type(flags) ~= "string" or flags == "" then return "" end
    local kept = {}
    for token in flags:gmatch("[^,%s]+") do
        local up = token:upper()
        if up ~= "OUTLINE" and up ~= "THICKOUTLINE" and up ~= "THICK" and up ~= "NONE" then
            kept[#kept + 1] = up
        end
    end
    return table.concat(kept, ", ")
end

-- Alpha for a separate shadow FontString (Focus, Presence, Vista, Essence draw
-- shadows as a black copy of the text). 0 hides it when the switch is on.
-- @param alpha number|nil
-- @return number
function addon.ResolveShadowAlpha(alpha)
    if addon.TextEffectsRemoved() then return 0 end
    return alpha or 0
end

-- Sets a FontString's own drop shadow. With the switch on the shadow is cleared,
-- and the shadow it had is kept so turning the switch off can put it back.
-- Called with only fs, it leaves the current (template) shadow alone while the
-- switch is off. Without r, g, b, a the colour is left as it was.
-- @param fs FontString
-- @param x, y number|nil       shadow offset
-- @param r, g, b, a number|nil shadow colour
function addon.ApplyTextShadow(fs, x, y, r, g, b, a)
    if not fs or not fs.SetShadowOffset then return end
    if addon.TextEffectsRemoved() then
        if fs._hsSavedShadow == nil and fs.GetShadowOffset then
            local ox, oy = fs:GetShadowOffset()
            local sr, sg, sb, sa
            if fs.GetShadowColor then sr, sg, sb, sa = fs:GetShadowColor() end
            fs._hsSavedShadow = { ox or 0, oy or 0, sr, sg, sb, sa }
        end
        fs:SetShadowOffset(0, 0)
        if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
        return
    end
    local saved = fs._hsSavedShadow
    fs._hsSavedShadow = nil
    if x == nil then
        if not saved then return end
        x, y = saved[1], saved[2]
    end
    if r == nil and saved then r, g, b, a = saved[3], saved[4], saved[5], saved[6] end
    fs:SetShadowOffset(x, y or 0)
    if r ~= nil and fs.SetShadowColor then fs:SetShadowColor(r, g or 0, b or 0, a or 1) end
end

addon.FONT_PATH = addon.GetDefaultFontPath()
addon.HeaderFont  = CreateFont("HorizonSuiteHeaderFont")
addon.HeaderFont:SetFont(addon.FONT_PATH, addon.HEADER_SIZE, "OUTLINE")
addon.TitleFont   = CreateFont("HorizonSuiteTitleFont")
addon.TitleFont:SetFont(addon.FONT_PATH, addon.TITLE_SIZE, "OUTLINE")
addon.ObjFont     = CreateFont("HorizonSuiteObjFont")
addon.ObjFont:SetFont(addon.FONT_PATH, addon.OBJ_SIZE, "OUTLINE")
addon.ZoneFont    = CreateFont("HorizonSuiteZoneFont")
addon.ZoneFont:SetFont(addon.FONT_PATH, addon.ZONE_SIZE, "OUTLINE")
addon.SectionFont = CreateFont("HorizonSuiteSectionFont")
addon.SectionFont:SetFont(addon.FONT_PATH, addon.SECTION_SIZE, "OUTLINE")
addon.ProgressBarFont = CreateFont("HorizonSuiteProgressBarFont")
addon.ProgressBarFont:SetFont(addon.FONT_PATH, addon.OBJ_SIZE, "OUTLINE")
addon.TimerFont   = CreateFont("HorizonSuiteTimerFont")
addon.TimerFont:SetFont(addon.FONT_PATH, addon.TITLE_SIZE, "OUTLINE")
addon.OptionsFont = CreateFont("HorizonSuiteOptionsFont")
addon.OptionsFont:SetFont(addon.FONT_PATH, addon.OBJ_SIZE, "OUTLINE")

-- Values are UI_* locale keys so tracker/options pick up translations; see locales/horizon/enUS.lua (Tracker section labels).
addon.SECTION_LABELS = {
    FOCUSED       = "UI_FOCUSED_QUEST",
    CURRENT       = "UI_CURRENT_QUEST",
    CURRENT_EVENT = "UI_CURRENT_EVENT",
    DUNGEON       = "UI_DUNGEON",
    RAID          = "UI_RAID",
    DELVES        = "UI_DELVES",
    SCENARIO      = "UI_SCENARIO_EVENTS",
    AVAILABLE     = "UI_EVENTS_IN_ZONE",
    NEARBY        = "UI_CURRENT_ZONE",
    CAMPAIGN      = "UI_CAMPAIGN",
    IMPORTANT     = "UI_IMPORTANT",
    LEGENDARY     = "UI_LEGENDARY",
    WORLD         = "UI_WORLD_QUESTS",
    WEEKLY        = "UI_WEEKLY_QUESTS",
    PREY          = "UI_PREY",
    DAILY         = "UI_DAILY_QUESTS",
    RARESCANNER   = "FOCUS_INTEGRATION_RARESCANNER",
    SILVERDRAGON  = "FOCUS_INTEGRATION_SILVERDRAGON",
    RARES         = "UI_RARE_BOSSES",
    RARE_LOOT     = "UI_RARE_LOOT",
    ACHIEVEMENTS  = "UI_ACHIEVEMENTS",
    ENDEAVORS     = "UI_ENDEAVORS",
    DECOR         = "UI_DECOR",
    APPEARANCES   = "UI_APPEARANCES",
    RECIPES       = "UI_RECIPES",
    ADVENTURE     = "UI_ADVENTURE_GUIDE",
    DEFAULT       = "UI_QUESTS",
    COMPLETE      = "UI_READY_TO_TURN_IN",
}

addon.SECTION_COLORS = {
    FOCUSED   = { 1.00, 0.92, 0.40 },  -- bright gold (super-tracked focus; distinct from CAMPAIGN)
    CURRENT   = { 0.95, 0.55, 0.45 },  -- coral (recent progress; distinct from NEARBY)
    DUNGEON   = { 0.64, 0.21, 0.93 },  -- WoW Epic purple (a335ee)
    RAID      = { 0.85, 0.25, 0.25 },  -- red: raid quests
    DELVES    = { 0.32, 0.72, 0.68 },  -- teal: Delve section
    SCENARIO  = { 0.38, 0.52, 0.88 },  -- deep blue: event/scenario steps
    SCENARIO_STAGE = { 0.55, 0.65, 0.75 },  -- matches ZONE_COLOR: scenario stage line
    AVAILABLE    = { 0.28, 0.48, 0.88 },  -- deep blue (Events in Zone; distinct from WEEKLY/DAILY cyan)
    CURRENT_EVENT = { 0.28, 0.48, 0.88 },  -- deep blue (continuity with Events in Zone)
    NEARBY    = { 0.35, 0.75, 0.98 },  -- sky blue (accepted, in zone)
    CAMPAIGN  = { 1.00, 0.82, 0.20 },
    IMPORTANT = { 1.00, 0.45, 0.80 },  -- pink to match importantavailablequesticon
    LEGENDARY = { 1.00, 0.50, 0.00 },
    WORLD     = { 0.78, 0.42, 0.95 },  -- purple-violet (slightly more purple)
    WEEKLY    = { 0.25, 0.88, 0.92 },  -- match quest-recurring-available icon (cyan)
    PREY      = { 0.72, 0.22, 0.22 },  -- dark crimson (Midnight Prey; distinct from RAID red)
    DAILY     = { 0.25, 0.88, 0.92 },  -- match quest-recurring-available icon (cyan)
    RARESCANNER  = { 0.20, 0.85, 0.75 },  -- teal (RareScanner integration)
    SILVERDRAGON = { 0.78, 0.87, 1.00 },  -- silver-blue (SilverDragon integration)
    RARES     = { 0.96, 0.56, 0.08 },  -- warm orange (distinct from CURRENT coral, LEGENDARY)
    RARE_LOOT = { 0.96, 0.56, 0.08 },  -- warm orange (same as Rare Bosses)
    ACHIEVEMENTS = { 0.78, 0.48, 0.22 },  -- bronze
    ENDEAVORS  = { 0.45, 0.95, 0.75 },  -- mint green (housing/endeavor)
    DECOR      = { 0.65, 0.55, 0.45 },  -- warm brown (housing decor)
    APPEARANCES = { 135/255, 96/255, 1 },  -- #8760FF (transmog appearances)
    RECIPES    = { 0.55, 0.75, 0.45 },  -- sage green (profession recipes)
    ADVENTURE  = { 0.90, 0.80, 0.50 },  -- artifact gold (WoW e6cc80; distinct from CAMPAIGN)
    DEFAULT   = { 0.90, 0.90, 0.90 },  -- matches QUEST_COLORS.DEFAULT so section/title/objective share same default
    COMPLETE  = { 0.20, 1.00, 0.40 },
}

-- Group by zone (groupQuestsByZone) splits the plain Quests section into one section per zone.
-- Each takes a key of this prefix plus the zone's name, in the slot DEFAULT holds in the order,
-- so collapse state is remembered per zone and colours fall back to DEFAULT's.
addon.ZONE_GROUP_PREFIX = "ZONE:"

-- The zone a section key names, or nil when the key is not a zone section.
-- @param groupKey string|nil
-- @return string|nil
function addon.GetZoneGroupName(groupKey)
    if type(groupKey) ~= "string" then return nil end
    local prefix = addon.ZONE_GROUP_PREFIX
    if groupKey:sub(1, #prefix) ~= prefix then return nil end
    local name = groupKey:sub(#prefix + 1)
    if name == "" then return nil end
    return name
end

addon.GROUP_ORDER = { "FOCUSED", "RARESCANNER", "SILVERDRAGON", "CURRENT_EVENT", "CURRENT", "DELVES", "SCENARIO", "ACHIEVEMENTS", "ENDEAVORS", "DECOR", "APPEARANCES", "RECIPES", "ADVENTURE", "DUNGEON", "RAID", "NEARBY", "COMPLETE", "WORLD", "WEEKLY", "PREY", "DAILY", "RARES", "RARE_LOOT", "AVAILABLE", "CAMPAIGN", "IMPORTANT", "LEGENDARY", "DEFAULT" }

addon.GROUP_ORDER_PRESETS = {
    ["Collection Focused"] = { "FOCUSED", "RARESCANNER", "SILVERDRAGON", "CURRENT_EVENT", "CURRENT", "ACHIEVEMENTS", "ENDEAVORS", "DECOR", "APPEARANCES", "RECIPES", "ADVENTURE", "DELVES", "SCENARIO", "DUNGEON", "RAID", "NEARBY", "COMPLETE", "WORLD", "WEEKLY", "PREY", "DAILY", "RARES", "RARE_LOOT", "AVAILABLE", "CAMPAIGN", "IMPORTANT", "LEGENDARY", "DEFAULT" },
    ["Quest Focused"]      = { "FOCUSED", "RARESCANNER", "SILVERDRAGON", "CURRENT_EVENT", "CURRENT", "COMPLETE", "NEARBY", "AVAILABLE", "DELVES", "SCENARIO", "DUNGEON", "RAID", "WORLD", "WEEKLY", "PREY", "DAILY", "CAMPAIGN", "IMPORTANT", "LEGENDARY", "RARES", "RARE_LOOT", "ACHIEVEMENTS", "ENDEAVORS", "DECOR", "APPEARANCES", "RECIPES", "ADVENTURE", "DEFAULT" },
    ["Campaign Focused"]   = { "FOCUSED", "RARESCANNER", "SILVERDRAGON", "CURRENT_EVENT", "CURRENT", "CAMPAIGN", "IMPORTANT", "LEGENDARY", "COMPLETE", "NEARBY", "DELVES", "SCENARIO", "DUNGEON", "RAID", "AVAILABLE", "WORLD", "WEEKLY", "PREY", "DAILY", "RARES", "RARE_LOOT", "ACHIEVEMENTS", "ENDEAVORS", "DECOR", "APPEARANCES", "RECIPES", "ADVENTURE", "DEFAULT" },
    ["World / Rare Focused"] = { "FOCUSED", "RARESCANNER", "SILVERDRAGON", "CURRENT_EVENT", "CURRENT", "WORLD", "WEEKLY", "PREY", "DAILY", "RARES", "RARE_LOOT", "NEARBY", "COMPLETE", "AVAILABLE", "DELVES", "SCENARIO", "DUNGEON", "RAID", "CAMPAIGN", "IMPORTANT", "LEGENDARY", "ACHIEVEMENTS", "ENDEAVORS", "DECOR", "APPEARANCES", "RECIPES", "ADVENTURE", "DEFAULT" },
}

-- Section groupKeys whose headers skip super-track dimming (achievements, rares, etc. — not quest log rows).
addon.NON_QUEST_SUPERTRACK_DIM_SECTION_KEYS = {
    ACHIEVEMENTS = true,
    ENDEAVORS = true,
    DECOR = true,
    APPEARANCES = true,
    RECIPES = true,
    ADVENTURE = true,
    RARESCANNER  = true,
    SILVERDRAGON = true,
    RARES = true,
    RARE_LOOT = true,
}

-- Category keys (enum-style) for consistent string usage across modules.
addon.CATEGORY_KEYS = {
    CURRENT = "CURRENT", CURRENT_EVENT = "CURRENT_EVENT", DUNGEON = "DUNGEON", RAID = "RAID", DELVES = "DELVES", SCENARIO = "SCENARIO", AVAILABLE = "AVAILABLE", NEARBY = "NEARBY", CAMPAIGN = "CAMPAIGN",
    IMPORTANT = "IMPORTANT", LEGENDARY = "LEGENDARY", WORLD = "WORLD", WEEKLY = "WEEKLY", PREY = "PREY",
    DAILY = "DAILY", RARESCANNER = "RARESCANNER", SILVERDRAGON = "SILVERDRAGON", RARES = "RARES", RARE = "RARE", RARE_LOOT = "RARE_LOOT", ACHIEVEMENT = "ACHIEVEMENT", ACHIEVEMENTS = "ACHIEVEMENTS",
    ENDEAVOR = "ENDEAVOR", ENDEAVORS = "ENDEAVORS",
    DECOR = "DECOR",
    APPEARANCE = "APPEARANCE", APPEARANCES = "APPEARANCES",
    RECIPE = "RECIPE", RECIPES = "RECIPES",
    ADVENTURE = "ADVENTURE",
    DEFAULT = "DEFAULT", COMPLETE = "COMPLETE", CALLING = "CALLING",
}

-- Quest type atlas names (Blizzard texture atlases for quest icons).
addon.ATLAS_QUEST_TURNIN = "QuestTurnin"
addon.ATLAS_QUEST_CAMPAIGN = "Quest-Campaign-Available"
addon.ATLAS_QUEST_RECURRING = "quest-recurring-available"
addon.ATLAS_QUEST_IMPORTANT = "importantavailablequesticon"
addon.ATLAS_QUEST_LEGENDARY = "UI-QuestPoiLegendary-QuestBang"
addon.ATLAS_QUEST_PVP = "questlog-questtypeicon-pvp"

-- Circular alpha-mask FileDataID (Blizzard's "MASK_CIRCULAR_V"). Used by Vista for the
-- minimap mask and by MinimapButton to round the Horizon icon when vistaCircular is on.
addon.MASK_CIRCULAR_FILEDATAID = 186178

addon.CATEGORY_TO_GROUP = {
    COMPLETE  = "COMPLETE",
    DUNGEON   = "DUNGEON",
    RAID      = "RAID",
    DELVES    = "DELVES",
    SCENARIO  = "SCENARIO",
    LEGENDARY = "LEGENDARY",
    IMPORTANT = "IMPORTANT",
    CAMPAIGN  = "CAMPAIGN",
    WORLD     = "WORLD",
    WEEKLY    = "WEEKLY",
    PREY      = "PREY",
    DAILY     = "DAILY",
    CALLING   = "WORLD",
    RARESCANNER  = "RARESCANNER",
    SILVERDRAGON = "SILVERDRAGON",
    RARE_LOOT = "RARE_LOOT",
    ACHIEVEMENT = "ACHIEVEMENTS",
    ENDEAVOR   = "ENDEAVORS",
    DECOR      = "DECOR",
    APPEARANCE = "APPEARANCES",
    RECIPE     = "RECIPES",
    ADVENTURE  = "ADVENTURE",
    DEFAULT   = "DEFAULT",
}

-- Returns a validated group order array.
function addon.GetGroupOrder()
    -- Stored in DB as an array of group keys.
    local saved = (addon.GetDB and addon.GetDB("groupOrder", nil)) or nil
    if type(saved) ~= "table" or #saved == 0 then
        return addon.GROUP_ORDER
    end

    -- Validate: keep only known keys, preserve saved ordering, then append any missing.
    local known = {}
    for i = 1, #addon.GROUP_ORDER do
        known[addon.GROUP_ORDER[i]] = true
    end

    local out, seen = {}, {}
    for i = 1, #saved do
        local k = saved[i]
        if type(k) == "string" and known[k] and not seen[k] then
            out[#out + 1] = k
            seen[k] = true
        end
    end
    -- Migration: prepend CURRENT_EVENT, CURRENT, and FOCUSED when missing so existing users get them at top.
    if not seen["CURRENT"] and known["CURRENT"] then
        table.insert(out, 1, "CURRENT")
        seen["CURRENT"] = true
    end
    if not seen["CURRENT_EVENT"] and known["CURRENT_EVENT"] then
        table.insert(out, 1, "CURRENT_EVENT")
        seen["CURRENT_EVENT"] = true
    end
    if not seen["FOCUSED"] and known["FOCUSED"] then
        table.insert(out, 1, "FOCUSED")
        seen["FOCUSED"] = true
    end
    for i = 1, #addon.GROUP_ORDER do
        local k = addon.GROUP_ORDER[i]
        if not seen[k] then
            out[#out + 1] = k
        end
    end
    return out
end

-- Persists a new group order.
function addon.SetGroupOrder(order)
    if type(order) ~= "table" then return end
    if not addon.SetDB then return end

    -- Store exactly what we were given; GetGroupOrder() will validate/repair.
    addon.SetDB("groupOrder", order)

    if addon.ScheduleRefresh then
        addon.ScheduleRefresh()
    elseif addon.FullLayout and not InCombatLockdown() then
        addon.FullLayout()
    end
end

-- Font list for options: "Game Font" first, then LibSharedMedia fonts if available
local fontListNames, fontListPaths = {}, {}

-- Saved value can be a file path (legacy/Game Font/Custom) or an LSM font key.
-- Returns a usable font file path.
function addon.ResolveFontPath(value)
    if type(value) ~= "string" or value == "" then
        return addon.GetDefaultFontPath()
    end
    -- Heuristic: real paths contain slashes/backslashes.
    if value:find("\\") or value:find("/") then
        return value
    end
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if LSM and LSM.Fetch then
        local ok, path = pcall(LSM.Fetch, LSM, "font", value, true)
        if ok and type(path) == "string" and path ~= "" then
            return path
        end
    end
    return addon.GetDefaultFontPath()
end

function addon.RefreshFontList()
    wipe(fontListNames)
    wipe(fontListPaths)
    local gamePath = addon.GetDefaultFontPath()
    fontListNames[1] = "Game Font"
    -- value for index 1 stays a concrete path for backwards compat
    fontListPaths[1] = gamePath
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if not (LSM and LSM.HashTable and LSM.Fetch) then
        return
    end

    -- HashTable is the authoritative list of *registered* media. LSM:List() can be incomplete
    -- depending on load order or internal filtering.
    local hash = LSM:HashTable("font")
    if type(hash) ~= "table" then
        return
    end

    local t = {}
    for name in pairs(hash) do
        if type(name) == "string" and name ~= "" then
            local ok, path = pcall(LSM.Fetch, LSM, "font", name, true)
            if ok and type(path) == "string" and path ~= "" then
                t[#t + 1] = name
            end
        end
    end
    table.sort(t)
    for _, name in ipairs(t) do
        fontListNames[#fontListNames + 1] = name
        -- store the LSM key as the value so the dropdown can persist it
        fontListPaths[#fontListPaths + 1] = name
    end
end

function addon.GetFontList()
    if #fontListNames == 0 then addon.RefreshFontList() end
    local list = {}
    for i = 1, #fontListNames do
        list[i] = { fontListNames[i], fontListPaths[i] }
    end
    return list
end

function addon.GetFontPathForIndex(index)
    if #fontListPaths == 0 then addon.RefreshFontList() end
    if not index or index < 1 or index > #fontListPaths then return addon.GetDefaultFontPath() end
    return fontListPaths[index]
end

function addon.GetFontNameForPath(path)
    if #fontListNames == 0 then addon.RefreshFontList() end
    if type(path) ~= "string" or path == "" then
        return "Custom"
    end

    -- If it's an LSM key (we store keys in fontListPaths), return the friendly name.
    for i = 1, #fontListPaths do
        if fontListPaths[i] == path then
            return fontListNames[i]
        end
    end

    -- If it's a concrete file path, try to find a matching LSM entry by resolving keys.
    if path:find("\\") or path:find("/") then
        for i = 1, #fontListPaths do
            local v = fontListPaths[i]
            if type(v) == "string" and v ~= "" and not (v:find("\\") or v:find("/")) then
                local resolved = addon.ResolveFontPath(v)
                if resolved == path then
                    return fontListNames[i]
                end
            end
        end
        return "Custom"
    end

    -- Otherwise, it's probably an unknown key; show it as-is.
    return path
end

-- ============================================================================
-- SOUND LIST (for rare boss sound picker via LibSharedMedia)
-- ============================================================================

function addon.GetSoundDropdownOptions()
    local list = { { "Default (Quest Complete)", "default" } }
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if not (LSM and LSM.HashTable) then return list end
    local hash = LSM:HashTable("sound")
    if type(hash) ~= "table" then return list end
    local names = {}
    for name in pairs(hash) do
        if type(name) == "string" and name ~= "" then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    for _, name in ipairs(names) do
        list[#list + 1] = { name, name }
    end
    return list
end

-- Dropdown options for the quest progress sounds: None first, then every LibSharedMedia sound A to Z.
-- LSM's own "None" entry is dropped so None appears once.
-- @return table Array of { label, value }
function addon.GetQuestSoundDropdownOptions()
    local list = { { (addon.L and addon.L["FOCUS_OUTLINE_NONE"]) or "None", "none" } }
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if not (LSM and LSM.HashTable) then return list end
    local hash = LSM:HashTable("sound")
    if type(hash) ~= "table" then return list end
    local names = {}
    for name in pairs(hash) do
        if type(name) == "string" and name ~= "" and name ~= "None" then
            names[#names + 1] = name
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    for _, name in ipairs(names) do
        list[#list + 1] = { name, name }
    end
    return list
end

-- Play a LibSharedMedia sound by name on the Master channel. "none", nil, or a name LSM
-- no longer knows (its addon was removed) plays nothing.
-- @param name string|nil LSM sound name
-- @return boolean True when a sound was played
function addon.PlaySharedMediaSound(name)
    if type(name) ~= "string" or name == "" or name == "none" or name == "None" then return false end
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if not (LSM and LSM.IsValid and LSM:IsValid("sound", name)) then return false end
    local path = LSM:Fetch("sound", name, true)
    if not path or not PlaySoundFile then return false end
    return pcall(PlaySoundFile, path, "Master") and true or false
end

-- ============================================================================
-- STATUSBAR LIST (for progress bar texture via LibSharedMedia)
-- ============================================================================

-- Resolve a LibSharedMedia statusbar key to a texture file path.
-- @param value string|nil LSM statusbar key (e.g. "Solid", "Blizzard")
-- @return string Texture path; fallback to WHITE8X8 if invalid
function addon.ResolveStatusbarPath(value)
    if type(value) ~= "string" or value == "" then
        return "Interface\\Buttons\\WHITE8X8"
    end
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if LSM and LSM.Fetch then
        local ok, path = pcall(LSM.Fetch, LSM, "statusbar", value, true)
        if ok and type(path) == "string" and path ~= "" then
            return path
        end
    end
    return "Interface\\Buttons\\WHITE8X8"
end

-- Build dropdown options for statusbar textures from LibSharedMedia.
-- @return table Array of { displayName, value } pairs; "Solid" first
function addon.GetStatusbarDropdownOptions()
    local list = {}
    local LSM = (LibStub and LibStub("LibSharedMedia-3.0", true)) or nil
    if not (LSM and LSM.HashTable) then
        list[1] = { "Solid", "Solid" }
        return list
    end
    local hash = LSM:HashTable("statusbar")
    if type(hash) ~= "table" then
        list[1] = { "Solid", "Solid" }
        return list
    end
    local names = {}
    for name in pairs(hash) do
        if type(name) == "string" and name ~= "" then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    -- Prefer "Solid" first to match default behavior
    if names[1] ~= "Solid" then
        local idx = nil
        for i, n in ipairs(names) do
            if n == "Solid" then idx = i break end
        end
        if idx then
            table.remove(names, idx)
            table.insert(names, 1, "Solid")
        end
    end
    for _, name in ipairs(names) do
        list[#list + 1] = { name, name }
    end
    if #list == 0 then list[1] = { "Solid", "Solid" } end
    return list
end

-- Apply progress bar fill texture and vertex color. Uses LSM statusbar texture from DB.
-- @param tex table Texture object (e.g. progressBarFill)
-- @param r number Red (0-1)
-- @param g number Green (0-1)
-- @param b number Blue (0-1)
-- @param a number|nil Alpha (0-1); default 0.85
function addon.ApplyProgressBarFillTexture(tex, r, g, b, a)
    if not tex then return end
    local path = addon.ResolveStatusbarPath(addon.GetDB("progressBarTexture", "Solid"))
    tex:SetTexture(path)
    tex:SetVertexColor(r or 0.4, g or 0.65, b or 0.9, a or 0.85)
end

-- Unread patch-notes marker: bundled media/update.tga; fallback masked green dot if missing.
-- Loaded from Config so MinimapButton (and beta TOC without PatchNotes.lua) can use it.
-- @param tex Texture
-- @return nil
function addon.PatchNotes_StyleAttentionBadge(tex)
    if not tex then return end
    pcall(function() tex:SetMask(nil) end)
    local folder = addon.ADDON_NAME
    local base = "Interface\\AddOns\\" .. folder .. "\\media\\update"
    local ok = pcall(function() tex:SetTexture(base) end)
    if not ok then
        ok = pcall(function() tex:SetTexture(base .. ".tga") end)
    end
    if ok then
        pcall(function() tex:SetVertexColor(1, 1, 1, 1) end)
        return
    end
    pcall(function()
        tex:SetTexture(nil)
        tex:SetColorTexture(0.20, 0.82, 0.28, 1)
        tex:SetMask("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    end)
end

-- ============================================================================
-- BRAND DISPLAY
-- Fixed English product and module display names — NOT localised.
-- UI sentences/descriptions belong in addon.L; see contributions/translate.md.
-- ============================================================================

addon.BrandDisplay = {
    optionsTitle = "HORIZON SUITE",
    -- Short name for minimap icon tooltip title (not localised).
    minimapTooltipTitle = "Horizon",
    productName = "Horizon Suite",
    horizonInsight = "Horizon Insight",
    module = {
        axis = L["NAME_ADDON_DASHBOARD"],
        focus = L["NAME_ADDON_OBJECTIVES"],
        presence = L["NAME_ADDON_TOASTS"],
        vista = L["NAME_ADDON_MINIMAP"],
        insight = L["NAME_ADDON_TOOLTIPS"],
        augment = L["NAME_ADDON_LOOT"],
        essence = L["NAME_ADDON_CHARACTER"],
        echo = L["NAME_ADDON_CHAT"],
        meridian = L["NAME_ADDON_C-----S"],
    },
    -- Human-readable descriptions shown in "Subtitle" and "simple" name modes.
    simple = {
        axis     = L["AXIS_MODULE_NAME_SIMPLE_DASHBOARD"],
        focus    = L["AXIS_MODULE_NAME_SIMPLE_OBJECTIVES"],
        presence = L["AXIS_MODULE_NAME_SIMPLE_NOTIFICATIONS"],
        vista    = L["AXIS_MODULE_NAME_SIMPLE_MINIMAP"],
        insight  = L["AXIS_MODULE_NAME_SIMPLE_TOOLTIPS"],
        augment  = L["AXIS_MODULE_NAME_SIMPLE_LOOT"],
        essence  = L["AXIS_MODULE_NAME_SIMPLE_CHARACTER"],
        echo     = L["AXIS_MODULE_NAME_SIMPLE_CHAT"],
        meridian = L["AXIS_MODULE_NAME_SIMPLE_C-----S"],
    },
}

