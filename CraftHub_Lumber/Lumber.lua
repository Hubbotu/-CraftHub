local ADDON, ns = ...
local CH = CraftHub
if not CH then return end
local UI = CH.UI
local SCOPE = "Lumber"
local function T(k, ...) return CH:T(SCOPE, k, ...) end

local DB
local M = { sort = "PER_LUMBER", prof = nil }
ns.M = M

local lumberByID = {}
for _, l in ipairs(ns.LUMBER) do lumberByID[l.id] = l end

-------------------------------------------------------------------------------
-- Item helpers
-------------------------------------------------------------------------------
local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local requested = {}

local function RequestItem(id)
    if requested[id] then return end
    requested[id] = true
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
end

local function ItemName(id, fallback)
    local name, _, quality = GetItemInfoFn(id)
    if type(name) == "table" then local t = name; name, quality = t.itemName, t.itemQuality end
    if name then return name, quality end
    RequestItem(id)
    return fallback or ("item:" .. id), nil
end

local function ItemIcon(id)
    local icon
    if C_Item and C_Item.GetItemInfoInstant then icon = select(5, C_Item.GetItemInfoInstant(id))
    elseif GetItemInfoInstant then icon = select(5, GetItemInfoInstant(id)) end
    return icon or 134400
end

local function ColorQuality(name, q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c and c.color then return c.color:WrapTextInColorCode(name) end
    return name
end

local function LumberName(l) return (ItemName(l.id, l.name)) end

-------------------------------------------------------------------------------
-- Reagents: static override (Data.lua) -> cache -> game client schematic
-------------------------------------------------------------------------------
local function Normalize(list)
    local out = {}
    for _, e in ipairs(list) do
        local ids = e.ids or (type(e[1]) == "table" and e[1]) or { e[1] }
        out[#out + 1] = { ids = ids, qty = e.qty or e[2] or 1 }
    end
    return out
end

local function ReadSchematic(spell)
    if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
    local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, spell, false)
    if not ok or type(sch) ~= "table" or type(sch.reagentSlotSchematics) ~= "table" then return nil end
    local basic = (Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic) or 1
    local out = {}
    for _, slot in ipairs(sch.reagentSlotSchematics) do
        if slot.reagentType == basic and type(slot.reagents) == "table" and #slot.reagents > 0 then
            local ids = {}
            for _, rg in ipairs(slot.reagents) do
                if rg.itemID then ids[#ids + 1] = rg.itemID end
            end
            if #ids > 0 then out[#out + 1] = { ids = ids, qty = slot.quantityRequired or 1 } end
        end
    end
    if #out == 0 then return nil end
    return out
end

local function GetReagents(rec)
    if rec._r then return rec._r end
    if rec.reagents then rec._r = Normalize(rec.reagents); return rec._r end
    local cached = DB and DB.reagents[rec.spell]
    if cached then rec._r = cached; return cached end
    local read = ReadSchematic(rec.spell)
    if read then
        if DB then DB.reagents[rec.spell] = read end
        rec._r = read
        return read
    end
end

-------------------------------------------------------------------------------
-- Profit calculation
-- perLumber = (sell price - total production cost) / amount of the selected lumber
-------------------------------------------------------------------------------
local function Analyze(rec, reagents, lumberID)
    local lumberQty = 0
    for _, e in ipairs(reagents) do
        for _, id in ipairs(e.ids) do
            if id == lumberID then lumberQty = lumberQty + e.qty; break end
        end
    end
    if lumberQty == 0 then return nil end

    local cost, complete = 0, true
    local entries = {}
    for _, e in ipairs(reagents) do
        local unit
        for _, id in ipairs(e.ids) do            -- cheapest quality tier
            local p = CH.Price:Get(id)
            if p and (not unit or p < unit) then unit = p end
        end
        local isLumber = false
        for _, id in ipairs(e.ids) do if id == lumberID then isLumber = true end end
        if unit then cost = cost + unit * e.qty else complete = false end
        entries[#entries + 1] = { ids = e.ids, qty = e.qty, unit = unit, isLumber = isLumber }
    end

    local sell, source = CH.Price:Get(rec.item)
    if sell and CH.db.ahCut then sell = sell * 0.95 end

    local a = {
        rec = rec, entries = entries, lumberQty = lumberQty, source = source,
        cost = complete and cost or nil, sell = sell,
    }
    if complete and sell then
        a.profit = sell - cost
        a.perLumber = a.profit / lumberQty
        if cost > 0 then a.margin = a.profit / cost * 100 end
    end
    return a
end

-------------------------------------------------------------------------------
-- Data model rebuild
-------------------------------------------------------------------------------
local function Num(x) return x ~= nil end

function M:Rebuild(keepOffset)
    local p = self.panel
    if not p or not DB then return end

    local counts, rows, unresolved = {}, {}, 0
    for _, rec in ipairs(ns.RECIPES) do
        local reag = GetReagents(rec)
        if not reag then
            unresolved = unresolved + 1
        else
            local seen = {}
            for _, e in ipairs(reag) do
                for _, id in ipairs(e.ids) do
                    if lumberByID[id] and not seen[id] then
                        seen[id] = true
                        counts[id] = (counts[id] or 0) + 1
                    end
                end
            end
            if not self.prof or rec.prof == self.prof then
                local a = Analyze(rec, reag, self.selected.id)
                if a then rows[#rows + 1] = a end
            end
        end
    end

    local key = (self.sort == "PROFIT" and "profit") or (self.sort == "MARGIN" and "margin") or "perLumber"
    table.sort(rows, function(a, b)
        local x, y = a[key], b[key]
        if x == nil and y == nil then return a.rec.spell < b.rec.spell end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return a.rec.spell < b.rec.spell end
        return x > y
    end)
    self.rows = rows

    -- left list (categorized by expansion)
    local left = {}
    for _, exp in ipairs(ns.EXPANSIONS) do
        left[#left + 1] = { kind = "header", exp = exp }
        for _, l in ipairs(ns.LUMBER) do
            if l.exp == exp then left[#left + 1] = { kind = "lumber", lumber = l, count = counts[l.id] or 0 } end
        end
    end
    p.leftList:SetData(left, true)
    p.rightList:SetData(rows, keepOffset)

    -- header / status
    local l = self.selected
    p.titleIcon:SetTexture(l.icon)
    p.titleText:SetText(LumberName(l))
    local price = CH.Price:Get(l.id)
    p.subText:SetText(T("lumber_price", price and CH:FormatMoney(price) or "|cff888888-|r"))

    local status = T("recipes_n", #rows)
    if unresolved > 0 then status = status .. "   |cffffaa33" .. T("unresolved", unresolved) .. "|r" end
    if not CH.Price:AnyAvailable() then status = "|cffff7755" .. T("no_price") .. "|r   " .. status end
    p.status:SetText(status)
    p.empty:SetShown(#rows == 0)
    p.empty:SetText(T("no_recipes"))

    for k, b in pairs(p.sortBtns) do b:SetSelected(self.sort == k) end
    p.profAll:SetSelected(self.prof == nil)
    for k, b in pairs(p.profBtns) do b:SetSelected(self.prof == k) end
end

local pending
local function DebouncedRebuild()
    if pending then return end
    pending = true
    C_Timer.After(0.4, function()
        pending = false
        if M.panel and M.panel:IsVisible() then M:Rebuild(true) end
    end)
end

-------------------------------------------------------------------------------
-- UI
-------------------------------------------------------------------------------
local COLW = 78

local function SignColor(v, text)
    if v == nil then return "|cff888888-|r" end
    return text
end

local function ShowRowTooltip(row)
    local d = row.d
    if not d then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local ok = pcall(GameTooltip.SetItemByID, GameTooltip, d.rec.item)
    if not ok then GameTooltip:ClearLines(); GameTooltip:AddLine(ItemName(d.rec.item)) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(T("tip_reagents"), 1, 0.82, 0)
    for _, e in ipairs(d.entries) do
        GameTooltip:AddDoubleLine(e.qty .. "x " .. ItemName(e.ids[1]),
            e.unit and CH:FormatMoney(e.unit * e.qty) or "?", 1, 1, 1, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(T("tip_lumber_needed"), tostring(d.lumberQty), 0.7, 0.7, 0.7, 1, 1, 1)
    GameTooltip:AddDoubleLine(T("tip_profession"), T("prof_" .. d.rec.prof), 0.7, 0.7, 0.7, 1, 1, 1)
    if d.source then GameTooltip:AddDoubleLine(T("tip_source"), d.source, 0.7, 0.7, 0.7, 1, 1, 1) end
    GameTooltip:Show()
end

local function CreateRightRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(true)
    row.hl = row:CreateTexture(nil, "BACKGROUND"); row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.03)
    row.sep = row:CreateTexture(nil, "BORDER")
    row.sep:SetPoint("BOTTOMLEFT"); row.sep:SetPoint("BOTTOMRIGHT"); row.sep:SetHeight(1)
    row.sep:SetColorTexture(1, 1, 1, 0.05)

    row.prof = row:CreateTexture(nil, "ARTWORK"); row.prof:SetSize(26, 26); row.prof:SetPoint("LEFT", 4, 0)
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(32, 32); row.icon:SetPoint("LEFT", row.prof, "RIGHT", 6, 0)

    row.cPer    = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.cProfit = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.cSell   = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.cCost   = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    local cols = { row.cPer, row.cProfit, row.cSell, row.cCost }
    for i, fs in ipairs(cols) do
        fs:SetPoint("RIGHT", row, "RIGHT", -4 - (i - 1) * COLW, 0)
        fs:SetWidth(COLW - 4); fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false)
    end

    row.name = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
    row.name:SetPoint("RIGHT", row.cCost, "LEFT", -6, 0)
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false); row.name:SetHeight(16)
    row.reag = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    row.reag:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
    row.reag:SetPoint("RIGHT", row.cCost, "LEFT", -6, 0)
    row.reag:SetJustifyH("LEFT"); row.reag:SetWordWrap(false); row.reag:SetHeight(14)

    row:SetScript("OnEnter", function(self) self.hl:SetColorTexture(1, 1, 1, 0.09); ShowRowTooltip(self) end)
    row:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0.03); GameTooltip:Hide() end)
    return row
end

local function UpdateRightRow(row, d)
    row.d = d
    local rec = d.rec
    local pinfo = ns.PROFESSIONS[rec.prof]
    row.prof:SetTexture(pinfo and pinfo.icon or 134400)
    row.icon:SetTexture(ItemIcon(rec.item))
    local name, q = ItemName(rec.item, (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(rec.spell)) or nil)
    row.name:SetText(ColorQuality(name, q))

    local parts = {}
    local acc = UI:Hex("accent")
    for _, e in ipairs(d.entries) do
        local n = ItemName(e.ids[1])
        local s = e.qty .. "x " .. n
        if e.isLumber then s = acc .. s .. "|r" end
        parts[#parts + 1] = s
    end
    row.reag:SetText("(" .. table.concat(parts, ", ") .. ")")

    row.cCost:SetText(CH:FormatMoney(d.cost))
    row.cSell:SetText(CH:FormatMoney(d.sell))
    row.cProfit:SetText(d.profit ~= nil and CH:FormatMoney(d.profit) or "|cff888888-|r")
    if d.perLumber ~= nil then
        local txt = CH:FormatMoney(d.perLumber)
        if d.perLumber >= 0 then txt = "|cff55ff77" .. txt .. "|r" end
        row.cPer:SetText(txt)
    else
        row.cPer:SetText("|cff888888-|r")
    end
end

local function CreateLeftRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(22, 22); row.icon:SetPoint("LEFT", 8, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0); row.name:SetPoint("RIGHT", -34, 0)
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
    row.count = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    row.count:SetPoint("RIGHT", -8, 0)
    row.head = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    row.head:SetPoint("LEFT", 8, -4)

    row:SetScript("OnEnter", function(self)
        self.hover = true
        if self.d and self.d.kind == "lumber" then
            self.bg:SetColorTexture(1, 1, 1, 0.08)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            pcall(GameTooltip.SetItemByID, GameTooltip, self.d.lumber.id)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self) self.hover = false; GameTooltip:Hide(); M:PaintLeft(self) end)
    row:SetScript("OnClick", function(self)
        if self.d and self.d.kind == "lumber" then
            M.selected = self.d.lumber
            DB.selected = self.d.lumber.id
            M:Rebuild(false)
        end
    end)
    return row
end

function M:PaintLeft(row)
    local d = row.d
    if not d then return end
    local r, g, b = UI:Color("accent")
    if d.kind == "header" then
        row.bg:SetColorTexture(r, g, b, 0.14)
    elseif self.selected and d.lumber.id == self.selected.id then
        row.bg:SetColorTexture(r, g, b, 0.35)
    else
        row.bg:SetColorTexture(0, 0, 0, 0)
    end
end

local function UpdateLeftRow(row, d)
    row.d = d
    if d.kind == "header" then
        row.icon:Hide(); row.name:Hide(); row.count:Hide(); row.head:Show()
        row.head:SetText(UI:Hex("accent") .. T("exp_" .. d.exp) .. "|r")
    else
        row.head:Hide(); row.icon:Show(); row.name:Show(); row.count:Show()
        row.icon:SetTexture(d.lumber.icon)
        row.name:SetText(LumberName(d.lumber))
        row.count:SetText(d.count > 0 and tostring(d.count) or "|cff666666-|r")
    end
    M:PaintLeft(row)
end

local function CreatePanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    M.panel = p
    M.selected = lumberByID[DB and DB.selected or 0] or ns.LUMBER[#ns.LUMBER]

    -- LEFT: lumber by expansion
    local left = CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", 8, -8); left:SetPoint("BOTTOMLEFT", 8, 8); left:SetWidth(210)
    local lbg = left:CreateTexture(nil, "BACKGROUND"); lbg:SetAllPoints()
    UI:Themed(function() local r, g, b = UI:Color("panel"); lbg:SetColorTexture(r, g, b, 0.7) end)
    p.leftList = UI:CreateList(left, 28, CreateLeftRow, UpdateLeftRow)
    p.leftList:SetPoint("TOPLEFT", 0, -4); p.leftList:SetPoint("BOTTOMRIGHT", 0, 4)
    UI:Themed(function() p.leftList:Update() end)

    -- RIGHT
    local right = CreateFrame("Frame", nil, p)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)

    p.titleIcon = right:CreateTexture(nil, "ARTWORK")
    p.titleIcon:SetSize(34, 34); p.titleIcon:SetPoint("TOPLEFT", 0, 0)
    p.titleText = right:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
    p.titleText:SetPoint("TOPLEFT", p.titleIcon, "TOPRIGHT", 10, -1)
    p.subText = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    p.subText:SetPoint("BOTTOMLEFT", p.titleIcon, "BOTTOMRIGHT", 10, 1)

    local refresh = UI:CreateButton(right, 110, 24, "refresh", SCOPE)
    refresh:SetPoint("TOPRIGHT", 0, 0)
    refresh:SetScript("OnClick", function() M:Rebuild(true) end)
    local rescan = UI:CreateButton(right, 150, 24, "rescan", SCOPE)
    rescan:SetPoint("RIGHT", refresh, "LEFT", -6, 0)
    rescan:SetScript("OnClick", function()
        wipe(DB.reagents)
        for _, rec in ipairs(ns.RECIPES) do rec._r = nil end
        M:Rebuild(true)
    end)

    -- sort
    local sl = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    sl:SetPoint("TOPLEFT", 0, -46)
    UI:L(sl, "sort_label", SCOPE)
    p.sortBtns = {}
    local prev
    for _, def in ipairs({ { "PER_LUMBER", "sort_per", 160 }, { "PROFIT", "sort_profit", 120 }, { "MARGIN", "sort_margin", 100 } }) do
        local b = UI:CreateButton(right, def[3], 22, def[2], SCOPE)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", sl, "RIGHT", 8, 0) end
        b:SetScript("OnClick", function() M.sort = def[1]; DB.sort = def[1]; M:Rebuild(false) end)
        p.sortBtns[def[1]] = b
        prev = b
    end

    -- profession filter (profession icons)
    local pf = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    pf:SetPoint("TOPLEFT", 0, -78)
    pf:SetText(" ")
    p.profAll = UI:CreateButton(right, 40, 26, "all", SCOPE)
    p.profAll:SetPoint("TOPLEFT", 0, -72)
    p.profAll:SetScript("OnClick", function() M.prof = nil; M:Rebuild(false) end)
    p.profBtns = {}
    prev = p.profAll
    for _, key in ipairs(ns.PROFESSION_ORDER) do
        local b = UI:CreateButton(right, 30, 26, nil)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.ico = b:CreateTexture(nil, "ARTWORK")
        b.ico:SetPoint("TOPLEFT", 3, -3); b.ico:SetPoint("BOTTOMRIGHT", -3, 3)
        b.ico:SetTexture(ns.PROFESSIONS[key].icon)
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(T("prof_" .. key)); GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function() M.prof = (M.prof == key) and nil or key; M:Rebuild(false) end)
        p.profBtns[key] = b
        prev = b
    end

    -- column headers
    local head = CreateFrame("Frame", nil, right)
    head:SetPoint("TOPLEFT", 0, -106); head:SetPoint("TOPRIGHT", -8, -106); head:SetHeight(18)
    local hbg = head:CreateTexture(nil, "BACKGROUND"); hbg:SetAllPoints()
    UI:Themed(function() local r, g, b = UI:Color("panel"); hbg:SetColorTexture(r, g, b, 0.9) end)
    local hdr = { "col_per", "col_profit", "col_sell", "col_cost" }
    for i, k in ipairs(hdr) do
        local fs = head:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
        fs:SetPoint("RIGHT", head, "RIGHT", -4 - (i - 1) * COLW, 0)
        fs:SetWidth(COLW - 4); fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false)
        UI:L(fs, k, SCOPE)
    end

    p.rightList = UI:CreateList(right, 44, CreateRightRow, UpdateRightRow)
    p.rightList:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    p.rightList:SetPoint("BOTTOMRIGHT", 0, 22)

    p.empty = right:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    p.empty:SetPoint("CENTER", p.rightList, "CENTER")
    p.empty:SetTextColor(0.6, 0.6, 0.6)

    p.status = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    p.status:SetPoint("BOTTOMLEFT", 0, 2); p.status:SetPoint("BOTTOMRIGHT", 0, 2)
    p.status:SetJustifyH("LEFT"); p.status:SetWordWrap(false)

    M:Rebuild(false)
    return p
end

-------------------------------------------------------------------------------
-- Events / registration
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        CraftHubLumberDB = CraftHubLumberDB or {}
        DB = CraftHubLumberDB
        DB.reagents = DB.reagents or {}
        local build = select(4, GetBuildInfo())
        if DB.build ~= build then wipe(DB.reagents); DB.build = build end
        if DB.sort then M.sort = DB.sort end
        M.selected = lumberByID[DB.selected or 0] or ns.LUMBER[#ns.LUMBER]
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if M.panel and M.panel:IsVisible() then DebouncedRebuild() end
    end
end)

CH:RegisterCallback("LOCALE_CHANGED", function() if M.panel then M:Rebuild(true) end end)
CH:RegisterCallback("PRICES_CHANGED", function() if M.panel then M:Rebuild(true) end end)
CH:RegisterCallback("COLORS_CHANGED", function() if M.panel then M:Rebuild(true) end end)

CH:RegisterModule(ADDON, {
    title = function() return T("title") end,
    icon = 7467222,
    order = 10,
    CreatePanel = CreatePanel,
    OnShow = function() M:Rebuild(true) end,
})
