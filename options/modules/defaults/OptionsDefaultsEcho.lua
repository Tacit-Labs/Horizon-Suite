--[[
    Horizon Suite - Echo - Defaults
    ECHO_DEFAULTS for the settings Echo reads through Echo.Setting; ECHO_KEYS routes a change
    of any of them (options/OptionsData.lua) to Echo.ApplyOptions; ECHO_LIMITS bounds the
    sliders on the options page. echoX / echoY have no default: unset means the default corner.
]]
local addon = _G.HorizonSuite
if not addon then return end
local L = addon.L

-- Group 1's default name, localised. enUS.lua loads before this file in the TOC, so L is
-- normally populated; the literal is a defensive fallback for a load order that isn't.
local DEFAULT_GROUP_1_NAME = (L and L["ECHO_GROUP_CHANNELS"]) or "Channels"

addon.ECHO_DEFAULTS = {
    echoColumnEdge         = "auto",
    echoLockPosition       = true,
    echoScale              = 1,
    echoFrameStrata        = "MEDIUM",
    echoMaxTiles           = 8,
    -- Collapse mode (EchoCollapse.lua): "off", "all" or "keepnew".
    echoCollapse           = "off",
    echoToastStyle         = "framed",
    echoToastSeconds       = 4,
    -- Most lines a pop-up's message wraps to (EchoTiles.lua); 1 keeps it on one line.
    echoToastLines         = 1,
    echoHoverDelay         = 0.35,
    echoHoldToastsInCombat = true,
    echoWhisperSound       = "blizzard",
    echoSoundInCombat      = true,
    echoSoundBnet          = true,
    -- Tier per conversation type; mirrors Store.DEFAULT_TIERS, except All and the combat log, always quiet.
    echoTierWhisper        = "loud",
    echoTierBnet           = "loud",
    echoTierParty          = "count",
    echoTierRaid           = "count",
    echoTierInstance       = "count",
    echoTierGuild          = "quiet",
    echoTierOfficer        = "quiet",
    echoTierChannel        = "quiet",
    echoTierNearby         = "quiet",
    echoTierLoot           = "quiet",
    echoTierProgress       = "quiet",
    echoTierSystem         = "quiet",
    echoKeywords           = "",
    echoFeedLoot           = true,
    echoFeedProgress       = true,
    echoFeedSystem         = true,
    echoAllView            = true,
    echoSaveHistory        = true,
    echoHistoryDays        = 30,
    echoSaveGuild          = true,
    echoSaveOfficer        = false,
    echoHideStoredWhispers = false,
    echoDockInput          = true,
    echoInputAlwaysVisible = false,
    -- What the card opens as the docked line starts in Say, Yell or Emote (EchoInput.lua):
    -- "nearby", or "all" for the All view.
    echoEnterOpens         = "nearby",
    echoHideBlizzardChat   = true,
    -- Where the combat log goes while Blizzard's chat is hidden (EchoCombatLog.lua):
    -- "echo" (in Echo's card), "blizzard" (its own tab) or "hide". Read through
    -- Echo.CombatLog.Mode, which maps an old echoKeepCombatLog = false to "hide".
    echoCombatLog          = "echo",
    echoCardWidth          = 360,
    echoCardHeight         = 440,
    echoCardTextSize       = 11,
    echoFontPath           = "__global__",
    echoAnimateCard        = true,
    -- A conversation line's time (HH:MM) beside it; feed lines always show theirs.
    echoShowTimestamps     = false,
    -- How every Echo time reads (EchoView.lua FeedTime/PinTime): "24h" ("21:04") or
    -- "12h" ("9:04 pm").
    echoClock              = "24h",
    -- How a channel names itself before its lines in the All view: "full", "short"
    -- (initials, e.g. LFG) or "hide" (EchoView.lua View.ChannelLabel).
    echoChannelNames       = "full",
    -- Seconds untouched before the card closes itself (EchoCard.lua); 0 keeps it open.
    echoCardIdleClose      = 30,
    -- Close the card when combat starts (EchoModule.lua); the combat log's card stays either way.
    echoCardCloseInCombat  = true,
    -- Chat groups (modules/Echo/EchoGroups.lua). A blank name leaves the group unused;
    -- echoGroupOf maps a member id to its group index. Read through Echo.Setting; never
    -- mutate these tables in place.
    echoGroupsEnabled      = true,
    echoGroupNames         = { DEFAULT_GROUP_1_NAME, "", "", "" },
    echoGroupOf            = {
        ["ch:General"] = 1, ["ch:Trade"] = 1, ["ch:Trade (Services)"] = 1,
        ["ch:LocalDefense"] = 1, ["ch:LookingForGroup"] = 1,
    },
    -- Chosen icon per group, index 1..4 -> fileID (number) or icon path (string). An
    -- absent entry means the group tile keeps View.GROUP_ICON.
    echoGroupIcons         = {},
}

addon.ECHO_LIMITS = {
    echoScale        = { min = 0.6, max = 1.6 },
    echoMaxTiles     = { min = 2,   max = 12 },
    echoToastSeconds = { min = 2,   max = 10 },
    echoToastLines   = { min = 1,   max = 6 },
    echoCardWidth    = { min = 320, max = 520 },
    echoCardHeight   = { min = 320, max = 640 },
    echoCardTextSize = { min = 9,   max = 16 },
    echoCardIdleClose = { min = 0,  max = 120 },
}

-- Every setting, plus the dragged position, re-applies Echo when it changes.
addon.ECHO_KEYS = { echoX = true, echoY = true }
for key in pairs(addon.ECHO_DEFAULTS) do addon.ECHO_KEYS[key] = true end
