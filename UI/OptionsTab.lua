-- Ordenshalle: "Optionen" tab.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

UI:RegisterTab({
    name = "options",
    label = "Optionen",
    build = function(panel)
        local checks = {}
        local function column(x, title, entries, startY)
            local header = UI.Section(panel, title)
            header:SetPoint("TOPLEFT", panel, "TOPLEFT", x, startY)
            header.line:SetPoint("RIGHT", panel, "LEFT", x + 360, 0)
            local y = startY - 18
            for _, entry in ipairs(entries) do
                local group, key = entry[1], entry[2]
                local check = UI.Check(panel, entry[3], function() return OH.settings[group][key] end, function(value)
                    OH.settings[group][key] = value
                    if entry[5] then entry[5](value) end
                end, entry[4])
                check:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
                checks[#checks + 1] = check
                y = y - 24
            end
            return y
        end

        local y1 = column(8, T("Gildenchat"), {
            { "chat", "classColors", T("Namen in Klassenfarbe"), nil, function() OH.Chat:ApplyClassColors() end },
            { "chat", "raceIcons", T("Rassen-Icon vor dem Namen") },
            { "chat", "rankBadges", T("Krone/Schild für Gildenmeister und Offiziere") },
            { "chat", "mainNames", T("Bei Twinks den Main zeigen"), "Bankrob (Robin): …" },
            { "chat", "levels", T("Level vor dem Namen") },
            { "chat", "mentions", T("@Name hervorheben"), "Schreibt jemand @DeinName, wird es markiert." },
            { "chat", "mentionSound", T("Ton bei @Erwähnung") },
            { "chat", "missed", T("Verpassten Gildenchat beim Einloggen zeigen") },
        }, -4)

        column(8, T("Herold"), {
            { "herald", "login", T("Meldung, wenn Gildies online kommen") },
            { "herald", "logout", T("Meldung, wenn Gildies offline gehen") },
            { "herald", "ding", T("Meldung bei Levelaufstieg") },
            { "herald", "groups", T("Gruppensuchen der Gilde (mein Levelbereich)"), "Rechtsklick aufs Wappen → Gruppe suchen. Klick auf die Meldung flüstert zurück." },
            { "herald", "sound", T("Töne für Meldungen") },
        }, y1 - 8)

        local y2 = column(400, T("Gildenkarte"), {
            { "map", "share", T("Meine Position mit der Gilde teilen"), "Nie in Dungeons/Raids. Auch per /oh karte umschaltbar.", function() OH.Map:SettingsChanged() end },
            { "map", "world", T("Gildies auf der Weltkarte zeigen"), nil, function() OH.Map:SettingsChanged() end },
            { "map", "minimap", T("Gildies auf der Minimap zeigen"), nil, function() OH.Map:SettingsChanged() end },
        }, -4)

        local y3 = column(400, T("Tooltips & Button"), {
            { "tooltip", "unit", T("Gildeninfos im Spieler-Tooltip") },
            { "tooltip", "item", T("„Gilde kann herstellen“ und Gildenbank im Item-Tooltip") },
            { "minimap", "show", T("Wappen an der Minimap"), nil, function(value) OH.MinimapButton:SetShown(value) end },
        }, y2 - 8)

        local personal = UI.Section(panel, T("Ich"))
        personal:SetPoint("TOPLEFT", panel, "TOPLEFT", 400, y3 - 8)
        personal.line:SetPoint("RIGHT", panel, "LEFT", 760, 0)
        local profile = UI.Button(panel, T("Mein Profil …"), 120, function() OH.ProfileEditor:Open() end)
        profile:SetPoint("TOPLEFT", panel, "TOPLEFT", 400, y3 - 28)
        local main = UI.Button(panel, T("Mein Main …"), 120, function(self)
            UI.OpenMainPicker(OH.playerName,function() return OH.Players:AccountChars() end,
                OH.Players:MyMain(),function(value) return OH.Players:SetMyMain(value) end,false,true)
        end)
        main:SetPoint("LEFT", profile, "RIGHT", 6, 0)
        local wizard = UI.Button(panel, T("Assistent"), 100, function() OH.Wizard:Open(true) end)
        wizard:SetPoint("LEFT", main, "RIGHT", 6, 0)

        local gm = UI.Section(panel, T("Gildenmeister"))
        gm:SetPoint("TOPLEFT", panel, "TOPLEFT", 400, y3 - 62)
        gm.line:SetPoint("RIGHT", panel, "LEFT", 760, 0)
        panel.emblem = UI.Button(panel, T("Gildenwappen …"), 140, function(self)
            local choices = {}
            for _, emblem in ipairs(UI.EMBLEMS) do
                choices[#choices + 1] = {
                    label = Util.Texture(OH.media .. "Emblems\\" .. emblem.key .. ".tga", 18) .. " " .. T(emblem.label),
                    value = emblem.key,
                }
            end
            UI.ChoiceMenu(self, T("Wappen für die ganze Gilde"), choices, function() return UI:EmblemKey() end, function(value)
                if OH.Ranks:SaveConfig({ emblem = value }) then
                    OH:Fire("CONFIG_UPDATED")
                else
                    Util.Print("Nur der Gildenmeister kann das Wappen festlegen.")
                end
            end)
        end)
        panel.emblem:SetPoint("TOPLEFT", panel, "TOPLEFT", 400, y3 - 82)
        panel.emblemPreview = panel:CreateTexture(nil, "ARTWORK")
        panel.emblemPreview:SetSize(40, 40)
        panel.emblemPreview:SetPoint("LEFT", panel.emblem, "RIGHT", 10, 0)

        local security = UI.Button(panel, T("Datenschutz / Rechte …"), 175, function() UI.OpenSecurityWindow() end)
        security:SetPoint("TOPLEFT", panel, "TOPLEFT", 400, y3 - 120)

        local language = UI.Button(panel, T("Sprache") .. " (" .. (OH.GetLanguage and OH.GetLanguage() or "deDE") .. ") …", 190, function(owner)
            if not OH.LanguageChoices then return end
            local choices = {}
            for _, item in ipairs(OH.LanguageChoices) do
                choices[#choices+1] = {label = item[2], value = item[1]}
            end
            UI.ChoiceMenu(owner, T("Sprache"), choices, function() return OH.settings.language or "auto" end, function(code)
                if OH.SetLanguage(code) then
                    Util.Print(T("Sprache gespeichert. /reload zum Anwenden."))
                end
            end)
        end)
        language:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, 28)
        UI.Tooltip(language, "Language", "Select your language, then /reload. Automatic follows the WoW client.")

        panel.info = UI.Label(panel, "", "GameFontDisableSmall")
        panel.info:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 8, 6)
        panel.info:SetPoint("RIGHT", panel, "RIGHT", -8, 0)

        panel.refresh = function()
            for _, check in ipairs(checks) do check:Refresh() end
            panel.emblem:SetEnabled(OH.guild ~= nil and OH.Guild:AmIGuildMaster())
            panel.emblemPreview:SetTexture(UI:EmblemTexture())
            panel.info:SetText(string.format(T("Ordenshalle %s · /oh hilfe zeigt alle Befehle"), OH.version))
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
