-- Guild-only dungeon listings. Only the listing owner can publish its state.
local _, OH = ...
local B = OH:NewModule('DungeonBrowser')
local U,V = OH.Util,OH.Validation
B.TTL=180
B.roles={{key='T',label='Tank'},{key='H',label='Heiler'},{key='D',label='Schaden'}}
B.styles={'Entspannt','Normal','Schnell','Questlauf','Farmrun'}
B.voices={'Keiner','Discord','WoW-Sprachchat'}
-- Suggested ranges, not server-enforced requirements. Custom destinations supported.
B.catalog={
 {"Der Flammenschlund",13,18,"DB_LOC_Der Flammenschlund","DUNGEON_RAGEFIRE"},
 {"Hall of Thanes",13,20,"DB_LOC_Hall of Thanes","DUNGEON_THANES"},
 {"Ruins of Lordaeron",15,22,"DB_LOC_Ruins of Lordaeron","DUNGEON_LORDAERON"},
 {"Die Höhlen des Wehklagens",15,24,"DB_LOC_Die Höhlen des Wehklagens","DUNGEON_WAILING_CAVERNS"},
 {"Die Todesminen",17,26,"DB_LOC_Die Todesminen","DUNGEON_DEADMINES"},
 {"Burg Schattenfang",20,30,"DB_LOC_Burg Schattenfang","DUNGEON_SHADOWFANG"},
 {"Die Tiefschwarze Grotte",24,32,"DB_LOC_Die Tiefschwarze Grotte","DUNGEON_BLACKFATHOM"},
 {"Das Verlies",24,32,"DB_LOC_Das Verlies","DUNGEON_STOCKADES"},
 {"Excavation Site: Wetlands",26,33,"DB_LOC_Excavation Site: Wetlands","DUNGEON_WETLANDS_EXCAVATION"},
 {"City of Dalaran",28,35,"DB_LOC_City of Dalaran","DUNGEON_DALARAN"},
 {"Gnomeregan",29,38,"DB_LOC_Gnomeregan","DUNGEON_GNOMEREGAN"},
 {"Kral von Razorfen",29,38,"DB_LOC_Kral von Razorfen","DUNGEON_RAZORFEN_KRAUL"},
 {"Scharlachroter Friedhof",30,38,"DB_LOC_Scharlachroter Friedhof","DUNGEON_SCARLET_GRAVEYARD"},
 {"Scharlachrote Bibliothek",33,41,"DB_LOC_Scharlachrote Bibliothek","DUNGEON_SCARLET_LIBRARY"},
 {"Die Versunkene Stadt",35,40,"DB_LOC_Die Versunkene Stadt","DUNGEON_SUNKEN_CITY"},
 {"Scharlachrote Waffenkammer",36,44,"DB_LOC_Scharlachrote Waffenkammer","DUNGEON_SCARLET_ARMORY"},
 {"Hügel von Razorfen",37,46,"DB_LOC_Hügel von Razorfen","DUNGEON_RAZORFEN_DOWNS"},
 {"Scharlachrotes Kloster – Kathedrale",38,46,"DB_LOC_Scharlachrotes Kloster – Kathedrale","DUNGEON_SCARLET_CATHEDRAL"},
 {"Krol'dok Stronghold",40,45,"DB_LOC_Krol'dok Stronghold","DUNGEON_KROLDOK"},
 {"Uldaman",41,51,"DB_LOC_Uldaman","DUNGEON_ULDAMAN"},
 {"Zul’Farrak",44,54,"DB_LOC_Zul’Farrak","DUNGEON_ZULFARRAK"},
 {"Maraudon",46,55,"DB_LOC_Maraudon","DUNGEON_MARAUDON"},
 {"Alcaz Prison",48,53,"DB_LOC_Alcaz Prison","DUNGEON_ALCAZ"},
 {"Versunkener Tempel",50,60,"DB_LOC_Versunkener Tempel","DUNGEON_SUNKEN_TEMPLE"},
 {"Schwarzfelstiefen",52,60,"DB_LOC_Schwarzfelstiefen","DUNGEON_BLACKROCK_DEPTHS"},
 {"Düsterbruch Ost",54,60,"DB_LOC_Düsterbruch Ost","DUNGEON_DIRE_MAUL_EAST"},
 {"Blackmaw Hold",55,60,"DB_LOC_Blackmaw Hold","DUNGEON_BLACKMAW"},
 {"Untere Schwarzfelsspitze",55,60,"DB_LOC_Untere Schwarzfelsspitze","DUNGEON_LOWER_BLACKROCK_SPIRE"},
 {"Düsterbruch Nord",56,60,"DB_LOC_Düsterbruch Nord","DUNGEON_DIRE_MAUL_NORTH"},
 {"Düsterbruch West",56,60,"DB_LOC_Düsterbruch West","DUNGEON_DIRE_MAUL_WEST"},
 {"Scholomance",58,60,"DB_LOC_Scholomance","DUNGEON_SCHOLOMANCE"},
 {"Shaper's Terrace",58,60,"DB_LOC_Shaper's Terrace","DUNGEON_SHAPERS_TERRACE"},
 {"Stratholme Haupttor",58,60,"DB_LOC_Stratholme Haupttor","DUNGEON_STRATHOLME_MAIN"},
 {"Stratholme Dienstbotentor",58,60,"DB_LOC_Stratholme Dienstbotentor","DUNGEON_STRATHOLME_SERVICE"},
 {"Obere Schwarzfelsspitze",59,60,"DB_LOC_Obere Schwarzfelsspitze","DUNGEON_UPPER_BLACKROCK_SPIRE"},
}
-- Stable internal IDs, independent of display text; protocol 3 still uses its
-- canonical legacy catalog keys so existing clients render the same listings.
local byID,byLegacy={},{}
for _,row in ipairs(B.catalog) do byID[row[5]]=row; byLegacy[row[1]]=row end
function B:CatalogEntry(value) return byID[value] or byLegacy[value] end
function B:DungeonID(value) local row=self:CatalogEntry(value); return row and row[5] end
function B:DungeonWireKey(value) local row=self:CatalogEntry(value); return row and row[1] or value end
function B:DungeonLabel(value)
 local row=self:CatalogEntry(value); local T=OH.T or function(k) return k end
 if row then return T(row[1]) end
 if value=='Düsterbruch' or value=='Stratholme' then return T(value) end
 return value
