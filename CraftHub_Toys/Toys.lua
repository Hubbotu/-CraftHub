local ADDON, ns = ...
local CH = CraftHub
if not CH then return end
local UI = CH.UI
local SCOPE = "Toys"
local function T(k, ...) return CH:T(SCOPE, k, ...) end

local DB
local M = { prof = "ALL", sort = "PROFIT" }
ns.M = M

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

local function ItemName(id)
    local name, _, quality = GetItemInfoFn(id)
    if type(name) == "table" then local t = name; name, quality = t.itemName, t.itemQuality end
    if name then return name, quality end
    RequestItem(id)
    return nil
end

local function ColorQuality(name, q)
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c and c.color then return c.color:WrapTextInColorCode(name) end
    return name
end

-------------------------------------------------------------------------------
-- Costing. An ingredient that can be crafted (ns.CRAFTS) is costed as the
-- cheaper of "buy on AH" and "craft from its own materials".
-------------------------------------------------------------------------------
local function UnitCost(id, depth)
    if ns.BOUND[id] then return ns.FIXED_PRICES[id] or 0, "bound" end   -- soulbound: not bought on the AH
    local buy = ns.FIXED_PRICES[id] or CH.Price:Get(id)   -- fixed price wins over the AH price
    local list = ns.CRAFTS[id]
    local craft
    if list and depth < 3 then
        local total, ok = 0, true
        for _, ing in ipairs(list) do
            local c = UnitCost(ing[1], depth + 1)
            if c then total = total + c * ing[3] else ok = false; break end
        end
        if ok then craft = total end
    end
    if buy and craft then
        if craft < buy then return craft, "craft", list end
        return buy, "buy"
    elseif buy then return buy, "buy"
    elseif craft then return craft, "craft", list end
end

local function Analyze(e)
    local cost, complete = 0, true
    local ings = {}
    for _, ing in ipairs(e.ing) do
        local unit, route, list = UnitCost(ing[1], 0)
        if unit then cost = cost + unit * ing[3] else complete = false end
        ings[#ings + 1] = { id = ing[1], icon = ing[2], qty = ing[3], unit = unit, route = route, list = list,
            fixed = ns.FIXED_PRICES[ing[1]] ~= nil, bound = ns.BOUND[ing[1]] ~= nil }
    end
    local sell, source = CH.Price:Get(e.item)
    if sell and CH.db.ahCut then sell = sell * 0.95 end
    local a = { e = e, ings = ings, unitCost = complete and cost or nil, unitSell = sell, source = source }
    if a.unitCost and sell then
        a.unitProfit = sell - a.unitCost
        if a.unitCost > 0 then a.margin = a.unitProfit / a.unitCost * 100 end
    end
    return a
end

local function Qty(e) return (DB and DB.qty[e.key]) or 1 end

