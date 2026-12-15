--[[
    Horizon Suite - Vista - Minimap redraw
    The game draws the minimap terrain once for the current size, mask and zoom,
    and only draws it again when the zoom level changes. When anything else about
    the minimap changes (its size, scale or mask, or it is shown again after being
    hidden), the old drawing is thrown away and the map stays black until the next
    zoom. Setting the zoom to the value it already has does nothing, so Vista
    steps one level away and straight back in the same frame: the game redraws,
    and the player never sees the in-between level.

    Pure logic with no game calls of its own: the minimap, the deferral function
    and the logger are passed in, so tools/test_vista_redraw_logic.js can drive it
    with a fake minimap.
]]

local addon = _G._HorizonSuite_Loading or _G.HorizonSuiteBeta or _G.HorizonSuite
if not addon then return end

addon.Vista = addon.Vista or {}
local Vista = addon.Vista

--- Build a redrawer for one minimap frame.
-- @param map table      The minimap (needs GetZoom and SetZoom; GetZoomLevels is optional)
-- @param defer function Runs a callback on a later frame, e.g. function(fn) C_Timer.After(0, fn) end
-- @param log function|nil Called with one string per redraw, for the Vista debug panel
-- @return table { Now(reason), Request(reason), IsBusy() }
function Vista.CreateMinimapRedrawer(map, defer, log)
    local busy, pending = false, false
    local reasons = {}

    local function Now(reason)
        if busy or not map or not map.GetZoom or not map.SetZoom then return false end
        local z = tonumber(map:GetZoom()) or 0
        local levels = map.GetZoomLevels and tonumber(map:GetZoomLevels()) or nil
        -- Step towards the middle of the range so the in-between level always exists.
        local other
        if z > 0 then
            other = z - 1
        elseif levels == nil or levels > 1 then
            other = z + 1
        else
            return false   -- a single zoom level: nothing to step to
        end
        busy = true
        local ok = pcall(function()
            map:SetZoom(other)
            map:SetZoom(z)
        end)
        busy = false
        if not ok then
            -- Never leave the map on the in-between level.
            pcall(function() map:SetZoom(z) end)
        end
        if log then log("Minimap redraw (" .. tostring(reason or "?") .. ")") end
        return ok
    end

    -- Coalesce: many triggers in one frame (size, mask and scale set together) give one redraw,
    -- after the game has taken all of them in.
    local function Request(reason)
        reasons[#reasons + 1] = tostring(reason or "?")
        if pending then return end
        pending = true
        defer(function()
            pending = false
            local why = table.concat(reasons, ", ")
            for i = #reasons, 1, -1 do reasons[i] = nil end
            Now(why)
        end)
    end

    return {
        Now = Now,
        Request = Request,
        IsBusy = function() return busy end,
    }
end

--- Ask for a minimap redraw on the next frame. Does nothing until Vista.Init has built the redrawer.
-- @param reason string What changed, shown in the Vista debug panel
function Vista.RequestMinimapRedraw(reason)
    local r = Vista._minimapRedraw
    if r then r.Request(reason) end
end
