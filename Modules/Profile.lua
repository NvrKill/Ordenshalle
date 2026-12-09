-- Ordenshalle: the self-written profile card.
-- Per character: short comment, role, status line.
-- Per player (shared by all chars of the account): bio, play times, offers,
-- wishes, Discord name, birthday.
local _, OH = ...
local Profile = OH:NewModule("Profile")
local Util = OH.Util

Profile.CHAR_FIELDS = {
    { key = "c", label = "Kurzkommentar", max = 80, hint = "Steht in der Liste und im Tooltip" },
    { key = "st", label = "Status", max = 80, hint = "z.B. Farme Runenstoff, ping mich" },
}
Profile.ACCOUNT_FIELDS = {
    { key = "b", label = "Über mich", max = 400, multiline = true },
    { key = "t", label = "Spielzeiten", max = 60, hint = "z.B. abends ab 20 Uhr, Wochenende" },
    { key = "o", label = "Ich biete", max = 120, hint = "Ports, Schlösser knacken, Verzauberungen ..." },
    { key = "s", label = "Ich suche", max = 120 },
    { key = "d", label = "Discord", max = 40 },
    { key = "bd", label = "Geburtstag (TT.MM.)", max = 6 },
}
Profile.ROLES = {
    { key = "T", label = "Tank", atlas = "roleicon-tiny-tank" },
    { key = "H", label = "Heiler", atlas = "roleicon-tiny-healer" },
    { key = "D", label = "Schaden", atlas = "roleicon-tiny-dps" },
}

local function accountStore()
    OH.db.profiles = OH.db.profiles or {}
    local profile = OH.db.profiles[OH.guildKey]
    if not profile then
        profile = {}
        OH.db.profiles[OH.guildKey] = profile
    end
    return profile
end

local function charStore()
    OH.charDB.profile = OH.charDB.profile or {}
    return OH.charDB.profile
end

function Profile:Own()
    local merged = {}
    for key, value in pairs(accountStore()) do merged[key] = value end
    for key, value in pairs(charStore()) do merged[key] = value end
    return merged
end

function Profile:SetOwn(values)
    local account, char = accountStore(), charStore()
    for _, field in ipairs(self.CHAR_FIELDS) do
        if values[field.key] ~= nil then
            local text = Util.Clip(Util.Trim(values[field.key]), field.max)
            char[field.key] = text ~= "" and text or nil
        end
    end
    for _, field in ipairs(self.ACCOUNT_FIELDS) do
        if values[field.key] ~= nil then
            local text = Util.Clip(Util.Trim(values[field.key]), field.max)
            account[field.key] = text ~= "" and text or nil
        end
    end
    if values.r ~= nil then char.r = (values.r ~= "") and values.r or nil end
    if values.sp ~= nil then char.sp = values.sp ~= 0 and values.sp or nil end
    if values.rr ~= nil then char.rr = values.rr and true or nil end
    self:Publish()
end

function Profile:Publish()
    if not OH.guild then return end
    local own = self:Own()
    OH.Sync:SetOwn("privateProfile",not OH.settings.privacy.profile)
    OH.Sync:SetOwn("privateContact",not OH.settings.privacy.contact)
    if not OH.settings.privacy.profile then own={} elseif not OH.settings.privacy.contact then own.d=nil own.bd=nil end
    OH.Sync:SetOwn("pr", next(own) and own or nil)
end

-- Profile of any character; twinks inherit the player-wide fields of their main.
function Profile:Get(name)
    local guild = OH.guild
    if not guild then return {} end
    local result = {}
    local record = guild.records[name]
    if record and record.privateProfile then return result end
    local main = OH.Players:MainOf(name)
    local mainRecord = guild.records[main]
    if main ~= name and mainRecord and type(mainRecord.pr) == "table" then
        for _, field in ipairs(self.ACCOUNT_FIELDS) do result[field.key] = mainRecord.pr[field.key] end
    end
    local record = guild.records[name]
    if record and type(record.pr) == "table" then
        for key, value in pairs(record.pr) do
            if value ~= nil and value ~= "" then result[key] = value end
        end
    end
    if record and record.privateContact then result.d=nil result.bd=nil end
    return result
end

function Profile:Comment(name)
    local record = OH.guild and OH.guild.records[name]
    return record and type(record.pr) == "table" and record.pr.c or nil
end

function Profile:RoleIcon(role, size)
    for _, info in ipairs(self.ROLES) do
        if info.key == role then return Util.Atlas(info.atlas, size or 12) end
    end
    return ""
end

function Profile:OnGuildReady()
    self:Publish()
end
