-- Ordenshalle: the main window (portrait = guild emblem, tabs at the bottom
-- like the classic social frame).
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util
local Main = OH:NewModule("MainWindow")

UI.EMBLEMS = {
    { key = "ewiges-wappen", label = "Ewiges Wappen" },
    { key = "gekreuzte-klingen", label = "Gekreuzte Klingen" },
    { key = "metkrug", label = "Der Metkrug" },
    { key = "gezinkter-wuerfel", label = "Gezinkter W20" },
    { key = "ewige-sanduhr", label = "Die ewige Sanduhr" },
    { key = "pflaster-schild", label = "Das geflickte Schild" },
}
UI.DEFAULT_EMBLEM = "ewiges-wappen"

UI.tabs = {}

function UI:RegisterTab(def)
    self.tabs[#self.tabs + 1] = def
end

function UI:EmblemKey()
    local key = OH.guild and OH.Guild:Config().emblem
    for _, emblem in ipairs(self.EMBLEMS) do
        if emblem.key == key then return key end
    end
    return self.DEFAULT_EMBLEM
end

function UI:EmblemTexture()
    return OH.media .. "Emblems\\" .. self:EmblemKey() .. ".tga"
end

-- Name with class color; optional race icon and rank badge in front.
function UI:NameText(name, colored, withIcons)
    if not name then return "?" end
    local member = OH.Roster and OH.Roster:Get(name)
    local text = Util.ShortName(name)
    if colored ~= false and member and member.classFile then text = Util.ClassColored(text, member.classFile) end
    if withIcons and member then
        local race, sex = OH.Roster:RaceAndSex(name)
        text = OH.Chat:RankBadge(member.rankOrder) .. OH.Chat:RaceIcon(race, sex) .. text
    end
    return text
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local frame

local function setTitle(text)
    if frame.SetTitle then frame:SetTitle(text)
    elseif frame.TitleContainer and frame.TitleContainer.TitleText then frame.TitleContainer.TitleText:SetText(text) end
end

local function updateHeader()
    if not frame then return end
    local guildName = OH.Guild.name or T("Keine Gilde")
    setTitle(guildName .. " · Ordenshalle")
    if frame.SetPortraitTextureRaw then frame:SetPortraitTextureRaw(UI:EmblemTexture())
    elseif frame.SetPortraitToAsset then frame:SetPortraitToAsset(UI:EmblemTexture()) end

    if not OH.guild then
        frame.summary:SetText(T("Du bist in keiner Gilde."))
        frame.motd:SetText("")
        return
    end
    local roster = OH.Roster
    frame.summary:SetText(string.format(T("%s online von %d Charakteren · %d Spieler · %d mit Addon"),
        Util.Colored(roster:OnlineCount(), Util.GREEN), roster:Count(), OH.Players:Count(), UI:AddonUserCount()))
    local motd = C_GuildInfo and C_GuildInfo.GetMOTD and C_GuildInfo.GetMOTD() or ""
    if not Util.Accessible(motd) or type(motd) ~= "string" then motd = "" end
    frame.motd:SetText(motd ~= "" and ("„" .. motd .. "“") or "")
end

function UI:AddonUserCount()
    local count = 0
    for _, member in ipairs(OH.Roster:All()) do
        if OH.guild.records[member.name] or OH.Sync.peers[member.name] or member.name==OH.playerName then count = count + 1 end
    end
    return count
end

local function selectTab(index)
    frame.selectedTabIndex = index
    PanelTemplates_SetTab(frame, index)
    for i, def in ipairs(UI.tabs) do
        if def.panel then def.panel:SetShown(i == index) end
    end
    local def = UI.tabs[index]
    if def and def.panel and def.refresh then OH.SafeCall(def.refresh, def.panel) end
end

function UI:SelectTabByName(name)
    if not frame then return end
    for i, def in ipairs(self.tabs) do
        if def.name == name then selectTab(i) return end
    end
end

local function updateTabVisibility()
    local previous
    for i, def in ipairs(UI.tabs) do
        local visible = not def.visible or def.visible()
        PanelTemplates_SetTabShown(frame, i, visible)
        if not visible and frame.selectedTabIndex == i then selectTab(1) end
        if visible then
            if def.tabLabel then
                local label=def.tabLabel()
                if def.currentLabel~=label then
                    def.currentLabel=label; def.tab:SetText(label)
                    if PanelTemplates_TabResize then PanelTemplates_TabResize(def.tab, 0) end
                end
            end
            def.tab:ClearAllPoints()
            if previous then
                def.tab:SetPoint("TOPLEFT", previous, "TOPRIGHT", 3, 0)
            else
                def.tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
            end
            previous = def.tab
        end
    end
end

local function createFrame()
    frame = CreateFrame("Frame", "OrdenshalleFrame", UIParent, "ButtonFrameTemplate")
    frame:SetSize(1000, 575)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relativePoint, x, y = self:GetPoint()
        OH.charDB.window = { point, relativePoint, x, y }
    end)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(frame) end
    tinsert(UISpecialFrames, "OrdenshalleFrame")

    local saved = OH.charDB.window
    if saved then
        frame:ClearAllPoints()
        frame:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    end

    frame.summary = UI.Label(frame, "", "GameFontNormalSmall")
    frame.summary:SetPoint("TOPLEFT", frame, "TOPLEFT", 64, -32)
    frame.summary:SetPoint("RIGHT", frame, "RIGHT", -165, 0)
    frame.summary:SetWordWrap(false)
    local dungeonButton = UI.Button(frame, T("Dungeonbrowser"), 130, function() UI.OpenDungeonBrowser() end)
    dungeonButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -27)
    frame.motd = UI.Label(frame, "", "GameFontHighlightSmall")
    frame.motd:SetPoint("TOPLEFT", frame.summary, "BOTTOMLEFT", 0, -4)
    frame.motd:SetPoint("RIGHT", frame, "RIGHT", -12, 0)
    frame.motd:SetWordWrap(false)
    frame.motd:SetTextColor(0.85, 0.8, 0.6)

    local content = CreateFrame("Frame", nil, frame.Inset or frame)
    content:SetPoint("TOPLEFT", frame.Inset or frame, "TOPLEFT", 6, -6)
    content:SetPoint("BOTTOMRIGHT", frame.Inset or frame, "BOTTOMRIGHT", -6, 6)
    frame.content = content

    for i, def in ipairs(UI.tabs) do
        local tab = CreateFrame("Button", "OrdenshalleFrameTab" .. i, frame, "PanelTabButtonTemplate")
        tab:SetID(i)
        tab:SetText(T(def.label))
        if i == 1 then
            tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 2)
        end
        tab:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
            selectTab(i)
        end)
        if PanelTemplates_TabResize then PanelTemplates_TabResize(tab, 0) end
        local panel = CreateFrame("Frame", nil, content)
        panel:SetAllPoints()
        panel:Hide()
        def.panel = panel
        def.tab = tab
        OH.SafeCall(def.build, panel)
    end
    PanelTemplates_SetNumTabs(frame, #UI.tabs)

    frame:HookScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPEN or 850)
        if OH.guild then OH.Roster:Request() end
        updateHeader()
        updateTabVisibility()
        selectTab(frame.selectedTabIndex or 1)
    end)
    frame:HookScript("OnHide", function() PlaySound(SOUNDKIT.IG_MAINMENU_CLOSE or 851) end)
    frame:Hide()
