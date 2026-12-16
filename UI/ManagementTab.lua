-- Guild management workspace, using existing native controls and theme palette.
local _,OH=...
local UI,T,M,U=OH.UI,OH.T,OH.Management,OH.Util
local modes={{'ann','Ankündigungen'},{'abs','Abwesenheiten'},{'rec','Rekrutierung'},{'members','Spielerakten'},{'demand','Rekrutierungsbedarf'}}
local function fmtTime(at) return at and at>0 and U.DateTime(at) or '—' end
local function statusText(s) return T('MG_'..(s or 'NONE')) end
UI:RegisterTab({name='management',label='Gildenverwaltung',visible=function() return OH.guild~=nil end,build=function(panel)
 local mode,page,selected,context='ann',1,nil,nil
 local entries,nav,rows={}, {}, {}
 local defaultEditor,filter
 local summary=UI.Text(panel,'','muted'); summary:SetPoint('TOPLEFT',8,-7); summary:SetPoint('RIGHT',-8,0); summary:SetWordWrap(false)
 local function clear() selected=nil; page=1 end
 for i,def in ipairs(modes) do
  local b=UI.FlatButton(panel,T(def[2]),174,27,function() mode=def[1]; clear(); panel.clearEditor(); defaultEditor(); filter:SetText(''); panel.refresh() end)
  b:SetPoint('TOPLEFT',8+181*(i-1),-29); nav[i]=b
 end
 local hint=UI.Text(panel,'','muted'); hint:SetPoint('TOPLEFT',8,-64); hint:SetPoint('RIGHT',-8,0); hint:SetWordWrap(true)
 local left=CreateFrame('Frame',nil,panel); left:SetPoint('TOPLEFT',8,-98); left:SetPoint('BOTTOMLEFT',8,6); left:SetWidth(355); UI.Surface(left,'panel')
 local right=CreateFrame('Frame',nil,panel); right:SetPoint('TOPLEFT',left,'TOPRIGHT',10,0); right:SetPoint('BOTTOMRIGHT',-8,6); UI.Surface(right,'panel')
 filter=UI.Search(left,330,function() page=1; panel.refresh() end); filter:SetPoint('TOPLEFT',12,-10)
 local listTitle=UI.Text(left,'','accent'); listTitle:SetPoint('TOPLEFT',12,-39)
 for i=1,10 do
  local b=UI.FlatButton(left,'',331,23,function()
   if context~=OH.guildKey or not M:Ready() then panel.refresh(); return end
   local row=entries[(page-1)*10+i]; if not row then return end
   if mode~='ann' and mode~='abs' and not M:CanManage() then panel.refresh(); return end
   selected=row; panel.loadEditor(row); panel.refresh()
  end); b:SetPoint('TOPLEFT',12,-58-(i-1)*25); b.label:SetJustifyH('LEFT'); b:HookScript('OnEnter',function(self)
   if mode=='ann' and context==OH.guildKey and M:Ready() then local e=entries[(page-1)*10+i]; if e then GameTooltip:SetOwner(self,'ANCHOR_RIGHT'); GameTooltip:SetText(e.r.title); GameTooltip:AddLine(e.r.body,1,1,1,true); GameTooltip:Show() end end
  end); b:HookScript('OnLeave',function() GameTooltip:Hide() end); rows[i]=b
 end
 local prev=UI.FlatButton(left,'<',34,25,function() page=math.max(1,page-1); panel.refresh() end); prev:SetPoint('BOTTOMLEFT',12,10)
 local nextb=UI.FlatButton(left,'>',34,25,function() if page*10<#entries then page=page+1; panel.refresh() end end); nextb:SetPoint('BOTTOMRIGHT',-12,10)
 local pagination=UI.Text(left,'','muted'); pagination:SetPoint('BOTTOM',0,17)
 local head=UI.Text(right,'','accent','GameFontNormal'); head:SetPoint('TOPLEFT',12,-10); head:SetPoint('RIGHT',-12,0)
 local detail=UI.Text(right,'','text'); detail:SetPoint('TOPLEFT',12,-36); detail:SetPoint('RIGHT',-12,0); detail:SetWordWrap(true); detail:SetJustifyH('LEFT'); if detail.SetJustifyV then detail:SetJustifyV('TOP') end; detail:SetHeight(130)
 local fields={}
 for i=1,3 do
  local label=UI.Text(right,'','muted'); label:SetPoint('TOPLEFT',12,-171-(i-1)*32); label:SetWidth(125); label:SetWordWrap(false)
  local edit=UI.Edit(right,250,i==1 and 120 or 80); edit:SetPoint('TOPLEFT',143,-167-(i-1)*32); edit:SetPoint('RIGHT',-14,0)
  local picker=UI.FlatButton(right,'',250,23,function(owner)
   local f=fields[i]; local choices={}; for _,v in ipairs(f.choices or {}) do choices[#choices+1]={label=statusText(v),value=v} end
   if MenuUtil and MenuUtil.CreateContextMenu then
    UI.ChoiceMenu(owner,T('Status'),choices,function() return edit:GetText() end,function(v) edit:SetText(v); owner:SetText(statusText(v)) end)
   else
    local list=f.choices or {}; for k,v in ipairs(list) do if v==edit:GetText() then local value=list[k%#list+1]; edit:SetText(value); owner:SetText(statusText(value)); return end end
   end
  end); picker:SetPoint('TOPLEFT',143,-169-(i-1)*32); picker:SetPoint('RIGHT',-14,0); picker:Hide()
  fields[i]={label=label,edit=edit,picker=picker}
 end
 local noteLabel=UI.Text(right,'','muted'); noteLabel:SetPoint('TOPLEFT',12,-263)
 local noteScroll,note=UI.MultiEdit(right,450,43,400); noteScroll:SetPoint('TOPLEFT',12,-280); noteScroll:SetPoint('RIGHT',-15,0)
 local message=UI.Text(right,'','accent'); message:SetPoint('BOTTOMLEFT',12,39); message:SetPoint('RIGHT',-12,0); message:SetWordWrap(false)
 local actions={}
 local function action(i,label,fn)
  local b=actions[i]; b.fn=fn; b:SetText(T(label)); b:SetShown(fn~=nil)
 end
 for i=1,3 do
  local b=UI.FlatButton(right,'',174,26,function(self)
   if context~=OH.guildKey or not M:Ready() then panel.refresh(); return end
   if self.fn then local ok=self.fn(); message:SetText(T(ok and 'Änderung gespeichert.' or 'Aktion nicht möglich. Eingaben und Rechte prüfen.')); panel.refresh() end
  end); b:SetPoint('BOTTOMLEFT',12+(i-1)*181,10); actions[i]=b
 end
 local function val(i) return fields[i].edit:GetText() or '' end
 local layout,noteLayout
 local function field(i,label,show) layout[i]={label=label,show=show} end
 local function noteShow(label,show) noteLayout={label=label,show=show} end
 local function stateChoice(i,values) layout[i]={label='Status',show=true,choices=values} end
 local function applyLayout()
  for i,f in ipairs(fields) do
   local spec=layout[i] or {}; f.choices=spec.choices; f.label:SetText(T(spec.label or '')); f.label:SetShown(not not spec.show)
   UI.SetInputShown(f.edit,spec.show and not spec.choices); f.picker:SetShown(spec.choices~=nil)
   if spec.choices then f.picker:SetText(statusText(f.edit:GetText())) end
  end
  local spec=noteLayout or {}; noteLabel:SetText(T(spec.label or '')); noteLabel:SetShown(not not spec.show); UI.SetInputShown(noteScroll,spec.show)
 end
 function panel.clearEditor()
  for _,f in ipairs(fields) do f.edit:SetText(''); f.edit:ClearFocus() end
  note:SetText(''); note:ClearFocus(); message:SetText('')
 end
 defaultEditor=function()
  if mode=='rec' then fields[3].edit:SetText('NEW')
  elseif mode=='abs' then fields[1].edit:SetText('7')
  elseif mode=='demand' then local d=M:Demand(); if d then for i,k in ipairs({'T','H','D'}) do fields[i].edit:SetText(tostring(d[k].target)) end end end
 end
 function panel.loadEditor(row)
  panel.clearEditor(); defaultEditor(); if not row then return end
  if mode=='ann' and row.owner==OH.playerName then fields[1].edit:SetText(row.r.title); note:SetText(row.r.body)
  elseif mode=='rec' then fields[1].edit:SetText(row.r.name); fields[2].edit:SetText(row.r.role); fields[3].edit:SetText(row.r.status); note:SetText(row.r.note)
  elseif mode=='members' then local r=M:MemberRecord(row.owner); fields[1].edit:SetText(r and r.trial or 'NONE'); fields[2].edit:SetText(tostring(r and math.max(0,math.ceil((r.due-U.Now())/M.DAY)) or 14)); note:SetText(r and r.note or '') end
 end
 local function reset() clear(); panel.clearEditor(); defaultEditor(); panel.refresh(); return true end
 local function keyOf(row) if not row then return nil end; return row.key or (row.slot and row.owner..':'..row.slot or row.owner) end
 local function config()
  local admin=M:CanManage(); local ready=M:Ready(); local q=U.SearchKey(U.Trim(filter:GetText() or '')); local oldKey=keyOf(selected)
  entries={}; selected=nil; local all={}
  local s=M:Summary(); summary:SetText(string.format(T('Ankündigungen: %d (%d ungelesen) · Abwesend: %d'),s.announcements,s.unread,s.absences)..(admin and string.format(T(' · Bewerber: %d · Probezeit: %d (%d fällig)'),s.applicants,s.trials,s.due) or ''))
  if mode=='ann' then
   hint:SetText(T('Gildenweit sichtbar. Nur berechtigte Mitglieder veröffentlichen.'))
   for _,e in ipairs(M:Announcements()) do e.label=((e.owner==OH.playerName or M:IsRead(e.owner,e.slot,e.r.rev)) and '' or '* ')..e.r.title..' · '..U.ShortName(e.owner); all[#all+1]=e end
  elseif mode=='abs' then
   hint:SetText(T('Freiwillige Meldung an die Gilde; ohne Grund. Die Frist gilt nur für diesen Charakter.'))
   for _,e in ipairs(M:Absences()) do e.label=U.ShortName(e.owner)..' · '..fmtTime(e.r.untilAt); all[#all+1]=e end
  elseif mode=='rec' then
   hint:SetText(T('Nur lokal gespeichert. Keine automatische Einladung oder Beförderung.'))
   for _,e in ipairs(M:Applicants()) do e.label=e.r.name..' · '..statusText(e.r.status); all[#all+1]=e end
  elseif mode=='members' then
   hint:SetText(T('Lokale Spielerakten und vorhandene Gildenchronik. Rangänderungen erfolgen weiterhin manuell.'))
   if admin then for _,m in ipairs(OH.Roster:All()) do local r=M:MemberRecord(m.name); all[#all+1]={owner=m.name,label=U.ShortName(m.name)..(r and ' · '..statusText(r.trial) or '')} end end
   table.sort(all,function(a,b) return a.label<b.label end)
  else hint:SetText(T('Ziele für bekannte Main-Rollen. Unbekannte Skillungen werden separat ausgewiesen.')) end
  for _,e in ipairs(all) do if keyOf(e)==oldKey then selected=e end; if q=='' or U.Contains(e.label,q) then entries[#entries+1]=e end end
  if oldKey and not selected then panel.clearEditor(); defaultEditor() end
  page=math.max(1,math.min(page,math.max(1,math.ceil(#entries/10))))
  for i,b in ipairs(rows) do local e=entries[(page-1)*10+i]; b:SetShown(e~=nil); b:SetText(e and e.label or ''); b:SetSelected(e~=nil and keyOf(e)==keyOf(selected)) end
  listTitle:SetText(string.format(T('%d Einträge'),#entries)); pagination:SetText(page..' / '..math.max(1,math.ceil(#entries/10)))
  UI.SetInputShown(filter,mode~='demand'); UI.SetInputShown(left,true)
  for i,d in ipairs(modes) do nav[i]:SetShown(i<=2 or admin); nav[i]:SetSelected(d[1]==mode) end
  for i=1,3 do field(i,'',false); action(i,'',nil) end; noteShow('',false); detail:SetText(''); head:SetText('')
  if not ready then head:SetText(T('Gildenliste wird geladen.')); return end
  if mode=='ann' then
   head:SetText(selected and selected.r.title or T('Neue Ankündigung'))
   if selected then
    local e=selected; local suffix=e.owner==OH.playerName and ('\n'..T('Lesebestätigungen')..': '..M:ReceiptCount(e.slot,e.r.rev)) or ''
    detail:SetText(U.ShortName(e.owner)..' · '..fmtTime(math.floor(e.r.rev/1000))..'\n'..e.r.body..suffix)
    if e.owner==OH.playerName and admin then
     field(1,'Titel',true); noteShow('Nachricht',true)
     action(1,'Speichern',function() return M:Publish(val(1),note:GetText(),e.slot) end)
     action(2,'Entfernen',function() if M:DeleteAnnouncement(e.slot) then return reset() end end)
     action(3,'Neu',reset)
    else
     action(1,'Als gelesen markieren',function() return M:MarkRead(e.owner,e.slot,false) end)
     action(2,'Lesebestätigung senden',function() return M:MarkRead(e.owner,e.slot,true) end)
     action(3,'Neu',reset)
    end
   else
    detail:SetText(T('Bis zu fünf Ankündigungen pro Autor; 30 Tage sichtbar.'))
    if admin then field(1,'Titel',true); noteShow('Nachricht',true); action(1,'Veröffentlichen',function() if M:Publish(val(1),note:GetText()) then return reset() end end) end
    action(2,'Datenabgleich starten',function() return M:Request() end)
   end
  elseif mode=='abs' then
   head:SetText(T('Meine Abwesenheit')); local own=M:Public().absences[OH.playerName]
   detail:SetText((own and not own.deleted and own.untilAt>U.Now() and T('Abwesend bis')..': '..fmtTime(own.untilAt) or T('Keine aktive Abwesenheit'))..(selected and ('\n'..U.ShortName(selected.owner)..' · '..fmtTime(selected.r.untilAt)) or ''))
   field(1,'Tage (1–90)',true); action(1,'Veröffentlichen',function() local n=tonumber(val(1)); return n and n>=1 and M:SetAbsence(n) end)
   action(2,'Abwesenheit beenden',function() return M:SetAbsence(0) end); action(3,'Datenabgleich starten',function() return M:Request() end)
  elseif mode=='rec' and admin then
   head:SetText(selected and selected.r.name or T('Neuer Bewerber'))
   detail:SetText(T('Status')..': '..(selected and statusText(selected.r.status) or statusText('NEW'))..'\n'..(selected and T('Letzte Änderung')..': '..fmtTime(selected.r.updated) or ''))
   field(1,'Name',true); field(2,'Klasse / Rolle',true); stateChoice(3,M.STATUSES); noteShow('Interne Notiz (lokal)',true)
   action(1,'Speichern',function() if selected and U.Lower(U.Trim(val(1)))~=selected.key then return false end; if not selected then for _,e in ipairs(M:Applicants()) do if e.key==U.Lower(U.Trim(val(1))) then return false end end end; if M:SaveApplicant(val(1),val(2),val(3):upper(),note:GetText()) then return reset() end end)
   if selected then action(2,'Entfernen',function() if M:DeleteApplicant(selected.key) then return reset() end end) end; action(3,'Neu',reset)
  elseif mode=='members' and admin then
   head:SetText(selected and U.ShortName(selected.owner) or T('Mitglied auswählen'))
   if selected then
    local m=OH.Roster:Get(selected.owner); local r=M:MemberRecord(selected.owner); local lines={T('Main')..': '..U.ShortName(OH.Players:MainOf(selected.owner))..' · '..T('Stufe')..' '..tostring(m.level or '?')..' · '..(m.rankOrder and OH.Guild:RankName(m.rankOrder) or '?'),T('Probezeit')..': '..(r and statusText(r.trial) or '—')..(r and r.due>0 and ' · '..fmtTime(r.due) or '')}
    for i,e in ipairs(M:MemberHistory(selected.owner)) do if i>3 then break end; lines[#lines+1]=fmtTime(e.t)..' · '..T('MG_EVENT_'..e.ty)..' '..tostring(e.a or '') end
    if r and r.history and #r.history>0 then local e=r.history[#r.history]; lines[#lines+1]=T('Letzte Änderung')..': '..fmtTime(e.at)..' · '..statusText(e.trial) end
    detail:SetText(table.concat(lines,'\n'))
    stateChoice(1,M.TRIALS); field(2,'Tage (0–90)',true); noteShow('Interne Notiz (lokal)',true)
    action(1,'Speichern',function() return M:SaveMember(selected.owner,val(1):upper(),tonumber(val(2)),note:GetText()) end)
    action(2,'Entfernen',function() if M:DeleteMember(selected.owner) then panel.loadEditor(selected); return true end end)
    action(3,'Profil öffnen',function() UI:ShowMember(selected.owner); return true end)
   end
  elseif mode=='demand' and admin then
   head:SetText(T('Rekrutierungsbedarf')); local d=M:Demand(); local lines={}; local names={'Tank','Heiler','Schaden'}
   if d then for i,k in ipairs({'T','H','D'}) do local r=d[k]; lines[#lines+1]=T(names[i])..': '..r.have..' / '..r.target..' · '..T('Fehlend')..': '..r.missing; field(i,names[i],true) end; lines[#lines+1]=T('Unbekannt')..': '..d.unknown end
   detail:SetText(table.concat(lines,'\n')); action(1,'Speichern',function() return M:SetTargets(tonumber(val(1)),tonumber(val(2)),tonumber(val(3))) end)
  end
 end
 panel.refresh=function()
  local key=OH.guildKey; if context~=key then context=key; mode='ann'; clear(); panel.clearEditor(); filter:SetText(''); defaultEditor() end
  if mode~='ann' and mode~='abs' and not M:CanManage() then mode='ann'; clear(); panel.clearEditor(); defaultEditor() end
  layout={}; noteLayout=nil; config(); applyLayout()
 end
 panel.inputContext=function()
  if not selected then return '' end
  if mode=='ann' then
   local p=M:Public(); local r=p and (p.announcements[selected.owner] or {})[selected.slot]
   return tostring(r and not r.deleted and M:CanPublish(selected.owner) and r.rev or 'missing')
  elseif mode=='members' then return tostring(OH.Roster:Get(selected.owner)~=nil)
  elseif mode=='rec' then
   local p=M:Local(); local r=p and p.applicants[selected.key]; return tostring(r and r.updated or 'missing')
  end
  return ''
 end
 panel.clearEditor(); defaultEditor()
end,refresh=function(panel) panel.refresh() end})
