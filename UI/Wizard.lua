-- Ordenshalle: one-time welcome per character (main or twink, role, comment,
-- map sharing). Three questions, then never again.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util
local Wizard = OH:NewModule("Wizard")

local frame
local choice = {}

local function create()
    frame = CreateFrame("Frame", "OrdenshalleWizard", UIParent, "BackdropTemplate")
    frame:SetSize(420, 360)
    frame:SetPoint("CENTER", 0, 80)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop(BACKDROP_GOLD_DIALOG_32_32 or BACKDROP_DIALOG_32_32)

    frame.emblem = frame:CreateTexture(nil, "ARTWORK")
    frame.emblem:SetSize(64, 64)
    frame.emblem:SetPoint("TOP", 0, -18)
    frame.title = UI.Label(frame, "", "GameFontNormalLarge", "CENTER")
    frame.title:SetPoint("TOP", frame.emblem, "BOTTOM", 0, -6)
    frame.title:SetWidth(380)

    local y = -126
    frame.mainQuestion = UI.Label(frame, "", "GameFontHighlight")
    frame.mainQuestion:SetPoint("TOPLEFT", 28, y)
    frame.isMain = UI.Check(frame, T("Ja, das ist mein Main"), function() return choice.main == OH.playerName end,
        function(value)
            choice.main = value and OH.playerName or nil
            frame.isMain:Refresh()
            frame.twinkOf:SetText(choice.main and choice.main ~= OH.playerName and ("Twink von " .. Util.ShortName(choice.main)) or "Twink von …")
        end)
    frame.isMain:SetPoint("TOPLEFT", 26, y - 16)
    frame.twinkOf = UI.Button(frame, T("Twink von …"), 150, function(self)
        UI.OpenMainPicker(OH.playerName,function()
            local names={}
            for _,name in ipairs(OH.Players:AccountChars()) do if name~=OH.playerName then names[#names+1]=name end end
            return names
        end,choice.main~=OH.playerName and choice.main or nil,function(value)
            choice.main=value
            frame.isMain:Refresh()
            self:SetText("Twink von "..Util.ShortName(value))
        end,false,false)
    end)
    frame.twinkOf:SetPoint("TOPLEFT", 230, y - 16)

    y = y - 52
    local roleLabel = UI.Label(frame, T("Was spielst du am liebsten?"), "GameFontHighlight")
    roleLabel:SetPoint("TOPLEFT", 28, y)
    frame.roles = {}
    local x = 26
    for _, role in ipairs(OH.Profile.ROLES) do
        local check = UI.Check(frame, OH.Profile:RoleIcon(role.key, 14) .. " " .. role.label,
            function() return choice.role == role.key end,
            function(value)
                choice.role = value and role.key or nil
                for _, other in pairs(frame.roles) do other:Refresh() end
            end)
        check:SetPoint("TOPLEFT", x, y - 16)
        frame.roles[role.key] = check
        x = x + 120
    end

    y = y - 52
    local commentLabel = UI.Label(frame, T("Ein Satz über dich (sieht die Gilde in der Liste):"), "GameFontHighlight")
    commentLabel:SetPoint("TOPLEFT", 28, y)
    frame.comment = UI.Edit(frame, 360, 80)
    frame.comment:SetPoint("TOPLEFT", 34, y - 16)

    y = y - 44
    frame.share = UI.Check(frame, T("Meine Position auf der Gildenkarte teilen"), function() return choice.share end,
        function(value) choice.share = value end, "Nie in Dungeons. Jederzeit umschaltbar mit /oh karte.")
    frame.share:SetPoint("TOPLEFT", 26, y)

    local done = UI.Button(frame, T("Fertig"), 120, function()
        if choice.main and choice.main ~= OH.playerName then
            OH.Players:SetMyMain(choice.main)
        elseif choice.main == OH.playerName then
            OH.Players:SetMyMain(OH.playerName)
        end
        OH.Profile:SetOwn({ c = frame.comment:GetText() or "", r = choice.role or "" })
        OH.settings.map.share = choice.share and true or false
        OH.Map:SettingsChanged()
        OH.charDB.wizardDone = true
        frame:Hide()
        Util.Print("Willkommen! /oh öffnet die Ordenshalle, oder klick auf das Wappen an der Minimap.")
    end)
    done:SetPoint("BOTTOMRIGHT", -24, 20)
    local later = UI.Button(frame, T("Später"), 100, function()
        OH.charDB.wizardDone = true
        frame:Hide()
    end)
    later:SetPoint("RIGHT", done, "LEFT", -8, 0)
end

function Wizard:Open(force)
    if not OH.guild then return end
    if OH.charDB.wizardDone and not force then return end
    if InCombatLockdown() then
        OH.After(10, function() Wizard:Open(force) end)
        return
    end
    if not frame then create() end
    local own = OH.Profile:Own()
    local myMain = OH.Players:MyMain()
    choice = { main = myMain or OH.playerName, role = own.r, share = OH.settings.map.share }
    frame.emblem:SetTexture(UI:EmblemTexture())
    frame.title:SetText("Willkommen in der Ordenshalle\n" .. Util.Colored(OH.Guild.name or "", "ffffff"))
    frame.mainQuestion:SetText("Ist " .. Util.ClassColored(Util.BaseName(OH.playerName), select(2, UnitClass("player"))) .. " dein Main?")
    frame.twinkOf:SetText(choice.main ~= OH.playerName and ("Twink von " .. Util.ShortName(choice.main)) or "Twink von …")
    frame.comment:SetText(own.c or "")
    frame.isMain:Refresh()
    frame.share:Refresh()
    for _, check in pairs(frame.roles) do check:Refresh() end
    frame:Show()
end

function Wizard:OnGuildReady()
    OH.After(12, function() Wizard:Open(false) end)
end
