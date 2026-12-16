-- Native guild agenda and local raid journal. UTC dates are explicit.
local _,OH=...
local UI,T,R,U=OH.UI,OH.T,OH.RaidEvents,OH.Util
local function tr(v) return T('RE_'..v) end
local function short(n) return U.ShortName(n or '') end
UI:RegisterTab({name='raidevents',label='RE_TITLE',visible=function() return OH.guild~=nil end,build=function(panel)
 local mode,page,selected,context='agenda',1,nil,nil; local formZone; local C=OH.Calendar
 local function zone() return C and C:Zone() or 'UTC' end
 local function fmt(ts) return C and C:Format(ts,zone()) or R.UTC(ts) end
 local function parse(s) if C then return C:Parse(s,formZone) end; return R.ParseUTC(s) end
 local function zoneLabel() return zone()=='LOCAL' and T('HQ_LOCAL') or 'UTC' end
  local entries,rows,fields,actions={}, {}, {}, {}
 local refresh,loadEditor,reset
 local header=UI.Text(panel,'','muted'); header:SetPoint('TOPLEFT',8,-6); header:SetPoint('RIGHT',-205,0)
 local newEvent=UI.FlatButton(panel,tr('NEW_EVENT'),190,24,function()
  if context~=OH.guildKey or not R:CanManage() then refresh(); return end
  mode='agenda'; reset(); refresh()
 end); newEvent:SetPoint('TOPRIGHT',-8,-2)
 local agenda=UI.FlatButton(panel,tr('AGENDA'),150,26,function() mode='agenda'; reset(); refresh() end); agenda:SetPoint('TOPLEFT',8,-30)
 local roster=UI.FlatButton(panel,tr('ROSTER'),150,26,function() mode='roster'; page=1; loadEditor(); refresh() end); roster:SetPoint('LEFT',agenda,'RIGHT',5,0)
 local journal=UI.FlatButton(panel,tr('JOURNAL'),150,26,function() mode='journal'; page=1; loadEditor(); refresh() end); journal:SetPoint('LEFT',roster,'RIGHT',5,0)
 local reminder=UI.FlatButton(panel,'',210,26,function() R:ToggleReminder(); refresh() end); reminder:SetPoint('LEFT',journal,'RIGHT',5,0)
 local calendar=UI.FlatButton(panel,T('HQ_CALENDAR'),150,26,function() UI:SelectTabByName('calendar') end); calendar:SetPoint('LEFT',reminder,'RIGHT',5,0); calendar:SetShown(C~=nil)
 local series=UI.FlatButton(panel,T('HQ_SERIES'),125,26,function()
  if context~=OH.guildKey or not selected or selected.owner~=OH.playerName then return end
  local created,skipped,ok=R:RepeatSeries(selected.r.id,3); refresh(); U.Print(string.format(T(ok and 'HQ_SERIES_DONE' or 'HQ_SERIES_PARTIAL'),created,skipped))
 end); series:SetPoint('LEFT',calendar,'RIGHT',5,0); series:Hide()
 local left=CreateFrame('Frame',nil,panel); left:SetPoint('TOPLEFT',8,-66); left:SetPoint('BOTTOMLEFT',8,6); left:SetWidth(338); UI.Surface(left,'panel')
 local right=CreateFrame('Frame',nil,panel); right:SetPoint('TOPLEFT',left,'TOPRIGHT',8,0); right:SetPoint('BOTTOMRIGHT',-8,6); UI.Surface(right,'panel')
 local filter=UI.Search(left,314,function() page=1; refresh() end); filter:SetPoint('TOPLEFT',12,-10)
 local range=UI.FlatButton(left,'',314,24,function() panel.historyRange=not panel.historyRange; page=1; refresh() end); range:SetPoint('TOPLEFT',12,-39)
 for i=1,10 do local b=UI.FlatButton(left,'',314,23,function()
  if context~=OH.guildKey or not R:Ready() then refresh(); return end
  local e=entries[(page-1)*10+i]; if not e then return end
  if mode=='agenda' then selected=e elseif mode=='roster' then panel.person=e.name elseif mode=='journal' then panel.entry=e end
  loadEditor(); refresh()
 end); b:SetPoint('TOPLEFT',12,-68-(i-1)*25); b.label:SetJustifyH('LEFT'); rows[i]=b end
 local prev=UI.FlatButton(left,'<',34,25,function() page=math.max(1,page-1); refresh() end); prev:SetPoint('BOTTOMLEFT',12,10)
 local nextb=UI.FlatButton(left,'>',34,25,function() if page*10<#entries then page=page+1; refresh() end end); nextb:SetPoint('BOTTOMRIGHT',-12,10)
 local pagination=UI.Text(left,'','muted'); pagination:SetPoint('BOTTOM',0,17)
 local head=UI.Text(right,'','accent'); head:SetPoint('TOPLEFT',12,-8); head:SetPoint('RIGHT',-12,0)
 local detail=UI.Text(right,'','text'); detail:SetPoint('TOPLEFT',12,-32); detail:SetPoint('RIGHT',-12,0); detail:SetHeight(83); detail:SetWordWrap(true); detail:SetJustifyH('LEFT'); if detail.SetJustifyV then detail:SetJustifyV('TOP') end
 for i=1,8 do
  local label=UI.Text(right,'','muted'); label:SetPoint('TOPLEFT',12,-122-(i-1)*26); label:SetWidth(145); label:SetWordWrap(false)
  local edit=UI.Edit(right,250,i==8 and 160 or 120); edit:SetPoint('TOPLEFT',162,-118-(i-1)*26); edit:SetPoint('RIGHT',-12,0)
  local pick=UI.FlatButton(right,'',250,23,function(self)
   local f=fields[i]; if not f.choices then return end
   if MenuUtil and MenuUtil.CreateContextMenu then local opts={}; for _,v in ipairs(f.choices) do opts[#opts+1]={label=tr(v),value=v} end; UI.ChoiceMenu(self,tr('CHOOSE'),opts,function() return edit:GetText() end,function(v) edit:SetText(v); self:SetText(tr(v)) end)
   else local idx=0; for j,v in ipairs(f.choices) do if v==edit:GetText() then idx=j end end; local v=f.choices[idx%#f.choices+1]; edit:SetText(v); self:SetText(tr(v)) end
  end); pick:SetPoint('TOPLEFT',162,-119-(i-1)*26); pick:SetPoint('RIGHT',-12,0); pick:Hide(); fields[i]={label=label,edit=edit,pick=pick}
 end
 local msg=UI.Text(right,'','accent'); msg:SetPoint('BOTTOMLEFT',12,38); msg:SetPoint('RIGHT',-12,0)
 for i=1,4 do local b=UI.FlatButton(right,'',132,25,function(self)
  if context~=OH.guildKey or not R:Ready() then refresh(); return end
  if selected and not R:Find(selected.owner,selected.r.id) then reset(); refresh(); return end
  if self.fn then local ok=self.fn(); msg:SetText(tr(ok and 'SAVED' or 'ERROR')); refresh() end
 end); b:SetPoint('BOTTOMLEFT',12+(i-1)*136,8); actions[i]=b end
 local function val(i) return fields[i].edit:GetText() or '' end
 local function set(i,v) fields[i].edit:SetText(tostring(v or '')) end
 local layout
 local function field(i,label,choices) layout[i]={label=label,choices=choices} end
 local function applyLayout()
  for i,f in ipairs(fields) do
   local spec=layout[i] or {}; local label,choices=spec.label,spec.choices
   f.label:SetText(label and tr(label) or ''); f.label:SetShown(label~=nil); UI.SetInputShown(f.edit,label~=nil and not choices)
   f.choices=choices; f.pick:SetShown(label~=nil and choices~=nil); if choices then f.pick:SetText(tr(val(i))) end
  end
  if mode=='agenda' and zone()=='LOCAL' and layout[3] and layout[3].label then fields[3].label:SetText(T('HQ_LOCAL_START')) end
 end
 local function action(i,label,fn) local b=actions[i]; b.fn=fn; b:SetText(label and tr(label) or ''); b:SetShown(fn~=nil) end
 loadEditor=function()
  formZone=zone()
  for i=1,8 do set(i,''); fields[i].edit:ClearFocus() end; msg:SetText('')
  local e=selected and selected.r
  if mode=='agenda' then
   if e and selected.owner~=OH.playerName then return end
   set(1,e and e.title); set(2,e and e.kind or 'RAID'); set(3,fmt(e and e.start or (math.floor(U.Now()/3600)+1)*3600)); set(4,e and e.duration or 120); set(5,e and e.t or 2); set(6,e and e.h or 5); set(7,e and e.d or 13); set(8,e and e.note)
  elseif mode=='roster' then
   set(1,'D'); set(2,'YES'); if selected then for _,r in ipairs(R:Roster(selected.owner,selected.r.id)) do if r.name==OH.playerName then set(1,r.role); set(2,r.status) end end end
  else set(1,'AWARD'); set(2,panel.person or ''); set(3,10) end
 end
 reset=function() selected=nil; panel.entry=nil; panel.person=nil; page=1; loadEditor(); return true end
 local function list()
  local all={}; local old=selected; if old then local r=R:Find(old.owner,old.r.id); selected=r and {owner=old.owner,r=r,key=old.key} or nil; if not selected then panel.person=nil; panel.entry=nil; loadEditor() end end
  if mode=='agenda' then for _,e in ipairs(R:List()) do if panel.historyRange or e.r.start+e.r.duration*60>U.Now() then e.label=fmt(e.r.start)..' · '..e.r.title; all[#all+1]=e end end
  elseif mode=='roster' and selected then for _,r in ipairs(R:Roster(selected.owner,selected.r.id)) do local profile=OH.Profile and OH.Profile:Get(r.name); r.label=short(r.name)..' · '..tr(r.role)..' · '..tr(r.position)..(profile and profile.rr and ' · '..tr('READY') or ''); all[#all+1]=r end
  elseif mode=='journal' then for _,r in ipairs(R:History()) do all[#all+1]={id=r.id,r=r,label='#'..r.id..' · '..tr(r.kind)..' · '..short(r.person)..(r.void and ' · '..tr('VOIDED') or '')} end end
  entries={}; local q=U.SearchKey(U.Trim(filter:GetText())); for _,e in ipairs(all) do if U.Contains(e.label,q) then entries[#entries+1]=e end end
  page=math.max(1,math.min(page,math.max(1,math.ceil(#entries/10))))
  for i,b in ipairs(rows) do local e=entries[(page-1)*10+i]; b:SetShown(e~=nil); b:SetText(e and e.label or ''); b:SetSelected(e~=nil and ((mode=='agenda' and selected and selected.key==e.key) or (mode=='roster' and panel.person==e.name) or (mode=='journal' and panel.entry and panel.entry.id==e.id)) or false) end
  pagination:SetText(page..' / '..math.max(1,math.ceil(#entries/10))..' · '..#entries)
 end
 local function render()
  if context~=OH.guildKey then context=OH.guildKey; mode='agenda'; panel.historyRange=false; reset(); filter:SetText('') end
  if formZone~=zone() then loadEditor() end
  if mode=='journal' and not R:CanManage() then mode='agenda'; reset() end
  agenda:SetSelected(mode=='agenda'); roster:SetSelected(mode=='roster'); journal:SetSelected(mode=='journal'); journal:SetShown(R:CanManage()); reminder:SetText(tr('REMINDERS')..': '..T(R:ReminderEnabled() and 'an' or 'aus')); range:SetShown(mode=='agenda'); range:SetText(tr(panel.historyRange and 'ALL' or 'UPCOMING'))
  newEvent:SetShown(R:Ready()); if newEvent.SetEnabled then newEvent:SetEnabled(R:CanManage()) end; header:SetText(string.format(tr('SUMMARY'),R:Summary())..(R:Ready() and not R:CanManage() and (' · '..T('RE_NO_CREATE')) or '')); for i=1,8 do field(i) end; for i=1,4 do action(i) end; head:SetText(''); detail:SetText(''); list()
  series:Hide()
  if not R:Ready() then detail:SetText(T('Gildenliste wird geladen.')); return end
  local e=selected; local r=e and e.r
  series:SetShown(C~=nil and mode=='agenda' and e~=nil and e.owner==OH.playerName and R:CanManage())
  if mode=='agenda' then
   head:SetText(r and r.title or tr('NEW_EVENT')); detail:SetText(r and (fmt(r.start)..' '..zoneLabel()..' · '..short(e.owner)..' · '..tr(r.kind)..'\n'..tr('CAPACITY')..': '..r.t..'/'..r.h..'/'..r.d..'\n'..r.note) or (not R:CanManage() and T('RE_NO_CREATE') or (zone()=='LOCAL' and T('HQ_LOCAL_HELP') or tr('HELP'))))
   if R:CanManage() and (not e or e.owner==OH.playerName) then
    for i,k in ipairs({'EVENT_NAME','TYPE','DATE','DURATION','TANKS','HEALERS','DAMAGE','NOTE'}) do field(i,k,i==2 and R.KINDS or nil) end
    action(1,'SAVE',function() local ok=R:Save({title=val(1),kind=val(2),start=parse(val(3)),duration=tonumber(val(4)),t=tonumber(val(5)),h=tonumber(val(6)),d=tonumber(val(7)),note=val(8)},e and r.slot); if ok then reset() end; return ok end)
    if e then action(2,'CANCEL_EVENT',function() if R:Cancel(r.slot) then return reset() end end); action(3,'REPEAT',function() return R:Repeat(r) end) else action(3,'SYNC',function() return R:Request() end) end
   end
   if e and (e.owner~=OH.playerName or not R:CanManage()) then action(1,'ROSTER',function() mode='roster'; page=1; loadEditor(); return true end) end
   if R:CanManage() then action(4,'NEW',reset) end
   if not e and not R:CanManage() then action(1,'SYNC',function() return R:Request() end) end
  elseif mode=='roster' then
   head:SetText(r and r.title or tr('SELECT_EVENT')); if not r then detail:SetText(tr('SELECT_EVENT')); action(1,'AGENDA',function() mode='agenda'; reset(); return true end); return end
   local counts={T=0,H=0,D=0}; local wait=0; for _,a in ipairs(R:Roster(e.owner,r.id)) do if a.position=='CONFIRMED' then counts[a.role]=counts[a.role]+1 elseif a.position=='WAITLIST' then wait=wait+1 end end
   detail:SetText(fmt(r.start)..' '..zoneLabel()..'\n'..tr('CAPACITY')..': '..counts.T..'/'..r.t..' · '..counts.H..'/'..r.h..' · '..counts.D..'/'..r.d..'\n'..tr('WAITLIST')..': '..wait..' · '..(panel.person or ''))
   if r.start>U.Now() then field(1,'ROLE',R.ROLES); field(2,'RESPONSE',R.STATES); action(1,'RSVP',function() return R:Respond(e.owner,r.id,val(1),val(2)) end) end
   if R:CanManage() then action(2,'JOURNAL',function() mode='journal'; page=1; panel.entry=nil; loadEditor(); return true end) end
   action(3,'SYNC',function() return R:Request() end); action(4,'AGENDA',function() mode='agenda'; page=1; loadEditor(); return true end)
  else
   head:SetText(tr('JOURNAL')); local ent=panel.entry and panel.entry.r; local person=val(2); local stats=R:Stats(person)
   detail:SetText(ent and ('#'..ent.id..' · '..tr(ent.kind)..' · '..ent.person..' · '..ent.points..' DKP · #'..ent.item..'\n'..ent.title..' · '..ent.note..(ent.void and (' · '..tr('VOIDED')) or '')) or ((r and r.title or tr('NO_EVENT'))..'\n'..tr('LOCAL_ONLY')..'\n'..person..' · DKP: '..stats.dkp..' · '..tr('ATTENDED')..': '..stats.attended..' · '..tr('ABSENT')..': '..stats.absent))
   field(1,'TYPE',R.LOG_TYPES); field(2,'PERSON'); field(3,'POINTS'); field(4,'ITEM'); field(5,'NOTE')
   action(1,'SAVE',function() local ok=R:Log(val(1),val(2),tonumber(val(3)),tonumber(val(4)),val(5),e and e.owner,r and r.id); if ok then panel.entry=nil; loadEditor() end; return ok end)
   if ent and not ent.void then action(2,'VOID',function() return R:Void(ent.id) end) end
   action(3,'STATS',function() return true end); action(4,'NEW',function() panel.entry=nil; loadEditor(); return true end)
  end
 end
 refresh=function() layout={}; render(); applyLayout() end
 panel.inputContext=function()
  local r=selected and R:Find(selected.owner,selected.r.id)
  return tostring(zone())..':'..tostring(r and r.rev or '')
 end
 panel.refresh=refresh; reset()
 function UI:OpenRaidEvent(owner,id)
  self:Toggle('raidevents'); if context~=OH.guildKey then refresh() end
  local r=R:Find(owner,id); if not r then return false end
  selected={owner=owner,r=r,key=owner..':'..string.format('%.0f',id)}; mode='roster'; page=1; panel.person=nil; panel.entry=nil; loadEditor(); refresh(); return true
 end
end,refresh=function(panel) panel.refresh() end})
