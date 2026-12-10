-- Ordenshalle: guild chat that looks alive.
-- Uses Blizzard's sender-name filter, so the decoration lands inside the
-- clickable [name] link and is skipped automatically for secret messages.
local _, OH = ...
local Chat = OH:NewModule("Chat")
local Util = OH.Util

local PREFIX = "GildenhalleC3"
local MAX_LOG = 1000      -- guild chat log, officers browse it in the officer tab
local LOG_DAYS = 30
local MAX_MISSED = 40     -- lines printed as "missed guild chat" and sent to members
local MAX_BACKFILL = 400  -- lines sent to an officer catching up on the log
local GUILD_EVENTS = { CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true }

local mentionLines = {}   -- [lineID] = true, a mention sounds once even with several chat tabs
local missedShown = false
local askedPartner         -- the only member whose chat history we accept

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------
local atlasExists = {}
local function hasAtlas(atlas)
    if atlasExists[atlas] == nil then
        atlasExists[atlas] = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)) ~= nil
    end
    return atlasExists[atlas]
end

-- Atlas names a race icon might have in this client, best first.
-- sex uses the classic numbers from UnitSex / GetPlayerInfoByGUID: 2 male, 3 female.
function Chat:RaceAtlasCandidates(raceFile, sex)
    local race = raceFile:lower()
    local gender = (sex == 3) and "female" or "male"
    local short = GetRaceAtlas and GetRaceAtlas(race, gender, false):match("^raceicon%-(.+)%-%a+$") or race
    return {
        "raceicon-" .. short .. "-" .. gender,
        "raceicon128-" .. short .. "-" .. gender,
        "raceicon64-" .. short .. "-" .. gender,
        "raceicon-" .. race .. "-" .. gender,
        "raceicon128-" .. race .. "-" .. gender,
    }
end

function Chat:RaceIcon(raceFile, sex, size)
    if not raceFile then return "" end
    for _, atlas in ipairs(self:RaceAtlasCandidates(raceFile, sex)) do
        if hasAtlas(atlas) then return Util.Atlas(atlas, size or 12) end
    end
    return ""
end
Chat.HasAtlas = hasAtlas

function Chat:RankBadge(rankOrder, size)
    if rankOrder == 1 then return Util.Texture("Interface\\GroupFrame\\UI-Group-LeaderIcon", size or 12) end
    if rankOrder and rankOrder <= OH.Guild:OfficerRankLimit() then
        return Util.Texture("Interface\\GroupFrame\\UI-Group-AssistantIcon", size or 12)
    end
    return ""
end

---------------------------------------------------------------------------
-- Sender name decoration
---------------------------------------------------------------------------
local function decorateName(event, decoratedName, senderName)
    local name = Util.FullName(senderName)
    local member = name and OH.Roster:Get(name)
    if not member then return nil end
    local settings = OH.settings.chat
    local prefix, suffix = "", ""
    if settings.rankBadges then prefix = prefix .. Chat:RankBadge(member.rankOrder) end
    if settings.raceIcons then
        local race, sex = OH.Roster:RaceAndSex(name)
        prefix = prefix .. Chat:RaceIcon(race, sex)
    end
    if settings.levels and member.level and member.level > 0 then
        prefix = prefix .. Util.Colored(member.level, Util.GREY) .. " "
    end
    if settings.mainNames then
        local main = OH.Players:MainOf(name)
        if main ~= name then suffix = Util.Colored(" (" .. Util.BaseName(main) .. ")", Util.GREY) end
    end
    if not settings.classColors and decoratedName:find("|c", 1, true) then
        decoratedName = Util.BaseName(name)
    end
    return prefix .. decoratedName .. suffix
end

