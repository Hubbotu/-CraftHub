local CH = CraftHub
local UI = {}
CH.UI = UI

UI.themed = {}
UI.localized = {}
UI.panels = {}
UI.navButtons = {}

-------------------------------------------------------------------------------
-- Fonts (ARIALN supports Latin + Cyrillic on every client locale)
-------------------------------------------------------------------------------
local FONT = "Fonts\\ARIALN.TTF"
do
    local a = CreateFont("CraftHubFont");      a:SetFont(FONT, 13, ""); a:SetTextColor(0.92, 0.92, 0.92)
    local b = CreateFont("CraftHubFontSmall"); b:SetFont(FONT, 11, ""); b:SetTextColor(0.62, 0.64, 0.68)
    local c = CreateFont("CraftHubFontBig");   c:SetFont(FONT, 17, ""); c:SetTextColor(1, 1, 1)
end

-------------------------------------------------------------------------------
-- Theme + localization registries
-------------------------------------------------------------------------------
function UI:Color(key)
    local c = CH.db.colors[key]
    return c[1], c[2], c[3], c[4] or 1
end

function UI:Hex(key)
    local r, g, b = self:Color(key)
    return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end

function UI:Themed(fn)
    fn()
    self.themed[#self.themed + 1] = fn
end

function UI:ApplyTheme()
    for i = 1, #self.themed do self.themed[i]() end
end

-- Binds a FontString to a localization key; updates live when the language changes.
function UI:L(fs, key, scope, ...)
    local args = { ... }
    local fn = function() fs:SetText(CH:T(scope or "core", key, unpack(args))) end
    fn()
    self.localized[#self.localized + 1] = fn
    return fn
end

function UI:RefreshLocalized()
    for i = 1, #self.localized do self.localized[i]() end
end

function UI:AddBorder(frame, alpha)
    local edges = {}
    for i = 1, 4 do edges[i] = frame:CreateTexture(nil, "BORDER") end
    edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT"); edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT"); edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
    self:Themed(function()
        local r, g, b = self:Color("accent")
        for i = 1, 4 do edges[i]:SetColorTexture(r, g, b, alpha or 0.6) end
    end)
    return edges
end

-------------------------------------------------------------------------------
-- Widgets
-------------------------------------------------------------------------------
function UI:CreateButton(parent, w, h, textKey, scope)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h)
    btn.bg = btn:CreateTexture(nil, "BACKGROUND")
    btn.bg:SetAllPoints()
    btn.text = btn:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    btn.text:SetPoint("CENTER")
    btn.selected, btn.hover = false, false

    function btn:Paint()
        local r, g, b = UI:Color("accent")
        if self.selected then self.bg:SetColorTexture(r, g, b, 0.85)
        elseif self.hover then self.bg:SetColorTexture(r, g, b, 0.35)
        else self.bg:SetColorTexture(1, 1, 1, 0.08) end
    end
    function btn:SetSelected(v) self.selected = v and true or false; self:Paint() end

    btn:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    btn:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
    UI:Themed(function() btn:Paint() end)
    if textKey then UI:L(btn.text, textKey, scope) end
    return btn
end

function UI:CreateCheck(parent, labelKey, scope, get, set)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(420, 22)
    c.box = c:CreateTexture(nil, "ARTWORK")
    c.box:SetSize(16, 16); c.box:SetPoint("LEFT")
    c.tick = c:CreateTexture(nil, "OVERLAY")
    c.tick:SetSize(10, 10); c.tick:SetPoint("CENTER", c.box)
    c.label = c:CreateFontString(nil, "OVERLAY", "CraftHubFont")
    c.label:SetPoint("LEFT", c.box, "RIGHT", 8, 0)
    c.label:SetJustifyH("LEFT")
    UI:L(c.label, labelKey, scope)
    function c:Refresh()
        self.box:SetColorTexture(1, 1, 1, 0.14)
        self.tick:SetColorTexture(UI:Color("accent"))
        self.tick:SetShown(get() and true or false)
    end
    c:SetScript("OnClick", function(self) set(not get()); self:Refresh() end)
    UI:Themed(function() c:Refresh() end)
    return c
