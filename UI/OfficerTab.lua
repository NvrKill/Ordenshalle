-- Ordenshalle: "Offiziere" tab – rank rules (guild master), suggestion queue,
-- who runs which addon version, and the guild chat log.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

local function rankChoices(withNone)
    local choices = {}
    if withNone then choices[1] = { label = "—", value = 0 } end
    for order = 1, OH.Guild:NumRanks() do
        choices[#choices + 1] = { label = order .. ". " .. OH.Guild:RankName(order), value = order }
    end
    return choices
end

local function rankLabel(order)
    if not order or order == 0 then return "—" end
    return OH.Guild:RankName(order)
end

-- A button that shows the chosen rank and opens a menu to pick another.
local function rankPicker(parent, get, set)
    local button = UI.Button(parent, "", 120, function(self)
        UI.ChoiceMenu(self, T("Rang"), rankChoices(true), get, function(value) set(value) end)
    end)
    button.Refresh = function(self) self:SetText(rankLabel(get())) end
    return button
end

local function numberBox(parent, get, set)
    local box = UI.Edit(parent, 36, 4)
    box:SetNumeric(true)
    box:SetJustifyH("CENTER")
    box:SetScript("OnEditFocusLost", function(self) set(tonumber(self:GetText()) or 0) end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box.Refresh = function(self) if not self:HasFocus() then self:SetText(tostring(get() or 0)) end end
    return box
end

UI:RegisterTab({
    name = "officers",
    label = "Offiziere",
    visible = function() return OH.guild ~= nil and OH.Permissions:Any() end,
    build = function(panel)
        local mode = "queue"
        local controls = {}

        -- Rules (guild master edits, officers read)
        local rulesTitle = UI.Section(panel, T("Rang-Regeln"))
        rulesTitle:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -4)
        panel.rulesHint = UI.Label(panel, "", "GameFontDisableSmall")
        panel.rulesHint:SetPoint("LEFT", rulesTitle, "RIGHT", 10, 0)

        local function rule(key) return OH.Ranks:Rules()[key] end
        local function setRule(key, field, value)
            local rules = OH.Ranks:Rules()
            rules[key][field] = value
            if not OH.Ranks:SaveConfig({ rules = rules }) then Util.Print("Nur der Gildenmeister kann Regeln ändern.") end
            panel.refresh()
        end

        local y = -26
        local function rowLabel(text, x)
            local label = UI.Label(panel, text, "GameFontHighlightSmall")
            label:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y - 5)
            return label
        end

        -- Probation
        local probationOn = UI.Check(panel, T("Probezeit:"), function() return rule("probation").on end,
            function(value) setRule("probation", "on", value) end)
        probationOn:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, y)
        rowLabel("von", 110)
        local probationFrom = rankPicker(panel, function() return rule("probation").from end, function(v) setRule("probation", "from", v) end)
        probationFrom:SetPoint("TOPLEFT", panel, "TOPLEFT", 132, y)
        rowLabel("nach", 258)
        local probationTo = rankPicker(panel, function() return rule("probation").to end, function(v) setRule("probation", "to", v) end)
        probationTo:SetPoint("TOPLEFT", panel, "TOPLEFT", 290, y)
        rowLabel("nach", 416)
        local probationDays = numberBox(panel, function() return rule("probation").days end, function(v) setRule("probation", "days", v) end)
        probationDays:SetPoint("TOPLEFT", panel, "TOPLEFT", 452, y)
        rowLabel("Tagen", 494)
        y = y - 26

        -- Twinks
        local twinksOn = UI.Check(panel, T("Twinks:"), function() return rule("twinks").on end,
            function(value) setRule("twinks", "on", value) end)
        twinksOn:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, y)
        rowLabel("bekommen Rang", 110)
        local twinksRank = rankPicker(panel, function() return rule("twinks").rank end, function(v) setRule("twinks", "rank", v) end)
        twinksRank:SetPoint("TOPLEFT", panel, "TOPLEFT", 196, y)
        y = y - 26

        -- Inactive
        local inactiveOn = UI.Check(panel, T("Inaktiv:"), function() return rule("inactive").on end,
            function(value) setRule("inactive", "on", value) end)
        inactiveOn:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, y)
        rowLabel("nach", 110)
        local inactiveDays = numberBox(panel, function() return rule("inactive").days end, function(v) setRule("inactive", "days", v) end)
        inactiveDays:SetPoint("TOPLEFT", panel, "TOPLEFT", 142, y)
        rowLabel("Tagen auf", 184)
        local inactiveTo = rankPicker(panel, function() return rule("inactive").to end, function(v) setRule("inactive", "to", v) end)
        inactiveTo:SetPoint("TOPLEFT", panel, "TOPLEFT", 240, y)
        rowLabel("entfernen nach", 368)
        local kickDays = numberBox(panel, function() return rule("inactive").kickDays end, function(v) setRule("inactive", "kickDays", v) end)
        kickDays:SetPoint("TOPLEFT", panel, "TOPLEFT", 452, y)
        rowLabel("Tagen (0 = nie)", 494)
        y = y - 26

        rowLabel("Offiziere sind die Ränge 1 bis", 12)
        local officerRanks = UI.Button(panel, "", 60, function(self)
            local choices = {}
            for order = 1, OH.Guild:NumRanks() do choices[#choices + 1] = { label = order .. " (" .. OH.Guild:RankName(order) .. ")", value = order } end
            UI.ChoiceMenu(self, "Offiziersränge", choices, function() return OH.Guild:OfficerRankLimit() end, function(value)
                if not OH.Ranks:SaveConfig({ officerRanks = value }) then Util.Print("Nur der Gildenmeister kann das ändern.") end
                panel.refresh()
            end)
        end)
        officerRanks:SetPoint("TOPLEFT", panel, "TOPLEFT", 190, y)
        officerRanks.Refresh = function(self) self:SetText(tostring(OH.Guild:OfficerRankLimit())) end
        y = y - 30

        controls = { probationOn, probationFrom, probationTo, probationDays, twinksOn, twinksRank,
            inactiveOn, inactiveDays, inactiveTo, kickDays, officerRanks }

        -- Queue / addon status switch
        local queueButton = UI.Button(panel, T("Vorschläge"), 110, function() mode = "queue" panel.refresh() end)
        queueButton:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, y)
        local addonButton = UI.Button(panel, T("Addon-Status"), 110, function() mode = "addon" panel.refresh() end)
        addonButton:SetPoint("LEFT", queueButton, "RIGHT", 4, 0)
        local logButton = UI.Button(panel, T("Gildenchat-Log"), 120, function() mode = "log" panel.refresh() end)
        logButton:SetPoint("LEFT", addonButton, "RIGHT", 4, 0)
        local logFilter = ""
        local logSearch = UI.Search(panel, 150, function(text)
            logFilter = Util.SearchKey(Util.Trim(text))
            panel.refresh()
        end)
        logSearch:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -8, y)
        panel.listHint = UI.Label(panel, "", "GameFontDisableSmall")
        panel.listHint:SetPoint("LEFT", logButton, "RIGHT", 10, 0)
        panel.listHint:SetPoint("RIGHT", panel, "RIGHT", -168, 0)
        y = y - 26

        local queue = UI.List(panel, {
            columns = {
                { key = "name", title = T("Name"), width = 170, sort = false },
                { key = "action", title = T("Vorschlag"), width = 200, sort = false },
                { key = "reason", title = T("Grund"), width = 360, sort = false },
            },
            render = function(row, suggestion)
                row.cells.name:SetText(UI:NameText(suggestion.name, true, true))
                if suggestion.kind == "kick" then
                    row.cells.action:SetText(Util.Colored("aus der Gilde entfernen", Util.RED))
                else
                    row.cells.action:SetText(rankLabel(suggestion.from) .. " → " .. Util.Colored(rankLabel(suggestion.to), Util.GOLD))
                end
                row.cells.reason:SetText(Util.Colored(suggestion.reason, Util.GREY))
            end,
            onClick = function(suggestion, mouse, row)
                MenuUtil.CreateContextMenu(row, function(_, root)
                    root:CreateTitle(Util.ShortName(suggestion.name))
                    root:CreateButton(T("Ausführen"), function() OH.Ranks:Apply(suggestion) end)
                    root:CreateButton(T("14 Tage ignorieren"), function() OH.Ranks:Dismiss(suggestion) end)
                    root:CreateButton(T("Profil zeigen"), function() UI:ShowMember(suggestion.name) end)
                end)
            end,
        })
        local addons = UI.List(panel, {
            sortKey = "state",
            columns = {
                { key = "name", title = T("Name"), width = 170, sort = function(a, b) return a.name < b.name end },
                { key = "state", title = "Ordenshalle", width = 150, sort = function(a, b) return a.order < b.order end },
                { key = "seen", title = T("Zuletzt online"), width = 200, sort = false },
            },
            render = function(row, entry)
                row.cells.name:SetText(UI:NameText(entry.name, true, true))
                row.cells.state:SetText(entry.label)
                row.cells.seen:SetText(entry.online and Util.Colored("online", Util.GREEN) or Util.Colored(Util.Ago(entry.lastSeen), Util.GREY))
            end,
            onClick = function(entry) UI:ShowMember(entry.name) end,
        })
        local chatLog = UI.List(panel, {
            sortKey = "time",
            sortAsc = false,
            columns = {
                { key = "time", title = T("Zeit"), width = 96, sort = function(a, b) return a.t < b.t end },
                { key = "name", title = T("Name"), width = 140, sort = function(a, b) return a.n < b.n end },
                { key = "text", title = T("Nachricht"), width = 500, sort = false },
            },
            render = function(row, line)
                -- Grey time: we were offline, another member passed the line on.
                row.cells.time:SetText(Util.Colored(Util.DateTime(line.t), line.v and "7f7f7f" or "d0d0d0"))
                row.cells.name:SetText(UI:NameText(line.n, true, false))
                row.cells.text:SetText(line.m)
            end,
            onEnter = function(line, row)
                GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
                GameTooltip:SetText(Util.ShortName(line.n) .. ", " .. Util.DateTime(line.t), 1, 0.82, 0)
                GameTooltip:AddLine(line.m, 1, 1, 1, true)
                GameTooltip:AddLine(line.v and ("Übernommen von " .. Util.ShortName(line.v) .. ", du warst offline.") or "Selbst gehört.", 0.6, 0.6, 0.6, true)
                GameTooltip:Show()
            end,
            onClick = function(line) if OH.Roster:Get(line.n) then UI:ShowMember(line.n) end end,
        })

        for _, list in ipairs({ queue, addons, chatLog }) do
            list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, y)
            list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
        end

        panel.setMode = function(newMode) mode = newMode panel.refresh() end
        panel.refresh = function()
            if not OH.guild then return end
            local isMaster = OH.Guild:AmIGuildMaster()
            for _, control in ipairs(controls) do
                if control.Refresh then control:Refresh() end
                control:SetEnabled(isMaster)
            end
            panel.rulesHint:SetText(isMaster and "Änderungen gelten für alle Offiziere." or "Nur der Gildenmeister ändert Regeln.")

            queue.frame:SetShown(mode == "queue")
            addons.frame:SetShown(mode == "addon")
            chatLog.frame:SetShown(mode == "log")
            logSearch:SetShown(mode == "log")
            if mode == "log" then
                local lines, all = {}, OH.Chat:Log()
                for _, line in ipairs(all) do
                    if logFilter == "" or Util.Contains(line.n, logFilter) or Util.Contains(line.m, logFilter) then
                        lines[#lines + 1] = line
                    end
                end
                chatLog:SetItems(lines)
                panel.listHint:SetText(#all == 0 and "Noch kein Gildenchat aufgezeichnet."
                    or string.format("%d Zeilen seit %s · graue Zeit = von anderen übernommen", #all, Util.DateTime(all[1].t)))
            elseif mode == "queue" then
                local suggestions = OH.Permissions:Me("ranks") and OH.Ranks:Suggestions() or {}
                queue:SetItems(suggestions)
                panel.listHint:SetText(#suggestions == 0 and "Nichts zu tun. Regeln oben einschalten, um Vorschläge zu bekommen."
                    or (#suggestions .. " Vorschläge · Klick: ausführen oder ignorieren · nichts passiert automatisch"))
            else
                local entries = {}
                for _, member in ipairs(OH.Roster:All()) do
                    local record = OH.guild.records[member.name]
                    local peer = OH.Sync.peers[member.name]
                    local version = (peer and peer.ver) or (record and record.ver)
                    local label, order
                    if version then
                        local outdated = version ~= OH.version
                        label = outdated and Util.Colored(version .. " (andere)", "ffd100") or Util.Colored(version, Util.GREEN)
                        order = outdated and 1 or 2
                    else
                        label, order = Util.Colored("unbekannt", Util.GREY), 0
                    end
                    entries[#entries + 1] = { name = member.name, label = label, order = order, online = member.online, lastSeen = member.lastSeen }
                end
                addons:SetItems(entries)
                local have = UI:AddonUserCount()
                panel.listHint:SetText(string.format("%d von %d Charakteren haben die Ordenshalle", have, OH.Roster:Count()))
            end
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
