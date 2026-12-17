local ADDON = ...

CraftHub = CraftHub or {}
local CH = CraftHub
CH.name = "CraftHub"
CH.version = (C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "1.0.0"
CH.modules = {}      -- loaded modules, registered by their own addon (key = addon name)
CH.callbacks = {}
CH.strings = {}

CH.LOCALES = {
    { code = "enUS", label = "English", short = "EN" },
    { code = "deDE", label = "Deutsch", short = "DE" },
    { code = "ruRU", label = "Русский", short = "RU" },
}

local DEFAULTS = {
    locale = "enUS",          -- English is the default, regardless of client language
    scale = 1,
    width = 1040,
    height = 620,
    lastTab = nil,
    useAuctionator = true,
    useOE = true,
    priceOrder = "AUCTIONATOR", -- which source is asked first: AUCTIONATOR | OE
    minimapHidden = false,
    minimapAngle = 210,
    wqShowDone = true,          -- world quest tracker: show completed quests
    ahCut = false,              -- subtract the 5% auction house cut from sell prices
    colors = {
        accent = { 0.20, 0.65, 1.00, 1.00 },
        bg     = { 0.06, 0.07, 0.09, 0.96 },
        panel  = { 0.10, 0.11, 0.14, 1.00 },
    },
}
CH.DEFAULTS = DEFAULTS

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-------------------------------------------------------------------------------
-- Callbacks (LOCALE_CHANGED, COLORS_CHANGED, MODULES_CHANGED, SIZE_CHANGED ...)
-------------------------------------------------------------------------------
function CH:RegisterCallback(event, fn)
    local t = self.callbacks[event]
    if not t then t = {}; self.callbacks[event] = t end
    t[#t + 1] = fn
end

function CH:Fire(event, ...)
    local t = self.callbacks[event]
    if not t then return end
    for i = 1, #t do
        local ok, err = pcall(t[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end

-------------------------------------------------------------------------------
-- Localization. Every addon (core or module) uses its own scope.
-------------------------------------------------------------------------------
function CH:AddLocale(scope, code, tbl)
    local s = self.strings[scope]
    if not s then s = {}; self.strings[scope] = s end
    local l = s[code]
    if not l then l = {}; s[code] = l end
    for k, v in pairs(tbl) do l[k] = v end
end

function CH:T(scope, key, ...)
    local s = self.strings[scope]
    local txt
    if s then
        local code = (self.db and self.db.locale) or "enUS"
        txt = (s[code] and s[code][key]) or (s.enUS and s.enUS[key])
    end
    txt = txt or key
    if select("#", ...) > 0 then
        local ok, r = pcall(string.format, txt, ...)
        if ok then return r end
    end
    return txt
end

function CH:SetLocale(code)
    if self.db.locale == code then return end
    self.db.locale = code
    self:Fire("LOCALE_CHANGED", code)
end

-------------------------------------------------------------------------------
-- Colors
-------------------------------------------------------------------------------
function CH:SetColor(key, r, g, b, a)
    self.db.colors[key] = { r, g, b, a or 1 }
    if self.UI then self.UI:ApplyTheme() end
    self:Fire("COLORS_CHANGED", key)
end

function CH:ResetColors()
    for k, v in pairs(DEFAULTS.colors) do
        self.db.colors[k] = { v[1], v[2], v[3], v[4] }
    end
    if self.UI then self.UI:ApplyTheme() end
    self:Fire("COLORS_CHANGED")
end

-------------------------------------------------------------------------------
-- Money formatting (shared with modules)
-------------------------------------------------------------------------------
local GOLD   = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"

function CH:FormatMoney(copper)
    if copper == nil then return "|cff888888-|r" end
    local neg = copper < 0
    local a = math.floor(math.abs(copper) + 0.5)
    local g = math.floor(a / 10000)
    local s = math.floor((a % 10000) / 100)
    local txt
    if g >= 100 then
        txt = BreakUpLargeNumbers(g) .. GOLD
    elseif g >= 1 then
        txt = BreakUpLargeNumbers(g) .. GOLD .. (s > 0 and (" " .. s .. SILVER) or "")
    else
        txt = s .. SILVER
    end
    if neg then return "|cffff5555-" .. txt .. "|r" end
    return txt
end

-------------------------------------------------------------------------------
-- Module detection
-- A module is any addon whose TOC contains "## X-CraftHub-Module: <id>".
-- Modules register themselves (UI panel etc.) with CraftHub:RegisterModule().
-------------------------------------------------------------------------------
function CH:RegisterModule(addon, def)
    def.addon = addon
    self.modules[addon] = def
    self:Fire("MODULES_CHANGED")
end

local function EnableState(name, player)
    local ok, v = pcall(C_AddOns.GetAddOnEnableState, name, player)
    if ok and type(v) == "number" then return v end
    return 0
end

function CH:ScanAddons()
    local list = {}
    local player = UnitName("player")
    for i = 1, C_AddOns.GetNumAddOns() do
        local a, title = C_AddOns.GetAddOnInfo(i)
        local name
        if type(a) == "table" then name, title = a.name, a.title else name = a end
        if name and C_AddOns.GetAddOnMetadata(name, "X-CraftHub-Module") then
            list[#list + 1] = {
                addon   = name,
                title   = C_AddOns.GetAddOnMetadata(name, "X-CraftHub-Title") or title or name,
                version = C_AddOns.GetAddOnMetadata(name, "Version") or "",
                enabled = EnableState(name, player) > 0,
                loaded  = C_AddOns.IsAddOnLoaded(name) and true or false,
                def     = self.modules[name],
            }
        end
    end
    table.sort(list, function(x, y) return x.addon < y.addon end)
    return list
end

function CH:SetModuleEnabled(addon, on)
    local player = UnitName("player")
    if on then pcall(C_AddOns.EnableAddOn, addon, player)
    else pcall(C_AddOns.DisableAddOn, addon, player) end
    self:Fire("MODULES_CHANGED")
end

StaticPopupDialogs["CRAFTHUB_RELOAD"] = {
    text = "",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function CH:PromptReload()
    StaticPopupDialogs["CRAFTHUB_RELOAD"].text = self:T("core", "reload_text")
    StaticPopup_Show("CRAFTHUB_RELOAD")
end

-------------------------------------------------------------------------------
-- Init / slash / compartment
-------------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, name)
    if name ~= ADDON then return end
    CraftHubDB = CraftHubDB or {}
    CH.db = CraftHubDB
    CopyDefaults(DEFAULTS, CH.db)
    CH:Fire("DB_READY")
end)

SLASH_CRAFTHUB1 = "/crafthub"
SLASH_CRAFTHUB2 = "/chub"
SlashCmdList["CRAFTHUB"] = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg == "settings" or msg == "options" then
        CH.UI:Open("__settings")
    elseif msg == "wq" then
        CH.UI:Open("WorldQuests")
    else
        CH.UI:Toggle()
    end
end

function CraftHub_OnAddonCompartmentClick() CH.UI:Toggle() end
function CraftHub_OnAddonCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:AddLine("CraftHub", 1, 1, 1)
    GameTooltip:AddLine("/crafthub", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end
function CraftHub_OnAddonCompartmentLeave() GameTooltip:Hide() end
