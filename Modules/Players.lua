-- Ordenshalle: groups characters into players (main + twinks).
--
-- Priority: officer decision, explicit owner choice, account claim, note, self.
local _, OH = ...
local Players = OH:NewModule("Players")
local Util = OH.Util

local cache, cacheDirty = nil, true

local NOTE_PATTERNS = {
    "^%s*[Tt]winks?%s*[:%-]?%s*von%s+([^,;%(%)]+)",
    "^%s*[Tt]winks?%s*[:%-]%s*([^,;%(%)]+)",
    "^%s*[Aa]lts?%s*[:%-]?%s*von%s+([^,;%(%)]+)",
    "^%s*[Aa]lts?%s+of%s+([^,;%(%)]+)",
    "^%s*[Aa]lts?%s*[:%-]%s*([^,;%(%)]+)",
    "^%s*[Tt]%s*:%s*([^,;%(%)]+)",
    "^%s*[Mm]ain%s*[:%-]%s*([^,;%(%)]+)",
}
local function mainFromNote(note)
    if type(note) ~= "string" then return nil end
    for _, pattern in ipairs(NOTE_PATTERNS) do
        local name = note:match(pattern)
        if name then return Util.Trim(name) end
    end
end

local function memberByLooseName(text)
    if not text or text == "" then return nil end
    local exact = OH.Roster:Get(Util.FullName(text))
    if exact then return exact.name end
    local wanted, full, first, ambiguousFull, ambiguousFirst = Util.Lower(text)
    for _, member in ipairs(OH.Roster:All()) do
        if Util.Lower(member.name) == wanted or Util.Lower(Util.BaseName(member.name)) == wanted then
            if full then ambiguousFull = true end
            full = member.name
        end
        if Util.Lower(Util.FirstName(member.name)) == wanted then
            if first then ambiguousFirst = true end
            first = member.name
        end
    end
    if full then return not ambiguousFull and full or nil end
    return not ambiguousFirst and first or nil
end

function Players:OfficerLink(name)
    local guild = OH.guild
    if not guild then return nil end
    local entry = guild.linkEntries and guild.linkEntries[name]
    if entry then return entry end -- explicit reset also shadows old snapshots
    local legacy = guild.links
    local target = legacy and legacy.map and legacy.map[name]
    if type(target) == "string" then return { main = target, by = legacy.by, v = legacy.v, legacy = true } end
end

local function directMain(name, claims)
    local guild = OH.guild
    local entry = Players:OfficerLink(name)
    if entry and type(entry.main) == "string" and OH.Roster:Get(entry.main) then
        return entry.main, "officer", entry.by, entry.v
    end
    local record = guild.records[name]
    local claim = claims[name]
    -- An account-wide main change published by a different character supersedes
    -- an older self-choice from the same installation, not another account.
    if claim and record and type(record.accountKey)=="string" and record.accountKey==claim.accountKey
        and claim.epoch>(tonumber(record.mainAt) or 0) then
        return claim.owner,"account",claim.by,claim.epoch
    end
    if record and type(record.main) == "string" and OH.Roster:Get(record.main)
        and (record.main ~= name or record.mainChosen == true) then
        return record.main, "addon", name, record.v
    end
    if claim then return claim.owner, "account", claim.by, claim.epoch > 0 and claim.epoch or claim.v end
    local member = OH.Roster:Get(name)
    if member then
        local fromNote = memberByLooseName(mainFromNote(member.note)) or memberByLooseName(mainFromNote(member.onote))
        if fromNote and fromNote ~= name then return fromNote, "note" end
    end
    return name, "self"
end

