-- Offline regression harness; run from the addon directory with lua Tests/offline_whisper.lua.
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1000
function GetTime() return now end
function GetServerTime() return now end
function GetRealmName() return 'Realm' end
function IsInGuild() return true end
local sent,status={},0
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,SendAddonMessage=function(p,text,c,t)
    if status==0 then sent[#sent+1]={prefix=p,text=text,channel=c,target=t} end
    return status
end}
C_Timer={NewTicker=function(_,fn) return {Cancel=function() end} end}
local timers,events,listeners={},{},{}
local OH={version='2.0.7',playerName='Self-Realm',guildKey='Guild-Realm',guild={members={},snapshot={},records={},recipes={},events={},eventKeys={},onotes={},linkEntries={}}}
function OH:NewModule(name) local m={}; self[name]=m; return m end
function OH:RegisterEvent(name,fn) events[name]=events[name] or {}; table.insert(events[name],fn) end
function OH:Listen(name,fn) listeners[name]=listeners[name] or {}; table.insert(listeners[name],fn) end
function OH:Fire(name,...) for _,f in ipairs(listeners[name] or {}) do f(...) end end
local function event(name,...) for _,f in ipairs(events[name] or {}) do f(name,...) end end
function OH.SafeCall(fn,...) return fn(...) end
function OH.After(delay,fn) timers[#timers+1]={at=now+delay,fn=fn} end
function OH.Debounce(_,delay,fn) OH.After(delay,fn) end
function OH.Every(_,fn) return {Cancel=function() end} end
local function advance(sec) now=now+sec; local before=timers; timers={}; for _,t in ipairs(before) do if t.at<=now then t.fn() else timers[#timers+1]=t end end end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
local rosterData={{name='Self',presence=1,guildRankOrder=3},{name='Kintarina Oe',presence=1,guildRankOrder=3},{name='Other Member',presence=1,guildRankOrder=3},{name='Mobile Member',presence=2,guildRankOrder=3}}
local ids={1,2,3,4}
C_Club={GetGuildClubId=function() return 1 end,GetClubMembers=function() return ids end,GetMemberInfo=function(_,id) return rosterData[id] end}
load('Core/Util.lua'); load('Core/Serialize.lua'); load('Core/Comm.lua'); load('Core/Roster.lua')
OH.Validation={}; OH.Permissions={}; OH.Guild={IsGuildMaster=function() return false end,AmIGuildMaster=function() return false end}
load('Core/Sync.lua'); OH.Sync:OnInit()
local C,S,R=OH.Comm,OH.Sync,OH.Roster
local peer,other='Kintarina Oe-Realm','Other Member-Realm'
local function pending() local n=0; for _ in pairs(S.pending) do n=n+1 end; return n end
local function presence(i,value) rosterData[i].presence=value; event('CLUB_MEMBER_PRESENCE_UPDATED',1,i,value) end
local ok,why=C:Send('T1',{t='a'},'WHISPER',peer); eq(ok,false,'unloaded roster blocked'); eq(why,'ROSTER_NOT_READY','unloaded reason'); eq(#sent,0,'no API while unloaded')
R:Rebuild(); eq(C:CanWhisper('Kintarina Oe'),peer,'full first and last name preserved')
eq(C:Send('T1',{t='a'},'WHISPER','Self'),false,'self blocked'); eq(C:Send('T1',{t='a'},'WHISPER','Unknown'),false,'unknown blocked'); eq(C:Send('T1',{t='a'},'WHISPER','Mobile Member'),false,'mobile only blocked')
eq(C:Send('T1',{t='a'},'WHISPER','Kintarina Oe'),true,'online accepted'); eq(sent[#sent].target,'Kintarina Oe','native target name preserved')
-- Block a partially transmitted message after its first burst; cancel all prefixes on logout.
local cancelled=0
local function done(success,reason) eq(success,false,'cancelled callback'); eq(reason,'PEER_OFFLINE','cancelled reason'); cancelled=cancelled+1 end
C:Send('T2',{t='a',data=string.rep('x',3500)},'WHISPER',peer,false,done); eq(C:Pending('T2'),1,'multipart remains queued')
status=3
C:Send('T3',{t='a'},'WHISPER',peer,false,done)
C:Send('T3',{t='a'},'WHISPER',other)
C:Send('T3',{t='a'},'GUILD')
C:Send('T3',{t='a'},'OFFICER')
eq(C:Pending('T3'),4,'throttled mixed queue')
eq(S:Send({t='Q',d={}},'WHISPER',peer),true,'reliable queued'); eq(pending(),1,'ACK entry while queued')
S.peers[peer]={seen=now}; S.peers[other]={seen=now}; S.partners={peer,other}; S.partner=peer
local before=#sent; presence(2,3)
eq(C:Pending('T2'),0,'partial message discarded on logout'); eq(C:Pending('T3'),3,'other peer and public channels retained'); eq(cancelled,2,'each callback once'); eq(pending(),0,'pending ACK cleared immediately'); eq(S.peers[peer],nil,'stale peer removed'); eq(S.partner,other,'remaining partner retained'); eq(C:Send('T1',{t='a'},'WHISPER',peer),false,'offline queue insertion rejected'); eq(S:Send({t='Q',d={}},'WHISPER',peer),false,'offline reliable rejected'); eq(#sent,before,'no API while offline')
status=0; advance(100); C._pump(); S:Tick(); eq(C:Pending('T3'),0,'unrelated traffic drained'); eq(#sent,before+3,'three unrelated messages sent'); eq(sent[before+1].target,'Other Member','other peer intact'); eq(sent[before+2].channel,'GUILD','guild intact'); eq(sent[before+3].channel,'OFFICER','officer intact'); eq(pending(),0,'no retry after logout')
-- Recheck just before native send even if no notification reached the transport.
presence(2,1); status=3; C:Send('T4',{t='a'},'WHISPER',peer,false,done); R:Get(peer).online=false; before=#sent; status=0; now=now+100; C._pump(); eq(#sent,before,'offline at dequeue blocked'); eq(C:Pending('T4'),0,'offline at dequeue dropped'); eq(cancelled,3,'dequeue cancellation callback')
-- Already sent but unacknowledged must be forgotten, even if the player immediately returns.
presence(2,1); eq(S:Send({t='Q',d={}},'WHISPER',peer),true,'reliable sent'); eq(pending(),1,'awaiting ACK'); presence(2,3); eq(pending(),0,'awaiting ACK removed'); presence(2,1); before=#sent; advance(100); S:Tick(); eq(#sent,before,'old ACK retry not revived on relogin')
-- A delayed hello reply cannot survive an offline/online transition.
S._onMessage({t='H',pv=3,ver='2.0.7'},peer,'GUILD'); before=#sent; presence(2,3); presence(2,1); advance(10); eq(#sent,before,'old delayed hello not sent'); S._onMessage({t='H',pv=3,ver='2.0.7'},peer,'GUILD'); advance(10); eq(#sent,before+1,'fresh hello reply allowed')
-- Roster update fallback cleans recipients who disappear without a presence event.
status=3; C:Send('T5',{t='a'},'WHISPER',peer,false,done); S:Send({t='Q',d={}},'WHISPER',peer); ids={1,3,4}; R:Rebuild(); eq(C:Pending('T5'),0,'missing member purged on rebuild'); eq(pending(),0,'missing member ACK purged'); eq(cancelled,4,'missing member callback')
print('PASS: '..count..' offline whisper assertions')
