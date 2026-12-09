local ADDON_NAME = ...

local RF_SPELL_ID = 25780
local FALLBACK_ICON = "Interface\\Icons\\Spell_Holy_SealOfFury"

local MODES = {
    { key = "disabled", label = "Disabled" },
    { key = "group",    label = "Party / Raid" },
    { key = "tank",     label = "Tank role" },
    { key = "always",   label = "Always" },
}

local defaults = {
    mode = "group",
    hideMinimap = false,
    minimapAngle = 215,
    point = "CENTER",
    x = 0,
    y = 150,
}

local db
local isPaladin = false
local testMode = false
local settingsCategory

------------------------------------------------------------
-- Helpers
------------------------------------------------------------
local function GetRFTexture()
    local tex
    if C_Spell and C_Spell.GetSpellTexture then
        tex = C_Spell.GetSpellTexture(RF_SPELL_ID)
    elseif GetSpellTexture then
        tex = GetSpellTexture(RF_SPELL_ID)
    end
    return tex or FALLBACK_ICON
end

local function HasRighteousFury()
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(RF_SPELL_ID) ~= nil
    end
    -- Fallback for older clients: scan buffs by spell id
    for i = 1, 40 do
        local _, _, _, _, _, _, _, _, _, spellId = UnitBuff("player", i)
        if not spellId then break end
        if spellId == RF_SPELL_ID then return true end
    end
    return false
end

local function IsTankRole()
    return UnitGroupRolesAssigned("player") == "TANK"
end

local function ShouldBeActive()
    if not isPaladin or not db then return false end
    if db.mode == "group" then
        return IsInGroup()
    elseif db.mode == "tank" then
        return IsTankRole()
    elseif db.mode == "always" then
        return true
    end
    return false -- disabled
end

------------------------------------------------------------
-- Alert frame
------------------------------------------------------------
local alert = CreateFrame("Frame", "RighteousFuryAlertFrame", UIParent)
alert:SetSize(48, 48)
alert:SetFrameStrata("HIGH")
alert:SetMovable(true)
alert:SetClampedToScreen(true)
alert:Hide()

alert.icon = alert:CreateTexture(nil, "ARTWORK")
alert.icon:SetAllPoints()
alert.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

alert.text = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
alert.text:SetPoint("TOP", alert, "BOTTOM", 0, -4)
alert.text:SetText("Missing RF!")
alert.text:SetTextColor(1, 0.1, 0.1)

-- Flashing: fade out and back in, repeating while the alert is visible
local FLASH_LOW_ALPHA = 0.2
local FLASH_DURATION = 0.5

alert.flash = alert:CreateAnimationGroup()
alert.flash:SetLooping("REPEAT")

local fadeOut = alert.flash:CreateAnimation("Alpha")
fadeOut:SetOrder(1)
fadeOut:SetDuration(FLASH_DURATION)
local fadeIn = alert.flash:CreateAnimation("Alpha")
fadeIn:SetOrder(2)
fadeIn:SetDuration(FLASH_DURATION)

if fadeOut.SetFromAlpha then
    fadeOut:SetFromAlpha(1)
    fadeOut:SetToAlpha(FLASH_LOW_ALPHA)
    fadeIn:SetFromAlpha(FLASH_LOW_ALPHA)
    fadeIn:SetToAlpha(1)
else
    -- Older clients
    fadeOut:SetChange(-(1 - FLASH_LOW_ALPHA))
    fadeIn:SetChange(1 - FLASH_LOW_ALPHA)
end

alert:SetScript("OnShow", function(self) self.flash:Play() end)
alert:SetScript("OnHide", function(self) self.flash:Stop() end)

alert:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" and testMode then self:StartMoving() end
end)
alert:SetScript("OnMouseUp", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint()
    db.point, db.x, db.y = point, x, y
end)

local function PositionAlert()
    alert:ClearAllPoints()
    alert:SetPoint(db.point, UIParent, db.point, db.x, db.y)
end

