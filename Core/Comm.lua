-- Ordenshalle: addon-channel transport with chunking and a per-prefix
-- token bucket. Blizzard throttles addon messages per prefix and locks them
-- down during encounters; both are answered by waiting, never by dropping.
local _, OH = ...
local Comm = {}
OH.Comm = Comm

local Serialize = OH.Serialize
local concat, sub, byte, char = table.concat, string.sub, string.byte, string.char
local GetTime = GetTime

local MAX_BYTES = 255
local CHUNK = MAX_BYTES - 1
local BURST = 8          -- messages we may send back to back per prefix
local RATE = 1.0         -- messages regained per second per prefix
local LOCKDOWN_PAUSE = 10

local C_SINGLE, C_FIRST, C_MIDDLE, C_LAST = char(1), char(2), char(3), char(4)
local MAX_PAYLOAD=400*CHUNK
-- Non-cryptographic checksum catches truncation and accidental chunk corruption.
-- The legacy prefix remains readable only for passive version discovery.
local function checksum(payload)
    local a,b=1,0
    for i=1,#payload do a=(a+byte(payload,i))%65521 b=(b+a)%65521 end
    return b*65536+a
end
local function envelope(prefix,payload)
    if prefix:sub(-1)~="3" then return payload end
    return "3:"..#payload..":"..string.format("%.0f",checksum(payload))..":"..payload
end
local function unwrap(prefix,payload)
    if prefix:sub(-1)~="3" then return payload end
    local len,hash,start=payload:match("^3:(%d+):(%d+):()")
    if not start then return nil end
    local body=sub(payload,start)
    if tonumber(len)~=#body or tonumber(hash)~=checksum(body) then return nil end
    return body
end

local handlers = {}      -- prefix -> function(data, sender, channel)
local queues = {}        -- prefix -> { items = {}, tokens, last, pausedUntil }
local buffers = {}       -- prefix .. sender -> { parts }
local ticker
local lastPrune = -math.huge
local pumping = false

Comm.stats = { sent = 0, received = 0, throttled = 0, dropped = 0, offlineRejected = 0, offlineCancelled = 0, nativeOffline = 0 }

local RESULT_SUCCESS = 0
local RESULT_THROTTLE = { [3] = true, [8] = true }   -- AddonMessageThrottle, ChannelThrottle
local RESULT_LOCKDOWN = 11                           -- AddOnMessageLockdown

local function queueFor(prefix)
    local queue = queues[prefix]
    if not queue then
        queue = { items = {}, tokens = BURST, last = GetTime(), pausedUntil = 0 }
        queues[prefix] = queue
    end
    return queue
end

