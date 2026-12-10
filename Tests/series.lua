-- Offline raid/event contracts: transport, roles, UTC, permission and local journal.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1700000000; function GetServerTime() return now end; function GetRealmName() return 'Realm' end; date=os.date
local names={GM={name='GM',rankOrder=1},Officer={name='Officer',rankOrder=2},Member={name='Member',rankOrder=3},Other={name='Other',rankOrder=3}}
local OH={guildKey='Guild-Realm',guild={},charDB={},playerName='Officer',listeners={},sent={}}
function OH:NewModule(n) local m={}; self[n]=m; return m end
function OH:Listen(n,f) self.listeners[n]=f end; function OH:Fire() end; function OH.Every() end
local loaded=true; OH.Roster={IsLoaded=function() return loaded end,Get=function(_,n) return names[n] end,All=function() local t={}; for _,m in pairs(names) do t[#t+1]=m end; return t end}
OH.Guild={IsOfficer=function(_,n) return names[n] and names[n].rankOrder<=2 end}
local send=true; local discarded=false; local pending=0
OH.Comm={Register=function(_,p,f) OH.prefix=p; OH.receive=f end,Send=function(_,p,d,c,t) if not send then return false end; OH.sent[#OH.sent+1]={prefix=p,data=d,channel=c,target=t}; return true end,Pending=function() return pending end,DiscardKind=function(_,...) discarded=true end}
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Serialize.lua'); load('Core/Permissions.lua'); load('Modules/RaidEvents.lua'); local R=OH.RaidEvents
R:OnInit(); eq(OH.prefix,'OHRaid3','prefix'); eq(R:Ready(),true,'ready'); eq(R:CanManage(),true,'officer')
eq(R.ParseUTC('1970-01-01 00:00'),nil,'year limit'); eq(R.ParseUTC('2000-01-01 00:00'),946684800,'epoch conversion'); eq(R.ParseUTC('2024-02-29 12:34'),1709210040,'leap'); eq(R.ParseUTC('2023-02-29 00:00'),nil,'invalid leap'); eq(R.ParseUTC('2024-13-01 00:00'),nil,'month'); eq(R.ParseUTC('2024-04-31 00:00'),nil,'day'); eq(R.ParseUTC('2024-04-30 24:00'),nil,'hour'); eq(R.ParseUTC('2024-04-30 23:60'),nil,'minute'); eq(R.ParseUTC(R.UTC(now)),now-now%60,'UTC roundtrip'); eq(R.ParseUTC(123),nil,'date type')
local function wire(t,r,sender,ch,g) return R:Receive({t=t,r=r,g=g or OH.guildKey},sender,ch or 'GUILD') end
local function data(start) return {title='Molten Core',kind='RAID',start=start or now+3600,duration=120,t=1,h=2,d=2,note='Bring potions'} end
local function remote(slot,id) local x=data(); x.slot=slot;x.id=id;x.rev=id;x.deleted=false;return x end
local ok,e=R:Save(data()); eq(ok,true,'source event')
local made,skip,complete=R:RepeatSeries(e.id,3); eq(made,3,'three weekly events'); eq(skip,0,'no duplicates'); eq(complete,true,'complete'); eq(#R:List(),4,'source plus series'); eq(R:List()[4].r.start,e.start+21*86400,'fixed UTC spacing')
made,skip,complete=R:RepeatSeries(e.id,3); eq(made,0,'no duplicate creation'); eq(skip,3,'existing dates skipped'); eq(complete,true,'repeat idempotent'); eq(#R:List(),4,'count stable')
made,skip,complete=R:RepeatSeries(e.id,9); eq(made,0,'bounded'); eq(complete,false,'invalid count'); send=false; made,skip,complete=R:RepeatSeries(e.id,4); eq(made,0,'transport failure'); eq(skip,3,'existing skipped'); eq(complete,false,'partial status'); send=true
OH.guild.config={permissions={['2']={ranks=false}}}; made,skip,complete=R:RepeatSeries(e.id,3); eq(made,0,'revoked rights'); eq(complete,false,'denied'); OH.guild.config=nil
OH.guild={}; OH.guildKey='Other'; made,skip,complete=R:RepeatSeries(e.id,3); eq(made,0,'guild isolation'); eq(complete,false,'unknown event')
print('PASS: '..count..' series assertions')
