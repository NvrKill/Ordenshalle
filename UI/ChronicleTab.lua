-- Ordenshalle: "Chronik" tab – the guild's history plus the level race.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

StaticPopupDialogs["ORDENSHALLE_CHRONICLE_NOTE"] = {
    text = "Neuer Eintrag in der Gildenchronik:",
    button1 = SAVE or "Speichern",
    button2 = CANCEL or "Abbrechen",
    hasEditBox = true,
    editBoxWidth = 340,
    maxLetters = 200,
    OnAccept = function(dialog)
        local box = UI.PopupEditBox(dialog)
        local text = box and Util.Trim(box:GetText())
        if text and text ~= "" then
            OH.Chronicle:Add("note", OH.playerName, Util.Clip(text, 200), true, "note:" .. OH.playerName .. ":" .. Util.Now())
        end
    end,
    EditBoxOnEnterPressed = function(box)
        local text = Util.Trim(box:GetText())
        if text ~= "" then
            OH.Chronicle:Add("note", OH.playerName, Util.Clip(text, 200), true, "note:" .. OH.playerName .. ":" .. Util.Now())
        end
        StaticPopup_Hide("ORDENSHALLE_CHRONICLE_NOTE")
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function upcomingBirthdays()
    local today = date("*t")
    local list = {}
    for _, group in ipairs(OH.Players:All()) do
        local profile = OH.Profile:Get(group.main)
        local day, month = (profile.bd or ""):match("^(%d%d?)%.(%d%d?)")
        day, month = tonumber(day), tonumber(month)
        if day and month then
            local when = time({ year = today.year, month = month, day = day, hour = 12 })
            local diff = math.floor((when - time({ year = today.year, month = today.month, day = today.day, hour = 12 })) / 86400)
            if diff < 0 then diff = diff + 365 end
            if diff <= 14 then list[#list + 1] = { name = group.main, days = diff, label = string.format("%02d.%02d.", day, month) } end
        end
    end
    table.sort(list, function(a, b) return a.days < b.days end)
    return list
end

UI:RegisterTab({
    name = "chronicle",
    label = "Chronik",
    build = function(panel)
        local title = UI.Label(panel, T("Gildenchronik"), "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -4)
        local write = UI.Button(panel, T("Eintrag schreiben"), 130, function()
            StaticPopup_Show("ORDENSHALLE_CHRONICLE_NOTE")
        end)
        write:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -262, -2)
        panel.write = write

        local events = UI.List(panel, {
            rowHeight = 20,
            columns = {
                { key = "date", title = T("Datum"), width = 82, sort = false },
                { key = "text", title = T("Ereignis"), width = 436, sort = false },
            },
            render = function(row, event)
                row.cells.date:SetText(Util.Colored(Util.Date(event.t), Util.GREY))
                row.cells.text:SetText(Util.Texture(OH.Chronicle:Icon(event), 16) .. " " .. OH.Chronicle:Text(event))
            end,
            onEnter = function(event, row)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:SetText(OH.Chronicle:Text(event), 1, 1, 1, 1, true)
                GameTooltip:AddLine(Util.DateTime(event.t) .. (event.by and (" · notiert von " .. Util.ShortName(event.by)) or ""), 0.6, 0.6, 0.6)
                GameTooltip:Show()
            end,
        })
        events:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -28)
        events:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -256, 0)

        local raceTitle = UI.Label(panel, T("Level-Rennen"), "GameFontNormalLarge")
        raceTitle:SetPoint("TOPLEFT", panel, "TOPRIGHT", -246, -4)
        local race = UI.List(panel, {
            columns = {
                { key = "pos", title = "#", width = 26, align = "CENTER", sort = false },
                { key = "name", title = T("Spieler"), width = 130, sort = false },
                { key = "level", title = T("Level"), width = 66, sort = false },
            },
            render = function(row, entry)
                local medal = ({ "ffd700", "c0c0c0", "cd7f32" })[entry.pos]
                row.cells.pos:SetText(medal and Util.Colored(entry.pos, medal) or entry.pos)
                row.cells.name:SetText(UI:NameText(entry.name, true))
                local xp = entry.xp and Util.Colored(string.format(" %d%%", entry.xp), Util.GREY) or ""
                row.cells.level:SetText(entry.level .. xp)
            end,
            onClick = function(entry) UI:ShowMember(entry.name) end,
        })
        race:SetPoint("TOPLEFT", panel, "TOPRIGHT", -250, -28)
        race:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 96)

        panel.birthdays = UI.Label(panel, "", "GameFontHighlightSmall")
        panel.birthdays:SetPoint("TOPLEFT", race.frame, "BOTTOMLEFT", 4, -8)
        panel.birthdays:SetPoint("RIGHT", panel, "RIGHT", -6, 0)
        panel.birthdays:SetJustifyV("TOP")
        panel.birthdays:SetHeight(84)

        panel.refresh = function()
            if not OH.guild then return end
            local list = {}
            for i = #OH.guild.events, 1, -1 do list[#list + 1] = OH.guild.events[i] end
            events:SetItems(list)

            -- Best character per player; addon users add their XP percentage.
            local entries = {}
            for _, group in ipairs(OH.Players:All()) do
                local best, bestLevel, bestXP = group.main, 0, nil
                for _, char in ipairs(group.chars) do
                    local member = OH.Roster:Get(char)
                    local record = OH.guild.records[char]
                    local level = member and member.level or 0
                    local xp = record and record.lvl == level and record.xp or nil
                    if level > bestLevel or (level == bestLevel and (xp or 0) > (bestXP or 0)) then
                        best, bestLevel, bestXP = char, level, xp
                    end
                end
                entries[#entries + 1] = { name = best, level = bestLevel, xp = bestXP }
            end
            table.sort(entries, function(a, b)
                if a.level ~= b.level then return a.level > b.level end
                return (a.xp or 0) > (b.xp or 0)
            end)
            for i, entry in ipairs(entries) do entry.pos = i end
            race:SetItems(entries)

            local lines = { Util.Colored("Geburtstage (14 Tage)", Util.GOLD) }
            for _, birthday in ipairs(upcomingBirthdays()) do
                local when = birthday.days == 0 and Util.Colored("heute!", Util.GREEN) or ("in " .. birthday.days .. " Tagen")
                lines[#lines + 1] = UI:NameText(birthday.name, true) .. "  " .. birthday.label .. "  " .. when
            end
            if #lines == 1 then lines[#lines + 1] = Util.Colored("keine eingetragen", Util.GREY) end
            panel.birthdays:SetText(table.concat(lines, "\n"))
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
