-- Ordenshalle: the guild roster, read through C_Club (what Blizzard's own
-- guild UI uses in Forever). Also turns changes into ROSTER_DIFF messages and
-- tracks who comes online.
--
-- In dungeons and encounters roster data becomes secret; we then simply keep
-- the last good state and refresh once the lockdown ends.
local _, OH = ...
local Roster = OH:NewModule("Roster")
local Util = OH.Util

local PRESENCE_ONLINE = { [1] = true, [2] = true, [4] = true, [5] = true }
local CONFIRM_LEFT_AFTER = 30

local members, byName, byMemberId = {}, {}, {}
local onlineCount = 0
local loaded = false
local sessionPrimed = false      -- first build of the session sets the baseline quietly
local pendingLeft = {}
local scheduledGuild
local knownPresence, recentPresence = {}, {}
-- Logout evidence must outlive the five-second UI presence cache.
local whisperBlocked = {}
local function inGame(presence) return presence==1 or presence==4 or presence==5 end
local classCache, raceCache = {}, {}

local function guildClubId()
    return C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
end

local function inLockdown()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end

local function classFile(classID)
    if not classID then return nil end
    if classCache[classID] == nil then
        local info = C_CreatureInfo and C_CreatureInfo.GetClassInfo(classID)
        classCache[classID] = info and info.classFile or false
    end
    return classCache[classID] or nil
end

local function raceFile(raceID)
    if not raceID then return nil end
    if raceCache[raceID] == nil then
        local info = C_CreatureInfo and C_CreatureInfo.GetRaceInfo(raceID)
        raceCache[raceID] = info and info.clientFileString or false
    end
    return raceCache[raceID] or nil
end

local function lastOnlineTimestamp(info)
    if not info.lastOnlineYear then return nil end
    local hours = (info.lastOnlineYear or 0) * 365 * 24 + (info.lastOnlineMonth or 0) * 30 * 24
        + (info.lastOnlineDay or 0) * 24 + (info.lastOnlineHour or 0)
    return Util.Now() - hours * 3600
end

