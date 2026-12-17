local CH = CraftHub
local UI = CH.UI
local S = {}
CH.Settings = S

local function Clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function OpenColorPicker(key)
    local c = CH.db.colors[key]
    local orig = { c[1], c[2], c[3], c[4] or 1 }
    local function apply()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        local a = ColorPickerFrame.GetColorAlpha and ColorPickerFrame:GetColorAlpha() or orig[4]
        CH:SetColor(key, r, g, b, a)
    end
    ColorPickerFrame:SetupColorPickerAndShow({
        r = orig[1], g = orig[2], b = orig[3],
        opacity = orig[4], hasOpacity = true,
        swatchFunc = apply,
        opacityFunc = apply,
        cancelFunc = function() CH:SetColor(key, orig[1], orig[2], orig[3], orig[4]) end,
    })
end

function S:Create(parent)
    local panel = CreateFrame("Frame", nil, parent)

    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", 16, -14)
    scroll:SetPoint("BOTTOMRIGHT", -16, 14)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, 900)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        self:SetVerticalScroll(Clamp(self:GetVerticalScroll() - d * 40, 0, self:GetVerticalScrollRange()))
    end)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

    local y = 0
    local function Header(key)
        local fs = content:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
        fs:SetPoint("TOPLEFT", 0, -y)
        UI:L(fs, key)
        local line = content:CreateTexture(nil, "ARTWORK")
        line:SetPoint("TOPLEFT", 0, -(y + 24)); line:SetPoint("TOPRIGHT", 0, -(y + 24)); line:SetHeight(1)
        UI:Themed(function() local r, g, b = UI:Color("accent"); line:SetColorTexture(r, g, b, 0.6) end)
        y = y + 36
    end

    ---------------------------------------------------------------- Language
    Header("language")
    local langBtns = {}
    for i, loc in ipairs(CH.LOCALES) do
        local b = UI:CreateButton(content, 110, 26, nil)
        b.text:SetText(loc.label)
        b:SetPoint("TOPLEFT", (i - 1) * 118, -y)
        b:SetScript("OnClick", function() CH:SetLocale(loc.code) end)
        langBtns[loc.code] = b
    end
    local function syncLang() for code, b in pairs(langBtns) do b:SetSelected(code == CH.db.locale) end end
    syncLang()
    CH:RegisterCallback("LOCALE_CHANGED", syncLang)
    y = y + 44

    -------------------------------------------------------------- Appearance
    Header("appearance")
    local sliders = {}
    local function SliderRow(labelKey, minV, maxV, step, getter, setter, fmt)
        local lbl = content:CreateFontString(nil, "OVERLAY", "CraftHubFont")
        lbl:SetPoint("TOPLEFT", 0, -y)
        lbl:SetWidth(170); lbl:SetJustifyH("LEFT")
        UI:L(lbl, labelKey)
        local s = UI:CreateSlider(content, 260, minV, maxV, step, getter, setter, fmt)
        s:SetPoint("TOPLEFT", 180, -(y - 1))
        sliders[#sliders + 1] = s
        y = y + 30
    end
    SliderRow("scale", 0.7, 1.5, 0.05, function() return CH.db.scale end,
        function(v) UI:SetScale(v) end, "%.2f")
    SliderRow("width", 900, 1600, 10, function() return CH.db.width end,
        function(v) CH.db.width = v; UI.main:SetWidth(v); CH:Fire("SIZE_CHANGED", v, CH.db.height) end)
    SliderRow("height", 480, 1000, 10, function() return CH.db.height end,
        function(v) CH.db.height = v; UI.main:SetHeight(v); CH:Fire("SIZE_CHANGED", CH.db.width, v) end)
    CH:RegisterCallback("SIZE_CHANGED", function() for _, s in ipairs(sliders) do s:Sync() end end)
    y = y + 6

    local function SwatchRow(key, labelKey)
        local b = CreateFrame("Button", nil, content)
        b:SetSize(260, 24)
        b:SetPoint("TOPLEFT", 0, -y)
        local sw = b:CreateTexture(nil, "ARTWORK")
        sw:SetSize(22, 22); sw:SetPoint("LEFT")
        local edge = b:CreateTexture(nil, "BORDER")
        edge:SetPoint("TOPLEFT", sw, -1, 1); edge:SetPoint("BOTTOMRIGHT", sw, 1, -1)
        edge:SetColorTexture(1, 1, 1, 0.5)
        local t = b:CreateFontString(nil, "OVERLAY", "CraftHubFont")
        t:SetPoint("LEFT", sw, "RIGHT", 10, 0)
        UI:L(t, labelKey)
        UI:Themed(function() sw:SetColorTexture(UI:Color(key)) end)
        b:SetScript("OnClick", function() OpenColorPicker(key) end)
        y = y + 30
    end
    SwatchRow("accent", "color_accent")
    SwatchRow("bg", "color_bg")
    SwatchRow("panel", "color_panel")
    local reset = UI:CreateButton(content, 170, 26, "reset_colors")
    reset:SetPoint("TOPLEFT", 0, -y)
    reset:SetScript("OnClick", function() CH:ResetColors() end)
    y = y + 38

    local cMM = UI:CreateCheck(content, "minimap_show", nil,
        function() return not CH.db.minimapHidden end,
        function(v) CH.db.minimapHidden = not v; CH.Minimap:Update() end)
    cMM:SetPoint("TOPLEFT", 0, -y)
    y = y + 44

    ------------------------------------------------------------ Price sources
    Header("price_sources")
    local function Status(anchor, isThere)
        local fs = content:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
        fs:SetPoint("LEFT", anchor, "LEFT", 300, 0)
        local function upd()
            local ok = isThere()
            fs:SetText((ok and "|cff55dd55" or "|cffff7755") .. "(" ..
                CH:T("core", ok and "detected" or "not_detected") .. ")|r")
        end
        upd()
        UI.localized[#UI.localized + 1] = upd
    end
    local cA = UI:CreateCheck(content, "use_auctionator", nil,
        function() return CH.db.useAuctionator end,
        function(v) CH.db.useAuctionator = v; CH:Fire("PRICES_CHANGED") end)
    cA:SetPoint("TOPLEFT", 0, -y); cA:SetWidth(300)
    Status(cA, function() return CH.Price:HasAuctionator() end)
    y = y + 28
    local cO = UI:CreateCheck(content, "use_oe", nil,
        function() return CH.db.useOE end,
        function(v) CH.db.useOE = v; CH:Fire("PRICES_CHANGED") end)
    cO:SetPoint("TOPLEFT", 0, -y); cO:SetWidth(300)
    Status(cO, function() return CH.Price:HasOE() end)
    y = y + 32

    local pl = content:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    pl:SetPoint("TOPLEFT", 0, -(y + 4))
    UI:L(pl, "priority")
    local bAuc = UI:CreateButton(content, 130, 24, "prio_auc")
    bAuc:SetPoint("TOPLEFT", 180, -y)
    local bOE = UI:CreateButton(content, 150, 24, "prio_oe")
    bOE:SetPoint("LEFT", bAuc, "RIGHT", 6, 0)
    local function syncPrio()
        bAuc:SetSelected(CH.db.priceOrder ~= "OE")
        bOE:SetSelected(CH.db.priceOrder == "OE")
    end
    bAuc:SetScript("OnClick", function() CH.db.priceOrder = "AUCTIONATOR"; syncPrio(); CH:Fire("PRICES_CHANGED") end)
    bOE:SetScript("OnClick", function() CH.db.priceOrder = "OE"; syncPrio(); CH:Fire("PRICES_CHANGED") end)
    syncPrio()
    y = y + 34

    local cCut = UI:CreateCheck(content, "ah_cut", nil,
        function() return CH.db.ahCut end,
        function(v) CH.db.ahCut = v; CH:Fire("PRICES_CHANGED") end)
    cCut:SetPoint("TOPLEFT", 0, -y)
    y = y + 28

    local warn = content:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    warn:SetPoint("TOPLEFT", 0, -y)
    warn:SetTextColor(1, 0.6, 0.3)
    UI:L(warn, "no_price_addon")
    local function warnUpd() warn:SetShown(not (CH.Price:HasAuctionator() or CH.Price:HasOE())) end
    warnUpd()
    y = y + 40

    ------------------------------------------------------------------ Modules
    Header("modules")
    local modTop = y
    local rows = {}
    local empty = content:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    empty:SetPoint("TOPLEFT", 0, -modTop)
    empty:SetWidth(560); empty:SetJustifyH("LEFT")
    UI:L(empty, "no_modules")

    local reloadBtn = UI:CreateButton(content, 200, 26, "reload_ui")
    reloadBtn:SetScript("OnClick", function() CH:PromptReload() end)
    reloadBtn:Hide()

    local function GetRow(i)
        local row = rows[i]
        if row then return row end
        row = CreateFrame("Frame", nil, content)
        row:SetHeight(40)
        row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints()
        UI:Themed(function() local r, g, b = UI:Color("panel"); row.bg:SetColorTexture(r, g, b, 0.9) end)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(28, 28); row.icon:SetPoint("LEFT", 8, 0)
        row.title = row:CreateFontString(nil, "OVERLAY", "CraftHubFont")
        row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -1)
        row.sub = row:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
        row.sub:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 1)
        row.btn = UI:CreateButton(row, 110, 26, nil)
        row.btn:SetPoint("RIGHT", -8, 0)
        rows[i] = row
        return row
    end

    function S:RefreshModules()
        local list = CH:ScanAddons()
        local anyPending = false
        for i, info in ipairs(list) do
            local row = GetRow(i)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(modTop + (i - 1) * 46))
            row:SetPoint("TOPRIGHT", 0, -(modTop + (i - 1) * 46))
            row.icon:SetTexture((info.def and info.def.icon) or 134400)
            local title = info.title
            if info.def and info.def.title then
                title = info.def.title
                if type(title) == "function" then title = title() end
            end
            row.title:SetText(title)
            local pending = (info.enabled ~= info.loaded)
            anyPending = anyPending or pending
            local st
            if pending then st = "|cffffaa33" .. CH:T("core", "st_reload") .. "|r"
            elseif info.loaded then st = "|cff55dd55" .. CH:T("core", "st_enabled") .. "|r"
            else st = "|cff999999" .. CH:T("core", "st_disabled") .. "|r" end
            row.sub:SetText(string.format("%s   v%s   %s", info.addon, info.version, st))
            row.btn.text:SetText(CH:T("core", info.enabled and "btn_disable" or "btn_enable"))
            row.btn:SetScript("OnClick", function()
                CH:SetModuleEnabled(info.addon, not info.enabled)
            end)
            row:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide() end
        empty:SetShown(#list == 0)
        local bottom = modTop + math.max(#list, 1) * 46
        reloadBtn:ClearAllPoints()
        reloadBtn:SetPoint("TOPLEFT", 0, -(bottom + 6))
        reloadBtn:SetShown(anyPending)
        content:SetHeight(bottom + 60)
    end

    S:RefreshModules()
    CH:RegisterCallback("MODULES_CHANGED", function() S:RefreshModules() end)
    CH:RegisterCallback("LOCALE_CHANGED", function() S:RefreshModules() end)
    CH:RegisterCallback("PRICES_CHANGED", warnUpd)

    panel:SetScript("OnShow", function() S:RefreshModules(); warnUpd() end)
    return panel
end