end

function UI:CreateSlider(parent, w, minV, maxV, step, getter, setter, fmt)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(w, 16)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s.track = s:CreateTexture(nil, "BACKGROUND")
    s.track:SetPoint("LEFT"); s.track:SetPoint("RIGHT"); s.track:SetHeight(4)
    s.track:SetColorTexture(1, 1, 1, 0.14)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    s:SetThumbTexture(thumb)
    UI:Themed(function() thumb:SetColorTexture(UI:Color("accent")) end)
    s.value = s:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    s.value:SetPoint("LEFT", s, "RIGHT", 10, 0)
    local function show(v) s.value:SetText(string.format(fmt or "%d", v)) end
    s:SetScript("OnValueChanged", function(_, v, user)
        show(v)
        if user then setter(v) end
    end)
    function s:Sync() local v = getter(); self:SetValue(v); show(v) end
    s:Sync()
    return s
end

-- Virtual (pooled) list with mouse wheel + thin scrollbar.
-- Row height is fixed per list but can be changed at runtime with list:SetRowHeight(h).
function UI:CreateList(parent, rowHeight, createRow, updateRow)
    local f = CreateFrame("Frame", nil, parent)
    f:SetClipsChildren(true)
    f.rows, f.data, f.offset, f.rowHeight = {}, {}, 0, rowHeight

    local bar = CreateFrame("Slider", nil, f)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT", 0, 0); bar:SetPoint("BOTTOMRIGHT", 0, 0)
    bar:SetValueStep(1); bar:SetObeyStepOnDrag(true)
    local barBg = bar:CreateTexture(nil, "BACKGROUND"); barBg:SetAllPoints(); barBg:SetColorTexture(1, 1, 1, 0.06)
    local thumb = bar:CreateTexture(nil, "OVERLAY"); thumb:SetSize(6, 36)
    bar:SetThumbTexture(thumb)
    UI:Themed(function() thumb:SetColorTexture(UI:Color("accent")) end)

    local function maxOffset()
        local visible = math.floor(f:GetHeight() / f.rowHeight)
        return math.max(0, #f.data - visible)
    end

    function f:Update()
        local h, rh = self:GetHeight(), self.rowHeight
        if h <= 0 then return end
        local count = math.ceil(h / rh) + 1
        local mo = maxOffset()
        if self.offset > mo then self.offset = mo end
        for i = 1, count do
            local row = self.rows[i]
            if not row then
                row = createRow(self)
                self.rows[i] = row
            end
            row:SetHeight(rh)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * rh)
            row:SetPoint("TOPRIGHT", -8, -(i - 1) * rh)
            local d = self.data[self.offset + i]
            if d then row:Show(); updateRow(row, d, self.offset + i) else row:Hide() end
        end
        for i = count + 1, #self.rows do self.rows[i]:Hide() end
        bar:SetMinMaxValues(0, mo)
        bar:SetValue(self.offset)
        bar:SetShown(mo > 0)
    end

    function f:SetRowHeight(h)
        if h == self.rowHeight then return end
        self.rowHeight = h
        self:Update()
    end

    function f:SetData(data, keepOffset)
        self.data = data or {}
        if not keepOffset then self.offset = 0 end
        self:Update()
    end

    bar:SetScript("OnValueChanged", function(_, v, user)
        if user then f.offset = math.floor(v + 0.5); f:Update() end
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        self.offset = math.max(0, math.min(maxOffset(), self.offset - delta * 3))
        self:Update()
    end)
    f:SetScript("OnSizeChanged", function(self) self:Update() end)
    return f
end

-------------------------------------------------------------------------------
-- Main window
-------------------------------------------------------------------------------
local function SavePosition(f)
    local point, _, _, x, y = f:GetPoint()
    CH.db.pos = { point, x, y }
end

