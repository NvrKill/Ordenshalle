-- Ordenshalle: the profile card shown next to the member and player lists.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

UI.PROFESSION_ICONS = {
    [171] = "Interface\\Icons\\Trade_Alchemy", [164] = "Interface\\Icons\\Trade_BlackSmithing",
    [333] = "Interface\\Icons\\Trade_Engraving", [202] = "Interface\\Icons\\Trade_Engineering",
    [182] = "Interface\\Icons\\Trade_Herbalism", [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [186] = "Interface\\Icons\\Trade_Mining", [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    [197] = "Interface\\Icons\\Trade_Tailoring", [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice", [356] = "Interface\\Icons\\Trade_Fishing",
}

function UI:ProfessionIcon(prof)
    return prof.icon or self.PROFESSION_ICONS[prof.id] or "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- A vertical stack of text lines inside a scroll frame.
---------------------------------------------------------------------------
local Stack = {}
Stack.__index = Stack

function UI.Stack(parent)
    local stack = setmetatable({ lines = {}, links = {}, used = 0, linksUsed = 0, y = 0 }, Stack)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    scroll:HookScript("OnSizeChanged", function(_, width) child:SetWidth(width) end)
    stack.scroll, stack.child = scroll, child
    return stack
end

function Stack:Clear()
    for i = 1, self.used do self.lines[i]:Hide() end
    for i = 1, self.linksUsed do self.links[i]:Hide() end
    self.used, self.linksUsed, self.y = 0, 0, 0
end

function Stack:Line(text, font, r, g, b, indent)
    self.used = self.used + 1
    local line = self.lines[self.used]
    if not line then
        line = self.child:CreateFontString(nil, "OVERLAY")
        line:SetJustifyH("LEFT")
        line:SetWordWrap(true)
        self.lines[self.used] = line
    end
    line:SetFontObject(font or "GameFontHighlightSmall")
    line:SetTextColor(r or 1, g or 1, b or 1)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.child, "TOPLEFT", indent or 0, -self.y)
    line:SetPoint("RIGHT", self.child, "RIGHT", -4, 0)
    line:SetText(text or "")
    line:Show()
    self.y = self.y + math.max(12, line:GetStringHeight()) + 3
    return line
end

function Stack:Gap(height)
    self.y = self.y + (height or 6)
end

function Stack:Section(title)
    self:Gap(4)
    self:Line(title, "GameFontNormal", 1, 0.82, 0)
end

-- Clickable line (e.g. a twink name that opens its card).
function Stack:Link(text, onClick, indent)
    self.linksUsed = self.linksUsed + 1
    local link = self.links[self.linksUsed]
    if not link then
        link = CreateFrame("Button", nil, self.child)
        link:SetHeight(14)
        link.text = link:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        link.text:SetPoint("LEFT")
        link:SetHighlightTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar", "ADD")
        self.links[self.linksUsed] = link
    end
    link.text:SetText(text)
    link:ClearAllPoints()
    link:SetPoint("TOPLEFT", self.child, "TOPLEFT", indent or 0, -self.y)
    link:SetPoint("RIGHT", self.child, "RIGHT", -4, 0)
    link:SetScript("OnClick", function() OH.SafeCall(onClick) end)
    link:Show()
    self.y = self.y + 15
    return link
end

function Stack:Finish()
    self.child:SetHeight(math.max(10, self.y))
end

---------------------------------------------------------------------------
-- Member card
---------------------------------------------------------------------------
function UI.MemberCard(parent, onSelect)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetBackdrop(BACKDROP_TOAST_12_12 or BACKDROP_DARK_DIALOG_32_32)
    card:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
    if UI.Tint then UI:Tint(card,"panel","backdrop") end
    card:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)

    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(36, 36)
    card.icon:SetPoint("TOPLEFT", 10, -10)
    card.name = UI.Label(card, "", "GameFontNormalLarge")
    card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, -1)
    card.name:SetPoint("RIGHT", card, "RIGHT", -10, 0)
    card.name:SetWordWrap(false)
    card.sub = UI.Label(card, "", "GameFontHighlightSmall")
    card.sub:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
    card.sub:SetPoint("RIGHT", card, "RIGHT", -10, 0)

    card.stack = UI.Stack(card)
    card.stack.scroll:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -54)
    card.stack.scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -28, 64)

    local function selected() return card.memberName end
    card.whisper = UI.Button(card, T("Flüstern"), 80, function()
        if selected() and ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(Util.ShortName(selected())) end
    end)
    card.whisper:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 8, 34)
    card.invite = UI.Button(card, T("Einladen"), 80, function()
        if selected() then C_PartyInfo.InviteUnit(Util.ShortName(selected())) end
    end)
    card.invite:SetPoint("LEFT", card.whisper, "RIGHT", 4, 0)
    card.edit = UI.Button(card, T("Mein Profil bearbeiten"), 90, function() OH.ProfileEditor:Open() end)
    card.edit:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 8, 34)

    card.officer = UI.Button(card, T("Offizier …"), 120, function(self)
        if selected() then UI.OfficerMenu(self, selected()) end
    end)
    card.officer:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 8, 8)
    card.onote = UI.Button(card, T("Offiziersnotiz"), 120, function()
        if selected() then UI.EditOfficerNote(selected()) end
    end)
    card.onote:SetPoint("LEFT", card.officer, "RIGHT", 4, 0)

    -- Two buttons per row, always inside the card whatever its width.
    card:HookScript("OnSizeChanged", function(self, width)
        local half = math.max(60, math.floor((width - 20) / 2))
        for _, button in ipairs({ self.whisper, self.invite, self.officer, self.onote }) do button:SetWidth(half) end
        self.edit:SetWidth(half * 2 + 4)
    end)

    card.onSelect = onSelect
    card.SetMember = UI.RenderMemberCard
    -- Text heights depend on the final width, so render again once laid out.
    card:HookScript("OnShow", function(self) UI.RenderMemberCard(self, self.memberName) end)
    card.stack.scroll:HookScript("OnSizeChanged", function()
        OH.Debounce("UI.card." .. tostring(card), 0.05, function() UI.RenderMemberCard(card, card.memberName) end)
    end)
    UI.RenderMemberCard(card, nil)
    return card
