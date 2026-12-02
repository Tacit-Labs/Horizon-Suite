--[[
    Horizon Suite - Colour sources (class colour / class resource colour)

    Any colour picker can follow the player's class colour or the colour of their current
    resource bar (mana, rage, energy, ...) instead of a fixed colour. The choice is kept per
    profile in `colorSources` ({ [sourceKey] = "class" | "resource" }).

    How a followed colour reaches the screen: when the source can change (login, which also
    covers a profile switch since that reloads, a spec change, a shapeshift that changes the
    power bar), the resolved colour is written through the option's own setter. Every module's
    existing draw code then reads an ordinary colour, so no module needs its own branch.

    A source key names where the colour lives:
      "<dbKey>"                    a colour row (found in addon.OptionCategories; its own
                                   setter is used), else a table at <dbKey>, or split
                                   <dbKey>R/G/B keys when the defaults know them.
      "<root>/<k1>/<k2>/..."       a colour inside a table setting, e.g.
                                   "colorMatrix/categories/DEFAULT/title".

    Must load after OptionsSearch.lua so OptionCategories is complete.
]]
local addon = _G.HorizonSuite
if not addon then return end

local CS = {}
addon.ColorSources = CS

local DB_KEY = "colorSources"
local MODES = { class = true, resource = true }
CS.MODES = MODES
local TOLERANCE = 0.002  -- below one 0-255 step: same colour, skip the write

-- ---------------------------------------------------------------------------
-- Resolving a mode to a colour
-- ---------------------------------------------------------------------------

--- The player's class colour, or nil when it can't be read.
--- @return number|nil, number|nil, number|nil
function CS.ClassColor()
    local ok, _, classFile = pcall(UnitClass, "player")
    if not ok or type(classFile) ~= "string" then return nil end
    local cc = C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile)
    if cc and type(cc.r) == "number" then return cc.r, cc.g, cc.b end
    local rc = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[classFile]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
    if rc and type(rc.r) == "number" then return rc.r, rc.g, rc.b end
    return nil
end

--- The colour of the player's current power bar (as Blizzard's PowerBarColor gives it), or nil.
--- @return number|nil, number|nil, number|nil
function CS.ResourceColor()
    if type(UnitPowerType) ~= "function" or type(PowerBarColor) ~= "table" then return nil end
    local ok, powerType, powerToken = pcall(UnitPowerType, "player")
    if not ok then return nil end
    local c = (type(powerToken) == "string" and PowerBarColor[powerToken])
        or (type(powerType) == "number" and PowerBarColor[powerType])
    if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
    return nil
end

--- Resolve a mode to r, g, b; nil for "custom", an unknown mode, or a colour that can't be read.
--- @param mode string|nil
function CS.Resolve(mode)
    if mode == "class" then return CS.ClassColor() end
    if mode == "resource" then return CS.ResourceColor() end
    return nil
end

-- ---------------------------------------------------------------------------
-- Stored choice (per profile)
-- ---------------------------------------------------------------------------

--- The mode a source key follows, or nil for a fixed (custom) colour.
--- @param sourceKey string
--- @return string|nil
function CS.Get(sourceKey)
    if type(sourceKey) ~= "string" or not addon.GetDB then return nil end
    local t = addon.GetDB(DB_KEY, nil)
    local v = type(t) == "table" and t[sourceKey] or nil
    if MODES[v] then return v end
    return nil
end

--- Set or clear (nil / "custom") the mode for a source key. Stores nothing once empty.
--- @param sourceKey string
--- @param mode string|nil
function CS.Set(sourceKey, mode)
    if type(sourceKey) ~= "string" or not addon.GetDB or not addon.SetDB then return end
    if not MODES[mode] then mode = nil end
    local t = addon.GetDB(DB_KEY, nil)
    if type(t) ~= "table" then
        if mode == nil then return end
        t = {}
    end
    t[sourceKey] = mode
    addon.SetDB(DB_KEY, next(t) and t or nil)
end