local function rebuild()
    cache = { mainOf = {}, source = {}, details = {}, groups = {}, list = {} }
    if not OH.guild or not OH.Roster or not OH.Roster:IsLoaded() then return end

    -- Build account claims once; resolve conflicting claims deterministically.
    local claims, direct = {}, {}
    for owner, record in pairs(OH.guild.records) do
        local main=record.main
        local modern=type(record.accountKey)=="string" and record.mainChosen==true
        if OH.Roster:Get(owner) and type(record.alts)=="table" and type(main)=="string" and OH.Roster:Get(main)
            and (modern or main==owner) then
            local containsMain=false
            for _,alt in ipairs(record.alts) do if alt==main then containsMain=true break end end
            if containsMain or main==owner then
                for _,alt in ipairs(record.alts) do
                    if type(alt)=="string" and OH.Roster:Get(alt) then
                        local v=tonumber(record.v) or 0
                        local epoch=modern and (tonumber(record.mainAt) or 0) or 0
                        local old=claims[alt]
                        if not old or epoch>old.epoch or (epoch==old.epoch and (v>old.v or (v==old.v and owner<old.by))) then
                            claims[alt]={owner=main,by=owner,v=v,epoch=epoch,accountKey=record.accountKey}
                        end
                    end
                end
            end
        end
    end
    for _, member in ipairs(OH.Roster:All()) do
        local main, source, by, v = directMain(member.name, claims)
        direct[member.name] = { main = main, source = source, by = by, v = v }
    end
    for name, link in pairs(direct) do
        local visited, current = {}, name
        while direct[current] and direct[current].main ~= current and not visited[current] do
            visited[current] = true
            current = direct[current].main
        end
        if visited[current] or not direct[current] then
            cache.mainOf[name], cache.source[name] = name, "cycle"
            cache.details[name] = { source = "cycle" }
        else
            cache.mainOf[name], cache.source[name] = current, link.source
            cache.details[name] = link
        end
    end

    for _, member in ipairs(OH.Roster:All()) do
        local main = cache.mainOf[member.name]
        local group = cache.groups[main]
        if not group then
            group = { main = main, chars = {}, online = false, lastSeen = 0, level = 0 }
            cache.groups[main] = group
            cache.list[#cache.list + 1] = group
        end
        group.chars[#group.chars + 1] = member.name
        if member.online then
            group.online = true
            if not group.onlineChar or member.name == main then group.onlineChar = member.name end
        end
        group.lastSeen = math.max(group.lastSeen, member.lastSeen or 0)
        group.level = math.max(group.level, member.level or 0)
    end

    for _, group in ipairs(cache.list) do
        table.sort(group.chars, function(a, b)
            if a == b then return false end
            if a == group.main then return true end
            if b == group.main then return false end
            local ma, mb = OH.Roster:Get(a), OH.Roster:Get(b)
            if (ma.level or 0) == (mb.level or 0) then return a < b end
            return (ma.level or 0) > (mb.level or 0)
        end)
    end
end

local function data()
    if cacheDirty or not cache then
        rebuild()
        cacheDirty = false
    end
    return cache
end

function Players:Invalidate()
    cacheDirty = true
    OH:Fire("PLAYERS_UPDATED")
end

function Players:MainOf(name)
    return data().mainOf[name] or name
end

function Players:IsTwink(name)
    return self:MainOf(name) ~= name
end

function Players:LinkSource(name)
    return data().source[name] or "self"
end

function Players:LinkDetails(name)
    return data().details[name] or { source = "self" }
end

function Players:GroupOf(name)
    local d = data()
    return d.groups[d.mainOf[name] or name]
end

function Players:All()
    return data().list
end

function Players:Count()
    return #data().list
end

---------------------------------------------------------------------------
-- Our own account: which of our characters are in this guild, and the main.
---------------------------------------------------------------------------
function Players:AccountChars()
    local list = {}
    for name, info in pairs(OH.db.chars) do
        if info.guild == OH.guildKey then list[#list + 1] = name end
    end
    table.sort(list, function(a, b)
        return (OH.db.chars[a].level or 0) > (OH.db.chars[b].level or 0)
    end)
    return list
end

function Players:MyMain()
    local chosen = OH.db.mains[OH.guildKey]
    if chosen and OH.db.chars[chosen] and OH.db.chars[chosen].guild == OH.guildKey then return chosen end
    return nil
end

function Players:SetMyMain(name)
    if not OH.guild or not OH.db.chars[name] or OH.db.chars[name].guild~=OH.guildKey then return false end
    OH.db.mainEpochs=OH.db.mainEpochs or {}
    OH.db.mainEpochs[OH.guildKey]=math.max(Util.Now(),(OH.db.mainEpochs[OH.guildKey] or 0)+1)
    OH.db.mains[OH.guildKey] = name
    self:PublishOwn()
    return true
end

function Players:PublishOwn()
    if not OH.guild then return end
    local main = self:MyMain()
    OH.db.accountKeys=OH.db.accountKeys or {}
    OH.db.mainEpochs=OH.db.mainEpochs or {}
    if not OH.db.accountKeys[OH.guildKey] then
        OH.db.accountKeys[OH.guildKey]=tostring(Util.Now())..":"..tostring(math.random(100000000,999999999))..":"..tostring(math.random(100000000,999999999))
    end
    if main and not OH.db.mainEpochs[OH.guildKey] then OH.db.mainEpochs[OH.guildKey]=Util.Now() end
    OH.Sync:SetOwn("accountKey",OH.db.accountKeys[OH.guildKey])
    OH.Sync:SetOwn("mainAt",OH.db.mainEpochs[OH.guildKey] or 0)
    OH.Sync:SetOwn("main", main or OH.playerName)
    OH.Sync:SetOwn("mainChosen", main ~= nil)
    OH.Sync:SetOwn("alts", self:AccountChars())
    self:Invalidate()
end

local function registerSelf()
    local _, classFile = UnitClass("player")
    local _, raceFile = UnitRace("player")
    local info = OH.db.chars[OH.playerName] or {}
    info.class = classFile
    info.race = raceFile
    info.level = UnitLevel("player")
    info.guild = OH.guildKey
    info.seen = Util.Now()
    OH.db.chars[OH.playerName] = info
end

-- Level, XP (in 5 % steps, for the level race), race and gender for icons.
local function publishStats()
    if not OH.guild then return end
    local level = UnitLevel("player")
    local max = UnitXPMax("player") or 0
    local xp = max > 0 and math.floor((UnitXP("player") or 0) / max * 20) * 5 or nil
    local _, raceFile = UnitRace("player")
    OH.Sync:SetOwn("lvl", level)
    OH.Sync:SetOwn("xp", xp)
    OH.Sync:SetOwn("race", raceFile)
    OH.Sync:SetOwn("sex", UnitSex("player"))
end

function Players:OnGuildReady()
    registerSelf()
    self:PublishOwn()
    publishStats()
end

OH:RegisterEvent("PLAYER_XP_UPDATE", function()
    if OH.guild then OH.Debounce("Players.xp", 90, publishStats) end
end)

function Players:OnGuildLeft()
    local info = OH.db.chars[OH.playerName]
    if info then info.guild = nil end
    self:Invalidate()
end

function Players:OnInit()
    local function dirty() Players:Invalidate() end
    OH:Listen("ROSTER_UPDATED", dirty)
    OH:Listen("RECORD_UPDATED", dirty)
    OH:Listen("LINKS_UPDATED", dirty)
end

OH:RegisterEvent("PLAYER_LEVEL_UP", function(_, level)
    local info = OH.playerName and OH.db and OH.db.chars[OH.playerName]
    if info then info.level = level end
    OH.After(1, publishStats)
end)

-- Officer links for members without the addon.
function Players:SetOfficerLink(alt, main)
    if not OH.Permissions:Me("links") or not OH.guild or not OH.Roster:IsLoaded() then return false end
    if not OH.Roster:Get(alt) then return false end
    if main ~= nil and main ~= alt then
        if not OH.Roster:Get(main) or self:MainOf(main) == alt or self:IsTwink(main) then
            Util.Print("Bitte einen anderen, eigenständigen Main auswählen.")
            return false
        end
    end
    local saved=OH.Sync:SetLink(alt, main)
    if not saved then Util.Print("Zuordnung nicht gespeichert: Prüfe die konfigurierten Offiziersränge.") end
    return saved
end

Players._mainFromNote = mainFromNote
