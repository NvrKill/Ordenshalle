-- Economy workspace, using the existing native frame/theme toolkit.
local _,OH=...
local UI,T,E,U=OH.UI,OH.T,OH.Economy,OH.Util
local modes={{'project','EC_PROJECTS'},{'demand','EC_DEMAND'},{'order','EC_ORDERS'},{'wish','EC_WISHES'},{'ledger','EC_LEDGER'}}
local function state(v) return T('EC_'..v) end
local function gold(v) return E.Gold(v) end
local function fmt(id) return E:ItemName(id)..' (#'..id..')' end
local function short(n) return n and n~='' and U.ShortName(n) or '—' end
local function stock(id) local n=E:Stock(id); return T('EC_STOCK')..': '..(n~=nil and tostring(n) or T('Unbekannt')) end
UI:RegisterTab({name='economy',label='EC_ECONOMY',visible=function() return OH.guild~=nil end,build=function(panel)
 local mode,page,selected,context='project',1,nil,nil
 local entries,nav,rows,fields,actions={},{},{},{},{}
 local refresh,reset,loadEditor,filter
 local seenFailure
 local pendingRefresh=false
 local function feedback(reason)
  local text=T(reason)
  if E.lastSendReason and (reason=='EC_ERR_SEND' or reason=='EC_PUBLIC_PENDING' or reason=='EC_RETRY_FAILED') then
   text=text..' · '..string.format(T('EC_TRANSPORT_CODE'),E.lastSendReason)
  end
  return text
 end
 local summary=UI.Text(panel,'','muted'); summary:SetPoint('TOPLEFT',8,-6); summary:SetPoint('RIGHT',-8,0); summary:SetWordWrap(false)
 for i,d in ipairs(modes) do
  local b=UI.FlatButton(panel,T(d[2]),178,26,function() mode=d[1]; reset(); filter:SetText(''); refresh() end); b:SetPoint('TOPLEFT',8+(i-1)*184,-28); nav[i]=b
 end
 local hint=UI.Text(panel,'','muted'); hint:SetPoint('TOPLEFT',8,-61); hint:SetPoint('RIGHT',-8,0); hint:SetWordWrap(true)
 local left=CreateFrame('Frame',nil,panel); left:SetPoint('TOPLEFT',8,-104); left:SetPoint('BOTTOMLEFT',8,6); left:SetWidth(350); UI.Surface(left,'panel')
 local right=CreateFrame('Frame',nil,panel); right:SetPoint('TOPLEFT',left,'TOPRIGHT',10,0); right:SetPoint('BOTTOMRIGHT',-8,6); UI.Surface(right,'panel')
 filter=UI.Search(left,324,function() page=1; if panel.refresh then panel.refresh() else refresh() end end); filter:SetPoint('TOPLEFT',12,-10)
 for i=1,9 do local b=UI.FlatButton(left,'',326,23,function()
   if context~=OH.guildKey or not E:Ready() or (mode=='ledger' and not E:CanManage()) then refresh(); return end
   selected=entries[(page-1)*9+i]; loadEditor(); refresh()
  end); b:SetPoint('TOPLEFT',12,-39-(i-1)*25); b.label:SetJustifyH('LEFT'); rows[i]=b end
 local prev=UI.FlatButton(left,'<',34,25,function() page=math.max(1,page-1); refresh() end); prev:SetPoint('BOTTOMLEFT',12,10)
 local nextb=UI.FlatButton(left,'>',34,25,function() if page*9<#entries then page=page+1; refresh() end end); nextb:SetPoint('BOTTOMRIGHT',-12,10)
 local pagination=UI.Text(left,'','muted'); pagination:SetPoint('BOTTOM',0,17)
 local head=UI.Text(right,'','accent','GameFontNormal'); head:SetPoint('TOPLEFT',12,-10); head:SetPoint('RIGHT',-12,0)
 local detail=UI.Text(right,'','text'); detail:SetPoint('TOPLEFT',12,-34); detail:SetPoint('RIGHT',-12,0); detail:SetHeight(99); detail:SetWordWrap(true); detail:SetJustifyH('LEFT'); if detail.SetJustifyV then detail:SetJustifyV('TOP') end
 for i=1,4 do
  local label=UI.Text(right,'','muted'); label:SetPoint('TOPLEFT',12,-143-(i-1)*30); label:SetWidth(145); label:SetWordWrap(false)
  local edit=UI.Edit(right,250,i==1 and 1024 or 120); edit:SetPoint('TOPLEFT',162,-139-(i-1)*30); edit:SetPoint('RIGHT',-14,0)
  local picker=UI.FlatButton(right,'',250,23,function(owner)
   local choices=fields[i].choices; if not choices then return end
   if MenuUtil and MenuUtil.CreateContextMenu then
    local opts={}; for _,v in ipairs(choices) do opts[#opts+1]={label=state(v),value=v} end
    UI.ChoiceMenu(owner,T('Status'),opts,function() return edit:GetText() end,function(v) edit:SetText(v); owner:SetText(state(v)) end)
   else for k,v in ipairs(choices) do if v==edit:GetText() then local value=choices[k%#choices+1]; edit:SetText(value); owner:SetText(state(value)); return end end; edit:SetText(choices[1]); owner:SetText(state(choices[1])) end
  end); picker:SetPoint('TOPLEFT',162,-140-(i-1)*30); picker:SetPoint('RIGHT',-14,0); picker:Hide()
  fields[i]={label=label,edit=edit,picker=picker}
 end
 local noteLabel=UI.Text(right,'','muted'); noteLabel:SetPoint('TOPLEFT',12,-261)
 local note=UI.Edit(right,430,160); note:SetPoint('TOPLEFT',162,-257); note:SetPoint('RIGHT',-14,0)
 local message=UI.Text(right,'','accent'); message:SetPoint('BOTTOMLEFT',12,37); message:SetPoint('RIGHT',-12,0); message:SetWordWrap(true)
 for i=1,3 do
  local b=UI.FlatButton(right,'',174,25,function(self)
   if context~=OH.guildKey or not E:Ready() then refresh(); return end
   if self.fn then local ok,reason=self.fn(); message:SetText(feedback(reason or (ok and 'EC_SAVED' or 'EC_ERROR'))); refresh() end
  end); b:SetPoint('BOTTOMLEFT',12+(i-1)*181,8); actions[i]=b
 end
 -- A dragged inventory item becomes its numeric ID; the cursor is cleared
 -- only after a valid item was accepted into a visible item editor.
 local function receiveItem(self)
  if mode~='order' and mode~='demand' and mode~='wish' then return end
  if context~=OH.guildKey or not E:Ready() or not GetCursorInfo or not self:IsShown() then return end
  local kind,id,link=GetCursorInfo(); if kind~='item' then return end
  id=E.ItemID(id) or E.ItemID(link); if not id then return end
  self:SetText(tostring(id)); if ClearCursor then ClearCursor() end
 end
 fields[1].edit:HookScript('OnReceiveDrag',receiveItem)
 fields[1].edit:HookScript('OnMouseUp',function(self,button) if button=='LeftButton' then receiveItem(self) end end)
 local function val(i) return fields[i].edit:GetText() or '' end
 local function set(i,v) fields[i].edit:SetText(tostring(v or '')) end
 -- Compute the final layout first. Hiding every EditBox during a refresh
 -- clears its keyboard focus in the client, even if it is shown again immediately.
 local fieldLayout,actionLayout,noteLayout
 local function field(i,label,choices) fieldLayout[i]={label=label,choices=choices} end
 local function action(i,label,fn) actionLayout[i]={label=label,fn=fn} end
 local function showNote(label) noteLayout=label end
 local function applyLayout()
  for i,f in ipairs(fields) do
   local spec=fieldLayout[i] or {}; local label,choices=spec.label,spec.choices
   f.label:SetText(T(label or '')); f.label:SetShown(label~=nil)
   f.choices=choices; local show=label~=nil and not choices; if f.edit:IsShown()~=show then f.edit:SetShown(show) end
   f.picker:SetShown(label~=nil and choices~=nil)
   if choices then f.picker:SetText(state(val(i))) end
  end
  for i,b in ipairs(actions) do
   local spec=actionLayout[i] or {}; b.fn=spec.fn
   b:SetText(spec.label and T(spec.label) or ''); b:SetShown(spec.fn~=nil)
  end
  noteLabel:SetText(T(noteLayout or '')); noteLabel:SetShown(noteLayout~=nil); if note:IsShown()~=(noteLayout~=nil) then note:SetShown(noteLayout~=nil) end
 end
 local function clearFields() for i=1,4 do set(i,''); fields[i].edit:ClearFocus() end; note:SetText(''); note:ClearFocus(); message:SetText('') end
 loadEditor=function()
  clearFields(); local r=selected and selected.r
  if mode=='project' then if r then set(1,r.title); set(2,E.GoldInput(r.goal)); set(3,E.GoldInput(r.funded)); note:SetText(r.note) else set(3,'0') end
  elseif mode=='demand' then if r then set(1,r.item); set(2,r.qty); note:SetText(r.note) end
  elseif mode=='order' then set(3,r and r.status or 'OPEN'); if r then set(1,r.item); set(2,r.qty); set(4,r.crafter); note:SetText(r.note) end
  elseif mode=='wish' and selected then set(1,selected.item); set(2,OH.Bank:MyWishes()[selected.item] or 0)
  elseif mode=='ledger' then set(1,'DONATION') end
 end
 reset=function() selected=nil; page=1; loadEditor(); return true end
 local function key(e) return e and (e.key or e.item or e.id) end
 local function buildList()
  local all={}
  if mode=='ledger' then for _,r in ipairs(E:Ledger()) do all[#all+1]={id=r.id,r=r,label='#'..r.id..' · '..state(r.kind)..' · '..gold(r.amount)..' · '..(r.person or '')} end
  elseif mode=='wish' then for _,r in ipairs(E:Wishes()) do r.label=fmt(r.item)..' · '..r.qty; all[#all+1]=r end
  else for _,e in ipairs(E:List(mode)) do local r=e.r
   e.label=(mode=='project' and r.title or fmt(r.item)..' × '..r.qty)..' · '..short(e.owner)..(mode=='order' and ' · '..state(r.status) or ''); all[#all+1]=e
  end end
  local old=key(selected); selected=nil; entries={}; local q=U.Lower(U.Trim(filter:GetText() or ''))
  for _,e in ipairs(all) do if key(e)==old then selected=e end; if U.Contains(e.label,q) then entries[#entries+1]=e end end
  if old and not selected then reset() end
  page=math.max(1,math.min(page,math.max(1,math.ceil(#entries/9))))
  for i,b in ipairs(rows) do local e=entries[(page-1)*9+i]; b:SetShown(e~=nil); b:SetText(e and e.label or ''); b:SetSelected(e~=nil and key(e)==key(selected)) end
  pagination:SetText(page..' / '..math.max(1,math.ceil(#entries/9))..' · '..#entries)
 end
 local function savePublic()
  local e=selected; if e and e.owner~=OH.playerName then return false end
  local d={note=note:GetText()}
  if mode=='project' then d.title=val(1); d.goal=E.ParseGold(val(2)); d.funded=E.ParseGold(val(3))
  else d.item=E.ItemID(val(1)); d.qty=tonumber(val(2)); if mode=='order' then d.status=val(3); d.crafter=val(4) end end
  local ok,reason=E:Save(mode,d,e and e.slot)
  if ok then reset(); filter:SetText(''); return true,reason or 'EC_PUBLIC_QUEUED' end
  return false,reason
 end
 refresh=function()
  if context~=OH.guildKey then context=OH.guildKey; seenFailure=E.lastSendFailure; mode='project'; reset(); filter:SetText('') end
  if E.lastSendFailure~=seenFailure then seenFailure=E.lastSendFailure; if seenFailure then message:SetText(feedback(E:PendingCount()>0 and 'EC_PUBLIC_PENDING' or 'EC_ERR_SEND')) end end
  local admin=E:CanManage(); if mode=='ledger' and not admin then mode='project'; reset(); filter:SetText('') end
  local s=E:Summary(); summary:SetText(string.format(T('EC_SUMMARY'),s.projects,s.demands,s.orders,s.wishes)..' · '..string.format(T('EC_PENDING_COUNT'),E:PendingCount()))
  for i,d in ipairs(modes) do nav[i]:SetShown(i~=5 or admin); nav[i]:SetSelected(d[1]==mode) end
  fieldLayout,actionLayout,noteLayout={},{},nil; head:SetText(''); detail:SetText(''); buildList()
  if not E:Ready() then hint:SetText(T('Gildenliste wird geladen.')); applyLayout(); return end
  hint:SetText(T('EC_HINT_'..mode)); local e=selected; local r=e and e.r
  if mode=='ledger' then
   local totals=E:Totals(); if not totals then applyLayout(); return end
   head:SetText(T('EC_BALANCE')..': '..gold(totals.balance))
   local lines={T('EC_DONATION')..': '..gold(totals.donations)..' · '..T('EC_INCOME')..': '..gold(totals.income),T('EC_EXPENSE')..': '..gold(totals.expenses)..' · '..T('EC_OPENING')..': '..gold(totals.opening)}
   if r then lines[#lines+1]='#'..r.id..' · '..state(r.kind)..' · '..gold(r.amount)..' · '..(r.person or '')..' · '..U.DateTime(r.at); lines[#lines+1]=(r.project or '')..' · '..(r.note or '')..(r.reverses and (' · #'..r.reverses) or '')
   else local names={}; for n,v in pairs(totals.people) do if v>0 then names[#names+1]={n=n,v=v} end end; table.sort(names,function(a,b) if a.v==b.v then return a.n<b.n end; return a.v>b.v end); local top={}; for i=1,math.min(3,#names) do top[#top+1]=names[i].n..': '..gold(names[i].v) end; lines[#lines+1]=T('EC_CONTRIBUTORS')..': '..table.concat(top,' · ') end
   detail:SetText(table.concat(lines,'\n'))
   if not r then field(1,'EC_TYPE',E.LEDGER_TYPES); field(2,'EC_AMOUNT'); field(3,'EC_PERSON'); field(4,'EC_PROJECT_REF'); showNote('EC_PRIVATE_NOTE'); action(1,'EC_ADD',function() if E:AddEntry(val(1),E.ParseGold(val(2)),val(3),val(4),note:GetText()) then return reset() end end)
   elseif r.kind~='REVERSAL' then action(2,'EC_REVERSE',function() if E:Reverse(r.id) then return reset() end end) end
   action(3,'Neu',function() return reset() end)
  elseif mode=='wish' then
   head:SetText(e and fmt(e.item) or T('EC_MY_WISH')); detail:SetText(e and (T('EC_TOTAL_WISH')..': '..e.qty..' · '..T('Mitglieder')..': '..e.people..'\n'..stock(e.item)..'\n'..T('EC_MY_WISH')..': '..(OH.Bank:MyWishes()[e.item] or 0)) or T('EC_WISH_HELP'))
   field(1,'EC_ITEM'); field(2,'EC_QTY'); action(1,'Speichern',function() if E:SetWish(E.ItemID(val(1)),tonumber(val(2))) then return reset() end end); action(3,'Neu',function() return reset() end)
  else
   head:SetText(r and (mode=='project' and r.title or fmt(r.item)) or T('EC_NEW_'..mode))
   if r then local lines={short(e.owner)..' · '..U.DateTime(math.floor(r.rev/1000))}
    if mode=='project' then lines[#lines+1]=T('EC_FUNDED')..': '..gold(r.funded)..' / '..gold(r.goal)..' ('..math.floor(r.funded/r.goal*100)..'%)'; lines[#lines+1]=T('EC_MISSING')..': '..gold(math.max(0,r.goal-r.funded)); local totals=E:Totals(); if totals then lines[#lines+1]=T('EC_LOCAL_PROJECT')..': '..gold(totals.projects[r.title] or 0) end
    else lines[#lines+1]=T('EC_QTY')..': '..r.qty..' · '..stock(r.item); if mode=='demand' then local n=E:Stock(r.item); if n then lines[#lines+1]=T('EC_MISSING_VISIBLE')..': '..math.max(0,r.qty-n) end
     else lines[#lines+1]=state(r.status)..' · '..T('EC_CRAFTER')..': '..short(r.crafter); local names={}; for i,n in ipairs(E:Crafters(r.item)) do if i>5 then break end; names[#names+1]=short(n) end; lines[#lines+1]=T('EC_KNOWN_CRAFTERS')..': '..table.concat(names,', ') end end
    lines[#lines+1]=r.note; detail:SetText(table.concat(lines,'\n'))
   else detail:SetText(T('EC_PUBLIC_HELP')..(mode=='order' and ('\n'..T('EC_ORDER_INPUT_HELP')) or '')) end
   if E:CanOwn(mode,OH.playerName) and (not e or e.owner==OH.playerName) then
    if mode=='project' then field(1,'Titel'); field(2,'EC_GOAL'); field(3,'EC_FUNDED')
    else field(1,'EC_ITEM'); field(2,'EC_QTY'); if mode=='order' then field(3,'Status',E.STATES); field(4,'EC_CRAFTER') end end
    showNote('EC_PUBLIC_NOTE'); action(1,'Speichern',savePublic)
    if e then action(2,'Entfernen',function() local ok,reason=E:Delete(mode,e.slot); if ok then reset() end; return ok,reason end) else action(2,'Datenabgleich starten',function() filter:SetText(''); page=1; return E:Request(true) end) end
   else action(2,'Datenabgleich starten',function() filter:SetText(''); page=1; return E:Request(true) end) end
   action(3,'Neu',function() return reset() end)
  end
  applyLayout()
 end
 -- Background events can arrive every few seconds (sync, roster and item cache).
 -- Keep the editor untouched while typing. A guild/permission change is never deferred.
 local function editing()
  if note.HasFocus and note:HasFocus() then return true end
  for _,f in ipairs(fields) do if f.edit.HasFocus and f.edit:HasFocus() then return true end end
  return false
 end
 local function flush()
  if pendingRefresh and not editing() then pendingRefresh=false; refresh() end
 end
 local function onBlur() if OH.After then OH.After(0,flush) else flush() end end
 for _,f in ipairs(fields) do f.edit:HookScript('OnEditFocusLost',onBlur) end
 note:HookScript('OnEditFocusLost',onBlur)
 panel.refresh=function()
  local safe=context==OH.guildKey and E:Ready() and (mode~='ledger' or E:CanManage())
    and ((mode~='project' and mode~='demand') or E:CanOwn(mode,OH.playerName))
  if safe and editing() then pendingRefresh=true; return end
  pendingRefresh=false; refresh()
 end
 reset()
end,refresh=function(panel) panel.refresh() end})