--- Clear every source key equal to `key` or inside it ("key/..."); used by a row reset.
--- @param key string
function CS.ClearUnder(key)
    if type(key) ~= "string" or not addon.GetDB then return end
    local t = addon.GetDB(DB_KEY, nil)
    if type(t) ~= "table" then return end
    local prefix = key .. "/"
    for k in pairs(t) do
        if k == key or k:sub(1, #prefix) == prefix then CS.Set(k, nil) end
    end
end

-- ---------------------------------------------------------------------------
-- Writers: put a resolved colour where a source key's setting lives
-- ---------------------------------------------------------------------------

local function Resolve(v)
    if type(v) == "function" then
        local ok, res = pcall(v)
        return ok and res or nil
    end
    return v
end

local rowIndex  -- [dbKey] = colour row; built on first use

--- Colour rows by dbKey from addon.OptionCategories. Rows missing from the options (a module
--- pruned for the platform) fall back to the storage writers below.
local function RowFor(dbKey)
    if not rowIndex then
        rowIndex = {}
        for _, cat in ipairs(addon.OptionCategories or {}) do
            local opts = Resolve(cat.options)
            if type(opts) == "table" then
                for _, opt in ipairs(opts) do
                    if type(opt) == "table" and opt.type == "color" and type(opt.dbKey) == "string"
                        and rowIndex[opt.dbKey] == nil then
                        rowIndex[opt.dbKey] = opt
                    end
                end
            end
        end
    end
    return rowIndex[dbKey]
end
CS._RowFor = RowFor
function CS._ResetIndex() rowIndex = nil end

local function Split(sourceKey)
    local parts = {}
    for p in sourceKey:gmatch("[^/]+") do parts[#parts + 1] = p end
    return parts
end

local function Same(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= TOLERANCE end

local function SameRGB(cur, r, g, b)
    return type(cur) == "table" and Same(cur[1], r) and Same(cur[2], g) and Same(cur[3], b)
end

local setDB = function(k, v)
    if addon.OptionsData_SetDB then addon.OptionsData_SetDB(k, v) else addon.SetDB(k, v) end
end

--- Write r, g, b to a source key, keeping any alpha it already has. Returns true when
--- something changed.
--- @param sourceKey string
--- @return boolean
function CS.Write(sourceKey, r, g, b)
    if type(sourceKey) ~= "string" or type(r) ~= "number" then return false end
    local parts = Split(sourceKey)
    if #parts == 0 then return false end

    -- A colour inside a table setting.
    if #parts > 1 then
        local root = addon.GetDB(parts[1], nil)
        if type(root) ~= "table" then root = {} end
        local node = root
        for i = 2, #parts - 1 do
            if type(node[parts[i]]) ~= "table" then node[parts[i]] = {} end
            node = node[parts[i]]
        end
        local leaf = parts[#parts]
        local cur = node[leaf]
        if SameRGB(cur, r, g, b) then return false end
        local a = type(cur) == "table" and cur[4] or nil
        node[leaf] = { r, g, b, a }
        setDB(parts[1], root)
        return true
    end

    local key = parts[1]
    local row = RowFor(key)
    if row and type(row.set) == "function" then
        local cur = { pcall(row.get or function() end) }
        local a
        if cur[1] then
            if type(cur[2]) == "table" then
                if SameRGB(cur[2], r, g, b) then return false end
                a = cur[2][4]
            else
                if SameRGB({ cur[2], cur[3], cur[4] }, r, g, b) then return false end
                a = cur[5]
            end
        end
        row.set(r, g, b, type(a) == "number" and a or 1)
        return true
    end

    -- Split <key>R/G/B keys when the defaults know them.
    local split = addon.OptionSplitColorKeys and addon.OptionSplitColorKeys(key) or {}
    if #split > 0 then
        local cur = { addon.GetDB(key .. "R", nil), addon.GetDB(key .. "G", nil), addon.GetDB(key .. "B", nil) }
        if SameRGB(cur, r, g, b) then return false end
        setDB(key .. "R", r); setDB(key .. "G", g); setDB(key .. "B", b)
        return true
    end

    -- A table at <key>.
    local cur = addon.GetDB(key, nil)
    if SameRGB(cur, r, g, b) then return false end
    local a = type(cur) == "table" and cur[4] or nil
    setDB(key, { r, g, b, a })
    return true
end

--- Re-resolve every followed colour in the active profile and write any that moved.
--- Returns how many were written.
--- @param onlyMode string|nil  Limit to one mode (e.g. "resource" on a shapeshift)
--- @return number
function CS.ApplyAll(onlyMode)
    local t = addon.GetDB and addon.GetDB(DB_KEY, nil)
    if type(t) ~= "table" then return 0 end
    local written = 0
    for sourceKey, mode in pairs(t) do
        if MODES[mode] and (onlyMode == nil or onlyMode == mode) then
            local r, g, b = CS.Resolve(mode)
            if r then
                local ok, changed = pcall(CS.Write, sourceKey, r, g, b)
                if ok and changed then written = written + 1 end
            end
        end
    end
    return written
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------

if type(CreateFrame) == "function" then
    local pending, pendingMode = false, nil
    local function Schedule(mode)
        -- Coalesce a burst (shapeshift + spec change in one frame) into one pass.
        if pending then
            if pendingMode ~= mode then pendingMode = nil end
            return
        end
        pending, pendingMode = true, mode
        local function run()
            pending = false
            local m = pendingMode
            pendingMode = nil
            CS.ApplyAll(m)
        end
        if C_Timer and C_Timer.After then C_Timer.After(0.1, run) else run() end
    end

    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(self, event, unit)
        if event == "PLAYER_LOGIN" then
            Schedule(nil)
            if self.RegisterUnitEvent then
                self:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
            else
                self:RegisterEvent("UNIT_DISPLAYPOWER")
            end
            pcall(self.RegisterEvent, self, "PLAYER_SPECIALIZATION_CHANGED")
        elseif event == "UNIT_DISPLAYPOWER" then
            if unit == nil or unit == "player" then Schedule("resource") end
        elseif event == "PLAYER_SPECIALIZATION_CHANGED" then
            if unit == nil or unit == "player" then Schedule("resource") end
        end
    end)
end
