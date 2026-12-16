-- One guild dungeon browser view, docked by default; optionally reparented to a movable window.
local _, OH=...
local T = OH.T or function(key) return key end
local UI,U,B=OH.UI,OH.Util,OH.DungeonBrowser
local frame,create,find,catalog,groups,people,details,summary,ownStatus,applyButton,withdrawButton,acceptButton,declineButton
local selected,selectedOwner,selectedPerson,role,style,voice = {},nil,nil,nil,2,1
local showAll=true -- creation catalog only
local roleButtons={}
local refresh, dock, undock, resizeLists
local host, floating, placeholder, detachButton
local page, browseOwner = "find", nil
local navigation = {}
local notified = {}
local picker, pickerOwner, pickerID, pickerMember
local showRolePicker, refreshRolePicker
local function live(r) return r and not r.closed and U.Now()-r.at<=B.TTL end
local function mineOrApplied(owner,r)
 local a=B.applications[owner]
 return owner==OH.playerName or r.members[OH.playerName]~=nil or (r.party and r.party[OH.playerName]) or (a and a.id==r.id and (a.status=="Angefragt" or a.status=="Angenommen"))
end
function UI:DungeonTabLabel()
 local n=0
 for _,r in pairs(B.listings or {}) do if live(r) then n=n+1 end end
 local pending=U.Count(B.pending or {})
 return T("Dungeonbrowser").." ("..n..")"..(pending>0 and " !" or "")
end
local function label(parent,text,x,y,font)
 local l=UI.Label(parent,text,font); l:SetPoint('TOPLEFT',x,y); return l
end
local function button(parent,text,w,x,y,fn)
 local b=UI.Button(parent,text,w,fn); b:SetPoint('TOPLEFT',x,y); return b
