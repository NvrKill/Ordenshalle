-- Ordenshalle: "Spieler" tab – one row per human, twinks folded underneath.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

UI:RegisterTab({
    name = "players",
    label = "Spieler & Twinks",
    build = function(panel)
        local filter = ""
        local expanded = {}

        local search = UI.Search(panel, 170, function(text)
            filter = Util.SearchKey(Util.Trim(text))
            panel.refresh()
        end)
        search:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -2)

        local expandAll = UI.Button(panel, T("Alle aufklappen"), 110, function()
            for _, group in ipairs(OH.Players:All()) do expanded[group.main] = true end
            panel.refresh()
        end)
        expandAll:SetPoint("LEFT", search, "RIGHT", 10, 0)
        local collapseAll = UI.Button(panel, T("Alle zuklappen"), 110, function()
            wipe(expanded)
            panel.refresh()
        end)
        collapseAll:SetPoint("LEFT", expandAll, "RIGHT", 4, 0)

        panel.count = UI.Label(panel, "", "GameFontNormalSmall", "RIGHT")
        panel.count:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -244, -6)

        local card
        local list = UI.List(panel, {
            adaptive = { name=3, online=2, comment=3 },
            identity = function(item) return item.name end,
            columns = {
                { key = "name", title = T("Spieler"), width = 170, sort = false },
                { key = "chars", title = "Chars", width = 44, align = "CENTER", sort = false },
                { key = "level", title = "Lvl", width = 36, align = "CENTER", sort = false },
                { key = "online", title = T("Gerade auf / Zuletzt"), width = 140, sort = false },
                { key = "comment", title = T("Kommentar"), width = 176, sort = false },
            },
            render = function(row, item)
                local member = OH.Roster:Get(item.name)
                if item.group then
                    local group = item.group
                    local arrow = #group.chars > 1 and (expanded[group.main] and "▾ " or "▸ ") or "   "
                    row.cells.name:SetText(arrow .. UI:NameText(group.main, group.online, true))
                    row.cells.chars:SetText(#group.chars)
                    row.cells.level:SetText(group.level)
                    if group.online then
                        local on = group.onlineChar
                        row.cells.online:SetText(Util.Colored("● ", Util.GREEN) .. (on == group.main and "Main" or UI:NameText(on, true)))
                    else
                        row.cells.online:SetText(Util.Colored(Util.Ago(group.lastSeen), Util.GREY))
                    end
                    local comment = OH.Profile:Comment(group.main)
                    row.cells.comment:SetText(comment and Util.Colored(comment, "e6d9a6") or "")
                else
                    row.cells.name:SetText("      " .. UI:NameText(item.name, member and member.online, true))
                    row.cells.chars:SetText("")
                    row.cells.level:SetText(member and member.level or "")
                    row.cells.online:SetText(member and member.online and Util.Colored("● online", Util.GREEN) or "")
                    local comment = OH.Profile:Comment(item.name)
                    row.cells.comment:SetText(comment and Util.Colored(comment, "bfb38a") or "")
                end
            end,
            onClick = function(item, mouse, row)
                if item.group and #item.group.chars > 1 and mouse == "LeftButton" then
                    expanded[item.group.main] = not expanded[item.group.main]
                    panel.refresh()
                end
                panel.select(item.name)
                if mouse == "RightButton" and OH.Permissions:Any() then UI.OfficerMenu(row, item.name) end
            end,
            onEnter = function(item, row)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                OH.Tooltip:AddMemberLines(GameTooltip, item.name, true)
                GameTooltip:Show()
            end,
        })
        list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -28)
        list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -236, 0)

        card = UI.MemberCard(panel, function(name) panel.select(name) end)
        card:SetPoint("TOPLEFT", panel, "TOPRIGHT", -232, 0)
        card:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)

        panel.select = function(name)
            panel.selected = name
            list:Select(name)
            card:SetMember(name)
        end

        panel.refresh = function()
            if not OH.guild then list:SetItems({}) card:SetMember(nil) panel.selected=nil panel.count:SetText("") return end
            local groups = {}
            for _, group in ipairs(OH.Players:All()) do
                local match = filter == ""
                if not match then
                    for _, char in ipairs(group.chars) do
                        if Util.SearchKey(char):find(filter, 1, true) then match = true break end
                    end
                end
                if match then groups[#groups + 1] = group end
            end
            table.sort(groups, function(a, b)
                if a.online ~= b.online then return a.online end
                if a.online then return a.main < b.main end
                return (a.lastSeen or 0) > (b.lastSeen or 0)
            end)
            local items, twinks = {}, 0
            for _, group in ipairs(groups) do
                items[#items + 1] = { name = group.main, group = group }
                twinks = twinks + #group.chars - 1
                if expanded[group.main] then
                    for _, char in ipairs(group.chars) do
                        if char ~= group.main then items[#items + 1] = { name = char } end
                    end
                end
            end
            list:SetItems(items)
            panel.count:SetText(string.format("%d Spieler · %d Twinks", #groups, twinks))
            card:SetMember(panel.selected and OH.Roster:Get(panel.selected) and panel.selected or nil)
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
