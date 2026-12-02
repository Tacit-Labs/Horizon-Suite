--[[
    Horizon Suite - Vista - Ctrl-click map pin
    Hold Ctrl and left-click the minimap to place the game's map pin (user waypoint) at the
    clicked point, as Ctrl-click does on the world map. On by default (vistaCtrlClickPin).

    How the click becomes a map position:
      1. The cursor's offset from the minimap centre, in the minimap's own units. Vista keeps the
         Minimap frame at 256 x 256 and scales it, so half its width is the view radius.
      2. Offset -> yards, using the minimap's view radius for the current zoom.
      3. With Rotate Minimap on, the map turns with the player: screen up is the way they face,
         so the offset is turned by GetPlayerFacing() into north/east.
      4. The player's world position (from their map position) plus that offset gives the target
         world point, which is converted back to a position on the player's map, or on a parent
         map when the point lies past the zone's edge.

    The logic functions take every game value as an argument so they can be checked outside the
    game (tools/test_vista_map_pin_logic.js). Only Vista.SetupMinimapPin touches frames.

    Clicks reach us through a transparent button over the minimap that takes the mouse only while
    Ctrl is held, so ordinary clicks still ping, and the Minimap's own scripts are never replaced.
]]

local addon = _G.HorizonSuite
if not addon then return end
addon.Vista = addon.Vista or {}
local Vista = addon.Vista

local MapPin = {}
Vista.MapPin = MapPin

-- Minimap view diameter in yards per zoom level (0 = most zoomed out), used only when the client
-- has no C_Minimap.GetViewRadius. Long-standing values for the default minimap.
local DIAMETER_OUTDOOR = { [0] = 466 + 2/3, 400, 333 + 1/3, 266 + 2/3, 200, 133 + 1/3 }
local DIAMETER_INDOOR  = { [0] = 300, 240, 180, 120, 80, 50 }

--- View radius in yards from the fallback table.
-- @param zoom number Minimap:GetZoom()
-- @param indoors boolean
-- @return number|nil
function MapPin.FallbackRadius(zoom, indoors)
    local t = indoors and DIAMETER_INDOOR or DIAMETER_OUTDOOR
    local d = t[tonumber(zoom) or 0]
    return d and d / 2 or nil
end

--- Turn a click offset on the minimap into yards north and east of the player.
-- @param dx number cursor x minus minimap centre x, in minimap units (right is positive)
-- @param dy number cursor y minus minimap centre y, in minimap units (up is positive)
-- @param half number half the minimap's width in the same units
-- @param radius number view radius in yards
-- @param rotate boolean Rotate Minimap is on
-- @param facing number|nil GetPlayerFacing(): radians, 0 = north, counter-clockwise
-- @param circular boolean the minimap is round, so its corners show no map
-- @return number|nil north, number|nil east, or nil and a reason
function MapPin.OffsetToYards(dx, dy, half, radius, rotate, facing, circular)
    if type(dx) ~= "number" or type(dy) ~= "number" then return nil, "nocursor" end
    if type(half) ~= "number" or half <= 0 then return nil, "nosize" end
    if type(radius) ~= "number" or radius <= 0 then return nil, "noradius" end
    if math.abs(dx) > half or math.abs(dy) > half then return nil, "outside" end
    if circular and (dx * dx + dy * dy) > half * half then return nil, "outside" end
    local ux, uy = dx / half * radius, dy / half * radius
    if not rotate then return uy, ux end
    if type(facing) ~= "number" then return nil, "nofacing" end
    -- Screen up is the facing direction; turn the screen vector counter-clockwise by facing.
    local c, s = math.cos(facing), math.sin(facing)
    local east  = ux * c - uy * s
    local north = ux * s + uy * c
    return north, east
end

--- Find the map position of a point a given distance from the player.
-- Game calls are passed in so this can run outside the client.
-- @param api table { mapForPlayer(), playerMapPos(mapID) -> x, y, worldFromMap(mapID, x, y) -> continent, wx, wy,
--                   mapFromWorld(continent, wx, wy, mapID) -> x, y, parentOf(mapID) -> mapID|nil,
--                   canPin(mapID) -> boolean }
-- @param north number yards north of the player
-- @param east number yards east of the player
-- @return number|nil mapID, number x, number y; or nil and a reason
function MapPin.ResolveTarget(api, north, east)
    local mapID = api.mapForPlayer()
    if not mapID then return nil, "nomap" end
    local px, py = api.playerMapPos(mapID)
    if type(px) ~= "number" or type(py) ~= "number" then return nil, "noposition" end
    local continent, wx, wy = api.worldFromMap(mapID, px, py)
    if not continent or type(wx) ~= "number" or type(wy) ~= "number" then return nil, "noworld" end
    -- World coordinates: x grows to the north, y grows to the west.
    local tx, ty = wx + north, wy - east
    local tried = 0
    local id = mapID
    while id and tried < 8 do
        tried = tried + 1
        if api.canPin(id) then
            local x, y = api.mapFromWorld(continent, tx, ty, id)
            if type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                return id, x, y
            end
        end
        id = api.parentOf(id)
    end
    return nil, "offmap"
