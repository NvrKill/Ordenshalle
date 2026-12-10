-- Run from addon folder. Real core modules, simulated game API.
local OH={}; local n=0
local function eq(a,b,label) n=n+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
local handlers,fail,attempts={},true,0
function CreateFrame() return {SetScript=function(_,_,fn) handlers.fire=fn end,RegisterEvent=function(_,event) if event=='TEST' then attempts=attempts+1; if fail then error('unavailable') end end end} end
function geterrorhandler() return function() end end
local timers={}
C_Timer={NewTimer=function(_,fn) local t={fn=fn,Cancel=function(self) self.cancelled=true end}; timers[#timers+1]=t; return t end,After=function(_,fn) timers[#timers+1]={fn=fn} end,NewTicker=function() return {Cancel=function() end} end}
load('Core/Init.lua'); load('Core/Util.lua'); load('Core/Serialize.lua'); load('Core/Maintenance.lua'); load('Core/Localization.lua')
eq(OH:RegisterEvent('TEST',function() end),false,'failed event registration'); fail=false; local fired=0
eq(OH:RegisterEvent('TEST',function() fired=fired+1 end),true,'retry event registration'); eq(attempts,2,'native retry'); handlers.fire(nil,'TEST'); eq(fired,1,'event delivered')
local result=0
for i=1,100 do OH.Debounce('test',1,function() result=i end) end
for i=1,99 do eq(timers[i].cancelled,true,'superseded timer cancelled'); timers[i].fn() end
eq(result,0,'cancelled callbacks inert'); timers[100].fn(); eq(result,100,'latest callback'); timers[100].fn(); eq(OH.runtimeStats.debounceExecuted,1,'no repeat execution')
OH.Debounce('test',1,function() result=101 end); timers[101].fn(); eq(result,101,'reusable key'); eq(OH.runtimeStats.debounceCancelled,99,'cancellation count')
C_Timer.NewTimer=nil; OH.Debounce('fallback',1,function() result=102 end); OH.Debounce('fallback',1,function() result=103 end); timers[102].fn(); eq(result,101,'fallback stale callback'); timers[103].fn(); eq(result,103,'fallback latest callback')
local ok=OH.SafeCall(function() error('test') end); eq(ok,false,'safe call error'); eq(OH.runtimeStats.errors,1,'error count')
OrdenshalleDB={schema=3,trace={{s='private'}},settings={}}; OH:InitDB(); eq(OH.db.trace,nil,'old persistent trace removed')
local now=100; function GetTime() return now end; function GetServerTime() return now end; function GetRealmName() return 'Realm' end; function IsInGuild() return true end
OH.playerName='Self-Realm'; OH.guild={members={},snapshot={}}
local data={{name='Self',presence=1},{name='Peer',presence=3}}; C_Club={GetGuildClubId=function() return 1 end,GetClubMembers=function() return {1,2} end,GetMemberInfo=function(_,id) return data[id] end}
C_ChatInfo={RegisterAddonMessagePrefix=function() end,SendAddonMessage=function() return 0 end}
load('Core/Roster.lua'); OH.Roster:Rebuild(); eq(OH.Roster:Count(),2,'roster count'); eq(OH.Roster:OnlineCount(),1,'cached online count'); handlers.fire(nil,'CLUB_MEMBER_PRESENCE_UPDATED',1,2,1); eq(OH.Roster:OnlineCount(),2,'login increments'); handlers.fire(nil,'CLUB_MEMBER_PRESENCE_UPDATED',1,2,1); eq(OH.Roster:OnlineCount(),2,'duplicate login stable'); handlers.fire(nil,'CLUB_MEMBER_PRESENCE_UPDATED',1,1,3); eq(OH.Roster:OnlineCount(),1,'logout decrements'); OH.Roster:Rebuild(); eq(OH.Roster:OnlineCount(),1,'rebuild resets count')
load('Core/Comm.lua'); load('Core/Quality.lua'); local C=OH.Comm; local got=0; C:Register('test',function() got=got+1 end)
local first=string.char(2)..'s1:'; local last=string.char(4)..'a'
C._receive('test',first,'GUILD','Peer-Realm'); now=191; C._receive('test',last,'GUILD','Peer-Realm'); eq(got,0,'expired fragment rejected')
C._receive('test',first,'GUILD','Peer-Realm'); now=192; C._receive('test',last,'GUILD','Peer-Realm'); eq(got,1,'valid fragments decoded')
C._receive('test',first,'GUILD','Peer-Realm'); local r=OH.Quality:Report(); eq(r.buffers,1,'buffer count'); eq(r.memoryKB,nil,'unsupported memory metric'); eq(r.errors,1,'error metric'); eq(r.received,1,'received metric')
function UpdateAddOnMemoryUsage() end; function GetAddOnMemoryUsage() return 123 end; eq(OH.Quality:Report().memoryKB,123,'native memory metric')
local completed=0
C:Send('test',{t='a'},'GUILD',nil,false,function()
    completed=completed+1
    C:Send('other',{t='b'},'GUILD',nil,false,function() completed=completed+1 end)
end)
eq(completed,1,'nested send deferred to next pump'); C._pump(); eq(completed,2,'queued nested send completes once'); eq(OH.Quality:Report().messages,0,'queue empty after completion')
OH.Roster:OnGuildLeft(); eq(OH.Roster:OnlineCount(),0,'guild leave resets cached count'); OH:Fire('GUILD_LEFT'); eq(OH.Quality:Report().buffers,0,'guild leave clears buffers')
for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then load('Localization/'..entry[1]..'.lua') end end
for _,entry in ipairs(OH.LanguageChoices) do local code=entry[1]; if code~='auto' then OH.settings.language=code; OH.InitLanguage(); for _,key in ipairs({'QA_TITLE','QA_QUEUE','QA_TRANSPORT','QA_TIMERS','QA_MEMORY','QA_MEMORY_UNKNOWN','AS_TITLE'}) do local val=OH.T(key); eq(type(val),'string',code..' '..key); eq(val~=key,true,'translation present'); local success=pcall(string.format,val,1,2,3,4); eq(success,true,'format valid') end end end
print('PASS: '..n..' quality assertions')
