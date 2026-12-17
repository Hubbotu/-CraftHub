-- Built-in World Quest tracker (core feature): Legion world quests that reward Blood of Sargeras,
-- with their completion requirements (quest objectives).
--
-- Refresh policy (kept deliberately quiet):
--   * one automatic scan, 30 seconds after login
--   * one scan after a world quest from the displayed list is turned in
--   * otherwise only the Refresh button scans
-- (A scan re-checks a few times, a couple of seconds apart, only while the game is still
--  loading reward / objective data for the quests it found.)
local CH = CraftHub
local UI = CH.UI
local WQ = {}
CH.WQ = WQ

local ITEM_ID       = 124124    -- Blood of Sargeras
local ITEM_ICON     = 1417744
local AUTO_DELAY    = 30        -- seconds after login for the single automatic scan
local MAX_RETRIES   = 4
local RETRY_DELAY   = 2
local FEL           = { 0.55, 1.00, 0.30 }

local function T(k, ...) return CH:T("core", k, ...) end

-- "maps" lists the zone map plus known sub-maps; "parent" zones are claimed last.
local ZONES = {
    { key = "ARGUS",        name = "Argus",          maps = { 905 }, parent = true },
    { key = "BROKENISLES",  name = "Broken Isles",   maps = { 619 }, parent = true },
    { key = "AZSUNA",       name = "Azsuna",         maps = { 630, 631, 632, 633 } },
    { key = "VALSHARAH",    name = "Val'sharah",     maps = { 641, 642, 643, 644 } },
    { key = "HIGHMOUNTAIN", name = "Highmountain",   maps = { 650 } },
    { key = "DALARAN",      name = "Dalaran",        maps = { 625 } },
    { key = "SURAMAR",      name = "Suramar",        maps = { 680 } },
    { key = "STORMHEIM",    name = "Stormheim",      maps = { 634 } },
    { key = "BROKENSHORE",  name = "Broken Shore",   maps = { 646 } },
    { key = "EYEAZSHARA",   name = "Eye of Azshara", maps = { 790 } },
    { key = "ANTORAN",      name = "Antoran Wastes", maps = { 885 } },
    { key = "KROKUUN",      name = "Krokuun",        maps = { 830 } },
    { key = "MCCAREE",      name = "Mac'Aree",       maps = { 882 } },
}

local cdb                                -- per-character ledger (CraftHubCharDB)
local zoneData = {}                      -- [zone key] = { open = {...}, openCount, openAmt }
local ZONE_BY_MAP, SCAN_MAPS = {}, {}