end
local roles={T=true,H=true,D=true}
local limits={T=1,H=1,D=3}
local function txt(s,n) return type(s)=='string' and #s<=n and not s:find('[%c|]') end
local function integer(x,a,b) return V.Number(x,a,b,true) end
local function clean(s,n) return U.Clip(U.Trim((s or ''):gsub('[%c|]',' ')),n) end
local function counts(r)
 local c={T=0,H=0,D=0}; for _,role in pairs(r.members) do c[role]=c[role]+1 end; return c
end
B.Counts=counts
-- Unassigned party members reserve real seats without inventing combat roles.
function B.Slots(r)
 return U.Count(r.members or {})+U.Count(r.party or {})+(r.outside or 0)
end
function B:CanApplyRole(r,role)
 return roles[role] and self.Slots(r)<5 and counts(r)[role]<limits[role]
end
-- Only guild character names are published. Other party members count as seats.
-- nil denotes an unavailable/incomplete snapshot, never an empty party.
-- Forever's second UnitName return is a surname, not a realm. Resolve
-- against canonical roster identities, never guess from a first name alone.
local function readAPI(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b=pcall(fn,...)
 if ok and U.Accessible(a,b) then return a,b end
end
local function validName(s)
 return type(s)=='string' and s~='' and s~=UNKNOWNOBJECT and s~=UNKNOWN and not s:find('[%c|]')
end
function B:ResolvePartyUnit(unit)
 local guid=readAPI(UnitGUID,unit)
 if type(guid)=='string' and guid~='' and OH.Roster.All then
  for _,m in ipairs(OH.Roster:All()) do
   if U.Accessible(m.guid) and type(m.guid)=='string' and m.guid==guid and V.Name(m.name) then return m.name,true,'GUID' end
  end
 end
 local display=readAPI(GetUnitName,unit,true)
 local first,last=readAPI(UnitName,unit)
 local split
 if validName(first) and validName(last) and not first:find(' ',1,true) and not first:find('-',1,true) then split=first..' '..last end
 -- Prefer an explicit surname over any API returning only a first name.
 local full=split or (validName(display) and display) or (validName(first) and first)
 if not full then
  local name=readAPI(NameUtil and NameUtil.GetUnmodifiedUnitFullName,unit)
  if validName(name) then full=name end
 end
 if not full then return nil,false,'UNAVAILABLE' end
 local name=U.FullName(full)
 if not V.Name(name) then return nil,false,'UNAVAILABLE' end
 if OH.Roster:Get(name) then return name,true,split and 'SPLIT' or 'NAME' end
 -- Realm suffixes can differ between APIs; match an exact full character
 -- name only when it uniquely identifies a guild member.
 if OH.Roster.All and U.BaseName(name):find(' ',1,true) then
  local match
  for _,m in ipairs(OH.Roster:All()) do
   if V.Name(m.name) and U.BaseName(m.name)==U.BaseName(name) then
    if match and match~=m.name then return name,false,'AMBIGUOUS' end
    match=m.name
   end
  end
  if match then return match,true,'FULL_NAME' end
 end
 return name,false,'NOT_IN_ROSTER'
end
function B:PartyMembers()
 self.partyStatus={state='UNAVAILABLE',rows={}}
 if readAPI(IsInRaid)==true then self.partyStatus.state='RAID'; return nil end
 if OH.Roster.IsLoaded and not OH.Roster:IsLoaded() then self.partyStatus.state='ROSTER'; return nil end
 local n=readAPI(GetNumSubgroupMembers)
 if not integer(n,0,4) then
  local total=readAPI(GetNumGroupMembers)
  if integer(total,0,5) then n=math.max(0,total-1) end
 end
 if not integer(n,0,4) then return nil end
 self.partyStatus.count=n
 local members,outside,seen={},0,{}
 for i=1,n do
  local name,inGuild,source=self:ResolvePartyUnit('party'..i)
  self.partyStatus.rows[i]={name=name,source=source}
  if not name or name==OH.playerName or seen[name] then return nil end
  seen[name]=true
  if inGuild then members[name]=true else outside=outside+1 end
 end
 self.partyStatus.state='READY'
 return members,outside
end
function B:PrintPartyStatus()
 self:PartyMembers()
 local T=OH.T or function(k) return k end
 local s=self.partyStatus
 U.Print(string.format(T('DB_PARTY_STATUS'),s.state,s.count or 0))
 for i,row in ipairs(s.rows) do U.Print('party'..i..': '..(row.name or '?')..' ['..row.source..']') end
 local r=self.own
 if r and not r.closed then U.Print(string.format(T('DB_PARTY_LISTING'),self.Slots(r),U.Count(r.party or {}))) end
end
function B:IsPartyPeer(name)
 local members=self:PartyMembers(); return members and members[name]==true
end
function B:ReconcileParty()
 local r=self.own; if not r or r.closed then return false end
 local actual,outside=self:PartyMembers(); if not actual then return false end
 local changed=false
 self.trackedParty=self.trackedParty or {}
 r.party=r.party or {}
 for name in pairs(self.trackedParty) do
  if not actual[name] then
   if r.members[name] or r.party[name] then changed=true end
   r.members[name]=nil; r.party[name]=nil; self.trackedParty[name]=nil
  end
 end
 if (r.outside or 0)~=outside then r.outside=outside; changed=true end
 for name in pairs(actual) do
  self.trackedParty[name]=true
  if self.pending[name] then self.pending[name]=nil; changed=true end
  if not r.members[name] and not r.party[name] then r.party[name]=true; changed=true end
 end
 -- Real party seats take precedence over browser-only reservations. Notify
 -- displaced applicants; never silently overbook the five-player party.
 if self.Slots(r)>5 then
  local reservations={}
  for name in pairs(r.members) do if name~=OH.playerName and not actual[name] then reservations[#reservations+1]=name end end
  table.sort(reservations)
  for _,name in ipairs(reservations) do
   if self.Slots(r)<=5 then break end
   r.members[name]=nil; changed=true
   OH.Sync:Send({t='DR',id=r.id,ok=false},'WHISPER',name,true)
  end
 end
 return changed
end
function B:CanChoosePartyRole(owner,role)
 local r=self.listings[owner]
 return roles[role] and r and not r.closed and U.Now()-r.at<=self.TTL and r.party and r.party[OH.playerName] and self:IsPartyPeer(owner) and counts(r)[role]<limits[role]
end
function B:ReplyPartyRole(owner,role)
 if not self:CanChoosePartyRole(owner,role) then return false end
 return OH.Sync:Send({t='DPR',id=self.listings[owner].id,role=role},'WHISPER',owner,true)
end
function B:SetPartyRole(name,role)
 local r=self.own
 if not r or r.closed or not roles[role] or not r.party or not r.party[name] or not self:IsPartyPeer(name) or counts(r)[role]>=limits[role] then return false end
 r.party[name]=nil; r.members[name]=role; self.pending[name]=nil
 self:Publish(); self:Changed(); return true
end
function B:FindRoleRequest()
 for owner,r in pairs(self.listings) do
  if owner~=OH.playerName and not r.closed and U.Now()-r.at<=self.TTL and r.party and r.party[OH.playerName] and self:IsPartyPeer(owner) then return owner,r.id end
 end
end
function B:CheckRoleRequests()
 local current={}
 for owner,r in pairs(self.listings) do
  if owner~=OH.playerName and not r.closed and U.Now()-r.at<=self.TTL and r.party and r.party[OH.playerName] and self:IsPartyPeer(owner) then
   local key=owner..':'..r.id; current[key]=true
   if not self.roleNotified[key] then OH:Fire('DUNGEON_ROLE_REQUEST',owner,r.id) end
  end
 end
 self.roleNotified=current
end
function B:Validate(r,owner)
 if type(r)~='table' or not txt(r.id,64) or r.id=='' or not integer(r.rev,1,2147483647) or not integer(r.at,0,2147483647) or math.abs(U.Now()-r.at)>self.TTL then return false end
 if r.closed==true then return true end
 if r.closed~=nil or not integer(r.lo,1,100) or not integer(r.hi,r.lo,100) or not txt(r.note,240) or not integer(r.style,1,#self.styles) or not integer(r.voice,1,#self.voices) then return false end
 if type(r.dungeons)~='table' or #r.dungeons<1 or #r.dungeons>12 then return false end
 local n=0; for k,v in pairs(r.dungeons) do n=n+1; if not integer(k,1,#r.dungeons) or not txt(v,100) or v=='' then return false end end
 if n~=#r.dungeons or type(r.members)~='table' or not roles[r.members[owner]] then return false end
 n=0; for name,role in pairs(r.members) do n=n+1; if n>5 or not V.Name(name) or not roles[role] then return false end end
 if r.party~=nil then
  if type(r.party)~='table' then return false end
  for name,pending in pairs(r.party) do n=n+1; if n>5 or not V.Name(name) or pending~=true or r.members[name] then return false end end
 end
 if r.outside~=nil and not integer(r.outside,0,4) then return false end
 local c=counts(r); return n+(r.outside or 0)<=5 and c.T<=1 and c.H<=1 and c.D<=3
end
function B:Changed() OH:Fire('DUNGEON_UPDATED') end
function B:Publish(target)
 if not OH.guild or not self.own then return false end
 self.own.at=U.Now(); self.own.rev=self.own.rev+1
 return OH.Sync:Send({t='DL',r=self.own},target and 'WHISPER' or 'GUILD',target,true)
end
function B:Create(dungeons,role,lo,hi,style,voice,note)
 if not OH.guild or not roles[role] then return false,'Wähle eine Rolle und trete einer Gilde bei.' end
 if self.own and not self.own.closed then return false,'Schließe zuerst deine aktive Suche.' end
 local list={}; for _,s in ipairs(type(dungeons)=='table' and dungeons or {}) do if #list<12 and type(s)=='string' then s=clean(self:DungeonWireKey(s),100); if s~='' then list[#list+1]=s end end end
 self.serial=(self.serial or 0)+1
 local r={id=U.Now()..':'..math.floor(GetTime()*1000)..':'..self.serial,rev=1,at=U.Now(),lo=lo,hi=hi,style=style,voice=voice,note=clean(note,240),dungeons=list,members={[OH.playerName]=role}}
 if not self:Validate(r,OH.playerName) then return false,'Bitte Dungeons, Levelbereich und Spielstil prüfen.' end
 self.own=r; self.pending={}; self.trackedParty={}; self.listings[OH.playerName]=r; self:ReconcileParty(); self:Publish(); self:Changed(); return true
end
function B:Close()
 if not self.own or self.own.closed then return end
 self.own={id=self.own.id,rev=self.own.rev,at=U.Now(),closed=true}; self.listings[OH.playerName]=self.own; self.pending={}; self:Publish(); self:Changed()
end
function B:Apply(owner,role)
 local r=self.listings[owner]; if not OH.guild or owner==OH.playerName or not r or r.closed or U.Now()-r.at>self.TTL or not roles[role] or r.members[OH.playerName] or (r.party and r.party[OH.playerName]) then return false end
 local level=UnitLevel('player'); if level<r.lo or level>r.hi or not self:CanApplyRole(r,role) then return false end
 local previous=self.applications[owner]; if previous and previous.status=='Angefragt' and U.Now()-previous.at<self.TTL then return false end
 if not OH.Sync:Send({t='DA',id=r.id,role=role},'WHISPER',owner,true) then return false end
 self.applications[owner]={id=r.id,role=role,status='Angefragt',at=U.Now()}; self:Changed(); return true
end
function B:Withdraw(owner)
 local r=self.listings[owner]; if not r or r.closed or owner==OH.playerName then return end
 OH.Sync:Send({t='DW',id=r.id},'WHISPER',owner,true); self.applications[owner]=nil; self:Changed()
end
function B:Decide(name,accept)
 local r,p=self.own,self.pending[name]; if not r or r.closed or not p then return false end
 local m=OH.Roster:Get(name)
 if accept and (not m or not m.online or m.level<r.lo or m.level>r.hi or not self:CanApplyRole(r,p.role)) then return false end
 if accept then r.members[name]=p.role end
 self.pending[name]=nil; OH.Sync:Send({t='DR',id=r.id,ok=accept==true},'WHISPER',name,true)
 self:Publish(); self:Changed(); return true
end
function B:Remove(name)
 local r=self.own; if not r or r.closed or name==OH.playerName or not r.members[name] then return end
 r.members[name]=nil; if self:IsPartyPeer(name) then r.party=r.party or {}; r.party[name]=true end; OH.Sync:Send({t='DR',id=r.id,ok=false},'WHISPER',name,true); self:Publish(); self:Changed()
end
function B:Receive(kind,d,sender,channel)
 if not OH.guild or sender==OH.playerName or not OH.Roster:Get(sender) or type(d)~='table' then return end
 if kind=='DQ' and channel=='GUILD' then
  if self.own and not self.own.closed and U.Now()-(self.lastReply or 0)>=5 then self.lastReply=U.Now(); if self:ReconcileParty() then self:Changed() end; self:Publish(sender) end
 elseif kind=='DL' and (channel=='GUILD' or channel=='WHISPER') then
  local r=d.r; if not self:Validate(r,sender) then return end
  local old=self.listings[sender]; if old and ((old.id==r.id and (old.rev>=r.rev or (old.closed and not r.closed))) or (old.id~=r.id and old.at>r.at)) then return end
  local retired=self.retired[sender] or {}; self.retired[sender]=retired
  if retired[r.id] then return end
  if old and old.id~=r.id then retired[old.id]=U.Now() end
  self.listings[sender]=r
  local a=self.applications[sender]; if a then if r.closed or a.id~=r.id then self.applications[sender]=nil elseif r.members[OH.playerName] then a.status='Angenommen' elseif a.status=='Angenommen' then a.status='Nicht mehr in Gruppe' end end
  self:CheckRoleRequests(); self:Changed()
 elseif channel=='WHISPER' and kind=='DPR' then
  local r=self.own; if r and not r.closed and d.id==r.id then self:SetPartyRole(sender,d.role) end
 elseif channel=='WHISPER' and kind=='DA' then
  local r=self.own; local m=OH.Roster:Get(sender)
  if r and not r.closed and d.id==r.id and roles[d.role] and not r.members[sender] and not (r.party and r.party[sender]) and m and m.online and m.level>=r.lo and m.level<=r.hi and self:CanApplyRole(r,d.role) and (self.pending[sender] or U.Count(self.pending)<50) then self.pending[sender]={role=d.role,at=U.Now()}; self:Changed() end
 elseif channel=='WHISPER' and kind=='DW' then
  local r=self.own; if r and not r.closed and d.id==r.id then self.pending[sender]=nil; self:Remove(sender); self:Changed() end
 elseif channel=='WHISPER' and kind=='DR' and type(d.ok)=='boolean' then
  local a=self.applications[sender]; if a and a.id==d.id then a.status=d.ok and 'Angenommen' or 'Abgelehnt'; self:Changed() end
 end
end
function B:Query()
 if self:ReconcileParty() then self:Publish(); self:Changed() end
 if not OH.guild or U.Now()-(self.lastQuery or 0)<5 then return end
 self.lastQuery=U.Now(); OH.Sync:Send({t='DQ'},'GUILD',nil,true)
end
function B:Tick()
 if not OH.guild then return end
 local now=U.Now(); local changed=false
 for owner,r in pairs(self.listings) do if owner~=OH.playerName and (now-r.at>self.TTL or not OH.Roster:Get(owner)) then self.listings[owner]=nil; self.applications[owner]=nil; changed=true end end
 for owner,ids in pairs(self.retired) do for id,at in pairs(ids) do if now-at>self.TTL then ids[id]=nil end end; if not next(ids) then self.retired[owner]=nil end end
 for name,p in pairs(self.pending) do if now-p.at>self.TTL then self.pending[name]=nil; changed=true end end
 for owner,a in pairs(self.applications) do if a.status=='Angefragt' and now-a.at>self.TTL then a.status='Keine Antwort'; changed=true end end
 if self.own and not self.own.closed then if self:ReconcileParty() then changed=true end; self:Publish() end
 self:CheckRoleRequests()
 if changed then self:Changed() end
end
function B:OnInit()
 self.listings={}; self.pending={}; self.applications={}; self.retired={}; self.roleNotified={}; self.trackedParty={}
 OH:Listen('SYNC_MESSAGE',function(...) self:Receive(...) end)
 OH:Listen('GUILD_LEFT',function() self.listings={}; self.pending={}; self.applications={}; self.retired={}; self.roleNotified={}; self.trackedParty={}; self.own=nil; self.lastQuery=nil; self.lastReply=nil; self:Changed() end)
 local function updateParty()
  if not OH.guild then return end
  if self:ReconcileParty() then self:Publish(); self:Changed() end
  self:CheckRoleRequests()
 end
 OH:RegisterEvent('GROUP_ROSTER_UPDATE',updateParty)
 OH:RegisterEvent('PLAYER_ENTERING_WORLD',updateParty)
 OH:RegisterEvent('UNIT_NAME_UPDATE',function(_,unit) if U.Accessible(unit) and type(unit)=='string' and unit:match('^party[1-4]$') then updateParty() end end)
 OH:Listen('ROSTER_UPDATED',updateParty)
 OH:RegisterEvent('PLAYER_LOGOUT',function() self:Close() end)
 self.ticker=OH.Every(45,function() self:Tick() end)
end