end

function UI:Toggle(tabName)
    if not frame then createFrame() end
    if frame:IsShown() and not tabName then
        frame:Hide()
        return
    end
    frame:Show()
    if tabName then self:SelectTabByName(tabName) end
end

function UI:IsShown()
    return frame ~= nil and frame:IsShown()
end

-- Refreshes the visible tab (debounced; data changes arrive in bursts).
function UI:Refresh()
    if not frame or not frame:IsShown() then return end
    OH.Debounce("UI.refresh", 0.25, function()
        if not frame:IsShown() then return end
        updateHeader()
        updateTabVisibility()
        local def = UI.tabs[frame.selectedTabIndex or 1]
        if def and def.panel and def.refresh then OH.SafeCall(def.refresh, def.panel) end
    end)
end

function Main:OnInit()
    for _, message in ipairs({ "ROSTER_UPDATED", "PLAYERS_UPDATED", "RECORD_UPDATED", "RECIPES_UPDATED",
        "EVENTS_ADDED", "BANK_UPDATED", "CONFIG_UPDATED", "LINKS_UPDATED", "ONOTES_UPDATED", "RANKS_UPDATED", "CHATLOG_UPDATED", "SYNC_STATUS", "AUDIT_UPDATED", "DUNGEON_UPDATED" }) do
        OH:Listen(message, function() UI:Refresh() end)
    end
    OH:Listen("GUILD_READY", function() UI:Refresh() end)
    OH:Listen("GUILD_LEFT", function() UI:Refresh() end)
end