-------------------------------------------------------------------------------
-- Map index
-------------------------------------------------------------------------------
local function BuildMapIndex()
    wipe(ZONE_BY_MAP); wipe(SCAN_MAPS)
    local ordered = {}
    for _, z in ipairs(ZONES) do if not z.parent then ordered[#ordered + 1] = z end end
    for _, z in ipairs(ZONES) do if z.parent     then ordered[#ordered + 1] = z end end

    local function claim(mapID, z, scan)
        if mapID and not ZONE_BY_MAP[mapID] then
            ZONE_BY_MAP[mapID] = z
            if scan then SCAN_MAPS[#SCAN_MAPS + 1] = mapID end
        end
    end
    for _, z in ipairs(ordered) do
        for _, m in ipairs(z.maps) do claim(m, z, true) end
    end
    for _, z in ipairs(ordered) do
        for _, m in ipairs(z.maps) do
            local kids = C_Map.GetMapChildrenInfo(m, nil, true)
            if kids then for _, k in ipairs(kids) do claim(k.mapID, z, false) end end
        end
    end
end

local function ZoneForMap(mapID)
    local guard = 0
    while mapID and mapID > 0 and guard < 15 do
        local z = ZONE_BY_MAP[mapID]
        if z then return z end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
        guard = guard + 1
    end
end

local function ResolveZone(questID, entryMapID, scannedMapID)
    return ZoneForMap(C_TaskQuest.GetQuestZoneID(questID))
        or ZoneForMap(entryMapID)
        or ZoneForMap(scannedMapID)
end

local function ZoneName(z)
    local info = C_Map.GetMapInfo(z.maps[1])
    if info and info.name and info.name ~= "" then return info.name end
    return z.name
end

-------------------------------------------------------------------------------
-- Quest helpers
-------------------------------------------------------------------------------
local function IsRealWorldQuest(questID)
    if C_QuestLog.IsWorldQuest(questID) then return true end
    local tag = C_QuestLog.GetQuestTagInfo(questID)
    return (tag and tag.worldQuestType ~= nil) or false
end

local function QuestTitle(questID)
    local t = C_TaskQuest.GetQuestInfoByQuestID(questID)
    if not t or t == "" then t = C_QuestLog.GetTitleForQuestID(questID) end
    if not t or t == "" then
        C_QuestLog.RequestLoadQuestByID(questID)
        return nil
    end
    return t
end

-- Blood of Sargeras amount, or nil while reward data is still loading.
local function EvaluateQuest(questID)
    if not HaveQuestRewardData(questID) then
        C_TaskQuest.RequestPreloadRewardData(questID)
        return nil
    end
    for i = 1, GetNumQuestLogRewards(questID) do
        local _, _, num, _, _, itemID = GetQuestLogRewardInfo(i, questID)
        if itemID == ITEM_ID then return num or 1 end
    end
    return 0
end

-- What the player has to do to complete the quest.
local function ReadObjectives(questID)
    local out = {}
    local objs = C_QuestLog.GetQuestObjectives(questID)
    if objs then
        for _, o in ipairs(objs) do
            if o.text and o.text ~= "" then
                out[#out + 1] = { text = o.text, done = o.finished and true or false }
            end
        end
    end
    if #out == 0 then C_QuestLog.RequestLoadQuestByID(questID) end
    return out
end

local function FormatTimeLeft(sec)
    if not sec or sec <= 0 then return nil end
    if sec >= 86400 then return string.format("%dd %dh", sec / 86400, (sec % 86400) / 3600) end
    if sec >= 3600 then return string.format("%dh %dm", sec / 3600, (sec % 3600) / 60) end
    return string.format("%dm", math.max(1, sec / 60))
end

-------------------------------------------------------------------------------
-- Scanning
-------------------------------------------------------------------------------
function WQ:Scan(isRetry)
    if not cdb then return end
    if not isRetry then self.retries = 0 end
    self.scanning = true
    BuildMapIndex()

    local now, seen, pending = time(), {}, 0
    wipe(zoneData)
    for _, z in ipairs(ZONES) do zoneData[z.key] = { open = {}, openCount = 0, openAmt = 0 } end

    for _, mapID in ipairs(SCAN_MAPS) do
        local quests = C_TaskQuest.GetQuestsOnMap(mapID)
        if quests then
            for _, q in ipairs(quests) do
                local id = q.questID
                if id and not seen[id] then
                    seen[id] = true
                    if IsRealWorldQuest(id) and not cdb.done[id] then
                        local z = ResolveZone(id, q.mapID, mapID)
                        if z then
                            local amt = EvaluateQuest(id)
                            local title = QuestTitle(id)
                            if amt == nil or title == nil then pending = pending + 1 end
                            if amt and amt > 0 then
                                local objs = ReadObjectives(id)
                                if #objs == 0 then pending = pending + 1 end
                                local tag = C_QuestLog.GetQuestTagInfo(id)
                                local left = C_TaskQuest.GetQuestTimeLeftSeconds(id)
                                local zd = zoneData[z.key]
                                zd.open[#zd.open + 1] = {
                                    id = id, name = title or "...", amt = amt, objectives = objs,
                                    tagName = tag and tag.tagName, elite = tag and tag.isElite,
                                    expires = left and (now + left) or nil,
                                }
                                zd.openCount = zd.openCount + 1
                                zd.openAmt = zd.openAmt + amt
                                cdb.cache[id] = {
                                    zone = z.key, name = title or "World Quest", amt = amt,
                                    expires = now + (left or 86400) + 60,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    for _, zd in pairs(zoneData) do
        table.sort(zd.open, function(a, b)
            if a.amt ~= b.amt then return a.amt > b.amt end
            return a.name < b.name
        end)
    end
    for id, c in pairs(cdb.cache) do if c.expires and c.expires < now then cdb.cache[id] = nil end end
    for id, d in pairs(cdb.done)  do if d.expires and d.expires < now then cdb.done[id]  = nil end end

    self.lastScan = now
    self.pendingLoad = pending > 0

    if pending > 0 and self.retries < MAX_RETRIES then
        self.retries = self.retries + 1
        C_Timer.After(RETRY_DELAY, function() WQ:Scan(true) end)
    else
        self.scanning = false
        self.pendingLoad = false
    end
    self:Refresh()
end

-- Only quests from the displayed list count; anything else is ignored.
function WQ:OnTurnIn(questID)
    local c = cdb and cdb.cache[questID]
    if not c or cdb.done[questID] then return end
    cdb.done[questID] = { zone = c.zone, name = c.name, amt = c.amt, expires = c.expires }
    cdb.lifetime.item = (cdb.lifetime.item or 0) + c.amt
    cdb.cache[questID] = nil
    C_Timer.After(1, function() WQ:Scan() end)
end

function WQ:GetDone()
    local by = {}
    for _, d in pairs(cdb.done) do
        local t = by[d.zone]
        if not t then t = { n = 0, amt = 0, list = {} }; by[d.zone] = t end
        t.n = t.n + 1; t.amt = t.amt + d.amt
        t.list[#t.list + 1] = d
    end
    for _, t in pairs(by) do table.sort(t.list, function(a, b) return a.amt > b.amt end) end
    return by
end

-------------------------------------------------------------------------------
-- Line pool for the scrolling list
-------------------------------------------------------------------------------
local pool = {}

local function ItemName()
    return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(ITEM_ID)) or T("wq_item")
end

local function ShowQuestTooltip(l)
    local q = l.data and l.data.q
    if not q then return end
    GameTooltip:SetOwner(l, "ANCHOR_RIGHT")
    GameTooltip:AddLine(q.name, 1, 1, 1)
    if q.tagName or q.elite then
        local tag = q.tagName or ""
        if q.elite then tag = (tag ~= "" and (tag .. " - ") or "") .. T("wq_elite") end
        GameTooltip:AddLine(tag, 1, 0.6, 0.2)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(T("wq_objectives"), 1, 0.82, 0)
    if #q.objectives == 0 then
        GameTooltip:AddLine(T("wq_no_obj"), 0.6, 0.6, 0.6)
    else
        for _, o in ipairs(q.objectives) do
            if o.done then GameTooltip:AddLine(o.text, 0.35, 0.85, 0.35, true)
            else GameTooltip:AddLine(o.text, 1, 1, 1, true) end
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(T("wq_reward"), "x" .. q.amt .. " |T" .. ITEM_ICON .. ":14|t " .. ItemName(),
        0.7, 0.7, 0.7, 0.55, 1, 0.3)
    local left = q.expires and FormatTimeLeft(q.expires - time())
    if left then GameTooltip:AddDoubleLine(T("wq_time"), left, 0.7, 0.7, 0.7, 1, 1, 1) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(T("wq_tip_click"), 0.5, 0.8, 1)
    GameTooltip:Show()
end

local function AcquireLine(content, i)
    local l = pool[i]
    if l then return l end
    l = CreateFrame("Button", nil, content)
    l.bg = l:CreateTexture(nil, "BACKGROUND"); l.bg:SetAllPoints()
    l.hl = l:CreateTexture(nil, "HIGHLIGHT"); l.hl:SetAllPoints(); l.hl:SetColorTexture(1, 1, 1, 0.08)
    l.accent = l:CreateTexture(nil, "ARTWORK")
    l.accent:SetPoint("TOPLEFT"); l.accent:SetPoint("BOTTOMLEFT"); l.accent:SetWidth(3)
    l.check = l:CreateTexture(nil, "ARTWORK")
    l.check:SetSize(12, 12); l.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    l.icon = l:CreateTexture(nil, "ARTWORK")
    l.icon:SetSize(14, 14); l.icon:SetTexture(ITEM_ICON); l.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    l.left  = l:CreateFontString(nil, "OVERLAY", "CraftHubFont");      l.left:SetJustifyH("LEFT");  l.left:SetWordWrap(false)
    l.sub   = l:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall"); l.sub:SetJustifyH("LEFT");   l.sub:SetWordWrap(false)
    l.right = l:CreateFontString(nil, "OVERLAY", "CraftHubFont");      l.right:SetJustifyH("RIGHT"); l.right:SetWordWrap(false)
    l.rsub  = l:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall"); l.rsub:SetJustifyH("RIGHT"); l.rsub:SetWordWrap(false)
    l:RegisterForClicks("LeftButtonUp")
    l:SetScript("OnClick", function(self) if self.data and self.data.onClick then self.data.onClick() end end)
    l:SetScript("OnEnter", function(self)
        local d = self.data
        if not d then return end
        if d.q then ShowQuestTooltip(self)
        elseif d.kind == "zone" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(T("wq_tip_zone"), 0.5, 0.8, 1); GameTooltip:Show()
        end
    end)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pool[i] = l
    return l
end

local function ApplyLine(l, d)
    l.data = d
    local kind = d.kind
    local r, g, b = UI:Color("accent")

    if kind == "zone" then
        l.bg:SetColorTexture(1, 1, 1, 0.05)
        l.accent:SetColorTexture(FEL[1], FEL[2], FEL[3], 0.7); l.accent:Show()
    else
        l.bg:SetColorTexture(1, 1, 1, kind == "quest" and 0.02 or 0)
        l.accent:Hide()
    end
    l.hl:SetShown(d.onClick ~= nil)
    l.icon:SetShown(d.icon == true)
    l.check:SetShown(d.done == true)

    local twoLine = d.sub ~= nil
    local indent = (kind == "quest" and (d.done and 34 or 24)) or 12

    l.icon:ClearAllPoints()
    l.icon:SetPoint(twoLine and "TOPRIGHT" or "RIGHT", -8, twoLine and -6 or 0)
    l.right:ClearAllPoints()
    if d.icon then l.right:SetPoint("RIGHT", l.icon, "LEFT", -4, 0)
    else l.right:SetPoint(twoLine and "TOPRIGHT" or "RIGHT", -8, twoLine and -5 or 0) end
    l.right:SetText(d.right or "")

    l.check:ClearAllPoints(); l.check:SetPoint("LEFT", 16, 0)

    l.left:ClearAllPoints()
    l.left:SetPoint(twoLine and "TOPLEFT" or "LEFT", indent, twoLine and -5 or 0)
    l.left:SetPoint("RIGHT", l.right, "LEFT", -8, 0)
    l.left:SetText(d.left or "")
    l.left:SetWordWrap(kind == "hint")

    l.sub:ClearAllPoints()
    if twoLine then
        l.sub:SetPoint("BOTTOMLEFT", indent, 6)
        l.sub:SetPoint("BOTTOMRIGHT", -88, 6)
        l.sub:SetText(d.sub); l.sub:Show()
    else
        l.sub:Hide()
    end
    l.rsub:ClearAllPoints()
    l.rsub:SetPoint("BOTTOMRIGHT", -8, 6)
    l.rsub:SetText(d.rsub or "")

    local c = d.textColor or { 1, 1, 1 }
    l.left:SetTextColor(c[1], c[2], c[3])
    local rc = d.rightColor or c
    l.right:SetTextColor(rc[1], rc[2], rc[3])
    l.rsub:SetTextColor(0.6, 0.62, 0.68)
    l:SetHeight(d.h)
    l:Show()
end

-------------------------------------------------------------------------------
-- Panel
-------------------------------------------------------------------------------
local function ObjectiveLine(q, scanning)
    if #q.objectives == 0 then
        return "|cff888888" .. T(scanning and "wq_loading" or "wq_no_obj") .. "|r"
    end
    local parts = {}
    for _, o in ipairs(q.objectives) do
        parts[#parts + 1] = (o.done and "|cff55dd55" or "|cffd0d0d8") .. o.text .. "|r"
    end
    return table.concat(parts, "  |cff666666•|r  ")
end

function WQ:Refresh()
    local p = self.panel
    if not p or not p:IsShown() or not cdb then return end
    local doneBy = self:GetDone()
    local showDone = CH.db.wqShowDone ~= false
    local lines = {}
    local totOpen, totGot, openN = 0, 0, 0
    local scanning = self.scanning

    for _, z in ipairs(ZONES) do
        local zd, dn = zoneData[z.key], doneBy[z.key]
        local openAmt, gotAmt = zd and zd.openAmt or 0, dn and dn.amt or 0
        totOpen = totOpen + openAmt; totGot = totGot + gotAmt; openN = openN + (zd and zd.openCount or 0)

        local items = {}
        if zd then for _, q in ipairs(zd.open) do items[#items + 1] = q end end
        if showDone and dn then
            for _, q in ipairs(dn.list) do items[#items + 1] = { name = q.name, amt = q.amt, done = true } end
        end
        if #items > 0 then
            lines[#lines + 1] = {
                kind = "zone", h = 26, gap = (#lines > 0) and 6 or 0,
                left = ZoneName(z), textColor = { 0.95, 0.95, 1 },
                right = BreakUpLargeNumbers(openAmt + gotAmt), rightColor = { 0.85, 0.85, 0.9 }, icon = true,
                onClick = function() if not InCombatLockdown() then OpenWorldMap(z.maps[1]) end end,
            }
            for _, q in ipairs(items) do
                local d
                if q.done then
                    d = { kind = "quest", h = 22, left = q.name, right = "x" .. q.amt, icon = true, done = true,
                          textColor = { 0.45, 0.7, 0.45 } }
                else
                    local name = q.name
                    if q.elite then name = name .. " |cffff9933[" .. T("wq_elite") .. "]|r" end
                    d = { kind = "quest", h = 42, q = q, left = name, sub = ObjectiveLine(q, scanning),
                          right = "x" .. q.amt, icon = true, textColor = { 0.9, 0.9, 0.93 }, rightColor = { 1, 1, 1 },
                          rsub = FormatTimeLeft(q.expires and (q.expires - time())),
                          onClick = function()
                              C_SuperTrack.SetSuperTrackedQuestID(q.id)
                              if not InCombatLockdown() then OpenWorldMap(z.maps[1]) end
                          end }
                end
                lines[#lines + 1] = d
            end
        end
    end

    if not self.lastScan then
        lines[#lines + 1] = { kind = "hint", h = 44, left = T("wq_never"), textColor = { 0.65, 0.67, 0.72 } }
    elseif #lines == 0 then
        lines[#lines + 1] = { kind = "hint", h = 28, left = T("wq_none"), textColor = { 0.5, 0.5, 0.55 } }
    end

    local content = p.content
    local y = 0
    for i, d in ipairs(lines) do
        local l = AcquireLine(content, i)
        y = y + (d.gap or 0)
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        l:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
        ApplyLine(l, d)
        y = y + d.h + (d.kind == "quest" and 1 or 0)
    end
    for i = #lines + 1, #pool do pool[i]:Hide() end
    content:SetHeight(math.max(y, 1))
    p.UpdateThumb()

    p.cardBig:SetText(BreakUpLargeNumbers(totGot) .. " / " .. BreakUpLargeNumbers(totOpen + totGot))
    p.cardSmall:SetText(T("wq_left", openN) .. "   |cff666666•|r   " ..
        T("wq_alltime", BreakUpLargeNumbers(cdb.lifetime.item or 0)))
    if scanning then p.updated:SetText(T("wq_scanning"))
    elseif self.lastScan then p.updated:SetText(T("wq_updated", date("%H:%M:%S", self.lastScan)))
    else p.updated:SetText("") end
    p.doneBtn.text:SetText(T(showDone and "wq_done_shown" or "wq_done_hidden"))
end

local function CreatePanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    WQ.panel = p

    local icon = p:CreateTexture(nil, "ARTWORK")
    icon:SetSize(34, 34); icon:SetPoint("TOPLEFT", 14, -12)
    icon:SetTexture(ITEM_ICON); icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local title = p:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    UI:L(title, "wq_title")
    local sub = p:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 1)
    UI:L(sub, "wq_subtitle")

    local refresh = UI:CreateButton(p, 100, 24, "wq_refresh")
    refresh:SetPoint("TOPRIGHT", -14, -12)
    refresh:SetScript("OnClick", function() WQ:Scan() end)           -- manual refresh
    p.doneBtn = UI:CreateButton(p, 170, 24, nil)
    p.doneBtn:SetPoint("RIGHT", refresh, "LEFT", -6, 0)
    p.doneBtn:SetScript("OnClick", function()
        CH.db.wqShowDone = not (CH.db.wqShowDone ~= false)
        WQ:Refresh()
    end)
    p.updated = p:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    p.updated:SetPoint("TOPRIGHT", refresh, "BOTTOMRIGHT", 0, -4)

    -- summary card
    local card = CreateFrame("Frame", nil, p)
    card:SetPoint("TOPLEFT", 14, -62); card:SetPoint("TOPRIGHT", -14, -62); card:SetHeight(50)
    local cbg = card:CreateTexture(nil, "BACKGROUND"); cbg:SetAllPoints(); cbg:SetColorTexture(1, 1, 1, 0.045)
    local edge = card:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT"); edge:SetWidth(3)
    edge:SetColorTexture(FEL[1], FEL[2], FEL[3], 1)
    local cicon = card:CreateTexture(nil, "ARTWORK")
    cicon:SetSize(30, 30); cicon:SetPoint("LEFT", 14, 0)
    cicon:SetTexture(ITEM_ICON); cicon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    p.cardBig = card:CreateFontString(nil, "OVERLAY", "CraftHubFontBig")
    p.cardBig:SetPoint("TOPLEFT", cicon, "TOPRIGHT", 12, 0)
    p.cardSmall = card:CreateFontString(nil, "OVERLAY", "CraftHubFontSmall")
    p.cardSmall:SetPoint("BOTTOMLEFT", cicon, "BOTTOMRIGHT", 12, 0)

    -- scrolling list
    local sf = CreateFrame("ScrollFrame", nil, p)
    sf:SetPoint("TOPLEFT", 14, -122)
    sf:SetPoint("BOTTOMRIGHT", -26, 12)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(400, 10)
    sf:SetScrollChild(content)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll()
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), cur - delta * 42)))
    end)
    sf:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

    local track = p:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOPRIGHT", -14, -122); track:SetPoint("BOTTOMRIGHT", -14, 12); track:SetWidth(4)
    track:SetColorTexture(1, 1, 1, 0.05)
    local thumb = p:CreateTexture(nil, "ARTWORK")
    thumb:SetWidth(4)
    UI:Themed(function() local r, g, b = UI:Color("accent"); thumb:SetColorTexture(r, g, b, 0.7) end)
    local function UpdateThumb()
        local range, viewH, trackH = sf:GetVerticalScrollRange(), sf:GetHeight(), track:GetHeight()
        if range <= 0 or trackH <= 0 then thumb:Hide(); return end
        local h = math.max(24, trackH * viewH / (viewH + range))
        local pos = (sf:GetVerticalScroll() / range) * (trackH - h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -pos)
        thumb:SetHeight(h); thumb:Show()
    end
    sf:SetScript("OnVerticalScroll", UpdateThumb)
    sf:SetScript("OnScrollRangeChanged", UpdateThumb)

    p.content, p.UpdateThumb = content, UpdateThumb
    p:SetScript("OnShow", function() WQ:Refresh() end)   -- redraws only; never starts a scan
    return p
end

-------------------------------------------------------------------------------
-- Events / registration
-------------------------------------------------------------------------------
CH:RegisterCallback("DB_READY", function()
    CraftHubCharDB = CraftHubCharDB or {}
    cdb = CraftHubCharDB
    cdb.done = cdb.done or {}
    cdb.cache = cdb.cache or {}
    cdb.lifetime = cdb.lifetime or {}
    CH.cdb = cdb
end)
CH:RegisterCallback("LOCALE_CHANGED", function() WQ:Refresh() end)
CH:RegisterCallback("COLORS_CHANGED", function() WQ:Refresh() end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        ev:UnregisterEvent("PLAYER_LOGIN")
        C_Timer.After(AUTO_DELAY, function() WQ:Scan() end)   -- the single automatic scan
    elseif event == "QUEST_TURNED_IN" then
        WQ:OnTurnIn(arg1)
    end
end)

CH:RegisterModule("WorldQuests", {
    title = function() return T("wq_title") end,
    icon = ITEM_ICON,
    order = 1,
    builtin = true,
    CreatePanel = CreatePanel,
    OnShow = function() WQ:Refresh() end,
})