end

local function professionLines(stack, name)
    local profs, source = OH.Professions:Of(name)
    if #profs == 0 then return end
    stack:Section("Berufe")
    for _, prof in ipairs(profs) do
        local skill = prof.rank and (prof.rank .. (prof.max and ("/" .. prof.max) or "")) or "Skill unbekannt (ohne Addon)"
        stack:Line(Util.Texture(UI:ProfessionIcon(prof), 14) .. " " .. (prof.name or "?") .. "  " .. Util.Colored(skill, Util.GREY), nil, 1, 1, 1, 2)
    end
    local record = OH.guild.recipes[name]
    if record and record.p then
        local count = 0
        for _, recipes in pairs(record.p) do count = count + Util.Count(recipes) end
        stack:Line(count .. " Rezepte bekannt", nil, 0.62, 0.62, 0.62, 2)
    elseif source == "roster" then
        stack:Line("Rezepte: erst mit Addon sichtbar", nil, 0.62, 0.62, 0.62, 2)
    end
    local cds = OH.guild.records[name] and OH.guild.records[name].cd
    if type(cds) == "table" then
        for _, cd in pairs(cds) do
            local ready = (cd.r or 0) <= Util.Now()
            stack:Line((cd.n or "Abklingzeit") .. ": " .. (ready and Util.Colored("bereit", Util.GREEN) or ("ab " .. Util.DateTime(cd.r))), nil, 0.8, 0.8, 0.8, 2)
        end
    end
end

