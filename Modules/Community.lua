-- Public author-owned collaboration entries, voter-owned responses, local preferences.
local _,OH=...
local M=OH:NewModule('Community')
local U=OH.Util
M.PREFIX='OHSocial3'; M.SLOTS=8; M.DAY=86400; M.TTL=90*86400
M.KINDS={'POLL','TASK','LIBRARY','BOARD','MILESTONE'}
local function int(v,a,b) return type(v)=='number' and v>=a and v<=b and v%1==0 end
local function text(v,n) return type(v)=='string' and #v<=n and U.Clip(v,n)==v end
local function clean(v,n) return U.Trim(U.Clip(v,n) or '') end
local function tbl(t,k) if type(t[k])~='table' then t[k]={} end; return t[k] end
local function member(n) return OH.guild and OH.Roster:IsLoaded() and type(n)=='string' and OH.Roster:Get(n)~=nil end
local function kind(v) for _,k in ipairs(M.KINDS) do if v==k then return true end end end
local function rev(old) return math.max(U.Now()*1000,old and old.rev+1 or 0) end
local function validRev(v) return int(v,math.max(1,(U.Now()-M.TTL)*1000),(U.Now()+60)*1000+999) end
local function notify() OH:Fire('COMMUNITY_UPDATED') end
function M:Ready() return OH.guildKey~=nil and not not member(OH.playerName) end
function M:CanPublish(n,k) return member(n) and kind(k) and (k=='TASK' or k=='BOARD' or OH.Permissions:Can(n,'ranks')) end
function M:Public() if not self:Ready() then return nil end; local p=tbl(OH.guild,'community'); tbl(p,'entries'); tbl(p,'responses'); return p end
function M:Local() if not self:Ready() or type(OH.charDB)~='table' then return nil end; local p=tbl(tbl(OH.charDB,'community'),OH.guildKey); tbl(p,'favorites'); tbl(p,'history'); return p end
local function validated(r)
 if type(r)~='table' or not kind(r.kind) or not int(r.slot,1,M.SLOTS) or not validRev(r.rev) or type(r.deleted)~='boolean' then return end
 local o={kind=r.kind,slot=r.slot,rev=r.rev,deleted=r.deleted}
 if r.deleted then return o end
 if not text(r.title,80) or r.title=='' or not text(r.body,400) then return end
 o.title,o.body=r.title,r.body
 if r.kind=='POLL' then
  if not int(r.ends,math.floor(r.rev/1000)+1,math.floor(r.rev/1000)+30*M.DAY) or type(r.options)~='table' then return end
  local count=0; for k in pairs(r.options) do if not int(k,1,4) then return end; count=count+1 end
  if count<2 or count>4 then return end
  o.ends=r.ends; o.options={}; local seen={}
  for i=1,count do local s=r.options[i]; if not text(s,60) or s=='' or seen[U.Lower(s)] then return end; seen[U.Lower(s)]=true; o.options[i]=s end
 elseif r.kind=='TASK' then
  if r.status~='OPEN' and r.status~='DONE' then return end
  if r.assignee~=nil and (not text(r.assignee,120) ) then return end
  o.status,o.assignee=r.status,r.assignee
 end
 return o
end
local function key(owner,k,slot) return owner..'\031'..k..'\031'..slot end
local function map(p,owner,k) return tbl(tbl(p.entries,owner),k) end
function M:Get(owner,k,slot)
 local p=self:Public(); if not p or not self:CanPublish(owner,k) or not int(slot,1,self.SLOTS) then return end
 local r=((p.entries[owner] or {})[k] or {})[slot]; if validated(r) and not r.deleted then return r end