end
local function choices(parent,values,x,y,width,prefix,get,set)
 local function update(b) b:SetText(T(prefix)..': '..T(values[get()])) end
 local b=button(parent,'',width,x,y,function(owner)
  local opts={}; for i,v in ipairs(values) do opts[#opts+1]={label=T(v),value=i} end
  UI.ChoiceMenu(owner,prefix,opts,get,function(i) set(i); update(owner) end)
 end); update(b); return b
end
local function roleLabel(r) for _,v in ipairs(B.roles) do if v.key==r then return T(v.label) end end return '–' end
local function roleControls(parent,x,y)
 for i,v in ipairs(B.roles) do
  local r=v.key
  local b=button(parent,T(v.label),110,x+(i-1)*118,y,function() role=r; refresh() end)
  local icon=b:CreateTexture(nil,'ARTWORK'); icon:SetSize(22,22); icon:SetPoint('CENTER',b,'CENTER',-38,0)
  local atlas=({T='roleicon-tiny-tank',H='roleicon-tiny-healer',D='roleicon-tiny-dps'})[r]
  if icon.SetAtlas then pcall(icon.SetAtlas,icon,atlas) end
  roleButtons[#roleButtons+1]={b=b,r=r,label=v.label}
 end
end
-- Independent prompt: the main window need not be open. No native group
-- invitation, combat action or Blizzard role setting is changed.
refreshRolePicker=function()
 if not picker or not picker:IsShown() then return end
 local r=B.listings[pickerOwner]
 local name=pickerMember or OH.playerName
 if not live(r) or r.id~=pickerID or not r.party or not r.party[name] or not B:IsPartyPeer(pickerMember or pickerOwner) then picker:Hide(); return end
 local c=B.Counts(r)
 for _,b in ipairs(picker.roles) do b.button:SetEnabled(c[b.role]<({T=1,H=1,D=3})[b.role]) end
end
showRolePicker=function(owner,id,member)
 local r=B.listings[owner]; local name=member or OH.playerName
 if not live(r) or r.id~=id or not r.party or not r.party[name] or not B:IsPartyPeer(member or owner) then return end
 if not picker then
  picker=CreateFrame('Frame','OrdenshalleDungeonRolePicker',UIParent,'ButtonFrameTemplate')
  picker:SetSize(430,170); picker:SetPoint('CENTER',0,120); picker:SetFrameStrata('DIALOG'); picker:SetToplevel(true); picker:EnableMouse(true); picker:SetClampedToScreen(true)
  if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(picker) end
  if picker.SetTitle then picker:SetTitle(T('DB_ROLE_CHECK')) end
  picker.message=UI.Label(picker,'','GameFontNormal'); picker.message:SetPoint('TOPLEFT',20,-38); picker.message:SetPoint('TOPRIGHT',-20,-38); picker.message:SetHeight(42); picker.message:SetWordWrap(true)
  picker.roles={}
  for i,v in ipairs(B.roles) do
   local chosen=v.key
   local b=button(picker,T(v.label),118,28+(i-1)*126,-86,function()
    local ok
    if pickerMember then ok=B:SetPartyRole(pickerMember,chosen) else ok=B:ReplyPartyRole(pickerOwner,chosen) end
    if ok then
     if not pickerMember then U.Print(T('DB_ROLE_SENT')) end
     picker:Hide()
    else U.Print(T('DB_ROLE_UNAVAILABLE')); refreshRolePicker() end
   end)
   picker.roles[#picker.roles+1]={role=chosen,button=b}
  end
  local later=UI.Button(picker,T('DB_ROLE_LATER'),120,function() picker:Hide() end); later:SetPoint('BOTTOM',0,12)
  if UISpecialFrames then table.insert(UISpecialFrames,'OrdenshalleDungeonRolePicker') end
  picker:Hide()
 end
 pickerOwner,pickerID,pickerMember=owner,id,member
 picker.message:SetText(string.format(T(member and 'DB_ROLE_ASSIGN_PROMPT' or 'DB_ROLE_PROMPT'),U.ShortName(member or owner)))
 picker:Show(); refreshRolePicker()
end
-- The legacy wire format stores the original catalog name. Render only exact known catalog entries.
local function dungeonNames(list)
 local out={}
 for i,name in ipairs(list or {}) do
  out[i]=name
  -- The old generic Dire Maul wire key remains readable after splitting its wings.
  if name=='Düsterbruch' or name=='Stratholme' then out[i]=T(name) end
  for _,d in ipairs(B.catalog) do if d[1]==name then out[i]=T(name); break end end
 end
 return table.concat(out,', ')
end
local function catalogRefresh()
 local rows={}; local lvl=UnitLevel('player') or 1
 for _,d in ipairs(B.catalog) do if showAll or selected[d[1]] or (lvl>=d[2] and lvl<=d[3]) then rows[#rows+1]=d end end
 catalog:SetItems(rows)
end
local function getSelected()
 local out={}; for _,d in ipairs(B.catalog) do if selected[d[1]] then out[#out+1]=d[1] end end
 local custom=U.Trim(create.custom:GetText() or ''); if custom~='' then out[#out+1]=custom end
 return out
end
local function showPage(which)
 if which~='create' and which~='find' and which~='mine' then return end
 if page=='find' then browseOwner=selectedOwner end
 if which=='find' and page~='find' then selectedOwner=browseOwner; selectedPerson=nil end
 if which=='mine' and page~='mine' then selectedOwner=live(B.own) and OH.playerName or nil; selectedPerson=nil end
 page=which
 create:SetShown(which=='create'); find:SetShown(which~='create')
 for name,b in pairs(navigation) do b:SetEnabled(name~=page) end
 if which=='find' and OH.guild then B:Query() end
 refresh()
end
refresh=function()
 if not frame or not frame:IsVisible() then return end
 if not OH.guild then return end
 for name,b in pairs(navigation) do b:SetEnabled(name~=page) end
 for _,v in ipairs(roleButtons) do v.b:SetText((role==v.r and '* ' or '')..T(v.label)) end
 catalogRefresh()
 local own=B.own; local active=OH.guild and own and not own.closed
 ownStatus:SetText(active and (T('Aktive Suche: ')..dungeonNames(own.dungeons)) or T('Keine eigene aktive Suche.'))
 create.publish:SetEnabled(OH.guild~=nil and not active and role~=nil)
 create.close:SetEnabled(active and true or false)
 local rows={}; local lvl=UnitLevel('player') or 1; local total,hidden=0,0
 for owner,r in pairs(B.listings or {}) do
  if live(r) then
   total=total+1
   local involved=mineOrApplied(owner,r)
   if (page=='mine' and involved) or (page~='mine' and (find.all or (lvl>=r.lo and lvl<=r.hi) or involved)) then
    rows[#rows+1]={owner=owner,r=r}
   elseif page~='mine' then hidden=hidden+1 end
  end
 end
 table.sort(rows,function(a,b) return a.owner<b.owner end)
 local visible={}; for _,entry in ipairs(rows) do visible[entry.owner]=entry.r end
 if not visible[selectedOwner] then selectedOwner=rows[1] and rows[1].owner or nil; selectedPerson=nil end
 groups:SetItems(rows); groups:Select(selectedOwner)
 local r=selectedOwner and visible[selectedOwner]
 local p={}; local mine=r and selectedOwner==OH.playerName
 if r then
  local c=B.Counts(r); local a=B.applications[selectedOwner]
  details:SetText(dungeonNames(r.dungeons)..('\n'..T('Spielstil')..': ')..T(B.styles[r.style])..' · Voice: '..T(B.voices[r.voice])..' · Level '..r.lo..'–'..r.hi..'\n'..(r.note~='' and r.note or T('Keine weiteren Details.'))..('\n'..T('Tank')..' ')..c.T..('/1 · '..T('Heiler')..' ')..c.H..('/1 · '..T('Schaden')..' ')..c.D..'/3'..' · '..string.format(T('DB_OCCUPIED'),B.Slots(r))..((r.outside or 0)>0 and (' · '..string.format(T('DB_EXTERNAL'),r.outside)) or '')..(a and (' · '..T(a.status)) or ''))
  for n,rr in pairs(r.members) do p[#p+1]={name=n,role=rr,state=n==selectedOwner and 'Leitung' or 'Angenommen'} end
  for n in pairs(r.party or {}) do p[#p+1]={name=n,state='DB_ROLE_PENDING'} end
  if mine then for n,v in pairs(B.pending) do p[#p+1]={name=n,role=v.role,state='Bewerbung'} end end
 else details:SetText(T('Wähle eine Gruppe aus der Liste aus.')) end
 table.sort(p,function(a,b) if a.state~=b.state then return a.state<b.state end return a.name<b.name end)
 local personVisible=false; for _,entry in ipairs(p) do if entry.name==selectedPerson then personVisible=true end end
 if not personVisible then selectedPerson=nil end
 people:SetItems(p); people:Select(selectedPerson)
 local a=r and B.applications[selectedOwner]
 local canApply=OH.guild and r and not mine and role and B:CanApplyRole(r,role) and not r.members[OH.playerName] and not (r.party and r.party[OH.playerName]) and lvl>=r.lo and lvl<=r.hi and (not a or a.id~=r.id or a.status~='Angefragt' or U.Now()-a.at>=B.TTL)
 applyButton:SetEnabled(canApply and true or false)
 withdrawButton:SetEnabled(r and not mine and (a~=nil or r.members[OH.playerName]~=nil) and true or false)
 local pending=mine and selectedPerson and B.pending[selectedPerson]
 acceptButton:SetEnabled(pending and true or false)
 declineButton:SetEnabled(mine and selectedPerson~=nil and (pending~=nil and pending~=false or (r.members[selectedPerson]~=nil and selectedPerson~=OH.playerName)) and true or false)
 local status=#rows..T(page=='mine' and ' eigene / beworbene Gruppen' or ' sichtbare Gruppenausschreibungen')..' / '..total..T(' insgesamt')..' · '..U.Count(B.pending or {})..T(' offene Bewerbungen · nur Gilde')
 if hidden>0 then status=status..' · '..string.format(T('%d durch Stufenfilter ausgeblendet'),hidden) end
 summary:SetText(status)
 find.allCheck:SetShown(page~='mine')
 find.endButton:SetEnabled(active and true or false)
 find.profileButton:SetEnabled(selectedPerson~=nil or selectedOwner~=nil)
 local canChoose=r and r.party and ((mine and selectedPerson and r.party[selectedPerson] and B:IsPartyPeer(selectedPerson)) or (not mine and r.party[OH.playerName] and B:IsPartyPeer(selectedOwner)))
 find.partyRoleButton:SetEnabled(not not canChoose)
end
local function build(panel)
 host=panel
 placeholder=CreateFrame('Frame',nil,panel); placeholder:SetAllPoints(panel)
 local placeholderText=UI.Label(placeholder,T('Der Dungeonbrowser ist in einem separaten Fenster geöffnet.'),'GameFontNormal'); placeholderText:SetPoint('CENTER',0,24)
 local attach=UI.Button(placeholder,T('Wieder integrieren'),180,function() dock(true) end); attach:SetPoint('CENTER',0,-8)
 placeholder:Hide()
 frame=CreateFrame('Frame',nil,panel); frame:SetAllPoints(panel)
 local parent=frame
 navigation.find=button(parent,T('Gruppen finden'),130,12,-10,function() showPage('find') end)
 navigation.create=button(parent,T('Gruppe erstellen'),130,150,-10,function() showPage('create') end)
 navigation.mine=button(parent,T('Meine Gruppe'),130,288,-10,function() showPage('mine') end)
 button(parent,T('Aktualisieren'),105,426,-10,function() B:Query(); refresh() end)
 detachButton=UI.Button(parent,T('Herauslösen'),130,function() if floating and frame:GetParent()~=host then dock(true) else undock() end end)
 detachButton:SetPoint('TOPRIGHT',-12,-10)
 create=CreateFrame('Frame',nil,parent); create:SetPoint('TOPLEFT',0,-42); create:SetPoint('BOTTOMRIGHT',0,0)
 find=CreateFrame('Frame',nil,parent); find:SetPoint('TOPLEFT',0,-42); find:SetPoint('BOTTOMRIGHT',0,0); find.all=true
 label(create,T('Deine Rolle'),12,-5,'GameFontNormal'); roleControls(create,12,-24)
 choices(create,B.styles,380,-24,160,'Spielstil',function() return style end,function(v) style=v end)
 local all=UI.Check(create,T('Alle Stufen anzeigen'),function() return showAll end,function(v) showAll=v; refresh() end); all:SetPoint('TOPLEFT',552,-24)
 label(create,T('Dungeons auswählen (Mehrfachauswahl)'),12,-58,'GameFontNormal')
 catalog=UI.List(create,{rowHeight=23,identity=function(d) return d[1] end,columns={{key='check',title=T('Auswahl'),width=76,sort=false},{key='name',title=T('Dungeon'),width=475,sort=false},{key='level',title=T('Stufen (ca.)'),width=114,sort=false}},render=function(row,d)
  row.cells.check:SetText(selected[d[1]] and '|cff55ff55[X]|r' or '[ ]'); row.cells.name:SetText(T(d[1])..(d[4] and (' · '..T(d[4])) or '')); row.cells.level:SetText(d[2]..' – '..d[3])
 end,onClick=function(d) if selected[d[1]] then selected[d[1]]=nil elseif U.Count(selected)<12 then selected[d[1]]=true end; refresh() end})
 catalog:SetPoint('TOPLEFT',12,-80); catalog:SetPoint('BOTTOMRIGHT',-12,190)
 local l=UI.Label(create,T('Anderes Ziel:')); l:SetPoint('BOTTOMLEFT',12,161)
 create.custom=UI.Edit(create,285,100); create.custom:SetPoint('LEFT',l,'RIGHT',8,0)
 local ll=UI.Label(create,T('Level von / bis:')); ll:SetPoint('BOTTOMLEFT',12,130)
 create.lo=UI.Edit(create,48,3); create.lo:SetNumeric(true); create.lo:SetPoint('LEFT',ll,'RIGHT',12,0)
 create.hi=UI.Edit(create,48,3); create.hi:SetNumeric(true); create.hi:SetPoint('LEFT',create.lo,'RIGHT',8,0)
 local voiceButton=choices(create,B.voices,0,0,200,'Voicechat',function() return voice end,function(v) voice=v end); voiceButton:ClearAllPoints(); voiceButton:SetPoint('BOTTOMRIGHT',-18,125)
 local noteLabel=UI.Label(create,T('Mehr Details über Eure Gruppe (optional):')); noteLabel:SetPoint('BOTTOMLEFT',12,105)
 local note=UI.Edit(create,690,240); note:SetPoint('BOTTOMLEFT',16,78); note:SetPoint('BOTTOMRIGHT',create,'BOTTOMRIGHT',-16,78); create.note=note
 ownStatus=UI.Label(create,''); ownStatus:SetPoint('BOTTOMLEFT',12,51); ownStatus:SetPoint('BOTTOMRIGHT',-12,51); ownStatus:SetWordWrap(false)
 create.publish=UI.Button(create,T('Gruppe ausschreiben'),170,function()
  local list=getSelected(); if #list>12 then U.Print(T('Maximal 12 Ziele auswählen.')); return end; local ok,err=B:Create(list,role,tonumber(create.lo:GetText()),tonumber(create.hi:GetText()),style,voice,create.note:GetText()); if ok then showPage('mine'); selectedOwner=OH.playerName; refresh() else U.Print(T(err)) end
 end); create.publish:SetPoint('BOTTOMRIGHT',-12,12)
 create.close=UI.Button(create,T('Suche beenden'),150,function() B:Close() end); create.close:SetPoint('BOTTOMLEFT',12,12)
 label(find,T('Deine Bewerbungsrolle'),12,-5,'GameFontNormal'); roleControls(find,12,-24)
 find.partyRoleButton=button(find,T('DB_ROLE_PICK'),165,366,-24,function()
  local r=B.listings[selectedOwner]; if not r then return end
  if selectedOwner==OH.playerName then
   if selectedPerson then showRolePicker(selectedOwner,r.id,selectedPerson) end
  else showRolePicker(selectedOwner,r.id) end
 end)
 local all2=UI.Check(find,T('Alle Stufen anzeigen'),function() return find.all end,function(v) find.all=v; refresh() end); all2:SetPoint('TOPLEFT',552,-24); find.allCheck=all2
 summary=label(find,'',12,-56)
 groups=UI.List(find,{rowHeight=23,identity=function(x) return x.owner end,columns={{key='dungeon',title=T('Dungeon'),width=280,sort=false},{key='leader',title=T('Gruppenleiter'),width=175,sort=false},{key='levels',title=T('Level'),width=80,sort=false},{key='slots',title=T('T / H / DD'),width=150,sort=false}},render=function(row,x)
  local c=B.Counts(x.r); row.cells.dungeon:SetText(dungeonNames(x.r.dungeons)); row.cells.leader:SetText(UI:NameText(x.owner,true)); row.cells.levels:SetText(x.r.lo..'–'..x.r.hi); row.cells.slots:SetText(c.T..'/1 '..c.H..'/1 '..c.D..'/3 · '..B.Slots(x.r)..'/5')
 end,onClick=function(x,mouse) selectedOwner=x.owner; selectedPerson=nil; refresh(); if mouse=='RightButton' then UI:ShowMember(x.owner) end end})
 groups:SetPoint('TOPLEFT',12,-76); groups:SetPoint('BOTTOMRIGHT',-12,285)
 details=UI.Label(find,'','GameFontHighlightSmall'); details:SetPoint('TOPLEFT',find,'BOTTOMLEFT',12,280); details:SetPoint('TOPRIGHT',find,'BOTTOMRIGHT',-14,280); details:SetHeight(84); details:SetJustifyV('TOP'); details:SetWordWrap(true)
 people=UI.List(find,{identity=function(x) return x.name end,columns={{key='name',title=T('Teilnehmer / Bewerber'),width=320,sort=false},{key='role',title=T('Rolle'),width=130,sort=false},{key='state',title=T('Status'),width=210,sort=false}},render=function(row,x)
  row.cells.name:SetText(UI:NameText(x.name,true)); row.cells.role:SetText(roleLabel(x.role)); row.cells.state:SetText(T(x.state))
 end,onClick=function(x,mouse) selectedPerson=x.name; refresh(); if mouse=='RightButton' then UI:ShowMember(x.name) end end})
  people:SetPoint('TOPLEFT',find,'BOTTOMLEFT',12,192); people:SetPoint('BOTTOMRIGHT',find,'BOTTOMRIGHT',-12,58)
 applyButton=UI.Button(find,T('Bewerben'),125,function() if not B:Apply(selectedOwner,role) then U.Print(T('Bewerbung derzeit nicht möglich.')) end end); applyButton:SetPoint('BOTTOMLEFT',12,30)
 withdrawButton=UI.Button(find,T('Zurückziehen'),125,function() B:Withdraw(selectedOwner) end); withdrawButton:SetPoint('LEFT',applyButton,'RIGHT',4,0)
 acceptButton=UI.Button(find,T('Annehmen'),110,function() if not B:Decide(selectedPerson,true) then U.Print(T('Bewerbung nicht mehr verfügbar oder Rolle voll.')) end end); acceptButton:SetPoint('LEFT',withdrawButton,'RIGHT',4,0)
 declineButton=UI.Button(find,T('Ablehnen / entfernen'),145,function() if B.pending[selectedPerson] then B:Decide(selectedPerson,false) else B:Remove(selectedPerson) end end); declineButton:SetPoint('LEFT',acceptButton,'RIGHT',4,0)
 local whisper=UI.Button(find,T('Flüstern'),100,function() if selectedOwner and ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(U.ShortName(selectedPerson or selectedOwner)) end end); whisper:SetPoint('LEFT',declineButton,'RIGHT',4,0)
 local hint=UI.Label(find,T('Zusage im Browser ≠ WoW-Einladung. Rechtsklick auf Spieler öffnet das Profil.')); hint:SetPoint('BOTTOMLEFT',12,7)
 find.profileButton=UI.Button(find,T('Profil'),90,function() local n=selectedPerson or selectedOwner; if n then UI:ShowMember(n) end end); find.profileButton:SetPoint('LEFT',whisper,'RIGHT',4,0)
 find.endButton=UI.Button(find,T('Eigene Suche beenden'),155,function() B:Close() end); find.endButton:SetPoint('TOPRIGHT',-12,-53)
 local lvl=UnitLevel('player') or 1; create.lo:SetText(tostring(math.max(1,lvl-5))); create.hi:SetText(tostring(math.min(100,lvl+5)))
 create:Hide(); find:Show(); navigation.find:SetEnabled(false)
 frame:HookScript('OnShow',function()
  -- Some clients do not dispatch a useful size event until the view is shown.
  for _,list in ipairs({catalog,groups,people}) do if list.Layout and not list.visibleRows then list:Layout() end end
  resizeLists(); if page=='find' then B:Query() end; refresh()
 end)
 for _,list in ipairs({catalog,groups,people}) do list.frame:HookScript('OnSizeChanged',function() resizeLists() end) end
 frame:HookScript('OnSizeChanged',function() resizeLists() end)
end
-- Stretch the main text column to the actual content width. The same list and
-- widgets are reused when moving between the host and the detached window.
local function fit(list,flex,base)
 local available=math.floor(list.frame:GetWidth() or 0)-26
 if available<600 then return end
 local columns=list.opts.columns; local other=0
 for i,c in ipairs(columns) do if i~=flex then other=other+c.width-2 end end
 local width=math.max(base,available-other)
 if columns[flex].width==width then return end
 columns[flex].width=width
 local x=0
 for i,c in ipairs(columns) do
  local header=list.headers[i]; header:ClearAllPoints(); header:SetPoint('TOPLEFT',list.frame,'TOPLEFT',x,0); header:SetWidth(c.width)
  for _,row in ipairs(list.rows) do local cell=row.cells[c.key]; cell:ClearAllPoints(); cell:SetPoint('LEFT',row,'LEFT',x+6,0); cell:SetWidth(c.width-8) end
  x=x+c.width-2
 end
 list.width=x+2
end
resizeLists=function()
 if not catalog or not groups or not people then return end
 fit(catalog,2,350); fit(groups,1,245); fit(people,1,265)
end
local moving=false
local function moveTo(parent)
 UI.CancelInputRefresh(frame); frame:Hide(); frame:SetParent(parent); frame:ClearAllPoints(); frame:SetAllPoints(parent)
 frame:SetFrameStrata(parent:GetFrameStrata()); frame:SetFrameLevel(parent:GetFrameLevel()+1); frame:Show(); resizeLists(); refresh()
end
dock=function(openMain)
 if not frame then return end
 moving=true
 if frame:GetParent()~=host then moveTo(host) end
 if floating then floating:Hide() end
 placeholder:Hide(); detachButton:SetText(T('Herauslösen'))
 moving=false
 if openMain and OH.guild then UI:Toggle('dungeons') end
end
undock=function()
 if not OH.guild or not frame or frame:GetParent()~=host then return end
 moving=true
 if not floating then
  floating=CreateFrame('Frame','OrdenshalleDungeonBrowser',UIParent,'ButtonFrameTemplate')
  floating:SetSize(850,625); floating:SetPoint('CENTER'); floating:SetFrameStrata('DIALOG'); floating:SetToplevel(true); floating:SetMovable(true); floating:EnableMouse(true); floating:SetClampedToScreen(true)
  floating:RegisterForDrag('LeftButton'); floating:SetScript('OnDragStart',floating.StartMoving); floating:SetScript('OnDragStop',floating.StopMovingOrSizing)
  if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(floating) end
  if floating.SetTitle then floating:SetTitle(T('Ordenshalle – Dungeonbrowser')) end
  if floating.SetResizable and (floating.SetResizeBounds or floating.SetMinResize) then
   floating:SetResizable(true)
   if floating.SetResizeBounds then floating:SetResizeBounds(800,560,1200,850)
   else floating:SetMinResize(800,560); if floating.SetMaxResize then floating:SetMaxResize(1200,850) end end
   local grip=CreateFrame('Button',nil,floating); grip:SetSize(18,18); grip:SetPoint('BOTTOMRIGHT',-2,2)
   grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
   grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
   grip:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
   grip:SetScript('OnMouseDown',function(_,mouse) if mouse=='LeftButton' then floating:StartSizing('BOTTOMRIGHT') end end)
   grip:SetScript('OnMouseUp',function() floating:StopMovingOrSizing() end)
  end
  tinsert(UISpecialFrames,'OrdenshalleDungeonBrowser')
  floating:HookScript('OnHide',function() if not moving then dock(false) end end)
  floating:Hide()
 end
 moving=true
 floating:Show(); moveTo(floating.Inset or floating); placeholder:Show(); detachButton:SetText(T('Integrieren')); moving=false
end
local function backgroundRefresh()
 if frame and frame:IsVisible() then UI.RefreshInputScope(frame,refresh,UI.InputContext,false) end
end
UI:RegisterTab({name='dungeons',label='Dungeonbrowser (0)',tabLabel=function() return UI:DungeonTabLabel() end,visible=function() return OH.guild~=nil end,build=build,refresh=backgroundRefresh})
function UI.OpenDungeonBrowser(which,owner,person)
 if not OH.guild then U.Print('Der Dungeonbrowser ist nur für Gildenmitglieder verfügbar.'); return end
 UI:Toggle('dungeons')
 if frame and frame:GetParent()~=host then dock(false) end
 if frame then
  showPage(which=='mine' and 'mine' or 'find')
  if owner and live(B.listings[owner]) then
   if page=='find' then
    find.all=true
    if find.allCheck.Refresh then find.allCheck:Refresh() end
   end
   selectedOwner=owner; selectedPerson=person
   refresh()
   -- Bring specifically requested entries into view even in a long list.
   local function reveal(list,key,field)
    if not key or not list.scroll or not list.visibleRows or not FauxScrollFrame_GetOffset or not FauxScrollFrame_SetOffset then return end
    for index,entry in ipairs(list.items) do if entry[field]==key then
     local offset=FauxScrollFrame_GetOffset(list.scroll)
     if index<=offset or index>offset+list.visibleRows then
      offset=math.max(0,math.min(index-1,#list.items-list.visibleRows))
      FauxScrollFrame_SetOffset(list.scroll,offset); list.scroll:SetVerticalScroll(offset*list.rowHeight); list:Update()
     end
     break
    end end
   end
   reveal(groups,selectedOwner,'owner'); reveal(people,selectedPerson,'name')
  end
 end
end
OH:Listen('DUNGEON_UPDATED',function()
 local current={}
 for name,entry in pairs(B.pending or {}) do
  local key=(B.own and B.own.id or '')..':'..name
  current[key]=true
  if not notified[key] then U.Print('Neue Dungeonbewerbung: '..U.ShortName(name)..' ('..roleLabel(entry.role)..'). /oh dungeon → Meine Gruppe') end
 end
 notified=current
 backgroundRefresh(); refreshRolePicker()
end)
function UI.OpenDungeonRoleCheck()
 local owner,id=B:FindRoleRequest()
 if owner then showRolePicker(owner,id) else B:Query(); U.Print(T('DB_ROLE_QUERY')) end
end
OH:Listen('DUNGEON_ROLE_REQUEST',function(owner,id) showRolePicker(owner,id) end)
OH:RegisterEvent('GROUP_ROSTER_UPDATE',function() backgroundRefresh(); refreshRolePicker() end)
OH:Listen('ROSTER_UPDATED',function() backgroundRefresh(); refreshRolePicker() end)
OH:RegisterEvent('PLAYER_LEVEL_UP',backgroundRefresh)
OH:Listen('GUILD_LEFT',function()
 if picker then picker:Hide() end
 if frame then
  UI.CancelInputRefresh(frame); dock(false); selectedOwner=nil; browseOwner=nil; selectedPerson=nil; selected={}; role=nil; showAll=true; find.all=true; if find.allCheck.Refresh then find.allCheck:Refresh() end
  create.custom:SetText(''); create.note:SetText('')
  local lvl=UnitLevel('player') or 1; create.lo:SetText(tostring(math.max(1,lvl-5))); create.hi:SetText(tostring(math.min(100,lvl+5)))
  page='find'; showPage('find')
 end
 notified={}
end)