local function UpdateAlert()
    if not db then return end
    if testMode then
        alert:EnableMouse(true)
        alert:Show()
        return
    end
    alert:EnableMouse(false)
    -- Buffs can't be read reliably in combat, so freeze the current state
    -- and re-check when combat ends (PLAYER_REGEN_ENABLED).
    if UnitAffectingCombat("player") then return end
    if ShouldBeActive() and not UnitIsDeadOrGhost("player") and not HasRighteousFury() then
        alert:Show()
    else
        alert:Hide()
    end
end

local function SetTestMode(on)
    testMode = on
    if on then
        print("|cffffd100Righteous Fury Alert:|r icon unlocked. Drag it to move; type /rfa move again to lock.")
    else
        print("|cffffd100Righteous Fury Alert:|r icon locked.")
    end
    UpdateAlert()
end

------------------------------------------------------------
-- Options panel
------------------------------------------------------------
local panel = CreateFrame("Frame", "RighteousFuryAlertOptions")
panel.name = "Righteous Fury Alert"

local radioButtons = {}
local minimapCheck

local function RefreshOptions()
    for _, rb in ipairs(radioButtons) do
        rb:SetChecked(db.mode == rb.modeKey)
    end
    if minimapCheck then minimapCheck:SetChecked(db.hideMinimap) end
end

local function BuildOptions()
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Righteous Fury Alert")

    local desc = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetText("Shows an alert when Righteous Fury is missing. Paladins only.")

    local loadHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    loadHeader:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -20)
    loadHeader:SetText("Alert Status")

    local previous = loadHeader
    for i, mode in ipairs(MODES) do
        local cb = CreateFrame("CheckButton", "RFAMode" .. i, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", i == 1 and 0 or 0, i == 1 and -8 or -2)
        cb.modeKey = mode.key
        local label = cb.Text or _G[cb:GetName() .. "Text"]
        label:SetText(mode.label)
        cb:SetScript("OnClick", function(self)
            db.mode = self.modeKey
            RefreshOptions()
            UpdateAlert()
        end)
        radioButtons[i] = cb
        previous = cb
    end

    local miscHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    miscHeader:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -20)
    miscHeader:SetText("Display")

    minimapCheck = CreateFrame("CheckButton", "RFAHideMinimap", panel, "UICheckButtonTemplate")
    minimapCheck:SetPoint("TOPLEFT", miscHeader, "BOTTOMLEFT", 0, -8)
    local mmLabel = minimapCheck.Text or _G[minimapCheck:GetName() .. "Text"]
    mmLabel:SetText("Hide minimap button")
    minimapCheck:SetScript("OnClick", function(self)
        db.hideMinimap = self:GetChecked() and true or false
        RighteousFuryAlert_UpdateMinimapButton()
    end)

    local moveBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    moveBtn:SetSize(180, 24)
    moveBtn:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 4, -12)
    moveBtn:SetText("Show / move alert icon")
    moveBtn:SetScript("OnClick", function() SetTestMode(not testMode) end)

    panel:SetScript("OnShow", RefreshOptions)

    -- Footer: author and version, read from the .toc so they never go out of date.
    local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local author  = (getMeta and getMeta(ADDON_NAME, "Author"))  or "Hynch"
    local version = (getMeta and getMeta(ADDON_NAME, "Version")) or ""

    local line = panel:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.12)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 16, 50)
    line:SetPoint("BOTTOMRIGHT", -16, 50)

    local by = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    by:SetPoint("BOTTOMLEFT", 16, 30)
    by:SetText("Created by " .. author)

    local ver = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", 16, 16)
    ver:SetText(version ~= "" and ("v" .. version) or "")

    -- Link: WoW can't open web pages, so show a read-only box the user can copy from.
    local URL = "https://www.curseforge.com/wow/addons/hynchs-righteous-fury-alert"
    local linkLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    linkLabel:SetPoint("BOTTOMLEFT", 180, 34)
    linkLabel:SetText("CurseForge page (click, then Ctrl+C to copy):")

    local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    box:SetSize(380, 20)
    box:SetPoint("BOTTOMLEFT", 186, 10)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetText(URL)
    box:SetCursorPosition(0)
    box:SetScript("OnTextChanged", function(self, user)
        if user then self:SetText(URL); self:HighlightText() end   -- read-only
    end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
end

local function OpenOptions()
    if settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

------------------------------------------------------------
-- Minimap button
------------------------------------------------------------
local mmButton = CreateFrame("Button", "RighteousFuryAlertMinimapButton", Minimap)
mmButton:SetSize(31, 31)
mmButton:SetFrameStrata("MEDIUM")
mmButton:SetFrameLevel(8)
mmButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mmButton:RegisterForDrag("LeftButton")

local mmBorder = mmButton:CreateTexture(nil, "OVERLAY")
mmBorder:SetSize(53, 53)
mmBorder:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
mmBorder:SetPoint("TOPLEFT")

local mmIcon = mmButton:CreateTexture(nil, "ARTWORK")
mmIcon:SetSize(20, 20)
mmIcon:SetPoint("CENTER", 0, 1)
mmIcon:SetTexture(FALLBACK_ICON)

mmButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local function PositionMinimapButton()
    local angle = math.rad(db.minimapAngle or 215)
    local radius = (Minimap:GetWidth() / 2) + 5
    mmButton:ClearAllPoints()
    mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function RighteousFuryAlert_UpdateMinimapButton()
    if not db then return end
    if db.hideMinimap then
        mmButton:Hide()
    else
        PositionMinimapButton()
        mmButton:Show()
    end
end

mmButton:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        db.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
        PositionMinimapButton()
    end)