end
function M:Merge(owner,r)
 local p=self:Public(); r=validated(r); if not p or not r or not self:CanPublish(owner,r.kind) then return false end
 local list=map(p,owner,r.kind); local old=list[r.slot]; if old and old.rev>=r.rev then return false end
 -- Accept newer author revisions even if an intermediate deletion was missed.
 list[r.slot]=r; local id=key(owner,r.kind,r.slot); p.responses[id]=nil
 -- A response may arrive before its definition during peer snapshots.
 for voter,items in pairs(self.pending or {}) do local d=items[id]; if d and d.entryRev<=r.rev then items[id]=nil; if d.entryRev==r.rev and not r.deleted then self:MergeResponse(voter,d) end end end
 return true
end
function M:Send(t,data,channel,target)
 if not self:Ready() then return false end; data.t=t; data.g=OH.guildKey; return OH.Comm:Send(self.PREFIX,data,channel or 'GUILD',target)
end
function M:Publish(k,title,body,options,days,slot)
 if not self:Ready() or not self:CanPublish(OH.playerName,k) then return false end
 local list=map(self:Public(),OH.playerName,k)
 if not slot then for i=1,self.SLOTS do local r=list[i]; if not r or r.deleted or not validated(r) then slot=i; break end end end
 if not int(slot,1,self.SLOTS) then return false end
 local old=list[slot]; if old and not old.deleted and validated(old) and k=='POLL' then return false end
 local r={kind=k,slot=slot,rev=rev(old),deleted=false,title=clean(title,80),body=clean(body,400)}
 if k=='POLL' then if not int(days,1,30) then return false end; r.options=options; r.ends=math.floor(r.rev/1000)+days*M.DAY
 elseif k=='TASK' then local active=old and not old.deleted and validated(old); r.status=active and old.status or 'OPEN'; r.assignee=active and old.assignee or nil end
 if not self:Merge(OH.playerName,r) then return false end
 self:Send('CO_E',{r=r}); notify(); return true
end
function M:Delete(k,slot)
 local r=self:Get(OH.playerName,k,slot); if not r then return false end
 local d={kind=k,slot=slot,rev=rev(r),deleted=true}; if not self:Merge(OH.playerName,d) then return false end; self:Send('CO_E',{r=d}); notify(); return true
end
function M:SetTask(slot,assignee,done)
 local old=self:Get(OH.playerName,'TASK',slot); if not old or type(done)~='boolean' or (assignee~=nil and not member(assignee)) then return false end
 local r={kind='TASK',slot=slot,rev=rev(old),deleted=false,title=old.title,body=old.body,assignee=assignee,status=done and 'DONE' or 'OPEN'}
 if not self:Merge(OH.playerName,r) then return false end; self:Send('CO_E',{r=r}); notify(); return true
