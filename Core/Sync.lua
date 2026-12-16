-- Ordenshalle: guild-wide data sync without a server.
--
-- Every character owns one "bundle" (profile, twinks, professions, level ...)
-- and one recipe list. Owners broadcast their own data to the guild when it
-- changes. Data of offline members is passed along between online addons:
-- on login we greet the guild, pick up to three peers and exchange
-- digests with it, so both sides end up with the newest version of everything.
-- Versions are server timestamps; versions and direct-source precedence determine updates.
--
-- Message kinds (field t) on this prefix, keep them unique:
--   H hello, I hello reply, Q/Q2 digest exchange, B bundle, R recipes,
--   E chronicle events, K bank, G guild config, L alt links, O officer notes,
--   OQ officer note digest (officer channel only),
--   D ding (Herald), GS group search (GroupSearch).
local _, OH = ...
local Sync = OH:NewModule("Sync")
local Util, Comm, Serialize = OH.Util, OH.Comm, OH.Serialize

local PREFIX = "Gildenhalle3"
local PROTOCOL = 3
local function versionNumber(value)
    if type(value)~="string" then return nil end
    local a,b,c=value:match("^(%d+)%.(%d+)%.(%d+)$")
    if a then return tonumber(a)*1000000+tonumber(b)*1000+tonumber(c) end
end
local V,P=OH.Validation,OH.Permissions
Sync.protocol=PROTOCOL
Sync.pending={}
Sync.health={acked=0,failed=0,retries=0,rejected=0,conflicts=0}
Sync.receivedIDs={}
Sync.sequence=0
local rawSend=Comm.Send
local reliableKinds={B=true,R=true,J=true,E=true,G=true,K=true,Q=true,Q2=true,DL=true,DA=true,DW=true,DR=true,DPR=true}
local function transmit(msg,channel,target,urgent,onDone)
    msg.pv=PROTOCOL
    if channel=="WHISPER" and Comm.CanWhisper then
        target=Util.FullName(target)
        if not Comm:CanWhisper(target) then return false end
    end
    if channel~="WHISPER" or not reliableKinds[msg.t] then
        local guard
        if channel=="OFFICER" then
            local guild,key=OH.guild,OH.guildKey
            guard=function()
                if OH.guild~=guild or OH.guildKey~=key or not P:Me("notesRead") then return false end
                if msg.t=="O" then return type(msg.r)=="table" and P:Can(msg.r.by,"notesWrite") and OH.Roster:Get(msg.o)~=nil end
                return msg.t=="OQ"
            end
        end
        local ok=rawSend(Comm,PREFIX,msg,channel,target,urgent,onDone,guard)
        if not ok then Sync.health.failed=Sync.health.failed+1 end
        return ok
    end
    if Util.Count(Sync.pending)>=2500 then Sync.health.failed=Sync.health.failed+1 return false end
    Sync.sequence=Sync.sequence+1
    local id=tostring(Util.Now())..":"..tostring(math.floor(GetTime()*1000))..":"..tostring(Sync.sequence)
    msg.mid=id
    local ok,encoded=pcall(Serialize.Encode,msg)
    if not ok or #encoded>101560 then Sync.health.failed=Sync.health.failed+1 return false end
    local entry={msg=Serialize.Decode(encoded),target=target,attempt=0,queued=true,urgent=urgent,created=GetTime()}
    Sync.pending[id]=entry
    return Sync:TrySend(id,entry)
end
function Sync:TrySend(id,entry)
    entry.attempt=entry.attempt+1 entry.queued=true entry.at=nil
    local ok,reason=rawSend(Comm,PREFIX,entry.msg,"WHISPER",entry.target,entry.urgent,function(success,why)
        if Sync.pending[id]~=entry then return end
        if not success and why=="TARGET_UNAVAILABLE" then
            Sync.pending[id]=nil; Sync.health.failed=Sync.health.failed+1; return
        end
        entry.queued=false entry.at=GetTime()
        if not success then entry.at=entry.at-90 end
    end)
    if not ok then
        if reason=="TARGET_UNAVAILABLE" then
            if Sync.pending[id]==entry then Sync.pending[id]=nil; Sync.health.failed=Sync.health.failed+1 end
        else entry.queued=false entry.at=GetTime()-90 end
    end
    return ok
end
function Sync:CancelKinds(...)
    local kinds={} for i=1,select("#",...) do kinds[select(i,...)]=true end
    for id,p in pairs(self.pending) do if kinds[p.msg.t] then self.pending[id]=nil end end
    Comm:DiscardKind(...)
