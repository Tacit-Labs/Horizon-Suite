--[[
    Horizon Suite - Horizon Insight (Tooltip Fader)

    Fades a unit tooltip out after the game has already hidden it.

    Why a copy: when the mouse leaves a world unit, the client hides GameTooltip
    itself, in the same frame, before any addon code can run (confirmed in game
    on #607: GameTooltip's OnHide fired and Insight's own dismiss never did).
    Fading GameTooltip's alpha therefore never gets a chance, and keeping it
    shown would mean replacing GameTooltip methods, which taints it (see the
    note above ApplyTRP3Integration in InsightCore.lua).

    So at OnHide this takes a snapshot of every visible font string and texture
    on the tooltip (and its visible child frames: backdrop, icons, embedded
    item), rebuilds them on a private frame at the same place and scale, and
    fades that frame out. Nothing is read or written on GameTooltip except
    getters, and every getter goes through pcall.

    When there is no fade and the tooltip just goes, as before:
      - in combat;
      - when any line's text or spot is secret: a copy with lines missing
        would be wrong, so no copy at all (a secret texture only drops itself);
      - when it was shown and hidden in the same frame (never drawn);
      - when the game is only refilling it: its owner is a frame still under
        the mouse (the world itself never counts as such an owner).
    The game can resize the tooltip in its own OnHide before ours runs, so the
    copy goes where Note() last saw it drawn, when that was after it showed.
]]

local addon = _G.HorizonSuite
addon.Insight = addon.Insight or {}
local Insight = addon.Insight

local MAX_CHILD_DEPTH = 2

local issecretvalue = _G.issecretvalue
local function IsSecret(v)
    if not issecretvalue then return false end
    local ok, secret = pcall(issecretvalue, v)
    return ok and secret and true or false
end

local function SafeCall(obj, method, ...)
    local fn = obj and obj[method]
    if not fn then return false end
    return pcall(fn, obj, ...)
end

-- A plain number, or nil when the value is missing or secret (arithmetic on a
-- secret value errors, so pcall turns it into nil).
local function PlainNumber(v)
    if type(v) ~= "number" then return nil end
    local ok, r = pcall(function() return v + 0 end)
    if ok then return r end
    return nil
end

local function IsHidden(obj)
    local okShown, shown = SafeCall(obj, "IsShown")
    if okShown and not shown then return true end
    local okAlpha, alpha = SafeCall(obj, "GetAlpha")
    alpha = okAlpha and PlainNumber(alpha)
    if alpha and alpha < 0.01 then return true end
    return false
end

-- Collect the visible regions of frame and of its visible children, in draw order.
local function CollectRegions(frame, out, depth)
    local ok, regions = pcall(function() return { frame:GetRegions() } end)
    if ok then
        for _, r in ipairs(regions) do
            if not IsHidden(r) then out[#out + 1] = r end
        end
    end
    if depth >= MAX_CHILD_DEPTH then return end
    local okC, children = pcall(function() return { frame:GetChildren() } end)
    if not okC then return end
    for _, child in ipairs(children) do
        local okF, forbidden = SafeCall(child, "IsForbidden")
        if not (okF and forbidden) and not IsHidden(child) then
            CollectRegions(child, out, depth + 1)
        end
    end
end

-- Region rectangle relative to the source's top-left, in the source's scale units.
local function RelativeRect(region, srcLeft, srcTop, srcScale)
    local okL, left   = SafeCall(region, "GetLeft")
    local okT, top    = SafeCall(region, "GetTop")
    local okW, width  = SafeCall(region, "GetWidth")
    local okH, height = SafeCall(region, "GetHeight")
    local okS, scale  = SafeCall(region, "GetEffectiveScale")
    left, top, width, height, scale =
        okL and PlainNumber(left), okT and PlainNumber(top), okW and PlainNumber(width),
        okH and PlainNumber(height), okS and PlainNumber(scale)
    if not (left and top and width and height and scale) or scale <= 0 then return nil end
    local k = scale / srcScale
    return left * k - srcLeft, top * k - srcTop, width * k, height * k, k
end

local function CopyFontString(dst, src, k)
    local okF, font, size, flags = SafeCall(src, "GetFont")
    size = okF and PlainNumber(size)
    if okF and font and size then
        if not pcall(dst.SetFont, dst, font, size * k, flags or "") then return false end
    else
        local okO, obj = SafeCall(src, "GetFontObject")
        if not (okO and obj) or not pcall(dst.SetFontObject, dst, obj) then return false end
    end
    local okTx, text = SafeCall(src, "GetText")
    if not okTx then return "secret" end
    if IsSecret(text) then return "secret" end
    if text == nil or text == "" then return false end
    if not pcall(dst.SetText, dst, text) then return "secret" end
    local okC, r, g, b, a = SafeCall(src, "GetTextColor")
    if okC then pcall(dst.SetTextColor, dst, r, g, b, a) else dst:SetTextColor(1, 1, 1, 1) end
    local okSO, sx, sy = SafeCall(src, "GetShadowOffset")
    if okSO then pcall(dst.SetShadowOffset, dst, sx, sy) end
    local okSC, sr, sg, sb, sa = SafeCall(src, "GetShadowColor")
    if okSC then pcall(dst.SetShadowColor, dst, sr, sg, sb, sa) end
    local okJH, jh = SafeCall(src, "GetJustifyH")
    if not okJH or not jh then jh = "LEFT" end
    pcall(dst.SetJustifyH, dst, jh)
    local okJV, jv = SafeCall(src, "GetJustifyV")
    if okJV and jv then pcall(dst.SetJustifyV, dst, jv) end
    local okWW, ww = SafeCall(src, "CanWordWrap")
    if okWW then pcall(dst.SetWordWrap, dst, ww and true or false) end
    local okSp, sp = SafeCall(src, "GetSpacing")
    sp = okSp and PlainNumber(sp)
    if sp then pcall(dst.SetSpacing, dst, sp * k) end
    return true, jh
end

local function CopyTexture(dst, src)
    local okA, atlas = SafeCall(src, "GetAtlas")
    if okA and atlas and atlas ~= "" then
        if not pcall(dst.SetAtlas, dst, atlas) then return false end
    else
        local okT, tex = SafeCall(src, "GetTexture")
        if not okT or tex == nil or IsSecret(tex) then return false end
        if not pcall(dst.SetTexture, dst, tex) then return false end
        local okC, c = pcall(function() return { src:GetTexCoord() } end)
        if okC and #c == 8 then pcall(dst.SetTexCoord, dst, unpack(c)) end
    end
    local okV, r, g, b, a = SafeCall(src, "GetVertexColor")
    if okV then pcall(dst.SetVertexColor, dst, r, g, b, a) else dst:SetVertexColor(1, 1, 1, 1) end
    local okB, mode = SafeCall(src, "GetBlendMode")
    if okB and mode then pcall(dst.SetBlendMode, dst, mode) end
    local okD, desat = SafeCall(src, "IsDesaturated")
    if okD then pcall(dst.SetDesaturated, dst, desat and true or false) end
    local okHT, ht = SafeCall(src, "GetHorizTile")
    if okHT then pcall(dst.SetHorizTile, dst, ht and true or false) end
    local okVT, vt = SafeCall(src, "GetVertTile")
    if okVT then pcall(dst.SetVertTile, dst, vt and true or false) end
    return true
end

-- BackdropTemplateMixin's pieces, by the keys it stores them under.
local BACKDROP_PIECES = {
    "Center", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge",
    "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
}

-- Give dst the same backdrop and colours as src. False when src has none.
local function CopyBackdrop(dst, src)
    if not (dst.SetBackdrop and src.GetBackdrop) then return false end
    local ok, info = SafeCall(src, "GetBackdrop")
    if not ok or type(info) ~= "table" then
        pcall(dst.SetBackdrop, dst, nil)
        return false
    end
    if not pcall(dst.SetBackdrop, dst, info) then return false end
    local okC, r, g, b, a = SafeCall(src, "GetBackdropColor")
    if okC and r then pcall(dst.SetBackdropColor, dst, r, g, b, a) end
    local okB, br, bg, bb, ba = SafeCall(src, "GetBackdropBorderColor")
    if okB and br then pcall(dst.SetBackdropBorderColor, dst, br, bg, bb, ba) end
    return true
end

--- Build a fader for one tooltip frame.
-- fader:Start(duration) snapshots source as it looks now and fades the copy out
-- over duration seconds; returns true when a copy is showing. fader:Stop() hides
-- the copy at once. fader:IsFading() says whether a copy is on screen.
-- Call fader:Shown() from source's OnShow and fader:Note() each frame it shows.
function Insight.CreateTooltipFader(source, parent)
    parent = parent or UIParent
    local ghost = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    ghost:Hide()
    if ghost.EnableMouse then ghost:EnableMouse(false) end

    local fontPool, texPool = {}, {}
    local elapsed, duration, startAlpha = 0, 0, 1
    local note = { t = -1 }  -- where source was last drawn: left, top, width, height, time
    local shownAt = -1
    local fader = {}

    local function Now()
        return (GetTime and GetTime()) or 0
    end

    --- Remember where source is drawn now. Call every frame while it shows.
    function fader:Note()
        local okL, l = SafeCall(source, "GetLeft")
        local okT, t = SafeCall(source, "GetTop")
        local okW, w = SafeCall(source, "GetWidth")
        local okH, h = SafeCall(source, "GetHeight")
        l, t, w, h = okL and PlainNumber(l), okT and PlainNumber(t), okW and PlainNumber(w), okH and PlainNumber(h)
        if not (l and t and w and h) then note.t = -1; return end
        note.l, note.top, note.w, note.h, note.t = l, t, w, h, Now()
    end

    --- source is showing (again): drop any copy and note the time.
    function fader:Shown()
        shownAt = Now()
        self:Stop()
    end

    -- The owner is a frame still under the mouse: the game is refilling the
    -- tooltip (hide and show again at once), not saying goodbye.
    local function Refilling()
        local ok, owner = SafeCall(source, "GetOwner")
        if not ok or type(owner) ~= "table" or IsSecret(owner) then return false end
        if owner == parent or owner == rawget(_G, "UIParent") or owner == rawget(_G, "WorldFrame") then return false end
        local okV, visible = SafeCall(owner, "IsVisible")
        local okM, over = SafeCall(owner, "IsMouseOver")
        return okV and okM and visible == true and over == true
    end

    local function Release()
        for _, fs in ipairs(fontPool) do fs:Hide() end
        for _, tx in ipairs(texPool) do tx:Hide() end
    end

    function fader:Stop()
        if not ghost:IsShown() then return end
        ghost:Hide()
        ghost:SetAlpha(1)
        Release()
    end

    function fader:IsFading()
        return ghost:IsShown() and true or false
    end

    ghost:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + (dt or 0)
        local alpha = startAlpha * (1 - elapsed / duration)
        if alpha <= 0 then
            fader:Stop()
            return
        end
        ghost:SetAlpha(alpha)
    end)

    function fader:Start(seconds)
        self:Stop()
        seconds = PlainNumber(seconds)
        if not seconds or seconds <= 0 then return false end
        if InCombatLockdown and InCombatLockdown() then return false end
        if shownAt == Now() then return false end
        if Refilling() then return false end
        local okA, srcAlpha = SafeCall(source, "GetAlpha")
        srcAlpha = okA and PlainNumber(srcAlpha) or 1
        if srcAlpha < 0.05 then return false end

        local okS, srcScale = SafeCall(source, "GetEffectiveScale")
        local okL, srcLeft  = SafeCall(source, "GetLeft")
        local okT, srcTop   = SafeCall(source, "GetTop")
        local okW, srcW     = SafeCall(source, "GetWidth")
        local okH, srcH     = SafeCall(source, "GetHeight")
        srcScale, srcLeft, srcTop, srcW, srcH =
            okS and PlainNumber(srcScale), okL and PlainNumber(srcLeft), okT and PlainNumber(srcTop),
            okW and PlainNumber(srcW), okH and PlainNumber(srcH)
        -- Box where it was last drawn; lines and icons are still where they were.
        local boxLeft, boxTop, boxW, boxH = srcLeft, srcTop, srcW, srcH
        if note.t >= shownAt and note.t >= 0 then
            boxLeft, boxTop, boxW, boxH = note.l, note.top, note.w, note.h
        end
        local parentScale = PlainNumber(parent:GetEffectiveScale())
        if not (srcScale and boxLeft and boxTop and boxW and boxH and parentScale)
            or srcScale <= 0 or parentScale <= 0 or boxW <= 0 or boxH <= 0 then
            return false
        end

        local regions = {}
        CollectRegions(source, regions, 0)
        -- The backdrop stretches with the tooltip, which the game may already
        -- have shrunk: the copy gets its own backdrop at the noted size instead.
        local skip = {}
        local hasBackdrop = CopyBackdrop(ghost, source)
        if hasBackdrop then
            for _, key in ipairs(BACKDROP_PIECES) do
                local piece = rawget(source, key)
                if piece then skip[piece] = true end
            end
        end

        local nFont, nTex = 0, 0
        for _, r in ipairs(regions) do
            local okType, kind = SafeCall(r, "GetObjectType")
            if okType and (kind == "FontString" or kind == "Texture") and not skip[r] then
                local x, y, w, h, k = RelativeRect(r, boxLeft, boxTop, srcScale)
                if not x and kind == "FontString" then
                    -- A line whose spot can't be read (secret): no copy at all.
                    local okTx, txt = SafeCall(r, "GetText")
                    if not okTx or IsSecret(txt) or (txt ~= nil and txt ~= "") then
                        Release()
                        return false
                    end
                end
                if x and w > 0 and h > 0 then
                    local dst, copied, justify
                    if kind == "FontString" then
                        dst = fontPool[nFont + 1] or ghost:CreateFontString(nil, "OVERLAY")
                        fontPool[nFont + 1] = dst
                        copied, justify = CopyFontString(dst, r, k)
                        if copied == "secret" then
                            Release()
                            return false
                        end
                        if copied then nFont = nFont + 1 end
                    else
                        dst = texPool[nTex + 1] or ghost:CreateTexture(nil, "ARTWORK")
                        texPool[nTex + 1] = dst
                        copied = CopyTexture(dst, r)
                        if copied then
                            nTex = nTex + 1
                            local okDL, layer, sub = SafeCall(r, "GetDrawLayer")
                            if okDL and layer then pcall(dst.SetDrawLayer, dst, layer, sub or 0) end
                        end
                    end
                    if copied then
                        dst:ClearAllPoints()
                        if kind == "FontString" then
                            -- A hair wider so the same words never wrap once more;
                            -- right-aligned text keeps its right edge.
                            if justify == "RIGHT" then
                                dst:SetPoint("TOPRIGHT", ghost, "TOPLEFT", x + w, y)
                            else
                                dst:SetPoint("TOPLEFT", ghost, "TOPLEFT", x, y)
                            end
                            dst:SetSize(w + 1, h)
                        else
                            dst:SetPoint("TOPLEFT", ghost, "TOPLEFT", x, y)
                            dst:SetSize(w, h)
                        end
                        dst:Show()
                    end
                end
            end
        end
        for i = nFont + 1, #fontPool do fontPool[i]:Hide() end
        for i = nTex + 1, #texPool do texPool[i]:Hide() end
        if nFont == 0 then
            Release()
            return false
        end

        local okStrata, strata = SafeCall(source, "GetFrameStrata")
        ghost:SetFrameStrata(okStrata and strata or "TOOLTIP")
        local okLvl, level = SafeCall(source, "GetFrameLevel")
        level = okLvl and PlainNumber(level)
        if level then ghost:SetFrameLevel(level) end
        ghost:SetScale(srcScale / parentScale)
        ghost:ClearAllPoints()
        ghost:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", boxLeft, boxTop)
        ghost:SetSize(boxW, boxH)
        elapsed, duration, startAlpha = 0, seconds, srcAlpha
        ghost:SetAlpha(srcAlpha)
        ghost:Show()
        return true
    end

    fader.frame = ghost
    return fader
end
