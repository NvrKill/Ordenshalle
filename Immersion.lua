-- Local-only companion UI. No new network messages, no protected actions.
local _, OH = ...
local UI,U,T=OH.UI,OH.Util,OH.T
local I=OH:NewModule('Immersion')
local defaults={hud=false,micro=false,roster=false,radar=false,nameplates=false,toasts=true,groupToasts=true,applicationToasts=true,economyToasts=false,extendedTips=true,hideCombat=true,hideInstance=false,locked=true,clickThrough=false,collapsed=false,scale=1,alpha=.9,duration=5,radius=300}
local frames,plates,units,seenGroups,seenApps,seenDecisions={},{},{},{},{},{}
local anchors={hud={'TOPRIGHT','TOPRIGHT',-30,-210},micro={'TOP','TOP',0,-32},roster={'LEFT','LEFT',30,0},radar={'BOTTOMRIGHT','BOTTOMRIGHT',-35,170}}
local validPoints={TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true,CENTER=true}
function I:Settings()
 local db=OH.charDB or {}; if type(db.immersion)~='table' then db.immersion={} end
 local p=db.immersion
 for k,v in pairs(defaults) do if type(p[k])~=type(v) then p[k]=v end end
 p.scale=UI.Clamp(p.scale,.65,1.3,1); p.alpha=UI.Clamp(p.alpha,.2,1,.9); p.duration=UI.Clamp(p.duration,3,12,5); p.radius=UI.Clamp(p.radius,100,1000,300)
 if type(p.positions)~='table' then p.positions={} end
 return p
end
function I:CanShow()
 local p=self:Settings()
 return OH.guild~=nil and not (p.hideCombat and InCombatLockdown and InCombatLockdown()) and not (p.hideInstance and IsInInstance and IsInInstance())
end
function I:CanToast()
 return self:Settings().toasts and self:CanShow()