function UI:CreateMain()
    if self.main then return self.main end
    local db = CH.db
    local f = CreateFrame("Frame", "CraftHubFrame", UIParent)
    self.main = f
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    f:SetResizeBounds(900, 480, 1600, 1000)
    f:SetSize(db.width, db.height)
    f:SetScale(db.scale)
    if db.pos then f:SetPoint(db.pos[1], UIParent, db.pos[1], db.pos[2], db.pos[3])
    else f:SetPoint("CENTER") end
    f:Hide()
    tinsert(UISpecialFrames, "CraftHubFrame")

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    UI:Themed(function() bg:SetColorTexture(UI:Color("bg")) end)
    UI:AddBorder(f, 0.7)

    -- title bar
    local tb = CreateFrame("Frame", nil, f)
    tb:SetPoint("TOPLEFT"); tb:SetPoint("TOPRIGHT"); tb:SetHeight(32)
    tb:EnableMouse(true)
    tb:RegisterForDrag("LeftButton")
    tb:SetScript("OnDragStart", function() f:StartMoving() end)
    tb:SetScript("OnDragStop", function() f:StopMovingOrSizing(); SavePosition(f) end)
    local tbBg = tb:CreateTexture(nil, "BACKGROUND"); tbBg:SetAllPoints()
    UI:Themed(function() tbBg:SetColorTexture(UI:Color("panel")) end)
    local accentLine = tb:CreateTexture(nil, "ARTWORK")
    accentLine:SetPoint("BOTTOMLEFT"); accentLine:SetPoint("BOTTOMRIGHT"); accentLine:SetHeight(2)
    UI:Themed(function() accentLine:SetColorTexture(UI:Color("accent")) end)

    local icon = tb:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20); icon:SetPoint("LEFT", 10, 0); icon:SetTexture(4620676)
    local title = tb:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    UI:L(title, "title")

    local close = UI:CreateButton(tb, 24, 22, nil)
    close:SetPoint("RIGHT", -6, 0)
    close.text:SetText("X")
    close:SetScript("OnClick", function() f:Hide() end)

    -- language switch (real time)
    local prev = close
    f.langButtons = {}
    for i = #CH.LOCALES, 1, -1 do
        local loc = CH.LOCALES[i]
        local lb = UI:CreateButton(tb, 30, 22, nil)
        lb.text:SetText(loc.short)
        lb:SetPoint("RIGHT", prev, "LEFT", prev == close and -10 or -4, 0)
        lb:SetScript("OnClick", function() CH:SetLocale(loc.code) end)
        lb:SetScript("OnEnter", function(self)
            self.hover = true; self:Paint()
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(loc.label); GameTooltip:Show()
        end)
        lb:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); GameTooltip:Hide() end)
        f.langButtons[loc.code] = lb
        prev = lb
    end
    local function syncLang()
        for code, b in pairs(f.langButtons) do b:SetSelected(code == CH.db.locale) end
    end
    syncLang()
    CH:RegisterCallback("LOCALE_CHANGED", syncLang)

    -- navigation
    local nav = CreateFrame("Frame", nil, f)
    nav:SetPoint("TOPLEFT", 0, -32); nav:SetPoint("BOTTOMLEFT")
    nav:SetWidth(160)
    local navBg = nav:CreateTexture(nil, "BACKGROUND"); navBg:SetAllPoints()
    UI:Themed(function() local r, g, b = UI:Color("panel"); navBg:SetColorTexture(r, g, b, 0.85) end)
    f.nav = nav

    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 0, 0)
    content:SetPoint("BOTTOMRIGHT", 0, 0)
    f.content = content

    -- resize grip
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        db.width, db.height = math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)
        SavePosition(f)
        CH:Fire("SIZE_CHANGED", db.width, db.height)
    end)

    f:SetScript("OnShow", function()
        local p = UI.panels[UI.currentTab]
        local def = CH.modules[UI.currentTab]
        if p and def and def.OnShow then def.OnShow(p) end
    end)

    self:RefreshNav()
    return f
end