local function buildMember(info, memberId)
    if type(info) ~= "table" or not info.name or not Util.Accessible(info.name) then return nil end
    local name = Util.FullName(info.name)
    if not name then return nil end
    if not Util.Accessible(info.presence) then return nil end
    local member = {
        name = name,
        memberId = memberId,
        guid = info.guid,
        level = info.level or 0,
        classID = info.classID,
        classFile = classFile(info.classID),
        raceID = info.race,
        raceFile = raceFile(info.race),
        rankOrder = info.guildRankOrder,
        rankName = info.guildRank,
        zone = info.zone,
        note = info.memberNote,
        onote = info.officerNote,
        presence = info.presence,
        online = PRESENCE_ONLINE[info.presence] == true,
        mobile = info.presence == 2,
        away = info.presence == 4,
        busy = info.presence == 5,
        isSelf = info.isSelf,
        profs = {},
    }
    if info.profession1ID and info.profession1ID > 0 then
        member.profs[#member.profs + 1] = { id = info.profession1ID, rank = info.profession1Rank, name = info.profession1Name }
    end
    if info.profession2ID and info.profession2ID > 0 then
        member.profs[#member.profs + 1] = { id = info.profession2ID, rank = info.profession2Rank, name = info.profession2Name }
    end
    if member.online then
        member.lastSeen = Util.Now()
    else
        member.lastSeen = lastOnlineTimestamp(info)
    end
    return member
end

local function updateFacts(member)
    local facts = OH.guild.members[member.name]
    if not facts then
        facts = { firstSeen = Util.Now() }
        OH.guild.members[member.name] = facts
    end
    if member.lastSeen and member.lastSeen > (facts.lastSeen or 0) then facts.lastSeen = member.lastSeen end
    member.lastSeen = facts.lastSeen
    member.firstSeen = facts.firstSeen
    member.joined = facts.joined
    facts.class, facts.level = member.classFile, member.level
end

local function diffAgainstSnapshot(fresh)
    local guild = OH.guild
    local snapshot = guild.snapshot
    local diff = { joined = {}, left = {}, ranks = {}, levels = {} }
    local hadSnapshot = next(snapshot) ~= nil

    for name, member in pairs(fresh) do
        local old = snapshot[name]
        if not old then
            if hadSnapshot then diff.joined[#diff.joined + 1] = name end
        else
            if old.r and member.rankOrder and old.r ~= member.rankOrder then
                diff.ranks[#diff.ranks + 1] = { name = name, from = old.r, to = member.rankOrder }
            end
            if old.l and member.level and member.level > old.l then
                diff.levels[#diff.levels + 1] = { name = name, from = old.l, to = member.level }
            end
        end
        pendingLeft[name] = nil
    end

    -- A member missing once may just be a partial roster; confirm on a later pass.
    local freshCount, snapshotCount = Util.Count(fresh), Util.Count(snapshot)
    local now = GetTime()
    for name in pairs(snapshot) do
        if not fresh[name] then
            if freshCount >= snapshotCount * 0.5 then
                if not pendingLeft[name] then
                    pendingLeft[name] = now
                elseif now - pendingLeft[name] >= CONFIRM_LEFT_AFTER then
                    diff.left[#diff.left + 1] = name
                    pendingLeft[name] = nil
                end
            end
        end
    end

    local nextSnapshot = {}
    for name, member in pairs(fresh) do nextSnapshot[name] = { l = member.level, r = member.rankOrder } end
    for name in pairs(pendingLeft) do nextSnapshot[name] = snapshot[name] end
    guild.snapshot = nextSnapshot
    return diff
end

function Roster:Rebuild()
    if not OH.guild or inLockdown() then return end
    local clubId = guildClubId()
    if not clubId then return end
    local ids = C_Club.GetClubMembers(clubId)
    if type(ids) ~= "table" or not Util.Accessible(ids) then return end

    local fresh, list, byId, count = {}, {}, {}, 0
    for _, memberId in ipairs(ids) do
        local ok, member = pcall(function() return buildMember(C_Club.GetMemberInfo(clubId, memberId), memberId) end)
        if not ok then member=nil end
        if member then
            -- Only raw roster evidence (not the event overlay) can confirm
            -- an offline-to-online transition when a login event was missed.
            if member.presence==3 or member.presence==2 then
                whisperBlocked[member.name]="seenOffline"
            elseif inGame(member.presence) and whisperBlocked[member.name]=="seenOffline" then
                whisperBlocked[member.name]=nil
            end
            local recent=recentPresence[member.name]
            if recent then
                if GetTime()-recent.at<5 then
                    member.presence=recent.value; member.online=PRESENCE_ONLINE[recent.value]==true
                    member.mobile,member.away,member.busy=recent.value==2,recent.value==4,recent.value==5
                else recentPresence[member.name]=nil end
            end
            updateFacts(member)
            fresh[member.name] = member
            list[#list + 1] = member
            byId[memberId] = member
            if member.online then count=count+1 end
        end
    end
    -- An incomplete/secret roster is not evidence that a player left or lost rights.
    if #list == 0 or (OH.playerName and not fresh[OH.playerName]) then return end

    members, byName, byMemberId = list, fresh, byId
    onlineCount = count
    loaded = true

    local diff = diffAgainstSnapshot(fresh)
    if sessionPrimed then
        for name, member in pairs(fresh) do
            local before = knownPresence[name]
            if member.presence == 0 or member.presence == nil then
                if before~=nil then member.online=before end
            else
                if before~=nil and before~=member.online then OH:Fire(member.online and "MEMBER_ONLINE" or "MEMBER_OFFLINE", name) end
                knownPresence[name]=member.online
            end
        end
    end
    for name,member in pairs(fresh) do if member.presence~=nil and member.presence~=0 then knownPresence[name]=member.online end end
    for name in pairs(knownPresence) do if not fresh[name] and not pendingLeft[name] then knownPresence[name]=nil end end
    for name in pairs(whisperBlocked) do if not fresh[name] and not pendingLeft[name] then whisperBlocked[name]=nil end end
    onlineCount=0; for _,member in ipairs(list) do if member.online then onlineCount=onlineCount+1 end end
    sessionPrimed = true

    OH:Fire("ROSTER_UPDATED")
    if #diff.joined + #diff.left + #diff.ranks + #diff.levels > 0 then OH:Fire("ROSTER_DIFF", diff) end
end

local function scheduleRebuild(delay)
    local guild=OH.guild
    if not guild or scheduledGuild==guild then return end
    scheduledGuild=guild
    OH.After(delay or 1,function()
        if scheduledGuild~=guild then return end
        scheduledGuild=nil
        if OH.guild==guild then Roster:Rebuild() end
    end)
end

function Roster:Request()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
end

-- Fast path for log in / log out: only one member changes.
local function onPresence(_, clubId, memberId, presence)
    if clubId ~= guildClubId() or not loaded or not Util.Accessible(memberId, presence) then return end
    local member = byMemberId[memberId]
    if presence==nil or presence==0 then
        if member then member.presence=0; OH:Fire("ROSTER_UPDATED") end
        scheduleRebuild(); return
    end
    if not member then scheduleRebuild() return end
    if inGame(presence) then whisperBlocked[member.name]=nil
    else
        -- Keep a block even if the club cache still reports the old state.
        whisperBlocked[member.name]="event"
    end
    local online = PRESENCE_ONLINE[presence] == true
    member.presence, member.mobile, member.away, member.busy = presence, presence == 2, presence == 4, presence == 5
    recentPresence[member.name]={value=presence,at=GetTime()}
    knownPresence[member.name]=online
    if member.online ~= online then
        member.online = online
        onlineCount = onlineCount + (online and 1 or -1)
        member.lastSeen = Util.Now()
        updateFacts(member)
        OH:Fire(online and "MEMBER_ONLINE" or "MEMBER_OFFLINE", member.name)
        OH:Fire("ROSTER_UPDATED")
    end
    -- Mobile/unknown presence can change reachability without changing the
    -- existing online indicator. Notify the transport in either case.
    if not inGame(presence) then OH:Fire("WHISPER_UNREACHABLE",member.name) end
    scheduleRebuild(3)
end

-- Some clients do not emit every club presence event. Use only a matching native
-- system message and a character already known in this guild; never parse chat posts.
local function matchSystem(template,message)
    if type(template)~="string" or template=="" then return nil end
    local parts,at={},1
    while true do
        local first,last=template:find("%%s",at)
        local literal=template:sub(at,first and first-1 or #template)
        parts[#parts+1]=literal:gsub("([^%w])","%%%1")
        if not first then break end
        parts[#parts+1]="(.-)"; at=last+1
    end
    if at==1 then return nil end
    local captures={message:match("^"..table.concat(parts).."$")}
    for _,value in ipairs(captures) do
        local candidate=value:match("|Hplayer:([^:|]+)") or value:match("^([^:|]+)")
        local name=candidate and Util.FullName(candidate)
        if name and byName[name] then return byName[name] end
    end
end
OH:RegisterEvent("CHAT_MSG_SYSTEM",function(_,message)
    if not OH.guild or not loaded or not Util.Accessible(message) or type(message)~="string" then return end
    local member=matchSystem(ERR_FRIEND_ONLINE_SS,message)
    local presence=1
    if not member then member=matchSystem(ERR_FRIEND_OFFLINE_S,message); presence=3 end
    if member and member.name~=OH.playerName then
        onPresence(nil,guildClubId(),member.memberId,presence)
    else
        -- Native player-not-found replies can arrive before presence changes.
        -- No chat filtering, no WHO query; quarantine only the identified guild peer.
        local missing=matchSystem(ERR_CHAT_PLAYER_NOT_FOUND_S,message)
        if missing and missing.name~=OH.playerName then
            Roster:BlockWhisper(missing.name)
        end
    end
end)

---------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------
function Roster:IsLoaded() return loaded end
function Roster:All() return members end
function Roster:Get(name) return name and byName[name] or nil end
function Roster:Count() return #members end

-- Local club-cache lookup only. Never issue a WHO query or a whisper probe.
-- Unknown/secret/mobile/offline data is not permission to send.
function Roster:BlockWhisper(name)
    if not loaded or not byName[name] then return end
    whisperBlocked[name]="event"
    OH:Fire("WHISPER_UNREACHABLE",name)
end

function Roster:CanWhisper(name)
    local member=loaded and OH.guild and byName[name]
    if not member or member.online~=true or not inGame(member.presence) or whisperBlocked[name] then return false end
    local clubId=guildClubId()
    if not clubId or inLockdown() or not C_Club.GetMemberInfo then return false end
    local ok,allowed=pcall(function()
        local info=C_Club.GetMemberInfo(clubId,member.memberId)
        if type(info)~="table" or not Util.Accessible(info,info.name,info.presence) or Util.FullName(info.name)~=name then return false end
        if info.presence==3 or info.presence==2 then whisperBlocked[name]="seenOffline" end
        return inGame(info.presence)
    end)
    return ok and allowed==true
end

function Roster:OnlineCount()
    return onlineCount
end

-- Race file and gender for icons; the addon bundle knows the gender.
function Roster:RaceAndSex(name)
    local member = byName[name]
    local record = OH.guild and OH.guild.records[name]
    local race = (record and record.race) or (member and member.raceFile)
    local sex = record and record.sex
    if not sex and member and member.guid and GetPlayerInfoByGUID then
        local ok, _, _, _, englishRace, guidSex = pcall(GetPlayerInfoByGUID, member.guid)
        if ok and guidSex then
            sex = guidSex
            race = race or englishRace
        end
    end
    return race, sex
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function Roster:OnGuildReady()
    loaded, sessionPrimed, onlineCount = false, false, 0
    members, byName, byMemberId, pendingLeft = {}, {}, {}, {}
    knownPresence={}; recentPresence={}; whisperBlocked={}; scheduledGuild=nil
    self:Request()
    scheduleRebuild(2)
    if not self.ticker then
        self.ticker = OH.Every(60, function()
            if OH.guild then Roster:Request() scheduleRebuild(2) end
        end)
    end
end

function Roster:OnGuildLeft()
    loaded, onlineCount = false, 0
    knownPresence={}; recentPresence={}; whisperBlocked={}; scheduledGuild=nil
    members, byName, byMemberId = {}, {}, {}
    OH:Fire("ROSTER_UPDATED")
end

OH:RegisterEvent("GUILD_ROSTER_UPDATE", function() if OH.guild then scheduleRebuild(1) end end)
OH:RegisterEvent("CLUB_MEMBER_UPDATED", function(_, clubId) if clubId == guildClubId() then scheduleRebuild(1) end end)
OH:RegisterEvent("CLUB_MEMBER_ADDED", function(_, clubId) if clubId == guildClubId() then scheduleRebuild(1) end end)
OH:RegisterEvent("CLUB_MEMBER_REMOVED", function(_, clubId) if clubId == guildClubId() then scheduleRebuild(1) end end)
OH:RegisterEvent("CLUB_MEMBERS_UPDATED", function(_, clubId) if clubId == guildClubId() then scheduleRebuild(1) end end)
OH:RegisterEvent("CLUB_MEMBER_PRESENCE_UPDATED", onPresence)
OH:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED", function() if OH.guild then scheduleRebuild(2) end end)
OH:RegisterEvent("PLAYER_ENTERING_WORLD", function() if OH.guild then scheduleRebuild(3) end end)