end
function I:Groups()
 local list={}; if not OH.guild then return list end
 for owner,r in pairs(OH.DungeonBrowser.listings or {}) do
  if not r.closed and U.Now()-r.at<=OH.DungeonBrowser.TTL and OH.Roster:Get(owner) then list[#list+1]={owner=owner,r=r} end
 end
 table.sort(list,function(a,b) if a.r.at~=b.r.at then return a.r.at>b.r.at end return a.owner<b.owner end)
 return list
end
function I:GroupText(r)
 local names={}; for _,name in ipairs(r.dungeons or {}) do
  local label=name; for _,entry in ipairs(OH.DungeonBrowser.catalog or {}) do if entry[1]==name then label=T(name); break end end
  names[#names+1]=label
 end
 return table.concat(names,', ')
end
function I:Online()
 local list={}; if not OH.guild then return list end
 for _,m in ipairs(OH.Roster:All()) do if m.online then list[#list+1]=m end end
 table.sort(list,function(a,b) return a.name<b.name end); return list
end
function I:Nearby(x,y,instance,radius)
 local list={}; if not OH.guild or not U.Accessible(x) or not U.Accessible(y) or not U.Accessible(instance) or type(x)~='number' or type(y)~='number' or type(instance)~='number' then return list end
 for name,pos in pairs(OH.Map.positions or {}) do
  if name~=OH.playerName and OH.Roster:Get(name) and pos.i==instance and GetTime()-(pos.at or 0)<75 and type(pos.X)=='number' and type(pos.Y)=='number' then
   local east,north=y-pos.Y,pos.X-x; local d=math.sqrt(east*east+north*north)
   if d<=radius then list[#list+1]={name=name,x=east/radius,y=north/radius,d=d} end
  end
 end
 table.sort(list,function(a,b) if a.d~=b.d then return a.d<b.d end return a.name<b.name end); return list
end
local function go(page) UI:Toggle(page) end
local function text(p,s,key,x,y)
 local l=UI.Text(p,s,key or 'text'); l:SetPoint('TOPLEFT',x,y); l:SetPoint('RIGHT',-8,0); l:SetWordWrap(false); return l
end
local function place(f,key)
 local p=I:Settings(); local a=p.positions[key]; if type(a)~='table' or not validPoints[a[1]] or not validPoints[a[2]] or type(a[3])~='number' or type(a[4])~='number' then a=anchors[key] end
 f:ClearAllPoints(); f:SetPoint(a[1],UIParent,a[2],a[3],a[4])
end
local function window(key,w,h,title)
 local f=CreateFrame('Frame',nil,UIParent); frames[key]=f; f:SetSize(w,h); f:SetFrameStrata('MEDIUM'); f:SetMovable(true); f:SetClampedToScreen(true); UI.Surface(f,'bg'); f:Hide()
 local bar=CreateFrame('Frame',nil,f); bar:SetPoint('TOPLEFT'); bar:SetPoint('TOPRIGHT'); bar:SetHeight(26); UI.Surface(bar,'panel'); bar:RegisterForDrag('LeftButton'); bar:EnableMouse(true); f.header=bar
 bar:SetScript('OnDragStart',function() if not I:Settings().locked and not I:Settings().clickThrough then f:StartMoving() end end)
 bar:SetScript('OnDragStop',function() f:StopMovingOrSizing(); local a,_,b,x,y=f:GetPoint(); if validPoints[a] and validPoints[b] then I:Settings().positions[key]={a,b,x,y} end end)
 f:SetScript('OnHide',function() f:StopMovingOrSizing() end)
 local label=text(bar,title,'accent',8,-6); label:SetPoint('RIGHT',-82,0)
 f.controls={}; local function control(label,x,action)
  local b=UI.FlatButton(bar,label,24,22,action); b:SetPoint('RIGHT',x,0); f.controls[#f.controls+1]=b; return b
 end
 control('X',-2,function() I:Settings()[key]=false; I:Apply() end)
 control('*',-28,function() go('immersion') end)
 place(f,key); return f
end
local function action(f,label,w,x,y,fn)
 local b=UI.FlatButton(f,label,w,23,fn); b:SetPoint('TOPLEFT',x,y); f.controls[#f.controls+1]=b; return b
end
local function makeHUD()
 local f=window('hud',300,188,'Ordenshalle'); f.summary=text(f,'','text',9,-34); f.roles=text(f,'','muted',9,-53); f.groups=text(f,'','accent',9,-74); f.lines={}
 for n=1,2 do f.lines[n]=text(f,'','text',9,-94-(n-1)*19) end
 f.sync=text(f,'','muted',9,-137); action(f,T('Dungeonbrowser'),175,8,-159,function() UI.OpenDungeonBrowser() end); f.toggle=action(f,'−',28,264,-159,function() local p=I:Settings(); p.collapsed=not p.collapsed; I:Apply() end)
 -- Header toggle remains available when the HUD is collapsed.
 f.headerToggle=UI.FlatButton(f.header,'−',24,22,function() local p=I:Settings(); p.collapsed=not p.collapsed; I:Apply() end); f.headerToggle:SetPoint('RIGHT',-54,0); f.controls[#f.controls+1]=f.headerToggle
 f.body={f.summary,f.roles,f.groups,f.lines[1],f.lines[2],f.sync,f.controls[3],f.toggle}; return f
end
local function makeMicro()
 local f=window('micro',560,58,'Ordenshalle'); f.buttons={}
 for n,d in ipairs({{'members','Online'},{'dungeons','Aktive Gruppen'},{'dungeons','Bewerbungen'},{'sync','Sync'},{'options','Positionsfreigabe'}}) do f.buttons[n]=action(f,'',108,8+(n-1)*109,-29,function() go(d[1]) end) end
 return f
end
local function makeRoster()
 local f=window('roster',300,272,T('Online-Mitglieder')); f.rows={}; f.offset=0
 for n=1,9 do local b=action(f,'',284,8,-30-(n-1)*24,function(self) if self.member and OH.guild and OH.Roster:Get(self.member) then UI:ShowMember(self.member) end end); b.label:SetJustifyH('LEFT'); f.rows[n]=b end
 f.prev=action(f,'<',34,8,-246,function() f.offset=math.max(0,f.offset-9); I:Refresh() end); f.next=action(f,'>',34,258,-246,function() f.offset=f.offset+9; I:Refresh() end); f.page=text(f,'','muted',51,-250); return f
end
local function makeRadar()
 local f=window('radar',236,284,T('Ordensradar')); f.plot=CreateFrame('Frame',nil,f); f.plot:SetSize(216,216); f.plot:SetPoint('TOP',0,-32); UI.Surface(f.plot,'panel'); f.dots={}
 local a=f.plot:CreateTexture(nil,'ARTWORK'); a:SetColorTexture(.55,.55,.55,.45); a:SetSize(1,216); a:SetPoint('CENTER')
 local b=f.plot:CreateTexture(nil,'ARTWORK'); b:SetColorTexture(.55,.55,.55,.45); b:SetSize(216,1); b:SetPoint('CENTER')
 local c=f.plot:CreateTexture(nil,'OVERLAY'); c:SetColorTexture(1,.8,.3,1); c:SetSize(7,7); c:SetPoint('CENTER'); local n=UI.Text(f.plot,'N','accent'); n:SetPoint('TOP',0,-2)
 for i=1,40 do local dot=f.plot:CreateTexture(nil,'OVERLAY'); dot:SetSize(6,6); dot:Hide(); f.dots[i]=dot end
 f.caption=text(f,'','muted',8,-254); return f
end
local makers={hud=makeHUD,micro=makeMicro,roster=makeRoster,radar=makeRadar}
function I:Apply()
 local p=self:Settings(); local allowed=self:CanShow()
 for key,make in pairs(makers) do
  local f=frames[key]; if p[key] and allowed and not f then f=make() end
  if f then
   f:SetScale(p.scale); f:SetAlpha(p.alpha); f.header:EnableMouse(not p.clickThrough); f:EnableMouse(not p.clickThrough)
   for _,b in ipairs(f.controls) do b:EnableMouse(not p.clickThrough) end
   f:SetShown(p[key] and allowed)
  end
 end
 if frames.hud then local f=frames.hud; for _,w in ipairs(f.body) do w:SetShown(not p.collapsed) end; f:SetHeight(p.collapsed and 26 or 188); f.headerToggle:SetText(p.collapsed and '+' or '−') end
 if not self:CanToast() and OH.Herald.Clear then OH.Herald:Clear() end
 self:Refresh(); self:RefreshPlates()
end
function I:Refresh()
 local p=self:Settings(); if not self:CanShow() then return end
 local h,m,r,rad=frames.hud,frames.micro,frames.roster,frames.radar
 local hv=h and h:IsShown(); local mv=m and m:IsShown(); local rv=r and r:IsShown()
 if hv or mv or rv then
  local online=OH.Roster:OnlineCount()
  local groups,apps,sync
  if hv or mv then groups=self:Groups(); apps=U.Count(OH.DungeonBrowser.pending or {}); sync=U.Count(OH.Sync.pending or {}) end
  local onlineMembers
  if (hv and not p.collapsed) or rv then onlineMembers=self:Online() end
  if hv and not p.collapsed then
   h.summary:SetText(string.format(T('%d online / %d Charaktere'),online,OH.Roster:Count()))
   local roles={T=0,H=0,D=0,['?']=0}; for _,member in ipairs(onlineMembers) do local role=OH.Specialization:Of(member.name).role; if role=='M' or role=='R' then role='D' end; roles[role]=(roles[role] or 0)+1 end
   h.roles:SetText(T('Tank')..': '..roles.T..'  '..T('Heiler')..': '..roles.H..'  '..T('Schaden')..': '..roles.D..'  ?: '..roles['?'])
   h.groups:SetText(T('Aktive Gruppen')..': '..#groups..'  ·  '..T('Bewerbungen')..': '..apps)
   for n,l in ipairs(h.lines) do local g=groups[n]; if g then l:SetText(self:GroupText(g.r)..'  '..OH.DungeonBrowser.Slots(g.r)..'/5') else l:SetText('') end end
   h.sync:SetText(T('Sync')..': '..sync..'  ·  '..T('Positionsfreigabe')..': '..T(OH.settings.map.share and 'an' or 'aus'))
  end
  if mv then for n,v in ipairs({T('Online')..': '..online,T('Aktive Gruppen')..': '..#groups,T('Bewerbungen')..': '..apps,'Sync: '..sync,T('Gildenkarte')..': '..T(OH.settings.map.share and 'an' or 'aus')}) do m.buttons[n]:SetText(v) end end
  if rv then local list=onlineMembers; r.offset=math.min(r.offset,math.max(0,math.floor((#list-1)/9)*9)); for n,b in ipairs(r.rows) do local member=list[r.offset+n]; b.member=member and member.name; b:SetShown(member~=nil); if member then b:SetText(UI:NameText(member.name,true)..'  '..member.level..'  '..(member.zone or '')) end end; r.page:SetText(#list==0 and '0' or (r.offset+1)..'–'..math.min(#list,r.offset+9)..' / '..#list) end
 end
 if rad and rad:IsShown() then
  local list={}; if (not IsInInstance or not IsInInstance()) and UnitPosition then local x,y,_,id=UnitPosition('player'); list=self:Nearby(x,y,id,p.radius) end
  for n,dot in ipairs(rad.dots) do local v=list[n]; dot:SetShown(v~=nil); if v then local member=OH.Roster:Get(v.name); local color=RAID_CLASS_COLORS and member.classFile and RAID_CLASS_COLORS[member.classFile]; dot:SetColorTexture(color and color.r or 1,color and color.g or .8,color and color.b or .3,1); dot:ClearAllPoints(); dot:SetPoint('CENTER',rad.plot,'CENTER',v.x*100,v.y*100) end end
  rad.caption:SetText(string.format(T('%d Mitglieder · %d Yards'),#list,p.radius))
 end
end
function I:Reset()
 local p=self:Settings(); p.positions={}; p.scale=1; p.alpha=.9; p.locked=true; p.clickThrough=false; p.collapsed=false
 for key,f in pairs(frames) do place(f,key) end; self:Apply()
end
-- Nameplate badge is visual only, never touches protected unit buttons. Disabled in combat/instances.
function I:PlateAllowed()
 return OH.guild~=nil and self:Settings().nameplates and C_NamePlate and C_NamePlate.GetNamePlateForUnit and not (InCombatLockdown and InCombatLockdown()) and not (IsInInstance and IsInInstance())
end
local function hidePlate(unit) local f=plates[unit]; if f then f:Hide(); f:ClearAllPoints(); end end
function I:RefreshPlate(unit)
 hidePlate(unit); if not self:PlateAllowed() or not UnitIsPlayer or not UnitIsFriend then return end
 local player,friend=UnitIsPlayer(unit),UnitIsFriend('player',unit); if not U.Accessible(player) or not U.Accessible(friend) or not player or not friend then return end
 local name=U.UnitFullName(unit); if not U.Accessible(name) or not name or not OH.Roster:Get(name) then return end
 local plate=C_NamePlate.GetNamePlateForUnit(unit); if not plate or (plate.IsForbidden and plate:IsForbidden()) or (plate.IsProtected and plate:IsProtected()) then return end
 local f=plates[unit]; if not f then f=CreateFrame('Frame',nil,UIParent); f:SetSize(17,17); f:EnableMouse(false); f.icon=f:CreateTexture(nil,'OVERLAY'); f.icon:SetAllPoints(); plates[unit]=f end
 f:SetPoint('BOTTOM',plate,'TOP',0,2); f.icon:SetTexture(UI:EmblemTexture()); f:Show()
end
function I:RefreshPlates()
 for unit in pairs(units) do OH.SafeCall(self.RefreshPlate,self,unit) end
end
function I:NoticeGroups()
 if not OH.guild then seenGroups,seenApps,seenDecisions={},{},{}; return end
 local p=self:Settings(); local B=OH.DungeonBrowser; local nextGroups,nextApps,nextDecisions={},{},{}
 for _,g in ipairs(self:Groups()) do
  local id=g.r.id; nextGroups[g.owner]=id
  if seenGroups[g.owner]~=id and g.owner~=OH.playerName and p.groupToasts then
   local level=UnitLevel('player'); local role=OH.Specialization:Of(OH.playerName).role; if role=='M' or role=='R' then role='D' end
   if level>=g.r.lo and level<=g.r.hi and B:CanApplyRole(g.r,role) and not g.r.members[OH.playerName] and not (g.r.party and g.r.party[OH.playerName]) then local owner=g.owner; OH.Herald:Show(T('Neue Gruppenausschreibung'),self:GroupText(g.r),nil,nil,function() UI.OpenDungeonBrowser('find',owner) end) end
  end
 end
 for name,a in pairs(B.pending or {}) do
  nextApps[name]=B.own and B.own.id or true
  if seenApps[name]~=nextApps[name] and p.applicationToasts then local applicant=name; OH.Herald:Show(T('Neue Bewerbung'),UI:NameText(name,true),nil,nil,function() UI.OpenDungeonBrowser('mine',OH.playerName,applicant) end) end
 end
 for name,a in pairs(B.applications or {}) do
  nextDecisions[name]=a.id..':'..a.status
  if seenDecisions[name]~=nextDecisions[name] and p.applicationToasts and (a.status=='Angenommen' or a.status=='Abgelehnt') then local owner=name; local page=a.status=='Angenommen' and 'mine' or 'find'; OH.Herald:Show(T(a.status),UI:NameText(name,true),nil,nil,function() UI.OpenDungeonBrowser(page,owner) end) end
 end
 seenGroups,seenApps,seenDecisions=nextGroups,nextApps,nextDecisions
end
function I:OnInit()
 for _,event in ipairs({'PLAYER_REGEN_DISABLED','PLAYER_REGEN_ENABLED','PLAYER_ENTERING_WORLD'}) do OH:RegisterEvent(event,function() self:Apply() end) end
 OH:RegisterEvent('NAME_PLATE_UNIT_ADDED',function(_,unit) units[unit]=true; OH.SafeCall(self.RefreshPlate,self,unit) end)
 OH:RegisterEvent('NAME_PLATE_UNIT_REMOVED',function(_,unit) units[unit]=nil; hidePlate(unit) end)
 for _,msg in ipairs({'ROSTER_UPDATED','RECORD_UPDATED','SYNC_STATUS','CONFIG_UPDATED'}) do OH:Listen(msg,function() OH.Debounce('immersion.refresh',.2,function() self:Refresh() end) end) end
 OH:Listen('DUNGEON_UPDATED',function() self:NoticeGroups(); self:Refresh() end)
 OH:Listen('ROSTER_UPDATED',function() self:RefreshPlates() end)
end
function I:OnLogin() BINDING_NAME_ORDENSHALLE_HUD=T("Hauptoverlay (HUD)"); BINDING_NAME_ORDENSHALLE_DUNGEON=T("Dungeonbrowser"); self:Apply(); self.ticker=OH.Every(2,function() for _,f in pairs(frames) do if f:IsShown() then self:Refresh(); break end end end) end
function I:OnGuildReady() self:Apply() end
function I:OnGuildLeft() self:NoticeGroups(); self:Apply() end

function I:ToggleHUD() local p=self:Settings(); p.hud=not p.hud; self:Apply() end
