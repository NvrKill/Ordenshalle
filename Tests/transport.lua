-- Offline transport tests using real Comm.lua and Serialize.lua, mocked game API.
local OH={playerName="Self-Realm",guild={},listeners={}}
local now=1000
function GetTime() return now end
function GetRealmName() return "Realm" end
function IsInGuild() return true end
function OH:RegisterEvent() end
function OH:Listen(k,fn) self.listeners[k]=fn end
function OH.SafeCall(fn,...) return fn(...) end
OH.Roster={IsLoaded=function() return true end,Get=function(_,n) if n=="Peer-Realm" or n=="Other-Realm" then return {online=true} end end}
function OH.Roster:CanWhisper(n) local m=self:Get(n); return m~=nil and m.online==true end
local frames={}
local status=0
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,SendAddonMessage=function(prefix,text,channel,target)
    if status==0 then frames[#frames+1]={prefix,text,channel,target} end
    return status
end}
C_Timer={NewTicker=function() return {Cancel=function() end} end}
for _,path in ipairs({"Core/Util.lua","Core/Serialize.lua","Core/Comm.lua"}) do assert(loadfile(path))("Ordenshalle",OH) end
local C=OH.Comm
local n=0
local function eq(a,b,label) n=n+1 assert(a==b,label..": "..tostring(a).." != "..tostring(b)) end
local received={}
C:Register("Gildenhalle3",function(data,sender,channel) received[#received+1]={data,sender,channel} end)
local function pump() now=now+100 C._pump() end
local function replay(list,skip,alter,sender)
    for i,f in ipairs(list) do
        if i~=skip then local text=f[2] if i==alter then text=text:sub(1,-2).."X" end C._receive(f[1],text,f[3],sender or "Peer-Realm") end
    end
end
local done
local body=string.rep("abcdef",200)
eq(C:Send("Gildenhalle3",{t="B",x=body},"WHISPER","Peer-Realm",false,function(v) done=v end),true,"chunked send queued")
pump() eq(done,true,"callback after complete send") eq(#frames>1,true,"split into multiple chunks")
for _,f in ipairs(frames) do eq(#f[2]<=255,true,"packet size limit") end
replay(frames) eq(#received,1,"complete packet delivered") eq(received[1][1].x,body,"exact payload")
replay(frames,2) eq(#received,1,"missing middle chunk rejected")
replay(frames,nil,2) eq(#received,1,"checksum detects changed data")
replay(frames,nil,nil,"Outsider-Realm") eq(#received,1,"unknown sender rejected before assembly")
local first=frames[1] C._receive(first[1],first[2],first[3],"Peer-Realm") now=now+91 C:Prune()
for i=2,#frames do local f=frames[i] C._receive(f[1],f[2],f[3],"Peer-Realm") end
eq(#received,1,"expired fragments not assembled")
-- legacy discovery is readable but not on protocol 3.
C:Register("Gildenhalle",function(data) received[#received+1]={data} end)
local legacy=string.char(1)..OH.Serialize.Encode({t="H",ver="0.2.0"})
C._receive("Gildenhalle",legacy,"GUILD","Peer-Realm") eq(received[2][1].ver,"0.2.0","legacy hello readable")
C._receive("Gildenhalle3",legacy,"GUILD","Peer-Realm") eq(#received,2,"legacy payload rejected on new prefix")
-- Throttled send stays queued; retry when token bucket recovers.
status=3 done=nil
C:Send("Gildenhalle3",{t="Q"},"WHISPER","Peer-Realm",false,function(v) done=v end)
pump() eq(done,nil,"throttle not a completed send") eq(C:Pending("Gildenhalle3"),1,"throttled message retained")
status=0 pump() eq(done,true,"throttle recovers")
-- Explicit cancellation prevents sending stale private content.
status=3 C:Send("Gildenhalle3",{t="O",x="secret"},"OFFICER") C:DiscardKind("O") eq(C:Pending("Gildenhalle3"),0,"private queue cancellation")
status=0 pump()
-- Clear on guild leave.
status=3 C:Send("Gildenhalle3",{t="B"},"GUILD") OH.listeners.GUILD_LEFT() eq(C:Pending("Gildenhalle3"),0,"guild leave clears queue")
eq(C:Send("Gildenhalle3",{t="B",x=string.rep("a",102000)},"GUILD"),false,"oversized packet refused")
-- Revoked rights after enqueue must stop the actual native send.
local allowed=true; status=3; done=nil
local sentBefore=#frames
eq(C:Send("OHAdmin3",{t="AS_S",x=body},"OFFICER",nil,false,function(v) done=v end,function() return allowed end),true,"guarded send queued")
eq(C:Pending("OHAdmin3"),1,"guarded message waiting")
allowed=false; status=0; pump()
eq(C:Pending("OHAdmin3"),0,"revoked message removed") eq(done,false,"guard cancellation callback") eq(#frames,sentBefore,"revoked payload never sent")
eq(C:Send("OHAdmin3",{t="AS_S",x="valid"},"OFFICER",nil,false,nil,function() return true end),true,"valid guard")
pump(); eq(#frames,sentBefore+1,"valid guard sends")
sentBefore=#frames; C:Send("OHAdmin3",{t="AS_S"},"OFFICER",nil,false,nil,function() error("guard failed") end); pump(); eq(#frames,sentBefore,"guard exception fails closed")
print("PASS: "..n.." transport assertions")
