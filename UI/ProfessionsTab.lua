-- Ordenshalle: "Berufe" tab – who has which profession, recipe search, cooldowns.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

UI:RegisterTab({
    name = "professions",
    label = "Berufe",
    build = function(panel)
        local mode, selectedProfession, searchText = "profession", nil, ""

        local search = UI.Search(panel, 220, function(text)
            searchText = Util.Trim(text)
            mode = (#searchText >= 2) and "search" or "profession"
            panel.refresh()
        end)
        search:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -2)
        if search.Instructions then search.Instructions:SetText(T("Rezept oder Gegenstand suchen …")) end

        local cooldownButton = UI.Button(panel, T("Abklingzeiten"), 110, function()
            mode = (mode == "cooldowns") and "profession" or "cooldowns"
            panel.refresh()
        end)
        cooldownButton:SetPoint("LEFT", search, "RIGHT", 10, 0)

        panel.info = UI.Label(panel, "", "GameFontHighlightSmall")
        panel.info:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 230, 4)
        panel.info:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
        panel.info:SetWordWrap(true)
        panel.info:SetHeight(28)

        -- Left: professions in the guild
        local professions = UI.List(panel, {
            identity = function(entry) return entry.name end,
            columns = {
                { key = "name", title = T("Beruf"), width = 160, sort = false },
                { key = "count", title = T("Anzahl"), width = 54, align = "CENTER", sort = false },
            },
            render = function(row, entry)
                row.cells.name:SetText(Util.Texture(UI:ProfessionIcon(entry), 14) .. " " .. entry.name)
                row.cells.count:SetText(#entry.members)
            end,
            onClick = function(entry)
                selectedProfession = entry.name
                mode = "profession"
                panel.refresh()
            end,
        })
        professions:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -28)
        professions:SetPoint("BOTTOMRIGHT", panel, "BOTTOMLEFT", 226, 0)

        local function memberRowName(name)
            local member = OH.Roster:Get(name)
            return UI:NameText(name, member and member.online, true)
        end

        -- Right (a): members of a profession
        local members = UI.List(panel, {
            sortKey = "rank", sortAsc = false,
            columns = {
                { key = "name", title = T("Name"), width = 170, sort = function(a, b) return a.name < b.name end },
                { key = "rank", title = "Skill", width = 60, align = "CENTER", sort = function(a, b) return a.rank < b.rank end },
                { key = "state", title = T("Status"), width = 110, sort = false },
                { key = "comment", title = T("Kommentar / Biete"), width = 190, sort = false },
            },
            render = function(row, entry)
                local member = OH.Roster:Get(entry.name)
                row.cells.name:SetText(memberRowName(entry.name))
                row.cells.rank:SetText(entry.rank > 0 and (entry.rank .. (entry.max and Util.Colored("/" .. entry.max, Util.GREY) or "")) or Util.Colored("?", Util.GREY))
                row.cells.state:SetText(member and member.online and Util.Colored("● online", Util.GREEN) or Util.Colored(Util.Ago(member and member.lastSeen), Util.GREY))
                local profile = OH.Profile:Get(entry.name)
                row.cells.comment:SetText(profile.o or profile.c or "")
            end,
            onClick = function(entry) UI:ShowMember(entry.name) end,
        })

        -- Right (b): recipe search results
        local recipes = UI.List(panel, {
            columns = {
                { key = "name", title = T("Rezept"), width = 220, sort = false },
                { key = "crafters", title = T("Hersteller (mit Addon)"), width = 310, sort = false },
            },
            render = function(row, entry)
                local icon = entry.itemID ~= 0 and C_Item.GetItemIconByID(entry.itemID)
                row.cells.name:SetText((icon and Util.Texture(icon, 14) .. " " or "") .. entry.name)
                local names = {}
                for i, name in ipairs(entry.crafters) do
                    if i > 4 then names[#names + 1] = "+" .. (#entry.crafters - 4) break end
                    names[#names + 1] = memberRowName(name)
                end
                row.cells.crafters:SetText(table.concat(names, ", "))
            end,
            onClick = function(entry)
                panel.info:SetText("Frage Blizzard nach allen Gildies mit diesem Rezept …")
                local asked = OH.Professions:QueryNative(entry.skillLine, entry.recipeID, function(list)
                    local names = {}
                    for _, crafter in ipairs(list) do
                        local label = Util.ClassColored(Util.BaseName(crafter.name), crafter.class)
                        if crafter.online then label = label .. Util.Colored("•", Util.GREEN) end
                        names[#names + 1] = label
                    end
                    panel.info:SetText(entry.name .. ": " .. (#names > 0 and table.concat(names, ", ") or "niemand gefunden"))
                end)
                if not asked then panel.info:SetText("") end
            end,
            onEnter = function(entry, row)
                if entry.itemID and entry.itemID ~= 0 then
                    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                    GameTooltip:SetItemByID(entry.itemID)
                    GameTooltip:Show()
                end
            end,
        })

        -- Right (c): crafting cooldowns
        local cooldowns = UI.List(panel, {
            columns = {
                { key = "name", title = T("Name"), width = 170, sort = false },
                { key = "label", title = T("Abklingzeit"), width = 200, sort = false },
                { key = "ready", title = T("Bereit"), width = 160, sort = false },
            },
            render = function(row, entry)
                row.cells.name:SetText(memberRowName(entry.name))
                row.cells.label:SetText(entry.label or (C_Spell and C_Spell.GetSpellName(entry.recipeID)) or "?")
                local ready = (entry.readyAt or 0) <= Util.Now()
                row.cells.ready:SetText(ready and Util.Colored("bereit", Util.GREEN) or Util.DateTime(entry.readyAt))
            end,
            onClick = function(entry) UI:ShowMember(entry.name) end,
        })

        for _, list in ipairs({ members, recipes, cooldowns }) do
            list:SetPoint("TOPLEFT", panel, "TOPLEFT", 232, -28)
            list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 34)
        end

        panel.refresh = function()
            if not OH.guild then return end
            local overview = OH.Professions:Overview()
            professions:SetItems(overview)
            if not selectedProfession and overview[1] then selectedProfession = overview[1].name end
            professions:Select(selectedProfession)

            members.frame:SetShown(mode == "profession")
            recipes.frame:SetShown(mode == "search")
            cooldowns.frame:SetShown(mode == "cooldowns")

            if mode == "profession" then
                local entries = {}
                for _, entry in ipairs(overview) do
                    if entry.name == selectedProfession then entries = entry.members end
                end
                members:SetItems(entries)
                panel.info:SetText("Hauptberufe kennt das Spiel von allen. Nebenberufe, Rezepte und Abklingzeiten kommen von Gildies mit Addon (Berufsfenster einmal öffnen).")
            elseif mode == "search" then
                local results = OH.Professions:Search(searchText)
                recipes:SetItems(results)
                panel.info:SetText(#results .. " Treffer · Klick auf ein Rezept fragt Blizzard nach allen Gildies, die es können (auch ohne Addon).")
            else
                cooldowns:SetItems(OH.Professions:Cooldowns())
                panel.info:SetText("Abklingzeiten werden beim Öffnen des Berufsfensters erfasst.")
            end
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
