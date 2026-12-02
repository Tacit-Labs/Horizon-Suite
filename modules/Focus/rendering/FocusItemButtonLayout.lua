--[[
    Horizon Suite - Focus - Inline Quest Item Button (layout logic)
    Pure functions: which side of a tracker entry the quest item button sits on, and how much
    room it takes from the text. No frames, so tools/ tests can load it.
]]

local addon = _G.HorizonSuite

--- Normalise the questItemButtonSide setting. Anything but "left" means "right" (the old layout).
-- @param side any
-- @return string "left" or "right"
local function NormalizeQuestItemButtonSide(side)
    if side == "left" then return "left" end
    return "right"
end

--- Work out where the inline quest item button goes and what space it reserves.
-- Right (default): the item shares the right gutter with the LFG button,
--   laid out right to left as [LFG] [gap] [item] [gap] [text].
-- Left: the item sits just after the quest type icon column, and the title (with everything
--   anchored to it) moves right by the button's width plus a gap.
-- A recipe's AH button owns the whole right gutter, as before.
-- @param o table { showItem, showLfg, showAh, side, itemSize, lfgSize, ahSize, gap, leftStartX }
-- @return table { side, rightGutterW, leftPadW, itemPoint, itemX }
--   itemPoint is the entry anchor ("TOPLEFT" or "TOPRIGHT") for the button's same-named point,
--   itemX its x offset from that anchor. leftPadW is the extra title offset; both widths also
--   come off the text width.
local function ComputeQuestItemButtonLayout(o)
    local side     = NormalizeQuestItemButtonSide(o.side)
    local itemSize = o.itemSize or 0
    local lfgSize  = o.lfgSize or 0
    local gap      = o.gap or 0
    local r = { side = side, rightGutterW = 0, leftPadW = 0, itemPoint = "TOPRIGHT", itemX = 0 }

    local itemInRightGutter = o.showItem and side == "right"
    if itemInRightGutter and o.showLfg then
        r.rightGutterW = itemSize + gap + lfgSize + gap
    elseif itemInRightGutter then
        r.rightGutterW = itemSize + gap
    elseif o.showLfg then
        r.rightGutterW = lfgSize + gap
    end
    if o.showAh then
        r.rightGutterW = (o.ahSize or 0) + gap
    end

    if o.showItem then
        if side == "left" then
            r.leftPadW  = itemSize + gap
            r.itemPoint = "TOPLEFT"
            r.itemX     = o.leftStartX or 0
        else
            r.itemPoint = "TOPRIGHT"
            r.itemX     = o.showLfg and -(lfgSize + gap) or 0
        end
    end
    return r
end

addon.NormalizeQuestItemButtonSide = NormalizeQuestItemButtonSide
addon.ComputeQuestItemButtonLayout = ComputeQuestItemButtonLayout