-------------------------------------------------------------------------------
-- Auctionator shopping list
-------------------------------------------------------------------------------
local function Flatten(id, qty, mats, order, depth)
    if ns.BOUND[id] then return end   -- soulbound reagents are never put on a shopping list
    local _, route, list = UnitCost(id, depth)
    if route == "craft" and list then
        for _, sub in ipairs(list) do Flatten(sub[1], sub[3] * qty, mats, order, depth + 1) end
    elseif ns.FIXED_PRICES[id] and not ns.FIXED_IN_SHOPPING_LIST then
        -- fixed-price item, not bought on the AH
    else
        if not mats[id] then order[#order + 1] = id end
        mats[id] = (mats[id] or 0) + qty
    end
end

local function Say(msg) print("|cff33a6ffCraftHub:|r " .. msg) end

local function CreateShoppingList(listName, analyses)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if not (api and api.CreateShoppingList) then Say(T("sl_no_auc")); return end

    local mats, order = {}, {}
    for _, a in ipairs(analyses) do
        local q = Qty(a.e)
        for _, ing in ipairs(a.ings) do Flatten(ing.id, ing.qty * q, mats, order, 0) end
    end
    if #order == 0 then Say(T("sl_empty")); return end

    local terms, missing = {}, 0
    for _, id in ipairs(order) do
        local name = ItemName(id)
        if name then
            local term
            if api.ConvertToSearchString then
                local ok, res = pcall(api.ConvertToSearchString, "CraftHub",
                    { searchString = name, isExact = true, quantity = mats[id] })
                if ok and type(res) == "string" then term = res end
            end
            terms[#terms + 1] = term or ('"' .. name .. '"')
        else
            missing = missing + 1
        end
    end
    if missing > 0 then Say(T("sl_missing", missing)) end
    if #terms == 0 then return end

    local ok = pcall(api.CreateShoppingList, "CraftHub", listName, terms)
    if ok then Say(T("sl_created", listName, #terms)) else Say(T("sl_failed")) end
end

-------------------------------------------------------------------------------
-- Model rebuild
-------------------------------------------------------------------------------
local COLW, QTYW = 74, 82

function M:Rebuild(keepOffset)
    local p = self.panel
    if not p or not DB then return end

    local faction = UnitFactionGroup("player")
    local counts, rows = { ALL = 0 }, {}
    local maxIng = 0
    for _, e in ipairs(ns.ENTRIES) do
        local skip = e.faction and (faction == "Alliance" or faction == "Horde") and e.faction ~= faction
        if not skip then
            counts.ALL = counts.ALL + 1
            counts[e.prof] = (counts[e.prof] or 0) + 1
            RequestItem(e.item)
            for _, ing in ipairs(e.ing) do RequestItem(ing[1]) end
            if self.prof == "ALL" or self.prof == e.prof then
                rows[#rows + 1] = Analyze(e)
                maxIng = math.max(maxIng, #e.ing)
            end
        end
    end

    local key = (self.sort == "MARGIN") and "margin" or "unitProfit"
    table.sort(rows, function(a, b)
        local x, y = a[key], b[key]
        if x == nil and y == nil then return a.e.order < b.e.order end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return a.e.order < b.e.order end
        return x > y
    end)
    self.rows = rows

    local left = { { key = "ALL", count = counts.ALL } }
    for _, k in ipairs(ns.PROF_ORDER) do left[#left + 1] = { key = k, count = counts[k] or 0 } end
    p.leftList:SetData(left, true)

    local rh = 48
    if DB.showIng then rh = 52 + math.ceil(maxIng / 2) * 20 + 6 end
    p.rightList:SetRowHeight(rh)
    p.rightList:SetData(rows, keepOffset)

    local isAll = (self.prof == "ALL")
    p.titleIcon:SetTexture(isAll and 1392562 or ns.PROFESSIONS[self.prof].icon)
    p.titleText:SetText(isAll and T("title") or T("prof_" .. self.prof))
    p.subText:SetText(T("items_n", #rows))
    p.ingBtn.text:SetText(T(DB.showIng and "hide_ing" or "show_ing"))
    p.ingBtn:SetSelected(DB.showIng)
    for k, b in pairs(p.sortBtns) do b:SetSelected(self.sort == k) end
    p.status:SetText(CH.Price:AnyAvailable() and "" or ("|cffff7755" .. T("no_price") .. "|r"))
end

local pending
local function Debounced()
    if pending then return end
    pending = true
    C_Timer.After(0.4, function()
        pending = false
        if M.panel and M.panel:IsVisible() then M:Rebuild(true) end
    end)
end

-------------------------------------------------------------------------------
-- UI: right rows
-------------------------------------------------------------------------------
local function CreateCell(row)
    local c = CreateFrame("Frame", nil, row)
    c:SetHeight(18)
    c:EnableMouse(true)
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(16, 16); c.icon:SetPoint("LEFT", 0, 0)
    c.price = c:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    c.price:SetPoint("RIGHT", 0, 0); c.price:SetWidth(96); c.price:SetJustifyH("RIGHT")
    c.text = c:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    c.text:SetPoint("LEFT", c.icon, "RIGHT", 4, 0); c.text:SetPoint("RIGHT", c.price, "LEFT", -4, 0)
    c.text:SetJustifyH("LEFT"); c.text:SetWordWrap(false)
    c.text:SetTextColor(0.85, 0.85, 0.85)
    c:SetScript("OnEnter", function(self)
        local ing = self.ing
        if not ing then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetItemByID, GameTooltip, ing.id) then GameTooltip:ClearLines() end
        if ing.bound then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(T("tip_bound"), 1, 0.67, 0.33, true)
        elseif ing.fixed and ing.route ~= "craft" then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(T("tip_fixed"), CH:FormatMoney(ns.FIXED_PRICES[ing.id]), 1, 0.8, 0.33, 1, 1, 1)
        end
        if ing.route == "craft" and ing.list then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(T("tip_craft"), 0.53, 0.8, 1, true)
            for _, sub in ipairs(ing.list) do
                local n = ItemName(sub[1]) or ("item:" .. sub[1])
                local u = UnitCost(sub[1], 1)
                GameTooltip:AddDoubleLine(sub[3] .. "x " .. n, u and CH:FormatMoney(u * sub[3]) or "?", 1, 1, 1, 1, 1, 1)
            end
        end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return c
end

local function ChangeQty(row, delta)
    local d = row.d
    if not d then return end
    if IsShiftKeyDown() then delta = delta * 10 end
    DB.qty[d.e.key] = math.max(1, math.min(999, Qty(d.e) + delta))
    M:Rebuild(true)
end

local function CreateRightRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(true)
    row.hl = row:CreateTexture(nil, "BACKGROUND"); row.hl:SetAllPoints(); row.hl:SetColorTexture(1, 1, 1, 0.03)
    row.sep = row:CreateTexture(nil, "BORDER")
    row.sep:SetPoint("BOTTOMLEFT"); row.sep:SetPoint("BOTTOMRIGHT"); row.sep:SetHeight(1)
    row.sep:SetColorTexture(1, 1, 1, 0.06)

    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(36, 36); row.icon:SetPoint("TOPLEFT", 8, -6)

    -- shopping list (per item)
    row.list = UI:CreateButton(row, 26, 26, nil)
    row.list:SetPoint("TOPRIGHT", -4, -11)
    row.list.ico = row.list:CreateTexture(nil, "ARTWORK")
    row.list.ico:SetPoint("TOPLEFT", 3, -3); row.list.ico:SetPoint("BOTTOMRIGHT", -3, 3)
    row.list.ico:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    row.list:SetScript("OnClick", function() if row.d then CreateShoppingList("CraftHub: " .. (ItemName(row.d.e.item) or row.d.e.item), { row.d }) end end)
    row.list:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(T("shopping_list"))
        GameTooltip:AddLine(T("tip_list"), 0.8, 0.8, 0.8, true); GameTooltip:Show()
    end)
    row.list:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- money columns (anchored to the first line of the row)
    row.cProfit = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.cSell   = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.cCost   = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    local cols = { row.cProfit, row.cSell, row.cCost }
    for i, fs in ipairs(cols) do
        fs:SetPoint("RIGHT", row, "TOPRIGHT", -34 - (i - 1) * COLW, -24)
        fs:SetWidth(COLW - 4); fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false)
    end

    -- quantity control  [-] xN [+]
    row.qty = CreateFrame("Frame", nil, row)
    row.qty:SetSize(QTYW, 22)
    row.qty:SetPoint("RIGHT", row, "TOPRIGHT", -34 - 3 * COLW - 4, -24)
    row.minus = UI:CreateButton(row.qty, 20, 20, nil); row.minus:SetPoint("LEFT")
    row.minus.text:SetText("-")
    row.plus = UI:CreateButton(row.qty, 20, 20, nil); row.plus:SetPoint("RIGHT")
    row.plus.text:SetText("+")
    row.qtyText = row.qty:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.qtyText:SetPoint("LEFT", row.minus, "RIGHT", 2, 0); row.qtyText:SetPoint("RIGHT", row.plus, "LEFT", -2, 0)
    for _, b in ipairs({ row.minus, row.plus }) do
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(T("tip_qty")); GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.minus:SetScript("OnClick", function() ChangeQty(row, -1) end)
    row.plus:SetScript("OnClick", function() ChangeQty(row, 1) end)

    row.name = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
    row.name:SetPoint("RIGHT", row.qty, "LEFT", -6, 0)
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false); row.name:SetHeight(16)
    row.info = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    row.info:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
    row.info:SetPoint("RIGHT", row.qty, "LEFT", -6, 0)
    row.info:SetJustifyH("LEFT"); row.info:SetWordWrap(false); row.info:SetHeight(14)

    -- ingredient cells (2 columns), shown only with "Show Ingredients"
    row.cells = {}
    for i = 1, 8 do
        local c = CreateCell(row)
        local line = math.floor((i - 1) / 2)
        local y = -(52 + line * 20)
        if (i - 1) % 2 == 0 then
            c:SetPoint("TOPLEFT", row, "TOPLEFT", 8, y); c:SetPoint("TOPRIGHT", row, "TOP", -6, y)
        else
            c:SetPoint("TOPLEFT", row, "TOP", 6, y); c:SetPoint("TOPRIGHT", row, "TOPRIGHT", -12, y)
        end
        row.cells[i] = c
    end

    row:SetScript("OnEnter", function(self)
        self.hl:SetColorTexture(1, 1, 1, 0.08)
        if not self.d then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetItemByID, GameTooltip, self.d.e.item) then GameTooltip:ClearLines() end
        if self.d.unitProfit then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(T("tip_profit_unit"), CH:FormatMoney(self.d.unitProfit), 0.7, 0.7, 0.7, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self) self.hl:SetColorTexture(1, 1, 1, 0.03); GameTooltip:Hide() end)
    return row
end

local function UpdateRightRow(row, d)
    row.d = d
    local e = d.e
    local q = Qty(e)
    row.icon:SetTexture(e.icon)
    local name, quality = ItemName(e.item)
    local txt = name and ColorQuality(name, quality) or ("item:" .. e.item)
    if e.faction then txt = txt .. " |cff999999(" .. T(e.faction == "Alliance" and "tip_alliance" or "tip_horde") .. ")|r" end
    row.name:SetText(txt)

    local info = "|T" .. ns.PROFESSIONS[e.prof].icon .. ":14|t " .. T("prof_" .. e.prof)
    if e.recipe then
        local sn = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(e.recipe)) or ("#" .. e.recipe)
        info = info .. "   |T" .. e.recipeIcon .. ":14|t " .. (sn or "")
    end
    row.info:SetText(info)

    row.qtyText:SetText("x" .. q)
    local cost = d.unitCost and d.unitCost * q or nil
    local sell = d.unitSell and d.unitSell * q or nil
    local profit = d.unitProfit and d.unitProfit * q or nil
    row.cCost:SetText(CH:FormatMoney(cost))
    row.cSell:SetText(CH:FormatMoney(sell))
    if profit then
        local s = CH:FormatMoney(profit)
        row.cProfit:SetText(profit >= 0 and ("|cff55ff77" .. s .. "|r") or s)
    else
        row.cProfit:SetText("|cff888888-|r")
    end

    for i, c in ipairs(row.cells) do
        local ing = d.ings[i]
        if DB.showIng and ing then
            c.ing = ing
            local total = ing.qty * q
            local n = ItemName(ing.id) or ("item:" .. ing.id)
            local s = total .. "x " .. n
            if ing.bound then s = s .. " |cffffaa55[" .. T("bound") .. "]|r"
            elseif ing.route == "craft" then s = s .. " |cff88ccff[" .. T("craft") .. "]|r"
            elseif ing.fixed then s = s .. " |cffffcc55[" .. T("fixed") .. "]|r" end
            c.icon:SetTexture(ing.icon)
            c.text:SetText(s)
            c.price:SetText(ing.bound and ("|cffffaa55" .. T("bound") .. "|r") or (ing.unit and CH:FormatMoney(ing.unit * total) or "|cff888888-|r"))
            c:Show()
        else
            c.ing = nil
            c:Hide()
        end
    end
end

-------------------------------------------------------------------------------
-- UI: left rows (professions) and panel
-------------------------------------------------------------------------------
local function PaintLeft(row)
    local d = row.d
    if not d then return end
    local r, g, b = UI:Color("accent")
    if M.prof == d.key then row.bg:SetColorTexture(r, g, b, 0.35)
    elseif row.hover then row.bg:SetColorTexture(1, 1, 1, 0.08)
    else row.bg:SetColorTexture(0, 0, 0, 0) end
end

local function CreateLeftRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(22, 22); row.icon:SetPoint("LEFT", 8, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0); row.name:SetPoint("RIGHT", -30, 0)
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
    row.count = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    row.count:SetPoint("RIGHT", -8, 0)
    row:SetScript("OnEnter", function(self) self.hover = true; PaintLeft(self) end)
    row:SetScript("OnLeave", function(self) self.hover = false; PaintLeft(self) end)
    row:SetScript("OnClick", function(self)
        if not self.d then return end
        M.prof = self.d.key
        DB.prof = self.d.key
        M:Rebuild(false)
    end)
    return row
end

local function UpdateLeftRow(row, d)
    row.d = d
    row.icon:SetTexture(d.key == "ALL" and 1392562 or ns.PROFESSIONS[d.key].icon)
    row.name:SetText(d.key == "ALL" and T("all") or T("prof_" .. d.key))
    row.count:SetText(tostring(d.count))
    PaintLeft(row)
end

local function CreatePanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    M.panel = p

    local left = CreateFrame("Frame", nil, p)
    left:SetPoint("TOPLEFT", 8, -8); left:SetPoint("BOTTOMLEFT", 8, 8); left:SetWidth(170)
    local lbg = left:CreateTexture(nil, "BACKGROUND"); lbg:SetAllPoints()
    UI:Themed(function() local r, g, b = UI:Color("panel"); lbg:SetColorTexture(r, g, b, 0.7) end)
    p.leftList = UI:CreateList(left, 30, CreateLeftRow, UpdateLeftRow)
    p.leftList:SetPoint("TOPLEFT", 0, -4); p.leftList:SetPoint("BOTTOMRIGHT", 0, 4)
    UI:Themed(function() p.leftList:Update() end)

    local right = CreateFrame("Frame", nil, p)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    right:SetPoint("BOTTOMRIGHT", -8, 8)

    p.titleIcon = right:CreateTexture(nil, "ARTWORK")
    p.titleIcon:SetSize(34, 34); p.titleIcon:SetPoint("TOPLEFT", 0, 0)
    p.titleText = right:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
    p.titleText:SetPoint("TOPLEFT", p.titleIcon, "TOPRIGHT", 10, -1)
    p.subText = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    p.subText:SetPoint("BOTTOMLEFT", p.titleIcon, "BOTTOMRIGHT", 10, 1)

    -- sort (top right)
    p.sortBtns = {}
    local prev
    for _, def in ipairs({ { "MARGIN", "sort_margin", 84 }, { "PROFIT", "sort_profit", 84 } }) do
        local b = UI:CreateButton(right, def[3], 22, def[2], SCOPE)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", 0, -2) end
        b:SetScript("OnClick", function() M.sort = def[1]; DB.sort = def[1]; M:Rebuild(false) end)
        p.sortBtns[def[1]] = b
        prev = b
    end
    local sl = right:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    sl:SetPoint("RIGHT", prev, "LEFT", -8, 0)
    UI:L(sl, "sort_label", SCOPE)

    -- action buttons
    p.ingBtn = UI:CreateButton(right, 170, 24, nil)
    p.ingBtn:SetPoint("TOPLEFT", 0, -44)
    p.ingBtn:SetScript("OnClick", function() DB.showIng = not DB.showIng; M:Rebuild(true) end)

    local sl2 = UI:CreateButton(right, 130, 24, "shopping_list", SCOPE)
    sl2:SetPoint("LEFT", p.ingBtn, "RIGHT", 6, 0)
    sl2:SetScript("OnClick", function()
        local name = "CraftHub: " .. (M.prof == "ALL" and T("title") or T("prof_" .. M.prof))
        CreateShoppingList(name, M.rows or {})
    end)
    sl2:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(T("shopping_list"))
        GameTooltip:AddLine(T("tip_list_all"), 0.8, 0.8, 0.8, true); GameTooltip:Show()
    end)
    sl2:HookScript("OnLeave", function() GameTooltip:Hide() end)

    local rf = UI:CreateButton(right, 100, 24, "refresh", SCOPE)
    rf:SetPoint("LEFT", sl2, "RIGHT", 6, 0)
    rf:SetScript("OnClick", function() M:Rebuild(true) end)

    -- column headers
    local head = CreateFrame("Frame", nil, right)
    head:SetPoint("TOPLEFT", 0, -78); head:SetPoint("TOPRIGHT", -8, -78); head:SetHeight(18)
    local hbg = head:CreateTexture(nil, "BACKGROUND"); hbg:SetAllPoints()
    UI:Themed(function() local r, g, b = UI:Color("panel"); hbg:SetColorTexture(r, g, b, 0.9) end)
    local function H(key, rightOffset, width)
        local fs = head:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
        fs:SetPoint("RIGHT", head, "RIGHT", rightOffset, 0)
        fs:SetWidth(width); fs:SetJustifyH("RIGHT"); fs:SetWordWrap(false)
        UI:L(fs, key, SCOPE)
    end
    H("col_profit", -34, COLW - 4)
    H("col_sell", -34 - COLW, COLW - 4)
    H("col_cost", -34 - 2 * COLW, COLW - 4)
    H("col_qty", -34 - 3 * COLW - 4, QTYW)

    p.rightList = UI:CreateList(right, 48, CreateRightRow, UpdateRightRow)
    p.rightList:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    p.rightList:SetPoint("BOTTOMRIGHT", 0, 22)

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
        CraftHubToysDB = CraftHubToysDB or {}
        DB = CraftHubToysDB
        DB.qty = DB.qty or {}
        if DB.showIng == nil then DB.showIng = false end   -- ingredients hidden by default
        if DB.prof then M.prof = DB.prof end
        if DB.sort then M.sort = DB.sort end
    elseif M.panel and M.panel:IsVisible() then
        Debounced()
    end
end)

CH:RegisterCallback("LOCALE_CHANGED", function() if M.panel then M:Rebuild(true) end end)
CH:RegisterCallback("PRICES_CHANGED", function() if M.panel then M:Rebuild(true) end end)
CH:RegisterCallback("COLORS_CHANGED", function() if M.panel then M:Rebuild(true) end end)

CH:RegisterModule(ADDON, {
    title = function() return T("title") end,
    icon = 1392562,
    order = 20,
    CreatePanel = CreatePanel,
    OnShow = function() M:Rebuild(true) end,
})