function UI.RenderMemberCard(card, name)
    card.memberName = name
    local stack = card.stack
    stack:Clear()
    local member = name and OH.Roster:Get(name)
    local isOfficer = OH.guild and OH.Permissions:Any()
    card.officer:SetShown(member ~= nil and isOfficer)
    card.onote:SetShown(member ~= nil and OH.Permissions:Me("notesWrite"))
    local mine = member ~= nil and (Util.IsMe(name) or OH.Players:MainOf(name) == OH.Players:MainOf(OH.playerName))
    card.whisper:SetShown(not mine)
    card.invite:SetShown(not mine)
    card.whisper:SetEnabled(member ~= nil and member.online)
    card.invite:SetEnabled(member ~= nil and member.online)
    card.edit:SetShown(mine)

    if not member then
        card.icon:SetTexture(UI:EmblemTexture())
        card.name:SetText(OH.Guild.name or "Ordenshalle")
        card.sub:SetText(T("Wähle links jemanden aus."))
        stack:Finish()
        return
    end

    if member.classFile then card.icon:SetAtlas("groupfinder-icon-class-" .. member.classFile:lower())
    else card.icon:SetTexture(UI:EmblemTexture()) end
    card.name:SetText(UI:NameText(name, true, true))
    local race = member.raceID and C_CreatureInfo.GetRaceInfo(member.raceID)
    local className = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
    card.sub:SetText(string.format("Level %d %s %s · %s", member.level or 0, race and race.raceName or "",
        className and className.className or "", member.rankName or ""))

    -- Status
    if member.online then
        local where = member.zone or ""
        local mapName = OH.Map:Where(name)
        if mapName and mapName ~= where then where = where .. " (" .. mapName .. ")" end
        local state = member.away and " <AFK>" or member.busy and " <DND>" or member.mobile and " (App)" or ""
        stack:Line(Util.Colored("● online", Util.GREEN) .. state .. "  " .. where)
    else
        stack:Line(Util.Colored("○ offline", Util.GREY) .. "  zuletzt " .. Util.Ago(member.lastSeen))
    end

    -- Player: main + twinks
    local group = OH.Players:GroupOf(name)
    if group and #group.chars > 1 then
        stack:Section("Spieler " .. Util.BaseName(group.main))
        for _, char in ipairs(group.chars) do
            local charMember = OH.Roster:Get(char)
            local label = UI:NameText(char, true) .. Util.Colored(string.format("  %d", charMember and charMember.level or 0), Util.GREY)
            if char == group.main then label = label .. Util.Colored("  Main", Util.GOLD) end
            if charMember and charMember.online then label = label .. Util.Colored("  online", Util.GREEN) end
            if char == name then label = "» " .. label end
            stack:Link(label, function() if card.onSelect then card.onSelect(char) end end, 2)
        end
    end
    local details=OH.Players:LinkDetails(name)
    local labels={officer="Offizier",addon="Eigene Angabe",account="Account-Zuordnung",note="Gildennotiz",self="Eigenständig / nicht zugeordnet",cycle="Konflikt: zyklische Zuordnung"}
    stack:Line("Zuordnung: "..(labels[details.source] or "Unbekannt"),nil,0.65,0.65,0.65)
    local decision=OH.Players:OfficerLink(name)
    if decision and decision.main==false then stack:Line("Automatik freigegeben von "..Util.ShortName(decision.by),nil,0.65,0.65,0.65,2) end
    if details.by then stack:Line("Von: "..Util.ShortName(details.by),nil,0.65,0.65,0.65,2) end
    if details.v then stack:Line("Stand: "..Util.Ago(details.v),nil,0.65,0.65,0.65,2) end
    local spec=OH.Specialization:Of(name)
    stack:Section("Skillung & Rolle")
    stack:Line(spec.label..(spec.manual and " (manuell)" or ""))
    stack:Line(T(OH.Specialization.ROLE_LABELS[spec.role])..(spec.override and " (Rollenangabe)" or ""))
    if spec.points then
        for i=1,3 do stack:Line(OH.Specialization:SpecLabel(spec.class,i)..": "..spec.points[i]) end
        stack:Line("Aktive Skillung: "..tostring(spec.active or "?"))
    end
    if spec.secondary then
        stack:Line("Andere Skillung: "..OH.Specialization:SpecLabel(spec.class,OH.Specialization:TreeIndex(spec.secondary)))
        stack:Line(table.concat(spec.secondary," / "))
    end
    if spec.itemLevel then stack:Line("Itemlevel (angelegt): "..spec.itemLevel) end
    stack:Line("Raidbereit: "..(spec.ready and "Ja (Selbstauskunft)" or "Nicht angegeben"))

    -- Profile
    local profile = OH.Profile:Get(name)
    if next(profile) then
        stack:Section("Profil")
        if profile.c then stack:Line("„" .. profile.c .. "“", "GameFontHighlight", 0.95, 0.88, 0.65) end
        if profile.st then stack:Line(profile.st, nil, 0.8, 0.8, 0.8) end
        if profile.r then
            for _, role in ipairs(OH.Profile.ROLES) do
                if role.key == profile.r then stack:Line(OH.Profile:RoleIcon(role.key, 14) .. " " .. role.label) end
            end
        end
        if profile.b then stack:Line(profile.b, nil, 0.9, 0.9, 0.9) end
        if profile.t then stack:Line(Util.Colored("Spielzeiten: ", Util.GOLD) .. profile.t) end
        if profile.o then stack:Line(Util.Colored("Biete: ", Util.GOLD) .. profile.o) end
        if profile.s then stack:Line(Util.Colored("Suche: ", Util.GOLD) .. profile.s) end
        if profile.d then stack:Line(Util.Colored("Discord: ", Util.GOLD) .. profile.d) end
        if profile.bd then stack:Line(Util.Colored("Geburtstag: ", Util.GOLD) .. profile.bd) end
    elseif not OH.guild.records[name] then
        stack:Gap(4)
        stack:Line("Keine Profildaten der Ordenshalle bekannt.", nil, 0.62, 0.62, 0.62)
    end

    professionLines(stack, name)

    -- Guild facts
    stack:Section("Gilde")
    local since = member.joined or member.firstSeen
    if since then stack:Line(Util.Colored("Dabei seit: ", Util.GOLD) .. Util.Date(since)) end
    if member.note and member.note ~= "" then stack:Line(Util.Colored("Notiz: ", Util.GOLD) .. member.note) end
    if OH.Permissions:Me("notesRead") and member.onote and member.onote ~= "" then stack:Line(Util.Colored("Offiziersnotiz: ", Util.GOLD) .. member.onote) end
    local longNote = OH.Permissions:Me("notesRead") and OH.guild.onotes[name]
    if longNote and longNote.x and longNote.x ~= "" then
        stack:Line(Util.Colored("Offiziere: ", "ff8000") .. longNote.x, nil, 1, 0.85, 0.7)
        stack:Line(string.format("(%s, %s)", Util.ShortName(longNote.by or "?"), Util.Ago(longNote.v)), nil, 0.5, 0.5, 0.5)
    end
    local record = OH.guild.records[name]
    if record and record.ver then stack:Line("Ordenshalle " .. record.ver, nil, 0.5, 0.5, 0.5) end
    stack:Finish()
