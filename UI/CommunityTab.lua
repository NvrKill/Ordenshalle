-- Community workspace; all shared writes are checked again by the module.
local _,OH=...
local UI,T,M,U=OH.UI,OH.T,OH.Community,OH.Util
local modes={'POLL','TASK','LIBRARY','BOARD','MILESTONE','FAVORITES','HISTORY'}
local function splitOptions(s)
 local out={}; for v in (s..';'):gmatch('(.-);') do out[#out+1]=U.Trim(v) end; return out
end
UI:RegisterTab({name='community',label='CO_TITLE',visible=function() return OH.guild~=nil end,build=function(panel)
 local mode,page,selected,context='POLL',1,nil,nil
 local entries,nav,rows,actions={},{},{},{}
 local filter,title,extra,body,bodyScroll,refresh
 local function resetFields() title:SetText(''); extra:SetText(''); body:SetText(''); title:ClearFocus(); extra:ClearFocus(); body:ClearFocus() end
 local function clear() selected=nil; page=1; resetFields() end
 local summary=UI.Text(panel,'','muted'); summary:SetPoint('TOPLEFT',8,-7); summary:SetPoint('RIGHT',-8,0); summary:SetWordWrap(false)
 for i,k in ipairs(modes) do
  local b=UI.FlatButton(panel,T('CO_'..k),128,26,function() mode=k; clear(); filter:SetText(''); refresh() end); b:SetPoint('TOPLEFT',8+(i-1)*134,-28); nav[i]=b
 end
 local left=CreateFrame('Frame',nil,panel); left:SetPoint('TOPLEFT',8,-62); left:SetPoint('BOTTOMLEFT',8,6); left:SetWidth(330); UI.Surface(left,'panel')
 local right=CreateFrame('Frame',nil,panel); right:SetPoint('TOPLEFT',left,'TOPRIGHT',10,0); right:SetPoint('BOTTOMRIGHT',-8,6); UI.Surface(right,'panel')
 filter=UI.Search(left,304,function() page=1; refresh() end); filter:SetPoint('TOPLEFT',12,-10)
 local count=UI.Text(left,'','muted'); count:SetPoint('TOPLEFT',12,-38)
 local function loadEditor(e)
  resetFields(); if not e or not e.r then return end
  if e.owner==OH.playerName then title:SetText(e.r.title); body:SetText(e.r.body); if e.r.kind=='TASK' then extra:SetText(e.r.assignee or '') end end
 end
 for i=1,10 do
  local b=UI.FlatButton(left,'',306,24,function()
   if context~=OH.guildKey or not M:Ready() then refresh(); return end
   selected=entries[(page-1)*10+i]; loadEditor(selected); refresh()
  end); b:SetPoint('TOPLEFT',12,-57-(i-1)*26); b.label:SetJustifyH('LEFT'); rows[i]=b
 end
 local prev=UI.FlatButton(left,'<',34,25,function() page=math.max(1,page-1); refresh() end); prev:SetPoint('BOTTOMLEFT',12,10)
 local nextb=UI.FlatButton(left,'>',34,25,function() if page*10<#entries then page=page+1; refresh() end end); nextb:SetPoint('BOTTOMRIGHT',-12,10)
 local pagination=UI.Text(left,'','muted'); pagination:SetPoint('BOTTOM',0,17)
 local head=UI.Text(right,'','accent'); head:SetPoint('TOPLEFT',12,-10); head:SetPoint('RIGHT',-12,0)
 local detail=UI.Text(right,'','text'); detail:SetPoint('TOPLEFT',12,-34); detail:SetPoint('RIGHT',-12,0); detail:SetHeight(150); detail:SetWordWrap(true); detail:SetJustifyH('LEFT'); if detail.SetJustifyV then detail:SetJustifyV('TOP') end
 local titleLabel=UI.Text(right,T('CO_FIELD_TITLE'),'muted'); titleLabel:SetPoint('TOPLEFT',12,-188)
 title=UI.Edit(right,250,80); title:SetPoint('TOPLEFT',12,-206); title:SetPoint('RIGHT',-14,0)
 local extraLabel=UI.Text(right,'','muted'); extraLabel:SetPoint('TOPLEFT',12,-231); extraLabel:SetPoint('RIGHT',-12,0)
 extra=UI.Edit(right,250,250); extra:SetPoint('TOPLEFT',12,-250); extra:SetPoint('RIGHT',-14,0)
 local bodyLabel=UI.Text(right,T('CO_BODY'),'muted'); bodyLabel:SetPoint('TOPLEFT',12,-274)
 bodyScroll,body=UI.MultiEdit(right,450,47,400); bodyScroll:SetPoint('TOPLEFT',12,-292); bodyScroll:SetPoint('RIGHT',-15,0)
 local result=UI.Text(right,'','accent'); result:SetPoint('BOTTOMLEFT',12,64); result:SetPoint('RIGHT',-12,0); result:SetWordWrap(false)
 for i=1,6 do
  local b=UI.FlatButton(right,'',190,25,function(self)
   if context~=OH.guildKey or not M:Ready() then refresh(); return end
   if self.fn then local ok=self.fn(); result:SetText(T(ok and 'CO_SAVED' or 'CO_ERROR')); refresh() end
  end); b:SetPoint('BOTTOMLEFT',12+((i-1)%3)*195,10+math.floor((i-1)/3)*28); actions[i]=b
 end
 local function action(i,label,fn) local b=actions[i]; b.fn=fn; b:SetText(T(label)); b:SetShown(fn~=nil) end
 local layout
 local function fields(a,b,c,lab) layout={a,b,c,lab} end
 local function applyLayout()
  local a,b,c,lab=layout[1],layout[2],layout[3],layout[4]
  UI.SetInputShown(title,a); titleLabel:SetShown(a); UI.SetInputShown(extra,b); extraLabel:SetShown(b); extraLabel:SetText(T(lab or '')); UI.SetInputShown(bodyScroll,c); bodyLabel:SetShown(c)
 end
 local function new() clear(); refresh(); return true end
 local function saveNew()
  local options,days
  if mode=='POLL' then options=splitOptions(extra:GetText()); days=7 end
  if M:Publish(mode,title:GetText(),body:GetText(),options,days) then return new() end
  return false
 end
 local function render()
  if context~=OH.guildKey then context=OH.guildKey; mode='POLL'; clear(); result:SetText(''); filter:SetText('') end
  local old=selected; selected=nil; local all={}; entries={}
  if mode=='HISTORY' then for i,r in ipairs(M:History()) do all[#all+1]={hist=r,key=r,label=U.DateTime(r.at)..' · '..r.title} end
  else for _,e in ipairs(mode=='FAVORITES' and M:Favorites() or M:Entries(mode)) do e.label=(M:IsFavorite(e) and '* ' or '')..e.r.title..' · '..U.ShortName(e.owner); all[#all+1]=e end end
  local q=U.Trim(filter:GetText() or '')
  for _,e in ipairs(all) do if old and e.key==old.key and (not old.r or old.r.rev==e.r.rev) then selected=e end; if U.Contains(e.label,q) then entries[#entries+1]=e end end
  if old and not selected then resetFields() end
  page=math.max(1,math.min(page,math.max(1,math.ceil(#entries/10))))
  for i,b in ipairs(rows) do local e=entries[(page-1)*10+i]; b:SetShown(e~=nil); b:SetText(e and e.label or ''); b:SetSelected(e~=nil and selected~=nil and e.key==selected.key) end
  for i,b in ipairs(nav) do b:SetSelected(modes[i]==mode) end
  summary:SetText(string.format(T('CO_SUMMARY'),#M:Entries('POLL'),#M:Entries('TASK'),#M:Favorites(),#M:History()))
  count:SetText(tostring(#entries)..' '..T('CO_ENTRIES')); pagination:SetText(page..' / '..math.max(1,math.ceil(#entries/10)))
  for i=1,6 do action(i,'',nil) end; fields(false,false,false); head:SetText(''); detail:SetText('')
  if not M:Ready() then head:SetText(T('CO_LOADING')); return end
  if mode=='HISTORY' then
   head:SetText(T('CO_HISTORY')); detail:SetText(selected and (selected.hist.title..'\n'..U.DateTime(selected.hist.at)..'\n'..selected.hist.body) or T('CO_HISTORY_HINT'))
   action(1,M:HistoryEnabled() and 'CO_HISTORY_OFF' or 'CO_HISTORY_ON',function() return M:SetHistory(not M:HistoryEnabled()) end)
   action(2,'CO_CLEAR',function() selected=nil; return M:ClearHistory() end); return
  end
  if not selected then
   head:SetText(T('CO_'..mode)); detail:SetText(T('CO_'..mode..'_HINT'))
   if M:CanPublish(OH.playerName,mode) then fields(true,mode=='POLL',true,'CO_OPTIONS'); action(1,'CO_PUBLISH',saveNew) end
   action(3,'CO_SYNC',function() return M:Request() end); return
  end
  local e=selected; local r=e.r; local own=e.owner==OH.playerName and M:CanPublish(e.owner,r.kind)
  head:SetText(r.title); local lines={U.ShortName(e.owner)..' · '..U.DateTime(math.floor(r.rev/1000)),r.body}
  action(3,'CO_NEW',new); action(4,M:IsFavorite(e) and 'CO_UNFAVORITE' or 'CO_FAVORITE',function() return M:ToggleFavorite(e.owner,r.kind,r.slot) end)
  if r.kind=='POLL' then
   local counts,my={},0; for _,v in ipairs(M:Responses(e.owner,r.kind,r.slot)) do counts[v.choice]=(counts[v.choice] or 0)+1; if v.name==OH.playerName then my=v.choice end end
   lines[#lines+1]=T('CO_ENDS')..': '..U.DateTime(r.ends)
   for i,v in ipairs(r.options) do lines[#lines+1]=i..'. '..v..' ('..(counts[i] or 0)..')'..(my==i and ' *' or '') end
   if U.Now()<r.ends then fields(false,true,false,'CO_VOTE_FIELD'); action(1,'CO_VOTE',function() return M:Respond(e.owner,r.kind,r.slot,tonumber(extra:GetText())) end); action(2,'CO_WITHDRAW',function() return M:Respond(e.owner,r.kind,r.slot,0) end) end
  elseif r.kind=='TASK' then
   lines[#lines+1]=T('CO_'..r.status)..' · '..(r.assignee and U.ShortName(r.assignee) or T('CO_UNASSIGNED'))
   local volunteers=M:Responses(e.owner,r.kind,r.slot); local names={}; for i,v in ipairs(volunteers) do if i<=6 then names[#names+1]=U.ShortName(v.name) end end
   lines[#lines+1]=T('CO_VOLUNTEERS')..' ('..#volunteers..'): '..table.concat(names,', ')
   if own then fields(true,true,true,'CO_ASSIGNEE'); action(1,'CO_SAVE',function() return M:Publish('TASK',title:GetText(),body:GetText(),nil,nil,r.slot) end); action(2,r.status=='DONE' and 'CO_REOPEN' or 'CO_COMPLETE',function() return M:SetTask(r.slot,r.assignee,r.status~='DONE') end); action(5,'CO_ASSIGN',function() local n=U.Trim(extra:GetText()); return M:SetTask(r.slot,n~='' and n or nil,r.status=='DONE') end)
   elseif r.status=='OPEN' and not r.assignee then action(1,'CO_VOLUNTEER',function() return M:Respond(e.owner,r.kind,r.slot,1) end); action(2,'CO_WITHDRAW',function() return M:Respond(e.owner,r.kind,r.slot,0) end) end
  elseif own then fields(true,false,true); action(1,'CO_SAVE',function() return M:Publish(r.kind,title:GetText(),body:GetText(),nil,nil,r.slot) end) end
  if own then action(6,'CO_DELETE',function() if M:Delete(r.kind,r.slot) then return new() end end) end
  detail:SetText(table.concat(lines,'\n'))
 end
 refresh=function() layout={false,false,false}; render(); applyLayout() end
 panel.inputContext=function()
  if not selected or not selected.r then return '' end
  local r=M:Get(selected.owner,selected.r.kind,selected.r.slot)
  return tostring(r and r.rev or 'missing')
 end
 panel.refresh=refresh; refresh()
end,refresh=function(panel) panel.refresh() end})
