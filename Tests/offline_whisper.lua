-- Regression: actual roster, transport and reliable sync, no WHO probes.
local OH={playerName='Self-Realm',guildKey='Guild-Realm',guild={members={},snapshot={}},settings={}}
local now=1000000; function GetTime() return now end; function GetServerTime() return now end
function GetRealmName() return 'Realm' end; function IsInGuild() return true end
local events,listeners={},{}; local function add(t,k,f) t[k]=t[k] or {}; table.insert(t[k],f) end
function OH:RegisterEvent(k,f) add(events,k,f) end
function OH:Listen(k,f) add(listeners,k,f) end
function OH:Fire(k,...) for _,f in ipairs(listeners[k] or {}) do f(...) end end
local function event(k,...) for _,f in ipairs(events[k] or {}) do f(k,...) end end
function OH:NewModule(k) self[k]={}; return self[k] end
function OH.After() end; function OH.Every() return {Cancel=function() end} end
function OH.SafeCall(f,...) return f(...) end
local rows={{name='Self',presence=1},{name='Peer Surname',presence=1},{name='Other',presence=1},{name='Mobile',presence=2},{name='Unknown',presence=0}}
local badRead=false
C_Club={GetGuildClubId=function() return 1 end,GetClubMembers=function() return {1,2,3,4,5} end,GetMemberInfo=function(_,id) if badRead then error('unavailable') end; return rows[id] end}
local calls,status,midLogout={},0,false
C_ChatInfo={RegisterAddonMessagePrefix=function() end,SendAddonMessage=function(p,text,c,t)
    calls[#calls+1]={p=p,c=c,t=t}
    if midLogout and t=='Peer Surname' then
        midLogout=false; rows[2].presence=3; event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,3)
    end
    return t=='Peer Surname' and status or 0
end}
C_Timer={NewTicker=function() return {Cancel=function() end} end}
local who=0; function SendWho() who=who+1; error('unexpected WHO') end
C_FriendList={SendWho=SendWho}; function SendChatMessage() error('unexpected chat') end
for _,path in ipairs({'Core/Util.lua','Core/Serialize.lua','Core/Validation.lua','Core/Roster.lua','Core/Comm.lua','Core/Sync.lua'}) do assert(loadfile(path))('Ordenshalle',OH) end
local R,C,S=OH.Roster,OH.Comm,OH.Sync; R:Rebuild(); S:OnInit()
local n=0; local function eq(a,b,label) n=n+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local function pump(seconds) now=now+(seconds or 100); C._pump() end
local function peerCalls() local count=0; for _,c in ipairs(calls) do if c.t=='Peer Surname' then count=count+1 end end; return count end
local peer,other='Peer Surname-Realm','Other-Realm'; local payload=string.rep('abc',1500)
local function pending() return OH.Util.Count(S.pending) end
local function login() rows[2].presence=1; event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,1) end
local function logout() rows[2].presence=3; event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,3) end
-- Multiple prefixes, partially transmitted packets, ACKs and reliable retries.
eq(C:Send('OHMgmt3',{t='MG_S',x=payload},'WHISPER',peer),true,'online accepted'); eq(C:Pending('OHMgmt3'),1,'partial queue')
eq(C:Send('OHEcon3',{t='EC_S',x=payload},'WHISPER',peer),true,'other prefix accepted')
eq(S:Send({t='Q',d={}},'WHISPER',peer),true,'reliable message accepted'); eq(pending(),1,'ACK waiting')
eq(S:Send({t='B',x=payload},'WHISPER',peer),true,'reliable multipart accepted'); eq(pending(),2,'second ACK waiting')
local before=peerCalls(); local done,why
C:Send('OHMgmt3',{t='MG_S'},'WHISPER',peer,false,function(ok,r) done=ok; why=r end)
logout(); eq(C:Pending('OHMgmt3'),0,'logout immediately purges management queue'); eq(C:Pending('OHEcon3'),0,'logout immediately purges economy queue'); eq(C:Pending(S.PREFIX),0,'logout purges sync queue'); eq(pending(),0,'logout clears ACK state'); eq(done,false,'callback receives failure'); eq(why,'TARGET_UNAVAILABLE','callback reason')
for i=1,5 do pump(); S:Tick() end; eq(peerCalls(),before,'no further native calls after logout')
local ok,reason=C:Send('X3',{t='q'},'WHISPER',peer); eq(ok,false,'new offline send refused'); eq(reason,'TARGET_UNAVAILABLE','explicit offline reason')
eq(S:Send({t='Q',d={}},'WHISPER',peer),false,'new sync send refused'); eq(pending(),0,'no new retry state')
eq(C:Send('X3',{t='q'},'WHISPER','Nobody-Realm'),false,'unknown member refused'); eq(C:Send('X3',{t='q'},'WHISPER','Mobile-Realm'),false,'mobile refused'); eq(C:Send('X3',{t='q'},'WHISPER','Unknown-Realm'),false,'unknown presence refused')
eq(C:Send('X3',{t='q'},'WHISPER',other),true,'unrelated online peer unaffected'); eq(C:Send('X3',{t='q'},'GUILD'),true,'guild broadcast unaffected'); eq(C:Send('X3',{t='q'},'OFFICER'),true,'officer broadcast unaffected')
-- Offline event before club-cache update; stale online row after >5 seconds.
login(); eq(C:CanWhisper(peer),true,'new login unblocks'); event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,3); now=now+10; R:Rebuild(); eq(C:CanWhisper(peer),false,'stale roster cannot lift logout block'); eq(C:Send('X3',{t='q'},'WHISPER',peer),false,'stale online prevented')
rows[2].presence=3; R:Rebuild(); rows[2].presence=1; R:Rebuild(); eq(C:CanWhisper(peer),true,'observed offline to online transition unblocks')
-- Missing logout event: read the live roster before the next chunk.
C:Send('Y3',{t='B',x=payload},'WHISPER',peer); before=peerCalls(); rows[2].presence=3; pump(); eq(peerCalls(),before,'live read catches missed logout'); eq(C:Pending('Y3'),0,'missed logout discards rest')
login(); badRead=true; eq(C:Send('X3',{t='q'},'WHISPER',peer),false,'restricted read fails closed'); badRead=false
-- Native result 12 despite stale positive roster: cancel every queued chunk.
status=3; C:Send('X3',{t='q',x=payload},'WHISPER',peer); C:Send('Y3',{t='q',x=payload},'WHISPER',peer); S:Send({t='Q',d={}},'WHISPER',peer); before=peerCalls(); status=12; pump(); eq(peerCalls(),before+1,'one native offline rejection'); eq(C:Pending('X3')+C:Pending('Y3')+C:Pending(S.PREFIX),0,'native offline purges all prefixes'); eq(pending(),0,'native offline clears retries'); status=0; before=peerCalls(); pump(); S:Tick(); eq(peerCalls(),before,'native failure not retried'); eq(C:Send('X3',{t='q'},'WHISPER',peer),false,'native result blocks later sends')
login(); eq(C:CanWhisper(peer),true,'login after rejection unblocks')
-- Localized native player-not-found event, only exact known target.
ERR_CHAT_PLAYER_NOT_FOUND_S='Spieler %s ist nicht online.'; C:Send('Z3',{t='B',x=payload},'WHISPER',peer); event('CHAT_MSG_SYSTEM','Spieler Stranger ist nicht online.'); eq(C:Pending('Z3'),1,'unrelated name ignored'); event('CHAT_MSG_SYSTEM','Spieler Peer Surname ist nicht online.'); eq(C:Pending('Z3'),0,'native system event purges queue'); eq(C:CanWhisper(peer),false,'native system event blocks sends')
-- Synchronous logout from inside native send: do not remove unrelated next item.
login(); status=3; C:Send('W3',{t='q'},'WHISPER',peer); C:Send('W3',{t='q'},'WHISPER',other); status=0; midLogout=true; pump(); eq(C:Pending('W3'),0,'reentrant cancellation drains queue'); eq(calls[#calls].t,'Other','other recipient not lost')
-- Unknown/mobile state event blocks even if UI still shows online.
login(); C:Send('M3',{t='B',x=payload},'WHISPER',peer); event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,0); eq(C:Pending('M3'),0,'unknown event clears queue'); eq(C:CanWhisper(peer),false,'unknown event blocks sends'); login(); C:Send('N3',{t='B',x=payload},'WHISPER',peer); event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,2); eq(C:Pending('N3'),0,'mobile event clears queue'); eq(C:CanWhisper(peer),false,'mobile event blocks sends')
eq(C.stats.nativeOffline,1,'native offline diagnostic'); eq(C.stats.offlineRejected>0,true,'blocked attempts counted'); eq(C.stats.offlineCancelled>0,true,'queue cancellation counted'); eq(who,0,'zero WHO calls'); print('PASS: '..n..' offline whisper assertions')
