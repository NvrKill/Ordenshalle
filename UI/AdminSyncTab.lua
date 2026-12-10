-- Read-only officer snapshots; native officer-channel audience is broader than UI rights.
local _,OH=...
local UI,A,T,U=OH.UI,OH.AdminSync,OH.T,OH.Util
local kinds=A.KINDS
local function gold(n) return OH.Economy.Gold(n) end
local function rowText(k,r)
 if k=='recruitment' then return r.person..'  ·  '..T('AS_'..r.kind)..'  ·  '..T('AS_'..r.status)..(r.due and r.due>0 and '  ·  '..U.DateTime(r.due) or '') end
 if k=='treasury' then return '#'..r.id..'  ·  '..T('AS_'..r.kind)..'  ·  '..gold(r.amount)..'  ·  '..r.person..(r.reverses and '  (#'..r.reverses..')' or '') end
 return '#'..r.id..'  ·  '..T('AS_'..r.kind)..'  ·  '..r.person..(r.points>0 and '  ·  '..r.points..' DKP' or '')..(r.item>0 and '  ·  Item #'..r.item or '')..(r.void and '  ·  '..T('AS_VOID') or '')
end
local function summary(k,rows)
 if k=='treasury' then
  local balance=0; for _,r in ipairs(rows) do local original=r.reverses and rows[r.reverses] or r; local sign=original.kind=='EXPENSE' and -1 or 1; balance=balance+sign*original.amount*(r.reverses and -1 or 1) end
  return T('AS_BALANCE')..': '..gold(balance)
 elseif k=='raid' then
  local totals={}; for _,r in ipairs(rows) do if not r.void and (r.kind=='AWARD' or r.kind=='SPEND') then totals[r.person]=(totals[r.person] or 0)+(r.kind=='AWARD' and r.points or -r.points) end end
  local keys={}; for n in pairs(totals) do keys[#keys+1]=n end; table.sort(keys,function(a,b) if totals[a]==totals[b] then return a<b end return totals[a]>totals[b] end)
  local top={}; for i=1,math.min(3,#keys) do local n=keys[i]; top[#top+1]=n..': '..totals[n] end
  return 'DKP: '..table.concat(top,'  ·  ')
 else
  local applicants,trials=0,0; for _,r in ipairs(rows) do if r.kind=='APPLICANT' then applicants=applicants+1 elseif r.status=='TRIAL' then trials=trials+1 end end
  return string.format(T('AS_RECRUIT_SUM'),applicants,trials)
 end
end
StaticPopupDialogs['OH_AS_PUBLISH']={text=T('AS_CONFIRM'),button1=T('AS_PUBLISH'),button2=CANCEL or T('AS_CANCEL'),timeout=0,whileDead=true,hideOnEscape=true,OnAccept=function(_,data) if data and OH.guildKey==data.guild then A:Publish(data.kind,data.clear) end end}
UI:RegisterTab({name='adminsync',label='AS_TITLE',visible=function() return OH.guild~=nil end,build=function(panel)
 local mode,page,rank,context='recruitment',1,2,nil
 local refresh,nav,lines,actions,rights={},{},{},{},{}
 local function label(text,x,y,w)
  local l=UI.Text(panel,text,'text'); l:SetPoint('TOPLEFT',x,y); l:SetWidth(w); l:SetJustifyH('LEFT'); l:SetWordWrap(true); return l
 end
 local warning=label(T('AS_WARNING'),8,-6,930); warning:SetHeight(46)
 for i,k in ipairs(kinds) do local b=UI.FlatButton(panel,T('AS_'..k),165,26,function() mode=k; page=1; refresh() end); b:SetPoint('TOPLEFT',8+(i-1)*170,-55); nav[i]=b end
 local st=label('',8,-90,930); st:SetHeight(36)
 local diag=label('',8,-129,930); diag:SetHeight(20)
 for i=1,9 do local l=label('',8,-154-(i-1)*23,930); l:SetHeight(22); l:SetWordWrap(false); lines[i]=l end
 local pageLabel=label('',95,-367,220)
 local prev=UI.FlatButton(panel,'<',36,24,function() page=math.max(1,page-1); refresh() end); prev:SetPoint('TOPLEFT',8,-363)
 local nextb=UI.FlatButton(panel,'>',36,24,function() page=page+1; refresh() end); nextb:SetPoint('LEFT',prev,'RIGHT',5,0)
 local function action(text,x,fn) local b=UI.FlatButton(panel,T(text),173,26,fn); b:SetPoint('TOPLEFT',x,-395); actions[#actions+1]=b; return b end
 local result=label('',710,-398,220)
 local function showResult(ok) result:SetText(T(ok and 'AS_QUEUED' or 'AS_REJECTED')); refresh() end
 local publish=action('AS_PUBLISH',8,function() if A:Master() then StaticPopup_Show('OH_AS_PUBLISH',nil,nil,{guild=OH.guildKey,kind=mode,clear=false}) end end)
 local clear=action('AS_REVOKE',186,function() if A:Master() then StaticPopup_Show('OH_AS_PUBLISH',nil,nil,{guild=OH.guildKey,kind=mode,clear=true}) end end)
 local request=action('AS_REQUEST',364,function() showResult(A:Request(mode)) end)
 local localclear=action('AS_CLEAR_LOCAL',542,function() showResult(A:ClearLocal(mode)) end)
 local rankText=label('',8,-432,330)
 local rankPrev=UI.FlatButton(panel,'<',30,22,function() rank=math.max(2,rank-1); refresh() end); rankPrev:SetPoint('TOPLEFT',335,-429)
 local rankNext=UI.FlatButton(panel,'>',30,22,function() rank=math.min(OH.Guild:NumRanks(),20,rank+1); refresh() end); rankNext:SetPoint('LEFT',rankPrev,'RIGHT',5,0)
 for i,k in ipairs(kinds) do
  local b=UI.FlatButton(panel,'',295,25,function()
   if not A:Master() then return end
   local p=A:Policy(); local r=p and p.rows[tostring(rank)]; local value=r and r[k]; local nextValue
   if value==nil then nextValue=true elseif value==true then nextValue=false else nextValue=nil end
   showResult(A:SetScope(rank,k,nextValue))
  end); b:SetPoint('TOPLEFT',8+(i-1)*305,-459); rights[i]=b
 end
 refresh=function()
  if context~=OH.guildKey then context=OH.guildKey; page=1; rank=2; result:SetText('') end
  for i,b in ipairs(nav) do b:SetSelected(kinds[i]==mode) end
  local ready=A:Ready(); local master=ready and A:Master(); local can=ready and A:CanView(mode); local snap=can and A:Get(mode); local rows=snap and snap.rows or {}
  st:SetText(snap and (U.DateTime(math.floor(snap.rev/1000))..' · '..U.ShortName(snap.owner)..' · '..#rows..' '..T('AS_ROWS')..'\n'..summary(mode,rows)) or T(can and 'AS_NO_DATA' or 'AS_NO_ACCESS'))
  local stage=A.staging and A.staging[mode]; diag:SetText(string.format(T('AS_DIAG'),OH.Comm:Pending(A.PREFIX),stage and stage.count or 0,stage and math.max(1,math.ceil(stage.n/A.PAGE)) or 0))
  page=math.max(1,math.min(page,math.max(1,math.ceil(#rows/#lines))))
  for i,l in ipairs(lines) do local r=rows[(page-1)*#lines+i]; l:SetText(r and rowText(mode,r) or '') end
  pageLabel:SetText(page..' / '..math.max(1,math.ceil(#rows/#lines)))
  publish:SetShown(master); clear:SetShown(master); request:SetShown(can and not master); localclear:SetShown(ready and not master)
  local showRanks=master and OH.Guild:NumRanks()>=2; rankPrev:SetShown(showRanks); rankNext:SetShown(showRanks); rankText:SetShown(showRanks)
  if showRanks then rank=math.max(2,math.min(rank,20,OH.Guild:NumRanks())); rankText:SetText(T('AS_SCOPE')..': '..OH.Guild:RankName(rank)) end
  local p=ready and A:Policy(); local row=p and p.rows[tostring(rank)]
  for i,b in ipairs(rights) do local k=kinds[i]; local v=row and row[k]; b:SetShown(showRanks); b:SetText(T('AS_'..k)..': '..T(v==true and 'AS_ALLOW' or v==false and 'AS_DENY' or 'AS_INHERIT')) end
 end
 panel.refresh=refresh
end,refresh=function(panel) panel.refresh() end})