end
function Sync:CancelTarget(name)
    for id,entry in pairs(self.pending) do
        if entry.target==name then
            self.pending[id]=nil; self.health.failed=self.health.failed+1
            if Comm.DiscardID then Comm:DiscardID(id) end
        end
    end
end
function Sync:Tick()
    local now=GetTime()
    if Comm.Prune then Comm:Prune() end
    local checked={}
    for id,entry in pairs(self.pending) do
        if Comm.CanWhisper and checked[entry.target]==nil then checked[entry.target]=Comm:CanWhisper(entry.target) end
        if checked[entry.target]==false then
            self.pending[id]=nil; self.health.failed=self.health.failed+1
            if Comm.DiscardID then Comm:DiscardID(id) end
        elseif entry.queued and now-entry.created>1800 then
            self.pending[id]=nil self.health.failed=self.health.failed+1
            if Comm.DiscardID then Comm:DiscardID(id) end
        elseif not entry.queued and entry.at and now-entry.at>=90 then
            if entry.attempt>=3 or not OH.Roster:Get(entry.target) or not OH.Roster:Get(entry.target).online then
                self.pending[id]=nil self.health.failed=self.health.failed+1
                local peer=self.peers[entry.target] or {} peer.failed=(peer.failed or 0)+1 self.peers[entry.target]=peer
            elseif Comm:Pending(PREFIX)<100 then
                self.health.retries=self.health.retries+1 self:TrySend(id,entry)
            end
        end
    end
    for id,at in pairs(self.receivedIDs) do if now-at>600 then self.receivedIDs[id]=nil end end
    OH:Fire("SYNC_STATUS")
end
Sync.PREFIX = PREFIX

local MAX_EVENTS = 600
local EVENT_RESEND_WINDOW = 2 * 86400
local MAX_EVENTS_PER_SYNC = 150
local MAX_FUTURE = 600

Sync.peers = {}          -- [name] = { ver, seen } for addon users seen this session
local candidates         -- replies to our hello while we choose a sync partner
local heardEvents = {}   -- [key] = true once someone else announced that event
local heardNotes = {}    -- [name] = { v, at }: last officer note seen on the officer channel

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function store() return OH.guild end

local function sanitize(value, depth)
    depth = depth or 0
    local kind = type(value)
    if kind == "string" then return Util.Clip(value, 2000) end
    if kind ~= "table" then return value end
    if depth > 6 then return nil end
    local clean, count = {}, 0
    for key, item in pairs(value) do
        count = count + 1
        if count > 10000 then return nil end
        if type(key) == "string" then key = Util.Clip(key, 120) end
        if key ~= nil then clean[key] = sanitize(item, depth + 1) end
    end
    return clean
end

local function validVersion(v)
    return type(v) == "number" and v > 0 and v <= Util.Now() + MAX_FUTURE
end

local function validOwner(owner)
    return V.Name(owner)
end

local function markPeer(name, version)
    local peer = Sync.peers[name] or {}
    peer.seen = Util.Now()
    if type(version)=="string" then
        peer.ver = Util.Clip(version,32)
        local incoming,own=versionNumber(peer.ver),versionNumber(OH.version)
        if incoming and own and incoming>own and incoming>(Sync.warnedVersion or 0) then
            Sync.warnedVersion=incoming
            Util.Print("Neuere Ordenshalle-Version beobachtet: "..peer.ver..". Bitte Update bei der Gildenleitung prüfen.")
        end
    end
    Sync.peers[name] = peer
    OH:Fire("SYNC_STATUS")
end

function Sync:RecordCount()
    local guild = store()
    if not guild then return 0 end
    return Util.Count(guild.records) + Util.Count(guild.recipes) + #guild.events
end

local function nextVersion(old)
    local now = Util.Now()
    if old and old >= now then return old + 1 end
    return now
end

---------------------------------------------------------------------------
-- Own data
---------------------------------------------------------------------------
function Sync:OwnBundle()
    local guild = store()
    if not guild or not OH.playerName then return nil end
    local bundle = guild.records[OH.playerName]
    if not bundle then
        bundle = { v = 0 }
        guild.records[OH.playerName] = bundle
    end
    return bundle
end

-- Modules publish their slice of our bundle here; unchanged values cost nothing.
function Sync:SetOwn(key, value)
    local bundle = self:OwnBundle()
    if not bundle then return end
    local before = bundle[key] ~= nil and Serialize.Encode(bundle[key]) or nil
    local after = value ~= nil and Serialize.Encode(value) or nil
    if before == after then return end
    bundle[key] = value
    bundle.ver = OH.version
    bundle.v = nextVersion(bundle.v)
    OH:Fire("RECORD_UPDATED", OH.playerName)
    OH.Debounce("Sync.broadcastOwn", 4, function() Sync:BroadcastOwn() end)
