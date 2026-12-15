-- Regression test: real DungeonBrowser and Core/Sync modules, serialized mock
-- transport and independent party snapshots per client. No live WoW APIs.
local now=1000000
local clients,packets={},{}
local active
function GetServerTime() return now end
function GetTime() return now end
function GetRealmName() return 'Realm' end
function GetNumSubgroupMembers() return #active.party end
function IsInRaid() return active.raid==true end
-- Forever exposes first and last names separately for party unit tokens.
function UnitName(unit)
 local full=unit=='player' and active.playerName or active.party[tonumber(unit:match('party(%d+)'))]
 if not full then return nil end
 local base=full:match('^(.-)%-') or full
 local first,last=base:match('^(%S+)%s+(.+)$')
 return first or base,last
end
-- NameUtil can return a shortened name; do not rely on its first return.
NameUtil={GetUnmodifiedUnitFullName=function(unit) return (UnitName(unit)) end}
function GetUnitName(unit) local first,last=UnitName(unit); if first and last then return first..' '..last end; return first end
function UnitLevel() return 40 end
local roster={['Holy-Realm']={online=true,level=40}} -- unrelated character with same first name
for _,n in ipairs({'Tank Leader-Realm','Holy Healer-Realm','Damage One-Realm','Damage Two-Realm','Damage Three-Realm','Applicant-Realm','Intruder-Realm'}) do roster[n]={online=true,level=40} end
local function client(name)
 local OH={version='2.0.7',playerName=name,guild={},party={},listeners={},events={},prompts={}}
 function OH:NewModule(n) local m={} self[n]=m return m end
 function OH:Fire(k,...) for _,f in ipairs(self.listeners[k] or {}) do f(...) end end
 function OH:Listen(k,f) self.listeners[k]=self.listeners[k] or {}; table.insert(self.listeners[k],f) end
 function OH:RegisterEvent(k,f) self.events[k]=f end
 function OH.Every() end
 OH.Roster={Get=function(_,n) return roster[n] end,IsLoaded=function() return not OH.loading end}
 OH.Comm={Send=function(_,prefix,msg,channel,target,urgent,done)
  packets[#packets+1]={prefix=prefix,from=name,data=OH.Serialize.Decode(OH.Serialize.Encode(msg)),channel=channel,target=target}; if done then done(true) end; return true
 end,Register=function() end,Pending=function() return 0 end}
 for _,p in ipairs({'Core/Util.lua','Core/Validation.lua','Core/Serialize.lua','Core/Sync.lua','Modules/DungeonBrowser.lua'}) do assert(loadfile(p))('Ordenshalle',OH) end
 OH:Listen('DUNGEON_ROLE_REQUEST',function(owner,id) OH.prompts[#OH.prompts+1]={owner,id} end)
 OH.DungeonBrowser:OnInit(); clients[name]=OH; return OH
end
local function run(c,method,...) active=c; return c.DungeonBrowser[method](c.DungeonBrowser,...) end
local function update(c,party) c.party=party; active=c; c.events.GROUP_ROSTER_UPDATE() end
local function deliver()
 local count=0
 while #packets>0 do
  count=count+1; assert(count<1000,'packet loop')
  local p=table.remove(packets,1); assert(p.prefix=='Gildenhalle3','original prefix retained')
  for n,c in pairs(clients) do
   if n~=p.from and (p.channel=='GUILD' or p.target==n) then active=c; c.Sync._onMessage(p.data,p.from,p.channel) end
  end
 end
end
local L=client('Tank Leader-Realm'); local H=client('Holy Healer-Realm'); local D=client('Damage One-Realm'); local A=client('Applicant-Realm'); local I=client('Intruder-Realm')
local ln,hn,dn,an=L.playerName,H.playerName,D.playerName,A.playerName
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
update(L,{hn}); update(H,{ln})
eq(run(L,'Create',{'Scholomance'},'T',58,60,2,1,''),true,'listing with existing party')
local LB=L.DungeonBrowser; local HB=H.DungeonBrowser
local id=LB.own.id
-- An existing party member can choose a role despite not meeting the advertised application level range.
eq(LB.own.party[hn],true,'existing healer added without assigning a role')
eq(LB.own.party['Holy-Realm'],nil,'unrelated first-name match not included')
eq(LB.Slots(LB.own),2,'unassigned party member reserves a seat')
eq(LB.Counts(LB.own).H,0,'no guessed healer role')
eq(LB:Validate(LB.own,ln),true,'extended listing validates')
deliver()
eq(#H.prompts,1,'real party member prompted without opening UI')
eq(H.prompts[1][1],ln,'prompt owner'); eq(H.prompts[1][2],id,'prompt listing ID')
eq(#I.prompts,0,'unrelated guild member not prompted')
eq(run(H,'Apply',ln,'H'),false,'existing member does not need application')
eq(run(H,'ReplyPartyRole',ln,'T'),false,'occupied tank role blocked')
eq(run(I,'ReplyPartyRole',ln,'H'),false,'non-party member cannot choose role')
active=I; I.Sync:Send({t='DPR',id=id,role='H'},'WHISPER',ln,true); deliver()
eq(LB.own.party[hn],true,'spoofed reply did not consume healer slot')
active=H; H.Sync:Send({t='DPR',id='old',role='H'},'WHISPER',ln,true); deliver()
eq(LB.own.party[hn],true,'stale listing reply rejected')
active=H; H.Sync:Send({t='DPR',id=id,role='H'},'GUILD',nil,true); deliver()
eq(LB.own.party[hn],true,'guild broadcast role reply rejected')
eq(run(H,'ReplyPartyRole',ln,'H'),true,'healer role reply sent via real Sync'); deliver()
eq(LB.own.members[hn],'H','owner applies reply automatically')
eq(LB.own.party[hn],nil,'pending seat removed after choice')
eq(HB.listings[ln].members[hn],'H','confirmed role propagated back')
eq(A.DungeonBrowser.listings[ln].members[hn],'H','role visible to other guild members')
eq(LB.Slots(LB.own),2,'no duplicate seat after confirmation')
eq(#H.prompts,1,'no repeat prompt')
-- Members entering an existing listing also receive a role check.
update(D,{ln,hn}); update(L,{hn,dn}); update(H,{ln,dn}); deliver()
eq(LB.own.party[dn],true,'new real party member incorporated')
eq(#D.prompts,1,'late join role check')
run(L,'Tick'); deliver(); eq(#D.prompts,1,'periodic publication does not repeat prompt')
eq(run(D,'ReplyPartyRole',ln,'H'),false,'filled healer role unavailable')
eq(run(D,'ReplyPartyRole',ln,'D'),true,'late join selects DPS'); deliver()
eq(LB.Counts(LB.own).D,1,'DPS role counted')
-- A member leaving frees a seat without a browser withdrawal.
update(L,{hn}); update(D,{}); deliver(); eq(LB.own.members[dn],nil,'departure removes assigned role'); eq(LB.Slots(LB.own),2,'seat freed')
-- An incomplete roster must not discard accepted roles.
L.loading=true; update(L,{}); eq(LB.own.members[hn],'H','incomplete guild roster does not clear party'); L.loading=false
update(L,{hn}); deliver()
-- Count other guild members without addon; organizer can choose role manually.
update(L,{hn,'Damage Two-Realm','Damage Three-Realm','Outside Guild-Realm'}); deliver()
eq(LB.own.party['Damage Two-Realm'],true,'no-addon guild member included')
eq(LB.own.outside,1,'non-guild member only counts as an anonymous seat')
eq(LB.own.party['Outside Guild-Realm'],nil,'non-guild character name not published')
eq(LB.Slots(LB.own),5,'full party with unassigned seats')
eq(LB:CanApplyRole(LB.own,'D'),false,'full real party cannot be overbooked')
active=A; A.Sync:Send({t='DA',id=id,role='D'},'WHISPER',ln,true); deliver(); eq(LB.pending[an],nil,'owner rejects application to full party')
eq(run(L,'SetPartyRole','Damage Two-Realm','D'),true,'manual role assignment for member without addon'); deliver()
eq(LB.Slots(LB.own),5,'manual role retains occupied seats')
eq(LB:Validate(LB.own,ln),true,'full listing validates')
local invalid=L.Serialize.Decode(L.Serialize.Encode(LB.own)); invalid.party[hn]=true; eq(LB:Validate(invalid,ln),false,'duplicate seat rejected')
invalid=L.Serialize.Decode(L.Serialize.Encode(LB.own)); invalid.outside=2; eq(LB:Validate(invalid,ln),false,'overbooked listing rejected')
invalid=L.Serialize.Decode(L.Serialize.Encode(LB.own)); invalid.party='x'; eq(LB:Validate(invalid,ln),false,'invalid party map rejected')
-- Guild membership verification is not a substitute for same-party verification.
update(L,{hn}); deliver(); eq(LB.own.members['Damage Two-Realm'],nil,'manual assignment removed after party exit')
update(L,{}); update(H,{}); deliver(); eq(LB.own.members[hn],nil,'disband clears old party members'); eq(LB.Slots(LB.own),1,'solo listing retained')
-- Legacy listings (without the optional party fields) are still accepted.
local legacy={id='legacy',rev=1,at=now,lo=30,hi=50,style=2,voice=1,note='',dungeons={'A'},members={[an]='T'}}
eq(LB:Validate(legacy,an),true,'legacy listing compatible')
-- Real party members take precedence over browser-only reservations.
run(L,'Close'); deliver(); eq(run(L,'Create',{'A'},'T',30,50,2,1,''),true,'new solo listing'); deliver()
eq(run(A,'Apply',ln,'H'),true,'normal application still works'); deliver(); eq(run(L,'Decide',an,true),true,'accept normal application'); deliver()
eq(LB.own.members[an],'H','browser-only reservation present')
update(L,{hn,dn,'Damage Two-Realm','Damage Three-Realm'}); deliver()
eq(LB.own.members[an],nil,'actual party displaces browser-only reservation if needed')
eq(LB.Slots(LB.own),5,'real party seats take priority'); eq(A.DungeonBrowser.applications[ln].status,'Abgelehnt','displaced applicant informed')
-- Forever API variants: split surname, full display name, missing/secret
-- identity, and GUID matching against the native guild roster.
active=L
local originalGetUnitName,originalUnitName=GetUnitName,UnitName
GetUnitName=nil
L.party={hn}; eq(LB:PartyMembers()[hn],true,'split UnitName fallback without GetUnitName')
UnitName=function() return 'Holy Healer' end
GetUnitName=originalGetUnitName
eq(LB:PartyMembers()[hn],true,'already combined name not duplicated')
UnitName=originalUnitName
L.Roster.All=function() return {{name=hn,guid='Player-1'}} end
UnitGUID=function() return 'Player-1' end
UnitName=function() return 'Holy' end
GetUnitName=function() return 'Holy' end
eq(LB:PartyMembers()[hn],true,'GUID resolves shortened display name')
UnitGUID=nil; L.Roster.All=nil
UnitName=function() return nil end; GetUnitName=function() return nil end
eq(LB:PartyMembers(),nil,'unavailable identity is not treated as empty party')
eq(LB.partyStatus.state,'UNAVAILABLE','unavailable identity diagnosed')
UnitName=originalUnitName; GetUnitName=originalGetUnitName
GetNumSubgroupMembers=nil; GetNumGroupMembers=function() return #active.party+1 end
eq(LB:PartyMembers()[hn],true,'group count fallback')
GetNumGroupMembers=nil; GetNumSubgroupMembers=function() return #active.party end
-- Reopening a pending role check works without a new listing revision.
run(L,'Close'); deliver(); update(L,{hn}); update(H,{ln}); eq(run(L,'Create',{'A'},'T',30,50,2,1,''),true,'fresh role listing'); deliver()
local owner,request=run(H,'FindRoleRequest'); eq(owner,ln,'manual role lookup owner'); eq(request,LB.own.id,'manual role lookup listing')
eq(run(H,'ReplyPartyRole',ln,'H'),true,'manual role selection succeeds'); deliver(); eq(run(H,'FindRoleRequest'),nil,'confirmed role no longer pending')
-- Clean up the listing on logout/leave without touching native group membership.
active=L; L:Fire('GUILD_LEFT'); eq(LB.own,nil,'guild leave clears listing'); eq(next(LB.trackedParty),nil,'party tracking cleared')
print('PASS: '..count..' dungeon party assertions')