-- Blizzard swallows errors of name filters, so the last guild lines are kept
-- in session memory only for /oh diagnose.
local MAX_TRACE = 5
local function decorate(event, decoratedName, _, senderName)
    if not GUILD_EVENTS[event] or not OH.guild then return nil end
    local ok, result = pcall(decorateName, event, decoratedName, senderName)
    if Util.Accessible(senderName) then
        Chat.trace = Chat.trace or {}
        local trace = Chat.trace
        trace[#trace + 1] = { t = Util.Now(), s = tostring(senderName), r = ok and tostring(result) or ("Fehler: " .. tostring(result)) }
        while #trace > MAX_TRACE do table.remove(trace, 1) end
    end
    if ok then return result end
    return nil
end
Chat.Decorate = decorate
Chat.DecorateName = decorateName

---------------------------------------------------------------------------
-- @mentions
---------------------------------------------------------------------------
-- Full names first, so "@Tolna Ironbark" highlights both words; with
-- surnames people mostly type the first name only.
local function myNames()
    local names = {}
    local main = OH.Players:MainOf(OH.playerName)
    for _, name in ipairs({ OH.playerName, main ~= OH.playerName and main or nil }) do
        names[#names + 1] = Util.BaseName(name):lower()
        names[#names + 1] = Util.FirstName(name):lower()
    end
    return names
end

local function mentionFilter(_, event, text, ...)
    if not OH.guild or not OH.settings.chat.mentions or type(text) ~= "string" then return false end
    local lower = text:lower()
    for _, name in ipairs(myNames()) do
        local start, finish = lower:find("@" .. name, 1, true)
        if start then
            local lineID = select(10, ...)
            if lineID and not mentionLines[lineID] then
                mentionLines[lineID] = true
                if OH.settings.chat.mentionSound then PlaySound(SOUNDKIT.TELL_MESSAGE, "Master") end
                if FlashClientIcon then FlashClientIcon() end
            end
            local highlighted = text:sub(1, start - 1) .. "|cffff8000" .. text:sub(start, finish) .. "|r" .. text:sub(finish + 1)
            return false, highlighted, ...
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Chat log + "what did I miss"
---------------------------------------------------------------------------
local function trimLog(log)
    local cutoff = Util.Now() - LOG_DAYS * 86400
    local drop = math.max(0, #log - MAX_LOG)
    while drop < #log and log[drop + 1].t < cutoff do drop = drop + 1 end
    if drop > 0 then
        for i = 1, #log - drop do log[i] = log[i + drop] end
        for i = #log, #log - drop + 1, -1 do log[i] = nil end
    end
end

-- The same line heard by two clients can carry timestamps a few seconds apart.
local function knownLine(log, line)
    for i = #log, 1, -1 do
        local other = log[i]
        if other.t < line.t - 5 then break end
        if other.n == line.n and other.m == line.m and math.abs(other.t - line.t) <= 5 then return true end
    end
    return false
end

local function insertSorted(log, line)
    local i = #log
    while i > 0 and log[i].t > line.t do i = i - 1 end
    table.insert(log, i + 1, line)
end

-- With Blizzard's Discord bridge set to a separate stream, messages written
-- in Discord arrive as CHAT_MSG_GUILD_DISCORD; they belong in the log too.
local function logLine(_, text, sender)
    if not OH.guild or not OH.settings.chat.log or not Util.Accessible(text, sender) then return end
    local name=Util.FullName(sender)
    if not name or type(text)~="string" then return end
    local log = OH.guild.chat
    log[#log + 1] = { t = Util.Now(), n = name, m = Util.Clip(text,255) }
    trimLog(log)
    OH:Fire("CHATLOG_UPDATED")
end
OH:RegisterEvent("CHAT_MSG_GUILD", logLine)
OH:RegisterEvent("CHAT_MSG_GUILD_DISCORD", logLine)

-- The guild chat log, oldest first. Lines with .v came from that member while we were offline.
function Chat:Log()
    if not OH.settings.chat.log then return {} end
    local log=OH.guild and OH.guild.chat or {} trimLog(log) return log
end

local function guildColor()
    local info = ChatTypeInfo and ChatTypeInfo.GUILD
    if info then return string.format("%02x%02x%02x", info.r * 255, info.g * 255, info.b * 255) end
    return "40ff40"
end

local function printMissed(lines)
    if #lines == 0 then return end
    local frame = DEFAULT_CHAT_FRAME
    local color = guildColor()
    if not missedShown then
        missedShown = true
        frame:AddMessage(Util.Colored("— Verpasster Gildenchat —", Util.GOLD))
    end
    for _, line in ipairs(lines) do
        local member = OH.Roster:Get(line.n)
        local name = member and Util.ClassColored(Util.BaseName(line.n), member.classFile) or Util.BaseName(line.n)
        frame:AddMessage(string.format("|cff%s[%s] %s: %s|r", color, Util.DateTime(line.t), name, line.m))
    end
end

-- Answers arrive in batches, oldest first; only the newest lines are printed.
local missedQueue = {}
local function queueMissed(lines)
    for _, line in ipairs(lines) do missedQueue[#missedQueue + 1] = line end
    local guild=OH.guild
    OH.Debounce("Chat.missed", 2, function()
        if OH.guild~=guild or not OH.settings.chat.log or not OH.settings.chat.missed then missedQueue={} return end
        table.sort(missedQueue, function(a, b) return a.t < b.t end)
        local from = math.max(1, #missedQueue - MAX_MISSED + 1)
        local show = {}
        for i = from, #missedQueue do show[#show + 1] = missedQueue[i] end
        missedQueue = {}
        printMissed(show)
    end)
end

local function validLine(line)
    if type(line) ~= "table" or type(line.n) ~= "string" or type(line.m) ~= "string" then return nil end
    local t = tonumber(line.t)
    if not t or t~=t or t > Util.Now() + 60 or t < Util.Now() - LOG_DAYS * 86400 then return nil end
    return { t = t, n = Util.Clip(line.n, 80), m = Util.Clip(line.m, 255) }
end

local function onChatMessage(data, sender, channel)
    if type(data) ~= "table" or not OH.guild or channel ~= "WHISPER" then return end
    if not OH.Roster:IsLoaded() or not OH.Roster:Get(sender) then return end
    if data.t == "q" and tonumber(data.s) and OH.settings.chat.log and OH.settings.chat.shareHistory then
        trimLog(OH.guild.chat)
        local since, lines = tonumber(data.s), {}
        for _, line in ipairs(OH.guild.chat) do
            if line.t > since and line.n ~= sender then lines[#lines + 1] = line end
        end
        -- Officers keep the guild chat log, so they get more of it.
        local limit = OH.Guild:IsOfficer(sender) and MAX_BACKFILL or MAX_MISSED
        local first = math.max(1, #lines - limit + 1)
        for i = first, #lines, 4 do
            local batch = {}
            for j = i, math.min(i + 3, #lines) do batch[#batch + 1] = { t = lines[j].t, n = lines[j].n, m = lines[j].m } end
            OH.Comm:Send(PREFIX, { t = "l", l = batch }, "WHISPER", sender)
        end
    elseif data.t == "l" and OH.settings.chat.log and type(data.l) == "table" and #data.l<=4 and sender == askedPartner then
        local log, show = OH.guild.chat, {}
        local lastLogout = OH.guild.lastLogout or 0
        for _, raw in ipairs(data.l) do
            local line = validLine(raw)
            if line and not knownLine(log, line) then
                line.v = sender
                insertSorted(log, line)
                if line.t > lastLogout then show[#show + 1] = line end
            end
        end
        trimLog(log)
        OH:Fire("CHATLOG_UPDATED")
        if OH.settings.chat.missed then queueMissed(show) end
    end
end

OH:RegisterEvent("PLAYER_LOGOUT", function()
    if OH.guild then OH.guild.lastLogout = Util.Now() end
end)

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function Chat:ApplyClassColors()
    if not OH.settings.chat.classColors or not SetChatColorNameByClass then return end
    pcall(SetChatColorNameByClass, "GUILD", true)
    pcall(SetChatColorNameByClass, "OFFICER", true)
end

function Chat:OnInit()
    OH.Comm:Register(PREFIX, onChatMessage)
    if ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter then
        ChatFrameUtil.AddSenderNameFilter(decorate)
    end
    local addFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if addFilter then
        addFilter("CHAT_MSG_GUILD", mentionFilter)
        addFilter("CHAT_MSG_OFFICER", mentionFilter)
        addFilter("CHAT_MSG_GUILD_DISCORD", mentionFilter)
    end
    OH:Listen("SYNC_PARTNER", function(partner)
        if not OH.guild or not OH.settings.chat.log or not OH.settings.chat.missed then return end
        -- Everything after the newest line we know; a first start asks for three days.
        local log = OH.guild.chat
        local since = (log[#log] and log[#log].t) or OH.guild.lastLogout or (Util.Now() - 3 * 86400)
        askedPartner = partner
        OH.Comm:Send(PREFIX, { t = "q", s = since }, "WHISPER", partner)
    end)
end

function Chat:PrivacyChanged()
    if not OH.settings.chat.log then
        for _,guild in pairs(OH.db.guilds or {}) do guild.chat={} end
        missedQueue={} askedPartner=nil
        OH.Comm:DiscardKind("q","l")
    elseif not OH.settings.chat.shareHistory then OH.Comm:DiscardKind("l") end
    OH:Fire("CHATLOG_UPDATED")
end
function Chat:OnGuildReady()
    self:ApplyClassColors() self:PrivacyChanged()
    if self.trimTicker then self.trimTicker:Cancel() end
    self.trimTicker=OH.Every(300,function() if OH.guild then trimLog(OH.guild.chat) end end)
end
function Chat:OnGuildLeft()
    self.trace=nil
    if self.trimTicker then self.trimTicker:Cancel() self.trimTicker=nil end
    missedQueue={} askedPartner=nil missedShown=false
end