end

function Sync:BroadcastOwn()
    local bundle = self:OwnBundle()
    if not bundle or bundle.v == 0 then return end
    if bundle.ver~=OH.version then bundle.ver=OH.version bundle.v=nextVersion(bundle.v) end
    transmit({ t = "B", o = OH.playerName, r = bundle }, "GUILD")
end

function Sync:SetOwnRecipes(professions)
    local guild = store()
    if not guild then return end
    local current = guild.recipes[OH.playerName]
    local encoded = Serialize.Encode(professions)
    if current and Serialize.Encode(current.p or {}) == encoded then return end
    local record = { v = nextVersion(current and current.v), p = professions }
    guild.recipes[OH.playerName] = record
    OH:Fire("RECIPES_UPDATED", OH.playerName)
    OH.Debounce("Sync.broadcastRecipes", 6, function()
        if store()==guild then transmit({ t = "R", o = OH.playerName, r = guild.recipes[OH.playerName] }, "GUILD") end
    end)
end

---------------------------------------------------------------------------
-- Chronicle events (shared log; every fact has a unique key)
---------------------------------------------------------------------------
local function insertEvent(guild, event)
    if guild.eventKeys[event.k] then return false end
    guild.eventKeys[event.k] = true
    local events = guild.events
    local position = #events + 1
    while position > 1 and (events[position - 1].t or 0) > event.t do position = position - 1 end
    table.insert(events, position, event)
    while #events > MAX_EVENTS do
        local removed = table.remove(events, 1)
        guild.eventKeys[removed.k] = nil
    end
    return true
end

local function validEvent(event)
    return type(event) == "table" and type(event.k) == "string" and #event.k < 120
        and validVersion(event.t) and V.Event(event)
end

-- Adds an observed event. Several members usually observe the same thing,
-- so we wait a moment and only announce it if nobody else did.
function Sync:AddEvent(event, announce)
    local guild = store()
    if not guild or not validEvent(event) then return false end
    event.by = event.by or OH.playerName
    if not insertEvent(guild, event) then return false end
    OH:Fire("EVENTS_ADDED", { event })
    if announce then
        OH.After(1 + math.random() * 6, function()
            if store() ~= guild or heardEvents[event.k] then return end
            heardEvents[event.k] = true
            transmit({ t = "E", l = { event } }, "GUILD")
        end)
    end
    return true
end

function Sync:HasEvent(key)
    local guild = store()
    return guild ~= nil and guild.eventKeys[key] == true
end

---------------------------------------------------------------------------
-- Shared guild-level records (bank, config, links, officer notes)
---------------------------------------------------------------------------
function Sync:SetShared(kind, record)
    local guild = store()
    if not guild or kind~="G" or not OH.Guild:AmIGuildMaster() or not V.Config(record) then return false end
    local field = "config"
    local old = guild[field]
    record.v = nextVersion(old and old.v)
    record.by = OH.playerName
    guild[field] = record
    OH.Maintenance:Audit("Konfiguration geändert",field)
    OH:Fire(({ K = "BANK_UPDATED", G = "CONFIG_UPDATED", L = "LINKS_UPDATED" })[kind])
    transmit({ t = kind, r = record }, "GUILD")
    return true
end

-- Version 0.2: independent officer decisions, including explicit self and reset.
local function newerLink(a, b)
    if not b then return true end
    if a.v ~= b.v then return a.v > b.v end
    if a.by ~= b.by then return a.by > b.by end
    return tostring(a.main) > tostring(b.main)
end

function Sync:SetLink(name, main)
    local guild = store()
    if not guild or not P:Me("links") then return false end
    if not validOwner(name) or not OH.Roster:Get(name) or (main~=nil and (not validOwner(main) or not OH.Roster:Get(main))) then return false end
    guild.linkEntries = guild.linkEntries or {}
    local previous = guild.linkEntries[name]
    local entry = { main = main or false, v = nextVersion(previous and previous.v), by = OH.playerName }
    guild.linkEntries[name] = entry
    OH.Maintenance:Audit("Main-Zuordnung",name,OH.playerName,tostring(entry.main))
    OH:Fire("LINKS_UPDATED")
    transmit({ t = "J", o = name, r = entry }, "GUILD")
    return true
end

local function sendLinks(target, digest, onlyOwn)
    local guild = store()
    if not guild or not P:Me("links") then return end
    for name, entry in pairs(guild.linkEntries or {}) do
        local old = type(digest) == "table" and digest[name]
        if OH.Roster:Get(name) and (entry.main==false or OH.Roster:Get(entry.main)) and (not onlyOwn or entry.by == OH.playerName) and (type(old) ~= "table" or not validVersion(old.v) or not validOwner(old.by) or newerLink(entry, old)) then
            transmit({ t = "J", o = name, r = entry }, "WHISPER", target)
        end
    end