function UI:GetEntries()
    local list = {}
    for addon, def in pairs(CH.modules) do
        list[#list + 1] = { key = addon, def = def, order = def.order or 100 }
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    return list
end

function UI:RefreshNav()
    if not self.main then return end
    local nav = self.main.nav
    local entries = self:GetEntries()
    entries[#entries + 1] = { key = "__settings" }

    for i, e in ipairs(entries) do
        local b = self.navButtons[i]
        if not b then
            b = CreateFrame("Button", nil, nav)
            b:SetHeight(34)
            b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
            b.bar = b:CreateTexture(nil, "ARTWORK")
            b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(3)
            b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 12, 0)
            b.text = b:CreateFontString(nil, "OVERLAY", "CraftHubFont")
            b.text:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.text:SetPoint("RIGHT", -6, 0)
            b.text:SetJustifyH("LEFT")
            function b:Paint()
                local r, g, bl = UI:Color("accent")
                local sel = (UI.currentTab == self.key)
                self.bar:SetShown(sel)
                self.bar:SetColorTexture(r, g, bl, 1)
                if sel then self.bg:SetColorTexture(r, g, bl, 0.22)
                elseif self.hover then self.bg:SetColorTexture(1, 1, 1, 0.07)
                else self.bg:SetColorTexture(0, 0, 0, 0) end
            end
            b:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
            b:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
            b:SetScript("OnClick", function(self) UI:ShowTab(self.key) end)
            UI:Themed(function() b:Paint() end)
            self.navButtons[i] = b
        end
        b.key = e.key
        b:ClearAllPoints()
        if e.key == "__settings" then
            b:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", 0, 6)
            b:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, 6)
            b.icon:SetTexture(136243)
            b.text:SetText(CH:T("core", "settings"))
        else
            local y = -8 - (i - 1) * 36
            b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, y)
            b:SetPoint("TOPRIGHT", nav, "TOPRIGHT", 0, y)
            b.icon:SetTexture(e.def.icon or 134400)
            local t = e.def.title
            if type(t) == "function" then t = t() end
            b.text:SetText(t or e.key)
        end
        b:Show()
        b:Paint()
    end
    for i = #entries + 1, #self.navButtons do self.navButtons[i]:Hide() end
end

function UI:ShowTab(key)
    local f = self:CreateMain()
    self.currentTab = key
    CH.db.lastTab = key
    for _, p in pairs(self.panels) do p:Hide() end

    local panel = self.panels[key]
    if not panel then
        local ok, res
        if key == "__settings" then
            ok, res = pcall(CH.Settings.Create, CH.Settings, f.content)
        else
            local def = CH.modules[key]
            if def and def.CreatePanel then ok, res = pcall(def.CreatePanel, f.content) end
        end
        if ok and res then
            panel = res
            panel:SetParent(f.content)
            panel:ClearAllPoints()
            panel:SetAllPoints(f.content)
            self.panels[key] = panel
        elseif ok == false then
            geterrorhandler()(res)
        end
    end
    if panel then
        panel:Show()
        local def = CH.modules[key]
        if def and def.OnShow then def.OnShow(panel) end
    end
    for _, b in ipairs(self.navButtons) do if b:IsShown() then b:Paint() end end
end

function UI:Open(tab)
    local f = self:CreateMain()
    f:Show()
    f:Raise()
    self:ShowTab(tab or self.currentTab or self:DefaultTab())
end

function UI:DefaultTab()
    local last = CH.db.lastTab
    if last and (last == "__settings" or CH.modules[last]) then return last end
    local e = self:GetEntries()[1]
    return e and e.key or "__settings"
end

function UI:Toggle()
    local f = self:CreateMain()
    if f:IsShown() then f:Hide() else self:Open() end
end

function UI:SetScale(v)
    CH.db.scale = v
    if self.main then self.main:SetScale(v) end
end

-------------------------------------------------------------------------------
-- Hooks
-------------------------------------------------------------------------------
CH:RegisterCallback("LOCALE_CHANGED", function()
    UI:RefreshLocalized()
    UI:RefreshNav()
end)
CH:RegisterCallback("MODULES_CHANGED", function() UI:RefreshNav() end)
