-- Minimap button: left click opens/closes CraftHub (and its modules), right click opens the settings.
local CH = CraftHub
local MM = {}
CH.Minimap = MM

local ICON = 4620670

local function Position(btn)
    local angle = math.rad(CH.db.minimapAngle or 210)
    local radius = (Minimap:GetWidth() / 2) + 5
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function MM:Create()
    if self.button then return end
    local btn = CreateFrame("Button", "CraftHubMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20); icon:SetPoint("CENTER")
    icon:SetTexture(ICON); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = btn:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(54, 54); border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    -- Additive blending removes the dark square the highlight texture shows with normal blending.
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    local hl = btn:GetHighlightTexture()
    hl:ClearAllPoints()
    hl:SetPoint("CENTER", btn, "CENTER", 0, 0)
    hl:SetSize(32, 32)

    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then CH.UI:Open("__settings") else CH.UI:Toggle() end
    end)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            CH.db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
            Position(self)
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("CraftHub", CH.db.colors.accent[1], CH.db.colors.accent[2], CH.db.colors.accent[3])
        GameTooltip:AddLine(CH:T("core", "mm_left"), 1, 1, 1)
        GameTooltip:AddLine(CH:T("core", "mm_right"), 1, 1, 1)
        GameTooltip:AddLine(CH:T("core", "mm_drag"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    Position(btn)
    self.button = btn
end

-- Shows or hides the button according to the saved setting (Settings -> Appearance).
function MM:Update()
    self:Create()
    if CH.db.minimapHidden then self.button:Hide() else self.button:Show(); Position(self.button) end
end

CH:RegisterCallback("DB_READY", function() MM:Update() end)