end

function Sync:SetOfficerNote(name, text)
    local guild = store()
    if not guild or not P:Me("notesWrite") or not OH.Roster:Get(name) then return false end
    local old = guild.onotes[name]
    local note = { v = nextVersion(old and old.v), by = OH.playerName, x = Util.Clip(text, 2000) }
    guild.onotes[name] = note
    OH.Maintenance:Audit("Offiziersnotiz geändert",name)
    heardNotes[name] = { v = note.v, at = GetTime() }
    OH:Fire("ONOTES_UPDATED", name)
    transmit({ t = "O", o = name, r = note }, "OFFICER")
end

---------------------------------------------------------------------------
-- Accepting data from others
---------------------------------------------------------------------------
local accept = {}

accept.B = function(guild, data, sender, channel)
    local owner, record = data.o, data.r
    if not validOwner(owner) or type(record) ~= "table" or not validVersion(record.v) then return false end
    if channel ~= "WHISPER" and owner ~= sender then return false end
    if not OH.Roster:Get(owner) or not V.Bundle(record) then return false end
    if owner==OH.playerName then return true end
    local current = guild.records[owner]
    local direct=sender==owner
    guild.sources=guild.sources or {} guild.sources["records"]=guild.sources["records"] or {}
    local source=guild.sources["records"][owner]
    if current and current.v>record.v and not (direct and source~="direct") then return true end
    if current and current.v==record.v then
        if Serialize.Encode(current)==Serialize.Encode(record) then if direct then guild.sources[data.t=="B" and "records" or "recipes"][owner]="direct" end return true end
        Sync.health.conflicts=Sync.health.conflicts+1
        if not direct then return false end
    end
    if not direct and source=="direct" and current and OH.Roster:Get(owner).online then return false end
    guild.records[owner] = sanitize(record)
    guild.sources["records"][owner]=direct and "direct" or "relay"
    OH:Fire("RECORD_UPDATED", owner)
end

accept.R = function(guild, data, sender, channel)
    local owner, record = data.o, data.r
    if not validOwner(owner) or type(record) ~= "table" or not validVersion(record.v) then return false end
    if channel ~= "WHISPER" and owner ~= sender then return false end
    if not OH.Roster:Get(owner) or not V.Recipes(record) then return false end
    if owner==OH.playerName then return true end
    local current = guild.recipes[owner]
    local direct=sender==owner
    guild.sources=guild.sources or {} guild.sources["recipes"]=guild.sources["recipes"] or {}
    local source=guild.sources["recipes"][owner]
    if current and current.v>record.v and not (direct and source~="direct") then return true end
    if current and current.v==record.v then
        if Serialize.Encode(current)==Serialize.Encode(record) then if direct then guild.sources[data.t=="B" and "records" or "recipes"][owner]="direct" end return true end
        Sync.health.conflicts=Sync.health.conflicts+1
        if not direct then return false end
    end
    if not direct and source=="direct" and current and OH.Roster:Get(owner).online then return false end
    guild.recipes[owner] = {v=record.v,p=sanitize(record.p)}
    guild.sources["recipes"][owner]=direct and "direct" or "relay"
    OH:Fire("RECIPES_UPDATED", owner)
end

