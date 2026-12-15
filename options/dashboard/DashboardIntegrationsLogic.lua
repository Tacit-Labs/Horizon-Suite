--[[
    Horizon Suite - Dashboard Integrations status logic.
    Pure functions behind the Integrations view's status pills, kept apart from
    the frame code so tools/test_integrations_logic.js can run them under fengari.

    Inputs are arguments (the C_AddOns table, whether this is Forever) so the
    test can feed each client's answers without a game client.
]]

local addon = _G.HorizonSuite
if not addon then return end

local Logic = {}
addon.DashboardIntegrationsLogic = Logic

--- Load state of one addon, from C_AddOns.
--- @param name string  TOC name
--- @param api table|nil  C_AddOns (or a stand-in)
--- @return string  "enabled" | "disabled" | "outdated" | "missing"
function Logic.GetIntegrationState(name, api)
    if type(name) ~= "string" or name == "" then return "missing" end
    if not api then return "missing" end

    if api.IsAddOnLoaded and api.IsAddOnLoaded(name) then
        return "enabled"
    end

    if not api.GetAddOnInfo then return "missing" end
    local _, _, _, loadable, reason = api.GetAddOnInfo(name)
    if loadable == false and reason == "DISABLED" then
        return "disabled"
    end
    -- Installed, but its TOC doesn't list this client's interface (e.g. a bridge
    -- addon built only for Retail, running on Forever). Reporting it as missing
    -- sends the player off to install something they already have.
    if loadable == false and reason == "INTERFACE_VERSION" then
        return "outdated"
    end
    -- LoadOnDemand libs (e.g. LibSharedMedia-3.0) are never auto-loaded when
    -- the host addon bundles its own copy, so IsAddOnLoaded returns false even
    -- when the standalone addon IS installed. DEMAND_LOADED means installed+enabled.
    if loadable == false and reason == "DEMAND_LOADED" then
        return "enabled"
    end
    return "missing"
end

local COMPANION_LABELS = {
    enabled     = "DASH_INT_COMPANION_ENABLED",
    disabled    = "DASH_INT_COMPANION_DISABLED",
    outdated    = "DASH_INT_COMPANION_OUTDATED",
    missing     = "DASH_INT_COMPANION_MISSING",
    unsupported = "DASH_INT_COMPANION_UNSUPPORTED",
}

--- What the companion (bridge) pill should say for a feed entry.
--- A bridge whose feed entry says it has no Forever build is reported as
--- "unsupported" on Forever whenever it isn't running, whatever the client's
--- reason. Depending on the player's AddOn list, the client reports it as
--- disabled ("Bridge: Off") or out of date; neither tells the player that no
--- build for Forever exists (issue #591). If the bridge does load (a player
--- edited its TOC, or it gained a Forever build before this flag was cleared),
--- it is reported as running.
--- @param entry table  feed entry (companionAddon, companionForever)
--- @param state string  GetIntegrationState of the companion
--- @param isForever boolean
--- @return string status, string labelKey
function Logic.GetCompanionStatus(entry, state, isForever)
    local status = state
    if isForever and entry and entry.companionForever == false and state ~= "enabled" then
        status = "unsupported"
    end
    if not COMPANION_LABELS[status] then status = "missing" end
    return status, COMPANION_LABELS[status]
end

return Logic