end
function M:MergeResponse(voter,d)
 local p=self:Public(); if not p or not member(voter) or type(d)~='table' or not validRev(d.rev) then return false end
 local r=self:Get(d.owner,d.kind,d.slot); if not r or d.entryRev~=r.rev or d.rev<r.rev then return false end
 if r.kind=='POLL' then if math.floor(d.rev/1000)>=r.ends or not int(d.choice,0,#r.options) then return false end
 elseif r.kind=='TASK' then if r.status~='OPEN' or r.assignee or not int(d.choice,0,1) then return false end
 else return false end
 local list=tbl(p.responses,key(d.owner,d.kind,d.slot)); local prev=list[voter]; if prev and prev.rev>=d.rev then return false end
 list[voter]={rev=d.rev,choice=d.choice,entryRev=r.rev}; return true
end
function M:ReceiveResponse(voter,d)
 if self:MergeResponse(voter,d) then return true end
 if not self:Ready() or not member(voter) or type(d)~='table' or not member(d.owner) or (d.kind~='POLL' and d.kind~='TASK') or not self:CanPublish(d.owner,d.kind) or not int(d.slot,1,self.SLOTS) or not validRev(d.entryRev) or not validRev(d.rev) or d.rev<d.entryRev or not int(d.choice,0,d.kind=='POLL' and 4 or 1) then return false end
 local p=self:Public(); local old=((p.entries[d.owner] or {})[d.kind] or {})[d.slot]
 if old and old.rev>=d.entryRev then return false end
 self.pending=self.pending or {}; local items=tbl(self.pending,voter); local id=key(d.owner,d.kind,d.slot); local prev=items[id]
 if prev and (prev.entryRev>d.entryRev or (prev.entryRev==d.entryRev and prev.rev>=d.rev)) then return false end
 if not prev and U.Count(items)>=80 then return false end
 items[id]={owner=d.owner,kind=d.kind,slot=d.slot,entryRev=d.entryRev,rev=d.rev,choice=d.choice}; return false
end
function M:Respond(owner,k,slot,choice)
 local r=self:Get(owner,k,slot); if not r or (k=='POLL' and U.Now()>=r.ends) then return false end
 local list=self:Public().responses[key(owner,k,slot)] or {}; local d={owner=owner,kind=k,slot=slot,entryRev=r.rev,choice=choice,rev=math.max(r.rev,rev(list[OH.playerName]))}
 if not self:MergeResponse(OH.playerName,d) then return false end; self:Send('CO_R',{r=d}); notify(); return true
end
function M:Responses(owner,k,slot)
 local r=self:Get(owner,k,slot); local out={}; if not r then return out end
 for n,v in pairs(self:Public().responses[key(owner,k,slot)] or {}) do if member(n) and v.entryRev==r.rev and v.choice>0 then out[#out+1]={name=n,choice=v.choice} end end
 table.sort(out,function(a,b) return a.name<b.name end); return out
end
function M:Entries(k)
 local p=self:Public(); local out={}; if not p then return out end
 for owner,types in pairs(p.entries) do for typ,slots in pairs(types) do if not k or typ==k then for slot in pairs(slots) do local r=self:Get(owner,typ,slot); if r then out[#out+1]={owner=owner,r=r,key=key(owner,typ,slot)} end end end end end
 table.sort(out,function(a,b) if a.r.rev==b.r.rev then return a.key<b.key end; return a.r.rev>b.r.rev end); return out
end
function M:ToggleFavorite(owner,k,slot)
 local r=self:Get(owner,k,slot); local l=self:Local(); if not r or not l then return false end
 self:Purge(); local id=key(owner,k,slot); if l.favorites[id]==r.rev then l.favorites[id]=nil elseif U.Count(l.favorites)<100 then l.favorites[id]=r.rev else return false end; notify(); return true
end
function M:IsFavorite(e) local l=self:Local(); return l and l.favorites[e.key]==e.r.rev or false end
function M:Favorites() local out={}; for _,e in ipairs(self:Entries()) do if self:IsFavorite(e) then out[#out+1]=e end end; return out end
function M:HistoryEnabled() local l=self:Local(); return l and l.capture==true or false end
function M:SetHistory(v) local l=self:Local(); if not l or type(v)~='boolean' then return false end; l.capture=v; notify(); return true end
local function plain(s,n) if type(s)~='string' then return '' end; return clean((s:gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|T.-|t',''):gsub('|A.-|a',''):gsub('|H.-|h(.-)|h','%1')),n) end
function M:RecordToast(title,body)
 if not self:HistoryEnabled() then return end; local l=self:Local(); l.history[#l.history+1]={title=plain(title,160),body=plain(body,400),at=U.Now()}; while #l.history>100 do table.remove(l.history,1) end; notify()
end
function M:History() local l=self:Local(); local out={}; if l then for i=#l.history,1,-1 do out[#out+1]=l.history[i] end end; return out end
function M:ClearHistory() local l=self:Local(); if not l then return false end; l.history={}; notify(); return true end
function M:Request()
 if not self:Ready() or (self.lastRequest and U.Now()-self.lastRequest<120) then return false end
 if not self:Send('CO_Q',{}) then return false end; self.lastRequest=U.Now(); return true
end
function M:ShareOwn(target)
 local p=self:Public(); if not p then return false end
 -- One bounded batch of own entries and responses; never relay another player's records.
 local entries,responses={},{}
 for k,slots in pairs(p.entries[OH.playerName] or {}) do if self:CanPublish(OH.playerName,k) then for _,r in pairs(slots) do if validated(r) then entries[#entries+1]=r end end end end
 for _,e in ipairs(self:Entries()) do local v=(p.responses[e.key] or {})[OH.playerName]; if v then responses[#responses+1]={owner=e.owner,kind=e.r.kind,slot=e.r.slot,entryRev=v.entryRev,choice=v.choice,rev=v.rev} end end
 -- Limit snapshot size; one message per batch of eight, maximum 80 responses per request.
 local function sendBatches(t,rows,max) for i=1,math.min(#rows,max),8 do local b={}; for j=i,math.min(i+7,#rows,max) do b[#b+1]=rows[j] end; if not self:Send(t,{rows=b},'WHISPER',target) then return false end end; return true end
 return sendBatches('CO_ES',entries,40) and sendBatches('CO_RS',responses,80)
end
function M:Receive(d,sender,channel)
 if not self:Ready() or not member(sender) or sender==OH.playerName or type(d)~='table' or d.g~=OH.guildKey then return false end
 local changed=false
 if d.t=='CO_E' and channel=='GUILD' then changed=self:Merge(sender,d.r)
 elseif d.t=='CO_R' and channel=='GUILD' then changed=self:ReceiveResponse(sender,d.r)
 elseif d.t=='CO_Q' and channel=='GUILD' then
  self.replies=self.replies or {}; if (self.replies[sender] and U.Now()-self.replies[sender]<120) or OH.Comm:Pending(self.PREFIX)>20 then return false end
  self.replies[sender]=U.Now(); return self:ShareOwn(sender)
 elseif (d.t=='CO_ES' or d.t=='CO_RS') and channel=='WHISPER' then
  if type(d.rows)~='table' then return false end; for i in pairs(d.rows) do if not int(i,1,8) then return false end end
  for _,r in pairs(d.rows) do if (d.t=='CO_ES' and self:Merge(sender,r)) or (d.t=='CO_RS' and self:ReceiveResponse(sender,r)) then changed=true end end
 end
 if changed then notify() end; return changed
end
function M:Purge()
 local p=self:Public(); if not p then return end; local live={}
 for owner,types in pairs(p.entries) do for k,slots in pairs(types) do for slot,r in pairs(slots) do if not member(owner) or not validated(r) then slots[slot]=nil else if not r.deleted then live[key(owner,k,slot)]=r.rev end end end; if not next(slots) then types[k]=nil end end; if not next(types) then p.entries[owner]=nil end end
 for id,list in pairs(p.responses) do if not live[id] then p.responses[id]=nil else for n,v in pairs(list) do if not member(n) or v.entryRev~=live[id] then list[n]=nil end end end end
 for voter,items in pairs(self.pending or {}) do if not member(voter) then self.pending[voter]=nil else for id,d in pairs(items) do if not validRev(d.rev) or not member(d.owner) then items[id]=nil end end; if not next(items) then self.pending[voter]=nil end end end
 local l=self:Local(); if l then for id,v in pairs(l.favorites) do if live[id]~=v then l.favorites[id]=nil end end; for i=#l.history,1,-1 do if l.history[i].at<U.Now()-30*M.DAY then table.remove(l.history,i) end end end
end
function M:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 OH:Listen('ROSTER_UPDATED',function() if self:Ready() then self:Purge(); if not self.primed then self.primed=true; self:Request() end end end)
 OH.Every(120,function() if self:Ready() then self:Purge(); notify() end end)
end
function M:OnGuildReady() self.primed=nil; self.lastRequest=nil; self.replies={}; self.pending={} end
function M:OnGuildLeft() self:OnGuildReady(); notify() end