accept.E = function(guild, data, sender, channel)
    if type(data.l) ~= "table" or #data.l>8 then return false end
    local added = {}
    local count=0
    for k,event in pairs(data.l) do
        count=count+1
        if not V.Number(k,1,8,true) or not validEvent(event) or (channel~="WHISPER" and event.by~=sender) or (event.ty=="note" and event.n~=event.by) then return false end
    end
    if count~=#data.l then return false end
    for _, event in ipairs(data.l) do
        if validEvent(event) then
            heardEvents[event.k] = true
            event = sanitize(event)
            if insertEvent(guild, event) then added[#added + 1] = event end
        end
    end
    if #added > 0 then OH:Fire("EVENTS_ADDED", added) end
end

accept.G = function(guild,data,sender,channel)
    local record=data.r
    if not V.Config(record) or not validVersion(record.v) or not OH.Guild:IsGuildMaster(record.by) then return false end
    -- Only the guild master can originate a policy. No third-party relay.
    if sender~=record.by then return false end
    if guild.config and guild.config.v>=record.v then return true end
    guild.config=sanitize(record)
    OH.Maintenance:Audit("Konfiguration empfangen","config",sender)
    OH:Fire("CONFIG_UPDATED")
    return true
end
accept.K = function(guild,data,sender,channel)
    if not OH.Guild:IsGuildMaster(sender) or not guild.config or data.policy~=guild.config.v then return false end
    local tab,r=data.tab,data.r
    if not V.Number(tab,1,8,true) or not P:PublicTab(tab) or not V.BankTab(r) or r.by~=sender or not validVersion(r.at) then return false end
    guild.bank=guild.bank or {tabs={},by=sender,v=0,money=0,policy=data.policy}
    local previous=guild.bank.tabs[tab]
    if not previous or r.at>=previous.at then guild.bank.tabs[tab]=sanitize(r) end
    guild.bank.v=math.max(guild.bank.v,r.at) guild.bank.by=sender
    OH:Fire("BANK_UPDATED")
    return true
end
function Sync:PublishBankTab(tab,r)
    if not OH.Guild:AmIGuildMaster() or not P:PublicTab(tab) or not V.BankTab(r) then return false end
    local guild=store()
    if not guild or not guild.config then return false end
    local msg={t="K",tab=tab,r=r,policy=guild.config.v}
    accept.K(guild,msg,OH.playerName,"GUILD")
    return transmit(msg,"GUILD")
end
accept.J = function(guild, data, sender, channel)
    local name, entry = data.o, data.r
    if not OH.Roster:IsLoaded() or not P:Can(sender,"links") then return false end
    if not validOwner(name) or type(entry) ~= "table" or not validVersion(entry.v) or not validOwner(entry.by) then return false end
    if not OH.Roster:Get(name) or (entry.main ~= false and (not validOwner(entry.main) or not OH.Roster:Get(entry.main))) then return false end
    if not P:Can(entry.by,"links") then return false end
    if channel ~= "WHISPER" and (channel ~= "GUILD" or sender ~= entry.by) then return false end
    guild.linkEntries = guild.linkEntries or {}
    local clean = { main = entry.main, by = entry.by, v = entry.v }
    local current=guild.linkEntries[name]
    if current and current.v==clean.v and current.main~=clean.main then Sync.health.conflicts=Sync.health.conflicts+1 end
    if newerLink(clean, guild.linkEntries[name]) then
        guild.linkEntries[name] = clean
        OH.Maintenance:Audit("Main-Zuordnung empfangen",name,entry.by,tostring(entry.main))
        OH:Fire("LINKS_UPDATED")
    end
end

-- All online officers can repair missing independent decisions on demand.
accept.JQ = function(guild, data, sender, channel)
    if channel ~= "GUILD" or not OH.Roster:IsLoaded() or not OH.Roster:Get(sender) then return end
    sendLinks(sender, data.d)
end

-- Officer notes travel only on the OFFICER channel: the server decides who may
-- read it, not our (synced, therefore forgeable) idea of officer ranks.
accept.O = function(guild, data, sender, channel)
    if channel ~= "OFFICER" or not P:Me("notesRead") then return end
    local name, note = data.o, data.r
    if not validOwner(name) or not OH.Roster:Get(name) or type(note) ~= "table" or not validVersion(note.v) or type(note.x)~="string" or #note.x>2000 or not validOwner(note.by) or not P:Can(note.by,"notesWrite") or not P:Can(sender,"notesRead") then return false end
    heardNotes[name] = { v = note.v, at = GetTime() }
    local current = guild.onotes[name]
    if current and current.v >= note.v then return end
    guild.onotes[name] = {v=note.v,by=note.by,x=Util.Clip(note.x,2000)}
    OH.Maintenance:Audit("Offiziersnotiz empfangen",name,note.by)
    OH:Fire("ONOTES_UPDATED", name)
end

-- An officer logging in asks the officer channel for newer notes. The other
-- officers wait a moment and only send what nobody has sent meanwhile.
accept.OQ = function(guild, data, sender, channel)
    if channel ~= "OFFICER" or not P:Me("notesRead") or not P:Can(sender,"notesRead") or type(data.d) ~= "table" then return end
    local theirs, asked = data.d, GetTime()
    OH.After(1 + math.random() * 4, function()
        if store()~=guild or not P:Me("notesRead") then return end
        for name, note in pairs(guild.onotes) do
            -- Skip what the asker has, or what another officer sent since the question.
            local heard = heardNotes[name]
            local answered = heard and heard.at >= asked and heard.v >= note.v
            if OH.Roster:Get(name) and P:Can(note.by,"notesWrite") and note.v > (tonumber(theirs[name]) or 0) and not answered then
                heardNotes[name] = { v = note.v, at = GetTime() }
                transmit({ t = "O", o = name, r = note }, "OFFICER")
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Handshake: hello -> replies -> digest exchange with up to three peers
---------------------------------------------------------------------------
function Sync:Digest()
    local guild = store()
    local digest = { b = {}, r = {}, e = 0, j = guild.linkEntries or {} }
    for owner, record in pairs(guild.records) do if OH.Roster:Get(owner) then digest.b[owner] = record.v end end
    for owner, record in pairs(guild.recipes) do if OH.Roster:Get(owner) then digest.r[owner] = record.v end end
    local last = guild.events[#guild.events]
    digest.e = last and last.t or 0
    digest.k = {}
    for index,tab in pairs(guild.bank and guild.bank.tabs or {}) do if guild.config and guild.bank.policy==guild.config.v and P:PublicTab(index) then digest.k[index]=tab.at end end
    digest.g = guild.config and guild.config.v or 0
    digest.l = guild.links and guild.links.v or 0
    return digest
end

-- Sends `target` everything we know that is newer than its digest.
function Sync:SendNewer(target, digest)
    local guild = store()
    if not guild or type(digest) ~= "table" then return end
    if OH.Guild:AmIGuildMaster() and guild.config and guild.config.by==OH.playerName and guild.config.v>(tonumber(digest.g) or 0) then
        transmit({t="G",r=guild.config},"WHISPER",target,true)
    end
    local b = type(digest.b) == "table" and digest.b or {}
    local r = type(digest.r) == "table" and digest.r or {}

    for owner, record in pairs(guild.records) do
        if OH.Roster:Get(owner) and record.v and record.v > (tonumber(b[owner]) or 0) then
            transmit({ t = "B", o = owner, r = record }, "WHISPER", target)
        end
    end
    for owner, record in pairs(guild.recipes) do
        if OH.Roster:Get(owner) and record.v and record.v > (tonumber(r[owner]) or 0) then
            transmit({ t = "R", o = owner, r = record }, "WHISPER", target)
        end
    end

    sendLinks(target, digest.j)

    local since = digest.full==true and 0 or ((tonumber(digest.e) or 0) - EVENT_RESEND_WINDOW)
    local eventLimit=digest.full==true and MAX_EVENTS or MAX_EVENTS_PER_SYNC
    local batch, total = {}, 0
    for i = #guild.events, 1, -1 do
        local event = guild.events[i]
        if event.t <= since or total >= eventLimit then break end
        batch[#batch + 1] = event
        total = total + 1
        if #batch == 8 then
            transmit({ t = "E", l = batch }, "WHISPER", target)
            batch = {}
        end
    end
    if #batch > 0 then transmit({ t = "E", l = batch }, "WHISPER", target) end

    if OH.Guild:AmIGuildMaster() and guild.config and guild.config.by==OH.playerName then
        for index,tab in pairs(guild.bank and guild.bank.tabs or {}) do
            local old=type(digest.k)=="table" and tonumber(digest.k[index]) or 0
            if guild.bank.policy==guild.config.v and P:PublicTab(index) and tab.at>(old or 0) then transmit({t="K",tab=index,r=tab,policy=guild.config.v},"WHISPER",target) end
        end
    end
end

function Sync:RequestPeer(name)
    local member=OH.Roster:Get(name)
    if not store() or not member or not member.online or name==OH.playerName then return false end
    local digest=self:Digest() digest.b[name]=nil digest.r[name]=nil
    return transmit({t="Q",d=digest},"WHISPER",name,true)
end

function Sync:Hello(full)
    if not store() then return false,"SYNC_NO_GUILD" end
    if candidates then return false,"SYNC_BUSY" end
    if not OH.Roster:IsLoaded() or not OH.Roster:Get(OH.playerName) then
        if OH.Roster.Request then OH.Roster:Request() end
        return false,"SYNC_WAIT_ROSTER"
    end
    candidates = {}
    local current,guild=candidates,store()
    self.fullRequested=full==true
    self.discoveryState="SYNC_DISCOVERING"
    local function finish(success)
        if store()~=guild or candidates~=current then return end
        if not success then
            candidates=nil; self.fullRequested=false; self.discoveryState="SYNC_SEND_FAILED"; OH:Fire("SYNC_STATUS"); return
        end
        OH.After(8,function() if store()==guild and candidates==current then Sync:ChoosePartner() end end)
    end
    if not transmit({t="H",ver=OH.version,n=self:RecordCount()},"GUILD",nil,true,finish) then finish(false) end
    if candidates~=current then return false,"SYNC_SEND_FAILED" end
    -- Watchdog also covers clients where the queued message never completes.
    OH.After(120,function() if store()==guild and candidates==current then finish(false) end end)
    OH:Fire("SYNC_STATUS")
    self:BroadcastOwn()
    local recipes=guild.recipes[OH.playerName]
    if recipes and V.Recipes(recipes) then transmit({t="R",o=OH.playerName,r=recipes},"GUILD") end
    transmit({ t = "JQ", d = guild.linkEntries or {} }, "GUILD")
    -- The guild master re-announces the config, so nobody depends on relays.
    if OH.Guild:AmIGuildMaster() and guild.config and guild.config.by == OH.playerName then
        transmit({ t = "G", r = guild.config }, "GUILD")
    end
    if P:Me("notesRead") then
        local digest = {}
        for name, note in pairs(guild.onotes) do digest[name] = note.v end
        transmit({ t = "OQ", d = digest }, "OFFICER")
    end
    return true,"SYNC_DISCOVERING"
end

function Sync:Manual(full)
    local ok,reason=self:Hello(full)
    if reason=="SYNC_WAIT_ROSTER" then self.waitForRoster={full=full==true} end
    if ok then
        for _,module in ipairs({"Economy","Management","RaidEvents","Community"}) do
            local m=OH[module]; if m and m.Request then OH.SafeCall(m.Request,m) end
        end
    end
    return ok,reason
end

function Sync:ChoosePartner()
    local list = candidates
    candidates = nil
    self.partners={} self.partner=nil
    if not list or #list==0 then
        list={}
        -- A hello reply may be delayed or dropped. Only previously observed online peers qualify.
        for name,peer in pairs(self.peers) do local member=OH.Roster:Get(name)
            if name~=OH.playerName and member and member.online and peer.seen and Util.Now()-peer.seen<600 then list[#list+1]={name=name,n=0} end
        end
    end
    if #list==0 then self.fullRequested=false; self.discoveryState="SYNC_NO_PEERS"; OH:Fire("SYNC_STATUS"); return end
    self.discoveryState="SYNC_PARTNERS"
    table.sort(list,function(a,b)
        local ga,gb=OH.Guild:IsGuildMaster(a.name),OH.Guild:IsGuildMaster(b.name)
        if ga~=gb then return ga end
        if a.n~=b.n then return a.n>b.n end return a.name<b.name
    end)
    local guild=store() local used={} self.partners={}
    for _,candidate in ipairs(list) do
        if not used[candidate.name] and #self.partners<3 then
            used[candidate.name]=true self.partners[#self.partners+1]=candidate.name
        end
    end
    self.partner=self.partners[1]
    local full=self.fullRequested self.fullRequested=false
    for i,name in ipairs(self.partners) do
        local index,target=i,name
        OH.After((index-1)*12,function() if store()==guild then
            local digest=(full and index==1) and {b={},r={},j={},e=0,k={},g=0,full=true} or self:Digest()
            transmit({t="Q",d=digest},"WHISPER",target,true)
        end end)
    end
    if self.partner then OH:Fire("SYNC_PARTNER",self.partner) end
    OH:Fire("SYNC_STATUS")
end

local function dispatch(data, sender, channel)
    if type(data) ~= "table" or type(data.t) ~= "string" then return end
    local guild = store()
    if not guild then return end
    -- Whispers are only taken from current guild members.
    if not (OH.Roster:IsLoaded() and OH.Roster:Get(sender)) then return false end
    markPeer(sender, data.ver)

    local kind = data.t
    if (kind=="J" or kind=="JQ") and not OH.Roster:IsLoaded() then return end
    if kind == "H" then
        OH.After(0.3 + math.random() * 2.5, function()
            if store()==guild then transmit({ t = "I", ver = OH.version, n = Sync:RecordCount() }, "WHISPER", sender, true) end
        end)
        OH:Fire("PEER_HELLO", sender)
    elseif kind == "I" then
        if candidates and #candidates<200 then candidates[#candidates + 1] = { name = sender, n = math.max(0,math.min(100000,tonumber(data.n) or 0)) } end
    elseif kind == "Q" then
        Sync:SendNewer(sender, data.d)
        transmit({ t = "Q2", d = Sync:Digest() }, "WHISPER", sender)
        OH:Fire("SYNC_REQUEST", sender)
    elseif kind == "Q2" then
        Sync:SendNewer(sender, data.d)
    elseif accept[kind] then
        return accept[kind](guild, data, sender, channel)
    elseif kind=="D" or kind=="GS" or kind=="DL" or kind=="DQ" or kind=="DA" or kind=="DW" or kind=="DR" or kind=="DPR" then
        OH:Fire("SYNC_MESSAGE", kind, data, sender, channel)
    else return false end
    return true
end

local function onMessage(data,sender,channel)
    if not store() or not OH.Roster:IsLoaded() or not OH.Roster:Get(sender) or type(data)~="table" or type(data.t)~="string" then return end
    if data.pv~=PROTOCOL then Sync.health.rejected=Sync.health.rejected+1 return end
    if channel~="GUILD" and channel~="WHISPER" and channel~="OFFICER" then return end
    local t=data.t
    if (t=="O" or t=="OQ")~=(channel=="OFFICER") then return end
    if (t=="Q" or t=="Q2" or t=="I" or t=="A") and channel~="WHISPER" then return end
    if t=="A" then
        local entry=type(data.id)=="string" and Sync.pending[data.id]
        if entry and entry.target==sender then
            Sync.pending[data.id]=nil
            if Comm.DiscardID then Comm:DiscardID(data.id) end
            local peer=Sync.peers[sender] or {} peer.seen=Util.Now() Sync.peers[sender]=peer
            if data.ok==true then Sync.health.acked=Sync.health.acked+1 peer.acked=(peer.acked or 0)+1 else Sync.health.rejected=Sync.health.rejected+1 peer.failed=(peer.failed or 0)+1 end
            Sync.lastAck=Util.Now() OH:Fire("SYNC_STATUS")
        end
        return
    end
    if (t=="Q" or t=="Q2") and type(data.d)~="table" then return end
    local id=channel=="WHISPER" and reliableKinds[t] and type(data.mid)=="string" and #data.mid<=64 and data.mid
    local key=id and (sender..":"..id)
    if key and Sync.receivedIDs[key] then
        transmit({t="A",id=id,ok=true},"WHISPER",sender,true) return
    end
    local ok,result=pcall(dispatch,data,sender,channel)
    local accepted=ok and result~=false
    if not accepted then Sync.health.rejected=Sync.health.rejected+1 end
    if key then
        if accepted and Util.Count(Sync.receivedIDs)<10000 then Sync.receivedIDs[key]=GetTime() end
        transmit({t="A",id=id,ok=accepted},"WHISPER",sender,true)
    end
    if accepted then Sync.lastReceived=Util.Now() end
    OH:Fire("SYNC_STATUS")
end
function Sync:Send(data, channel, target, urgent)
    return transmit(data, channel, target, urgent)
end

function Sync:OnInit()
    OH:Listen("MEMBER_OFFLINE",function(name) Sync:CancelTarget(name) end)
    OH:Listen("WHISPER_UNREACHABLE",function(name) Sync:CancelTarget(name) end)
    OH:Listen("ROSTER_UPDATED",function()
        if Comm.CanWhisper then
            local checked={}
            for _,entry in pairs(Sync.pending) do
                if checked[entry.target]==nil then checked[entry.target]=Comm:CanWhisper(entry.target) end
            end
            for name,allowed in pairs(checked) do if not allowed then Sync:CancelTarget(name) end end
        end
        if Sync.waitForRoster and OH.Roster:IsLoaded() and OH.Roster:Get(OH.playerName) then
            local full=Sync.waitForRoster.full; Sync.waitForRoster=nil; Sync:Manual(full)
        end
    end)
    Comm:Register(PREFIX, onMessage)
    Comm:Register("Gildenhalle",function(data,sender)
        if store() and OH.Roster:IsLoaded() and OH.Roster:Get(sender) and type(data)=="table" and (data.t=="H" or data.t=="I") then
            markPeer(sender,type(data.ver)=="string" and Util.Clip(data.ver,32) or "Alt")
        end
    end)
end

function Sync:OnGuildReady()
    candidates = nil; self.discoveryState=nil
    local guild = store()
    OH.After(6, function() if store() == guild then Sync:Hello() end end)
    OH.After(30, function() if store()==guild and not Sync.lastReceived then Sync:Hello() end end)
    if self.linkTicker then self.linkTicker:Cancel() end
    if self.healthTicker then self.healthTicker:Cancel() end
    self.healthTicker=OH.Every(5,function() Sync:Tick() end)
    self.linkTicker = OH.Every(300+math.random(0,90), function()
        if store() == guild and Comm:Pending(PREFIX) < 20 and Util.Count(Sync.pending)<20 then
            Sync:Hello()
        end
    end)
end

function Sync:OnGuildLeft()
    if self.linkTicker then self.linkTicker:Cancel() self.linkTicker = nil end
    candidates = nil; self.discoveryState=nil; self.fullRequested=false; self.waitForRoster=nil
    if self.healthTicker then self.healthTicker:Cancel() self.healthTicker=nil end
    self.pending={} self.receivedIDs={} self.partners={} self.lastAck=nil self.lastReceived=nil
    self.peers = {}
    self.health={acked=0,failed=0,retries=0,rejected=0,conflicts=0}
    self.partner = nil
    heardEvents = {}
    heardNotes = {}
end

-- Exposed for tests.
Sync._onMessage = onMessage
