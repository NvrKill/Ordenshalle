-- Ordenshalle: the guild emblem at the minimap edge. Left click opens the
-- hall, right click a quick menu, drag moves it around the minimap.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util
local Button = OH:NewModule("MinimapButton")

local button
local MAX_TOOLTIP_NAMES = 14

local function position()
    local angle = math.rad(OH.settings.minimap.angle or 200)
    local radius = Minimap:GetWidth() / 2 + 6
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    OH.settings.minimap.angle = math.deg(math.atan2(py - my, px - mx))
    position()
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if not OH.guild then
        GameTooltip:SetText("Ordenshalle", 1, 0.82, 0)
        GameTooltip:AddLine(T("Du bist in keiner Gilde."), 1, 1, 1)
        GameTooltip:Show()
        return
    end
    GameTooltip:SetText(OH.Guild.name or "Ordenshalle", 1, 0.82, 0)
    GameTooltip:AddLine(string.format("%d online · %d Spieler", OH.Roster:OnlineCount(), OH.Players:Count()), 1, 1, 1)

    local online = {}
    for _, group in ipairs(OH.Players:All()) do
        if group.online then online[#online + 1] = group end
    end
    table.sort(online, function(a, b) return a.main < b.main end)
    for i, group in ipairs(online) do
        if i > MAX_TOOLTIP_NAMES then
            GameTooltip:AddLine(string.format("… und %d weitere", #online - MAX_TOOLTIP_NAMES), 0.6, 0.6, 0.6)
            break
        end
        local char = OH.Roster:Get(group.onlineChar)
        local left = UI:NameText(group.main, true, true)
        if group.onlineChar ~= group.main then left = left .. Util.Colored(" (" .. Util.BaseName(group.onlineChar) .. ")", Util.GREY) end
        GameTooltip:AddDoubleLine(left, char and char.zone or "", 1, 1, 1, 0.7, 0.7, 0.7)
    end

    if OH.Guild:AmIOfficer() then
        local suggestions = #OH.Ranks:Suggestions()
        if suggestions > 0 then GameTooltip:AddLine(suggestions .. " Rang-Vorschläge warten", 1, 0.5, 0) end
    end
    if OH.Immersion then
        GameTooltip:AddLine(T("Aktive Gruppen")..": "..#OH.Immersion:Groups().."  ·  "..T("Bewerbungen")..": "..Util.Count(OH.DungeonBrowser.pending or {}),1,.82,0)
        GameTooltip:AddLine("Sync: "..Util.Count(OH.Sync.pending or {}).."  ·  "..T("Positionsfreigabe")..": "..T(OH.settings.map.share and "an" or "aus"),.7,.7,.7)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(T("Linksklick: Ordenshalle · Rechtsklick: Menü"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(T("Ziehen: verschieben"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function quickMenu(owner)
    if not MenuUtil then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Ordenshalle")
        root:CreateButton(T("Mitglieder"), function() UI:Toggle("members") end)
        root:CreateButton(T("Spieler & Twinks"), function() UI:Toggle("players") end)
        root:CreateButton(T("Berufe"), function() UI:Toggle("professions") end)
        root:CreateButton(T("Gildenbank"), function() UI:Toggle("bank") end)
        root:CreateButton(T("Chronik"), function() UI:Toggle("chronicle") end)
        root:CreateDivider()
        root:CreateButton(T("Dungeonbrowser …"), function() UI.OpenDungeonBrowser() end)
        root:CreateButton(T("Schnelle Gruppensuche …"), function() OH.GroupSearch:Open() end)
        root:CreateCheckbox(T("Position teilen"), function() return OH.settings.map.share end, function()
            OH.settings.map.share = not OH.settings.map.share
            OH.Map:SettingsChanged()
        end)
        root:CreateCheckbox(T("Gildies auf der Karte"), function() return OH.settings.map.world end, function()
            OH.settings.map.world = not OH.settings.map.world
            OH.settings.map.minimap = OH.settings.map.world
            OH.Map:SettingsChanged()
        end)
        if OH.Immersion then root:CreateButton(T("Interface & Overlay"),function() UI:Toggle("immersion") end) end
        root:CreateButton(T("Mein Profil …"), function() OH.ProfileEditor:Open() end)
    end)
end

local function create()
    button = CreateFrame("Button", "OrdenshalleMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(21, 21)
    button.icon:SetPoint("CENTER", 0, 0)
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then quickMenu(self) else UI:Toggle() end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", onDragUpdate)
        GameTooltip:Hide()
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", showTooltip)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 1, -1) end)
    button:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
end

function Button:Refresh()
    if not button then return end
    button.icon:SetTexture(UI:EmblemTexture())
end

function Button:SetShown(shown)
    if not button then return end
    button:SetShown(shown)
end

function Button:OnLogin()
    create()
    position()
    self:Refresh()
    button:SetShown(OH.settings.minimap.show)
    OH:Listen("CONFIG_UPDATED", function() Button:Refresh() end)
    OH:Listen("GUILD_READY", function() Button:Refresh() end)
end

-- Entry in Blizzard's addon compartment (the drawer at the minimap).
function Ordenshalle_OnAddonCompartmentClick(_, mouse)
    if mouse == "RightButton" and button then quickMenu(button) else UI:Toggle() end
end

function Ordenshalle_OnAddonCompartmentEnter(_, menuButton)
    showTooltip(menuButton)
end

function Ordenshalle_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