---------------------------------------------------------------------------
-- /oh diagnose: raw client values for bug reports
---------------------------------------------------------------------------
local function diagnose()
    local function line(text) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Ordenshalle|r " .. text) end
    local function yes(value) return value and "|cff40ff40ja|r" or "|cffff4040nein|r" end
    line(string.format("Diagnose %s, Gilde: %s, Roster geladen: %s", tostring(OH.version),
        tostring(OH.guildKey or "keine"), yes(OH.Roster:IsLoaded())))

    local _, raceFile, raceID = UnitRace("player")
    local sex = UnitSex("player")
    local me = OH.Roster:Get(OH.playerName)
    line(string.format("Rasse %s (ID %s), Geschlecht %s, laut Gildenliste %s / %s", tostring(raceFile), tostring(raceID),
        tostring(sex), tostring(me and me.raceID), tostring(me and me.raceFile)))
    if raceFile then
        for _, atlas in ipairs(OH.Chat:RaceAtlasCandidates(raceFile, sex)) do
            line("  " .. atlas .. ": " .. yes(OH.Chat.HasAtlas(atlas)))
        end
    end
    line("  Vergleich raceicon-human-male: " .. yes(OH.Chat.HasAtlas("raceicon-human-male")))
    local probe = OH.guild and OH.Chat.DecorateName("CHAT_MSG_GUILD", Util.BaseName(OH.playerName), OH.playerName)
    line("Chat-Probe: " .. tostring(probe or "(leer, nicht in der Gildenliste)") .. ", Rassen-Icons an: " .. yes(OH.settings.chat.raceIcons))
    if probe then line("  roh: " .. probe:gsub("|", "||")) end
    for _, entry in ipairs(OH.db.trace or {}) do
        line(string.format("Gildenchat %s von %s: %s", Util.DateTime(entry.t), entry.s, entry.r))
        line("  roh: " .. entry.r:gsub("|", "||"))
    end
    if not OH.db.trace then line("Noch keine Gildenchat-Zeile gesehen: Blizzards Namensfilter hat das Addon nie aufgerufen.") end

    -- Which icon combinations survive inside a real player link?
    local race = raceFile and OH.Chat:RaceIcon(raceFile, sex) or ""
    local crownT = Util.Texture("Interface\\GroupFrame\\UI-Group-LeaderIcon", 12)
    local crownA = Util.Atlas("groupfinder-icon-leader", 12)
    local variants = { { "A", crownT .. race }, { "B", crownT .. " " .. race }, { "C", race .. crownT }, { "D", crownA .. race } }
    for _, variant in ipairs(variants) do
        local text = "[" .. variant[2] .. Util.BaseName(OH.playerName) .. "]"
        line("Test " .. variant[1] .. ": " .. (GetPlayerLink and GetPlayerLink(Util.ShortName(OH.playerName), text) or text))
    end

    local indices = { GetProfessions() }
    for i = 1, 7 do
        if indices[i] then
            local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(indices[i])
            local info = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID and skillLine
                and C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLine)
            line(string.format("Beruf %s (Linie %s): alt %s/%s, neu %s/%s", tostring(name), tostring(skillLine),
                tostring(rank), tostring(maxRank), tostring(info and info.skillLevel), tostring(info and info.maxSkillLevel)))
        end
    end
    for _, prof in ipairs(me and me.profs or {}) do
        line(string.format("Gildenliste: %s (ID %s) %s", tostring(prof.name), tostring(prof.id), tostring(prof.rank)))
    end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_ORDENSHALLE1 = "/oh"
SLASH_ORDENSHALLE2 = "/ordenshalle"
SLASH_ORDENSHALLE3 = "/gh"
SLASH_ORDENSHALLE4 = "/gildenhalle"
SlashCmdList.ORDENSHALLE = function(raw)
    raw = Util.Trim(raw)
    local message = Util.Lower(raw)
    if message == "profil" or message == "profile" then OH.ProfileEditor:Open()
    elseif message == "assistent" or message == "wizard" then OH.Wizard:Open(true)
    elseif message == "settings" or message == "optionen" then UI:Toggle("options")
    elseif message == "language" or message == "sprache" then UI:Toggle("options")
    elseif message:match("^language%s+") or message:match("^sprache%s+") then
        local requested = raw:match("^%S+%s+(%S+)$")
        local chosen
        for _, entry in ipairs(OH.LanguageChoices or {}) do
            if requested and entry[1]:lower() == requested:lower() then chosen = entry[1] break end
        end
        if chosen and OH.SetLanguage(chosen) then Util.Print(T("Sprache gespeichert. /reload zum Anwenden."))
        else Util.Print("Unknown language. Use /oh language to select one.") end
    elseif message == "sync" then OH.Sync:Hello() Util.Print(T("Abgleich mit der Gilde gestartet."))
    elseif message == "syncui" then UI:Toggle("sync")
    elseif message == "sicherheit" or message == "security" then UI.OpenSecurityWindow()
    elseif message == "status" then
        local stats = OH.Comm.stats
        Util.Print(string.format("Version %s · %d Datensätze · gesendet %d, empfangen %d, gedrosselt %d · Partner: %s",
            OH.version, OH.Sync:RecordCount(), stats.sent, stats.received, stats.throttled, OH.Sync.partner or "keiner"))
    elseif message == "karte" or message == "map" then
        OH.settings.map.share = not OH.settings.map.share
        OH.Map:SettingsChanged()
        Util.Print(T("Position teilen: ") .. T(OH.settings.map.share and "an" or "aus"))
    elseif message == "dungeon" or message == "dungeons" or message == "browser" then
        UI.OpenDungeonBrowser()
    elseif message:match("^gruppe") then
        local text = raw:match("^%S+%s+(.+)$")
        if text then OH.GroupSearch:Send(text) else UI.OpenDungeonBrowser() end
    elseif message == "diagnose" then
        diagnose()
    elseif message == "hilfe" or message == "help" then
        Util.Print(T("/oh – Fenster · /oh profil · /oh gruppe · /oh dungeon · /oh gruppe <wofür> · /oh karte (Position teilen an/aus) · /oh sync · /oh syncui · /oh sicherheit · /oh status · /oh assistent · /oh diagnose"))
    else
        UI:Toggle()
    end
end