end

-- ============================================================================
-- GAME SIDE
-- ============================================================================

local function Enabled()
    if not addon:IsModuleEnabled("vista") then return false end
    local D = addon.VISTA_DEFAULTS
    local default = not D or D.vistaCtrlClickPin ~= false
    return addon.GetDB and addon.GetDB("vistaCtrlClickPin", default) and true or false
end

local function ViewRadius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok, r = pcall(C_Minimap.GetViewRadius)
        if ok and type(r) == "number" and r > 0 then return r end
    end
    local zoom = Minimap.GetZoom and Minimap:GetZoom() or 0
    local indoors = IsIndoors and IsIndoors() and true or false
    return MapPin.FallbackRadius(zoom, indoors)
end

local function IsRotating()
    local v = (C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("rotateMinimap")) or (GetCVar and GetCVar("rotateMinimap"))
    return v == "1"
end

local gameApi = {
    mapForPlayer = function() return C_Map.GetBestMapForUnit("player") end,
    playerMapPos = function(mapID)
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        if not pos then return nil end
        return pos:GetXY()
    end,
    worldFromMap = function(mapID, x, y)
        local continent, world = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
        if not continent or not world then return nil end
        return continent, world:GetXY()
    end,
    mapFromWorld = function(continent, wx, wy, mapID)
        local _, pos = C_Map.GetMapPosFromWorldPos(continent, CreateVector2D(wx, wy), mapID)
        if not pos then return nil end
        return pos:GetXY()
    end,
    parentOf = function(mapID)
        local info = C_Map.GetMapInfo(mapID)
        local p = info and info.parentMapID
        if p and p ~= 0 and p ~= mapID then return p end
        return nil
    end,
    canPin = function(mapID)
        if not C_Map.CanSetUserWaypointOnMap then return true end
        return C_Map.CanSetUserWaypointOnMap(mapID) and true or false
    end,
}

local function Refuse(reason)
    addon.Log.debug("vista", "Map pin not placed: " .. tostring(reason))
    local L = addon.L
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(L["VISTA_MAP_PIN_CANNOT_PLACE"], 1, 0.1, 0.1)
    end
end

--- Place the map pin where the cursor is on the minimap. Returns true when a pin was placed.
function Vista.PlaceMinimapPinAtCursor()
    if not (C_Map and C_Map.SetUserWaypoint and UiMapPoint and CreateVector2D) then
        Refuse("noapi"); return false
    end
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    if not (scale and cx and cy and x and y) then Refuse("nocursor"); return false end
    local dx, dy = x / scale - cx, y / scale - cy
    local half = (Minimap:GetWidth() or 0) / 2
    local facing = GetPlayerFacing and GetPlayerFacing() or nil
    local circular = addon.GetDB and addon.GetDB("vistaCircular", false) and true or false

    local north, east = MapPin.OffsetToYards(dx, dy, half, ViewRadius(), IsRotating(), facing, circular)
    if not north then
        if east ~= "outside" then Refuse(east) end   -- a click in a round map's corner just does nothing
        return false
    end
    local ok, mapID, mx, my = pcall(MapPin.ResolveTarget, gameApi, north, east)
    if not ok or not mapID then Refuse(ok and mx or mapID); return false end

    local placed = pcall(function()
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, mx, my))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end)
    if not placed then Refuse("setfailed"); return false end
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK then
        PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_CONTROL_CLICK)
    end
    addon.Log.debug("vista", string.format("Map pin placed on map %s at %.3f, %.3f", tostring(mapID), mx, my))
    return true
end

local catcher

local function UpdateCatcher()
    if not catcher then return end
    catcher:EnableMouse(Enabled() and IsControlKeyDown() and true or false)
end

--- Create the Ctrl-click catcher over the minimap. Safe to call more than once.
function Vista.SetupMinimapPin()
    if catcher or not Minimap or not CreateFrame then return end
    catcher = CreateFrame("Button", nil, Minimap)
    catcher:SetAllPoints(Minimap)
    catcher:SetFrameLevel((Minimap:GetFrameLevel() or 2) + 1)
    catcher:RegisterForClicks("LeftButtonUp")
    catcher:EnableMouse(false)
    catcher:SetScript("OnClick", function()
        -- Ctrl may have been let go outside the game window, so the release event never came.
        if not IsControlKeyDown() or not Enabled() then UpdateCatcher(); return end
        Vista.PlaceMinimapPinAtCursor()
    end)
    catcher:SetScript("OnEnter", UpdateCatcher)
    catcher:RegisterEvent("MODIFIER_STATE_CHANGED")
    catcher:SetScript("OnEvent", UpdateCatcher)
end