local function split(payload)
    if #payload <= CHUNK then return { C_SINGLE .. payload } end
    local chunks, pos = {}, 1
    while pos <= #payload do
        local part = sub(payload, pos, pos + CHUNK - 1)
        pos = pos + CHUNK
        local control = (#chunks == 0 and C_FIRST) or (pos > #payload and C_LAST) or C_MIDDLE
        chunks[#chunks + 1] = control .. part
    end
    return chunks
end

-- Some client generations return a boolean, others a result enum, and
-- transitional builds may return both. Keep the final API result, never
-- log message payloads or exception text (which may contain private data).
local function lastResult(...)
    if select("#",...)>0 then return select(-1,...) end
end
local function sendRaw(prefix, text, channel, target)
    if target then target = OH.Util.ShortName(target) end
    local ok, result = pcall(function()
        if target then return lastResult(C_ChatInfo.SendAddonMessage(prefix,text,channel,target)) end
        return lastResult(C_ChatInfo.SendAddonMessage(prefix,text,channel))
    end)
    if not ok then return "drop", "API_EXCEPTION" end
    if not OH.Util.Accessible(result) then return "drop", "API_RESTRICTED_RESULT" end
    if result == nil or result == true or result == RESULT_SUCCESS then return "ok" end
    if channel=="WHISPER" and result==(Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.TargetOffline or 12) then
        return "drop", "TARGET_OFFLINE"
    end
    if result == false then return "throttle", "API_FALSE" end
    if RESULT_THROTTLE[result] then return "throttle", "API_"..result end
    if result == RESULT_LOCKDOWN then return "lockdown", "API_"..result end
    if type(result)=="number" then return "drop", "API_"..tostring(result) end
    return "drop", "API_UNKNOWN_RESULT"
end

-- A single gate for every module and every native WHISPER chunk.
function Comm:CanWhisper(target)
    local roster=OH.Roster
    if not OH.guild or not roster or not roster:IsLoaded() or not target or target==OH.playerName then return false end
    if not roster.CanWhisper then return false end
    local ok,allowed=pcall(roster.CanWhisper,roster,target)
    return ok and allowed==true
end

local function discardWhispers(predicate)
    local removed={}
    for _,q in pairs(queues) do
        for i=#q.items,1,-1 do
            local item=q.items[i]
            if item.channel=="WHISPER" and predicate(item.target) then
                table.remove(q.items,i)
                item.cancelled=true
                Comm.stats.dropped=Comm.stats.dropped+1
                Comm.stats.offlineCancelled=Comm.stats.offlineCancelled+1
                removed[#removed+1]=item
            end
        end
    end
    -- Remove all entries first; callbacks may re-enter the transport.
    for _,item in ipairs(removed) do
        if item.done then OH.SafeCall(item.done,false,"TARGET_UNAVAILABLE") end
    end
end
function Comm:DiscardTarget(name)
    discardWhispers(function(target) return target==name end)
end

local function pumpImpl()
    local now = GetTime()
    local busy = false
    local prefixes = {}
    for prefix in pairs(queues) do prefixes[#prefixes+1]=prefix end
    for _,prefix in ipairs(prefixes) do
        local queue=queues[prefix]
        local items = queue and queue.items or {}
        if #items > 0 then
            busy = true
            queue.tokens = math.min(BURST, queue.tokens + (now - queue.last) * RATE)
            queue.last = now
            while queues[prefix]==queue and #items > 0 and queue.tokens >= 1 and now >= queue.pausedUntil do
                local item = items[1]
                local status,reason
                if item.channel=="WHISPER" and not Comm:CanWhisper(item.target) then
                    status,reason="drop","TARGET_UNAVAILABLE"
                end
                if not status and item.guard then
                    local ok, allowed = pcall(item.guard)
                    if not ok or allowed ~= true then status,reason = "drop","GUARD_REJECTED" end
                end
                if not status then status,reason = sendRaw(prefix, item.chunks[item.index], item.channel, item.target) end
                if reason=="TARGET_OFFLINE" then Comm.stats.nativeOffline=Comm.stats.nativeOffline+1 end
                if item.cancelled then
                    -- A synchronous native failure event may already have removed
                    -- this item. Never remove the next message in its place.
                    if status=="ok" then Comm.stats.sent=Comm.stats.sent+1; queue.tokens=queue.tokens-1 end
                elseif status == "ok" then
                    Comm.stats.sent = Comm.stats.sent + 1
                    queue.tokens = queue.tokens - 1
                    item.index = item.index + 1
                    if item.index > #item.chunks then table.remove(items, 1) if item.done then OH.SafeCall(item.done,true) end end
                elseif status == "throttle" then
                    Comm.stats.throttled = Comm.stats.throttled + 1
                    queue.tokens = 0
                    break
                elseif status == "lockdown" then
                    queue.pausedUntil = now + LOCKDOWN_PAUSE
                    break
                else
                    if reason=="TARGET_UNAVAILABLE" or reason=="TARGET_OFFLINE" then
                        if reason=="TARGET_OFFLINE" and OH.Roster.BlockWhisper then OH.Roster:BlockWhisper(item.target) end
                        Comm:DiscardTarget(item.target)
                    else
                        Comm.stats.dropped = Comm.stats.dropped + 1
                        table.remove(items, 1)
                        if item.done then OH.SafeCall(item.done,false,reason) end
                    end
                end
            end
        end
    end
    if not busy and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function pump()
    if pumping then return end
    pumping = true
    local ok, err = pcall(pumpImpl)
    pumping = false
    if not ok then error(err) end
end

local function ensureTicker()
    if not ticker then ticker = C_Timer.NewTicker(0.2, function() OH.SafeCall(pump) end) end
end

function Comm:Register(prefix, handler)
    handlers[prefix] = handler
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    end
end

-- Queues `data` (any serializable value) for `channel` ("GUILD", "OFFICER", "WHISPER").
-- urgent = true puts small control messages ahead of bulk sync traffic.
function Comm:Send(prefix, data, channel, target, urgent, onDone, guard)
    if channel == "GUILD" or channel == "OFFICER" then
        if not IsInGuild() then return false,"NOT_IN_GUILD" end
    elseif channel == "WHISPER" then
        target=OH.Util.FullName(target)
        if not target or target == OH.playerName then return false,"INVALID_TARGET" end
        if not self:CanWhisper(target) then
            self.stats.offlineRejected=self.stats.offlineRejected+1
            self:DiscardTarget(target)
            return false,"TARGET_UNAVAILABLE"
        end
    end
    local ok, payload = pcall(Serialize.Encode, data)
    if not ok then return false,"ENCODE_FAILED" end
    payload=envelope(prefix,payload)
    if #payload>MAX_PAYLOAD then return false,"PAYLOAD_TOO_LARGE" end
    local item = { chunks = split(payload), index = 1, channel = channel, target = target, kind=type(data)=="table" and data.t, mid=type(data)=="table" and data.mid, done=onDone, guard=guard }
    local items = queueFor(prefix).items
    if #items>=2500 then return false,"QUEUE_FULL" end
    if urgent then
        -- Never jump into the middle of a message that is already half sent.
        local position = (#items > 0 and items[1].index > 1) and 2 or 1
        table.insert(items, math.min(position, #items + 1), item)
    else
        items[#items + 1] = item
    end
    ensureTicker()
    pump()
    if item.cancelled then return false,"TARGET_UNAVAILABLE" end
    return true
end

function Comm:Pending(prefix)
    local queue = queues[prefix]
    return queue and #queue.items or 0
end

function Comm:DiscardKind(...)
    local kinds={} for i=1,select("#",...) do kinds[select(i,...)]=true end
    for _,q in pairs(queues) do for i=#q.items,1,-1 do if kinds[q.items[i].kind] then local item=table.remove(q.items,i) if item.done then item.done(false,"CANCELLED") end end end end
end

function Comm:DiscardID(id)
    for _,q in pairs(queues) do for i=#q.items,1,-1 do
        local item=q.items[i] if item.mid==id then table.remove(q.items,i) end
    end end
end

function Comm:Prune()
    local now=GetTime()
    for id,parts in pairs(buffers) do if now-(parts.at or 0)>90 then buffers[id]=nil end end
end

local function receive(prefix, text, channel, sender)
    local handler = handlers[prefix]
    if not handler or type(text) ~= "string" or #text < 1 or #text>MAX_BYTES then return end
    if channel~="GUILD" and channel~="OFFICER" and channel~="WHISPER" then return end
    sender = OH.Util.FullName(sender)
    if not sender or sender == OH.playerName then return end
    if not OH.guild or not OH.Roster:IsLoaded() or not OH.Roster:Get(sender) then return end

    local control, body = sub(text, 1, 1), sub(text, 2)
    local key = prefix .. "\31" .. sender .. "\31" .. channel
    local now=GetTime()
    -- Sweep globally at most every five seconds; the active buffer is checked
    -- on every chunk so expiry semantics do not depend on the sweep interval.
    if now-lastPrune >= 5 or now<lastPrune then Comm:Prune(); lastPrune=now end
    local existing=buffers[key]
    if existing and now-(existing.at or 0)>90 then buffers[key]=nil end
    local payload
    if control == C_SINGLE then
        buffers[key] = nil
        payload = body
    elseif control == C_FIRST then
        if not buffers[key] and OH.Util.Count(buffers)>=200 then
            Comm:Prune(); lastPrune=now
            if OH.Util.Count(buffers)>=200 then return end
        end
        buffers[key] = { body, at=now }
    elseif control == C_MIDDLE then
        local parts = buffers[key]
        if parts then parts[#parts + 1] = body parts.at=now end
        if parts and #parts > 400 then buffers[key] = nil end
    elseif control == C_LAST then
        local parts = buffers[key]
        if parts and #parts<400 then
            parts[#parts + 1] = body
            payload = concat(parts)
        end
        buffers[key] = nil
    end
    if not payload or #payload>MAX_PAYLOAD then return end
    payload=unwrap(prefix,payload)
    if not payload then Comm.stats.dropped=Comm.stats.dropped+1 return end

    local data = Serialize.Decode(payload)
    if data == nil then return end
    Comm.stats.received = Comm.stats.received + 1
    handler(data, sender, channel)
end

OH:RegisterEvent("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
    if not handlers[prefix] then return end
    if not OH.Util.Accessible(text, sender) then return end
    receive(prefix, text, channel, sender)
end)

OH:Listen("MEMBER_OFFLINE",function(name) Comm:DiscardTarget(name) end)
OH:Listen("WHISPER_UNREACHABLE",function(name) Comm:DiscardTarget(name) end)
OH:Listen("ROSTER_UPDATED",function()
    local checked={}
    discardWhispers(function(target)
        if checked[target]==nil then checked[target]=Comm:CanWhisper(target) end
        return not checked[target]
    end)
end)

OH:Listen("GUILD_LEFT",function()
    queues={} buffers={} lastPrune=-math.huge
    if ticker then ticker:Cancel() ticker=nil end
end)

-- Local aggregate diagnostics; no payloads, names or private notes.
function Comm:Diagnostics()
    local messages,chunks=0,0
    for _,q in pairs(queues) do
        messages=messages+#q.items
        for _,item in ipairs(q.items) do chunks=chunks+#item.chunks-item.index+1 end
    end
    return messages,chunks,OH.Util.Count(buffers)
end

-- Exposed for the offline test harness.
Comm._receive = receive
Comm._pump = pump