end

---------------------------------------------------------------------------
-- Officer actions
---------------------------------------------------------------------------
function UI.OfficerMenu(owner, name)
    local member = OH.Roster:Get(name)
    if not member or not MenuUtil or not OH.Permissions:Any() then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(Util.ShortName(name))
        if OH.Permissions:Me("ranks") then
        local rankMenu = root:CreateButton(T("Rang setzen"))
        for order = 1, OH.Guild:NumRanks() do
            local label = OH.Guild:RankName(order) .. (order == member.rankOrder and " (aktuell)" or "")
            rankMenu:CreateButton(label, function() OH.Ranks:SetRank(name, order) end)
        end
        end
        if OH.Permissions:Me("links") then root:CreateButton(T("Main / Twink zuordnen …"), function() UI.OpenOfficerMainPicker(name) end) end
        root:CreateDivider()
        if OH.Permissions:Me("ranks") then root:CreateButton(T("|cffff5050Aus der Gilde entfernen|r"), function() OH.Ranks:Remove(name) end) end
    end)
end

StaticPopupDialogs["ORDENSHALLE_OFFICER_NOTE"] = {
    text = "Offiziersnotiz für %s (nur für Offiziere sichtbar):",
    button1 = SAVE or "Speichern",
    button2 = CANCEL or "Abbrechen",
    hasEditBox = true,
    editBoxWidth = 320,
    maxLetters = 2000,
    OnShow = function(dialog, data)
        local note = OH.guild and OH.Permissions:Me("notesRead") and OH.guild.onotes[data]
        local box = UI.PopupEditBox(dialog)
        if box then box:SetText(note and note.x or "") box:HighlightText() end
    end,
    OnAccept = function(dialog, data)
        local box = UI.PopupEditBox(dialog)
        if box then OH.Sync:SetOfficerNote(data, box:GetText() or "") end
    end,
    EditBoxOnEnterPressed = function(box, data)
        OH.Sync:SetOfficerNote(data, box:GetText() or "")
        StaticPopup_Hide("ORDENSHALLE_OFFICER_NOTE")
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function UI.PopupEditBox(dialog)
    if dialog.GetEditBox then return dialog:GetEditBox() end
    return dialog.EditBox or dialog.editBox
end

function UI.EditOfficerNote(name)
    if not OH.Permissions:Me("notesWrite") then return end
    StaticPopup_Show("ORDENSHALLE_OFFICER_NOTE", Util.ShortName(name), nil, name)
end