end)
mmButton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

mmButton:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        SetTestMode(not testMode)
    else
        OpenOptions()
    end
end)

local function ShowTooltip(anchor)
    GameTooltip:SetOwner(anchor, "ANCHOR_LEFT")
    GameTooltip:AddLine("Righteous Fury Alert")
    GameTooltip:AddLine("Left-click: open options", 1, 1, 1)
    GameTooltip:AddLine("Right-click: show / move icon", 1, 1, 1)
    GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
    GameTooltip:Show()
end
mmButton:SetScript("OnEnter", ShowTooltip)
mmButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

------------------------------------------------------------
-- Addon compartment (global functions referenced by the .toc)
------------------------------------------------------------
function RFA_OnAddonCompartmentClick()
    OpenOptions()
end

function RFA_OnAddonCompartmentEnter(_, menuButtonFrame)
    ShowTooltip(menuButtonFrame or UIParent)
end

function RFA_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

------------------------------------------------------------
-- Events
------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")

events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        RighteousFuryAlertDB = RighteousFuryAlertDB or {}
        db = RighteousFuryAlertDB
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = v end
        end

        isPaladin = select(2, UnitClass("player")) == "PALADIN"
        mmIcon:SetTexture(GetRFTexture())
        alert.icon:SetTexture(GetRFTexture())
        PositionAlert()

        BuildOptions()
        if Settings and Settings.RegisterCanvasLayoutCategory then
            settingsCategory = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
            Settings.RegisterAddOnCategory(settingsCategory)
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(panel)
        end

        RighteousFuryAlert_UpdateMinimapButton()

        -- Paladin-only: only register gameplay events for paladins
        if isPaladin then
            self:RegisterUnitEvent("UNIT_AURA", "player")
            self:RegisterEvent("GROUP_ROSTER_UPDATE")
            self:RegisterEvent("PLAYER_ROLES_ASSIGNED")
            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:RegisterEvent("PLAYER_DEAD")
            self:RegisterEvent("PLAYER_ALIVE")
            self:RegisterEvent("PLAYER_UNGHOST")
            self:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
        self:UnregisterEvent("ADDON_LOADED")
        UpdateAlert()
    else
        UpdateAlert()
    end
end)

------------------------------------------------------------
-- Slash commands
------------------------------------------------------------
SLASH_RIGHTEOUSFURYALERT1 = "/rfa"
SlashCmdList["RIGHTEOUSFURYALERT"] = function(msg)
    msg = (msg or ""):lower()
    if msg == "move" or msg == "test" then
        SetTestMode(not testMode)
    else
        OpenOptions()
    end
end
