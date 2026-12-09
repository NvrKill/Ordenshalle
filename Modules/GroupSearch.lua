-- Ordenshalle: guild-internal group search. "Looking for Deadmines" reaches
-- guildies in a fitting level range as a toast; clicking it whispers back.
local _, OH = ...
local Search = OH:NewModule("GroupSearch")
local Util = OH.Util

local RANGE = 5
local COOLDOWN = 60

local lastSent = -COOLDOWN

function Search:Send(text)
    text = Util.Clip(Util.Trim(text or ""), 80)
    if not OH.guild or text == "" then return end
    if GetTime() - lastSent < COOLDOWN then
        Util.Print("Bitte eine Minute warten, bevor du erneut suchst.")
        return
    end
    lastSent = GetTime()
    local level = UnitLevel("player")
    OH.Sync:Send({ t = "GS", x = text, lo = math.max(1, level - RANGE), hi = level + RANGE }, "GUILD", nil, true)
    Util.Print(string.format("Gruppensuche an die Gilde geschickt (Level %d–%d): %s", math.max(1, level - RANGE), level + RANGE, text))
end

local function onSearch(data, sender)
    if not OH.settings.herald.groups or type(data.x) ~= "string" then return end
    local level = UnitLevel("player")
    local low, high = tonumber(data.lo) or 1, tonumber(data.hi) or 999
    if level < low or level > high then return end
    local text = Util.Clip(data.x, 80)
    OH.Herald:Show(OH.UI:NameText(sender, true) .. " sucht Gruppe", text .. Util.Colored("  (klicken zum Flüstern)", Util.GREY),
        nil, SOUNDKIT.TELL_MESSAGE, function()
            if ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(Util.ShortName(sender)) end
        end)
end

StaticPopupDialogs["ORDENSHALLE_GROUP_SEARCH"] = {
    text = "Wofür suchst du eine Gruppe?\nGildies in deinem Levelbereich (±5) bekommen eine Meldung.",
    button1 = "Senden",
    button2 = CANCEL or "Abbrechen",
    hasEditBox = true,
    editBoxWidth = 300,
    maxLetters = 80,
    OnAccept = function(dialog)
        local box = OH.UI.PopupEditBox(dialog)
        if box then Search:Send(box:GetText()) end
    end,
    EditBoxOnEnterPressed = function(box)
        Search:Send(box:GetText())
        StaticPopup_Hide("ORDENSHALLE_GROUP_SEARCH")
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function Search:Open()
    StaticPopup_Show("ORDENSHALLE_GROUP_SEARCH")
end

function Search:OnInit()
    OH:Listen("SYNC_MESSAGE", function(kind, data, sender)
        if kind == "GS" then onSearch(data, sender) end
    end)
end
