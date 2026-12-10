-- Guild management: public, author-owned notices/absence records; private local files.
-- No applicant data or staff notes are sent over addon channels.
local _,OH=...
local M=OH:NewModule('Management')
local U=OH.Util
M.PREFIX='OHMgmt3'
M.DAY=86400
M.ANNOUNCEMENT_TTL=30*86400
M.ABSENCE_TTL=91*86400
M.SLOTS=5
M.STATUSES={'NEW','REVIEW','ACCEPTED','DECLINED'}
M.TRIALS={'NONE','TRIAL','PASSED','FAILED'}
local function integer(v,a,b) return type(v)=='number' and v==v and v>=a and v<=b and v%1==0 end
local function text(v,n) return type(v)=='string' and #v<=n and U.Clip(v,n)==v end
local function clean(v,n) return U.Trim(U.Clip(v,n) or '') end
local function enum(v,list) for _,s in ipairs(list) do if v==s then return true end end return false end
local function member(n) return OH.guild and OH.Roster:IsLoaded() and type(n)=='string' and OH.Roster:Get(n)~=nil end
function M:Ready() return OH.guildKey~=nil and not not member(OH.playerName) end
function M:CanManage() return self:Ready() and OH.Permissions:MeScoped('recruitment') end
function M:CanPublish(n) return member(n) and OH.Permissions:Scoped(n,'recruitment') end
local function tbl(t,k) if type(t[k])~='table' then t[k]={} end return t[k] end
function M:Public()
 if not self:Ready() then return nil end
 local p=tbl(OH.guild,'management'); tbl(p,'announcements'); tbl(p,'absences'); return p
end
-- Stored per character AND guild. Never passed to Comm, core Sync, or shared audit.
function M:Local()
 if not self:Ready() or type(OH.charDB)~='table' then return nil end
 local p=tbl(tbl(OH.charDB,'management'),OH.guildKey)
 tbl(p,'applicants'); tbl(p,'records'); tbl(p,'targets'); tbl(p,'seen'); tbl(p,'receipts'); return p
end
local function revtime(r) return math.floor(r.rev/1000) end
local function nextrev(old)
 local n=U.Now()*1000; if old and old.rev>=n then n=old.rev+1 end; return n
end
local function validRev(r,ttl)
 local now=U.Now(); return integer(r.rev,1,(now+60)*1000+999) and revtime(r)>=now-ttl
end
local function announcement(r)
 if type(r)~='table' or not integer(r.slot,1,M.SLOTS) or not validRev(r,M.ANNOUNCEMENT_TTL) or type(r.deleted)~='boolean' then return nil end
 if r.deleted then return {slot=r.slot,rev=r.rev,deleted=true} end
 if not text(r.title,80) or r.title=='' or not text(r.body,400) or r.body=='' then return nil end
 return {slot=r.slot,rev=r.rev,deleted=false,title=r.title,body=r.body}
end
local function absence(r)
 if type(r)~='table' or not validRev(r,M.ABSENCE_TTL) or type(r.deleted)~='boolean' then return nil end
 if r.deleted then return {rev=r.rev,deleted=true} end
 if not integer(r.untilAt,revtime(r)+1,revtime(r)+90*M.DAY) then return nil end
 return {rev=r.rev,deleted=false,untilAt=r.untilAt}
end
local function newer(r,old) return not old or type(old.rev)~='number' or r.rev>old.rev end
function M:MergeAnnouncement(owner,r)
 local p=self:Public(); if not p or not self:CanPublish(owner) then return false end
 r=announcement(r); if not r then return false end
 local list=tbl(p.announcements,owner); if not newer(r,list[r.slot]) then return false end
 list[r.slot]=r; return true
end
function M:MergeAbsence(owner,r)
 local p=self:Public(); if not p or not member(owner) then return false end
 r=absence(r); if not r or not newer(r,p.absences[owner]) then return false end
 p.absences[owner]=r; return true
end
local function notify() OH:Fire('MANAGEMENT_UPDATED') end
function M:Send(kind,fields,channel,target)
 if not self:Ready() then return false end
 fields.t=kind; fields.g=OH.guildKey
 return OH.Comm:Send(self.PREFIX,fields,channel or 'GUILD',target)
end
function M:Publish(title,body,slot)
 if not self:CanManage() or not self:CanPublish(OH.playerName) then return false end
 title,body=clean(title,80),clean(body,400); if title=='' or body=='' then return false end
 local own=tbl(self:Public().announcements,OH.playerName)
 if slot==nil then for i=1,self.SLOTS do local r=own[i]; if not r or r.deleted or not announcement(r) then slot=i; break end end end
 if not integer(slot,1,self.SLOTS) then return false end
 local r={slot=slot,rev=nextrev(own[slot]),deleted=false,title=title,body=body}
 if not self:MergeAnnouncement(OH.playerName,r) then return false end
 self:Send('MG_A',{r=r}); notify(); return true
end
function M:DeleteAnnouncement(slot)
 if not self:CanManage() or not integer(slot,1,self.SLOTS) then return false end
 local own=tbl(self:Public().announcements,OH.playerName); local old=own[slot]
 if not old or old.deleted then return false end
 local r={slot=slot,rev=nextrev(old),deleted=true}
 if not self:MergeAnnouncement(OH.playerName,r) then return false end
 self:Send('MG_A',{r=r}); notify(); return true
end
function M:SetAbsence(days)
 if not self:Ready() or not integer(days,0,90) then return false end
 local old=self:Public().absences[OH.playerName]; local rev=nextrev(old)
 local r={rev=rev,deleted=days==0}
 if days>0 then r.untilAt=math.floor(rev/1000)+days*self.DAY end
 if not self:MergeAbsence(OH.playerName,r) then return false end
 self:Send('MG_B',{r=r}); notify(); return true
end
function M:Announcements()
 local p=self:Public(); local out={}; if not p then return out end
 for owner,list in pairs(p.announcements) do
  if self:CanPublish(owner) and type(list)=='table' then
   for slot,r in pairs(list) do if integer(slot,1,self.SLOTS) and announcement(r) and not r.deleted then out[#out+1]={owner=owner,slot=slot,r=r} end end
  end
 end
 table.sort(out,function(a,b) if a.r.rev==b.r.rev then if a.owner==b.owner then return a.slot<b.slot end return a.owner<b.owner end return a.r.rev>b.r.rev end)
 return out
end
function M:Absences()
 local p=self:Public(); local out={}; if not p then return out end
 for n,r in pairs(p.absences) do if member(n) and absence(r) and not r.deleted and r.untilAt>U.Now() then out[#out+1]={owner=n,r=r} end end
 table.sort(out,function(a,b) if a.r.untilAt==b.r.untilAt then return a.owner<b.owner end return a.r.untilAt<b.r.untilAt end); return out
end
local function getNotice(self,owner,slot)
 if not self:CanPublish(owner) or not integer(slot,1,self.SLOTS) then return nil end
 local p=self:Public(); local list=p and p.announcements[owner]; local r=list and list[slot]
 if announcement(r) and not r.deleted then return r end
end
function M:IsRead(owner,slot,rev)
 local p=self:Local(); return p and p.seen[owner] and p.seen[owner][slot]==rev or false
end
function M:MarkRead(owner,slot,sendReceipt)
 local r=getNotice(self,owner,slot); local p=self:Local(); if not r or not p then return false end
 if sendReceipt and owner~=OH.playerName then
  if not self:Send('MG_R',{slot=slot,rev=r.rev},'WHISPER',owner) then return false end
 end
 tbl(p.seen,owner)[slot]=r.rev; notify(); return true
end
function M:ReceiptCount(slot,rev)
 local p=self:Local(); local count=0; if not p or not self:CanManage() then return count end
 local row=p.receipts[slot]; if type(row)=='table' and row.rev==rev then for n in pairs(row.names or {}) do if member(n) then count=count+1 end end end
 return count
end
-- Sync only the sending character's current records; no untrusted relaying.
function M:ShareOwn(target)
 local p=self:Public(); if not p then return false end
 local out={}; if self:CanPublish(OH.playerName) then
  for i=1,self.SLOTS do local r=(p.announcements[OH.playerName] or {})[i]; if announcement(r) then out[#out+1]=r end end
 end
 local b=p.absences[OH.playerName]; if not absence(b) then b=nil end
 if #out==0 and not b then return true end
 return self:Send('MG_S',{a=out,b=b},'WHISPER',target)
end
function M:Request()
 if not self:Ready() then return false end
 local now=U.Now(); if self.lastRequest and now-self.lastRequest<120 then return false end
 if not self:Send('MG_Q',{}) then return false end
 self.lastRequest=now; return true
end
function M:Receive(data,sender,channel)
 if not self:Ready() or not member(sender) or sender==OH.playerName or type(data)~='table' or data.g~=OH.guildKey then return false end
 local changed=false
 if data.t=='MG_A' and channel=='GUILD' then changed=self:MergeAnnouncement(sender,data.r)
 elseif data.t=='MG_B' and channel=='GUILD' then changed=self:MergeAbsence(sender,data.r)
 elseif data.t=='MG_Q' and channel=='GUILD' then
  self.replies=self.replies or {}; local now=U.Now(); local prev=self.replies[sender]
  if prev and now-prev<120 then return false end
  if OH.Comm:Pending(self.PREFIX)>20 then return false end
  self.replies[sender]=now; return self:ShareOwn(sender)
 elseif data.t=='MG_S' and channel=='WHISPER' then
  if type(data.a)~='table' then return false end
  local count=0; for k in pairs(data.a) do count=count+1; if count>self.SLOTS or not integer(k,1,self.SLOTS) then return false end end
  for _,r in pairs(data.a) do if self:MergeAnnouncement(sender,r) then changed=true end end
  if data.b and self:MergeAbsence(sender,data.b) then changed=true end
 elseif data.t=='MG_R' and channel=='WHISPER' and self:CanManage() then
  local r=getNotice(self,OH.playerName,data.slot)
  if not r or r.rev~=data.rev then return false end
  local p=self:Local(); if not p then return false end
  local row=p.receipts[data.slot]; if not row or row.rev~=r.rev then row={rev=r.rev,names={}}; p.receipts[data.slot]=row end
  if row.names[sender] then return false end; row.names[sender]=true; changed=true
 end
 if changed then notify() end; return changed
end
-- Private manual applicant and member records. Never invite, promote or remove automatically.
function M:SaveApplicant(name,role,status,note)
 if not self:CanManage() then return false end
 local p=self:Local(); if not p then return false end
 name,role,note=clean(name,120),clean(role,60),clean(note,400)
 if name=='' or not enum(status,self.STATUSES) then return false end
 local key=U.Lower(name); local old=p.applicants[key]
 if not old and U.Count(p.applicants)>=200 then return false end
 p.applicants[key]={name=name,role=role,status=status,note=note,created=old and old.created or U.Now(),updated=U.Now()}; notify(); return true
end
function M:DeleteApplicant(key)
 local p=self:Local(); if not self:CanManage() or not p or type(key)~='string' or not p.applicants[key] then return false end
 p.applicants[key]=nil; notify(); return true
end
function M:Applicants()
 local p=self:Local(); local out={}; if not self:CanManage() or not p then return out end
 for key,r in pairs(p.applicants) do if type(r)=='table' then out[#out+1]={key=key,r=r} end end
 table.sort(out,function(a,b) return a.r.name<b.r.name end); return out
end
function M:SaveMember(name,trial,days,note)
 if not self:CanManage() or not member(name) or not enum(trial,self.TRIALS) or not integer(days,0,90) then return false end
 local p=self:Local(); if not p then return false end
 local old=p.records[name]; local history=old and old.history or {}; local now=U.Now()
 history[#history+1]={at=now,trial=trial}; while #history>20 do table.remove(history,1) end
 p.records[name]={trial=trial,due=trial=='TRIAL' and now+days*self.DAY or 0,note=clean(note,400),updated=now,history=history}; notify(); return true
end
function M:DeleteMember(name)
 local p=self:Local(); if not self:CanManage() or not p or not p.records[name] then return false end
 p.records[name]=nil; notify(); return true
end
function M:MemberRecord(name)
 local p=self:Local(); if not self:CanManage() or not p or not member(name) then return nil end; return p.records[name]
end
function M:MemberHistory(name)
 local out={}; if not self:CanManage() or not member(name) then return out end
 for _,e in ipairs(OH.guild.events or {}) do if e.n==name and (e.ty=='join' or e.ty=='rank' or e.ty=='level' or e.ty=='leave') then out[#out+1]=e end end
 table.sort(out,function(a,b) return a.t>b.t end); return out
end
function M:SetTargets(t,h,d)
 local p=self:Local(); if not self:CanManage() or not p or not integer(t,0,1000) or not integer(h,0,1000) or not integer(d,0,1000) then return false end
 p.targets={T=t,H=h,D=d}; notify(); return true
end
function M:Demand()
 if not self:CanManage() then return nil end
 local p=self:Local(); if not p then return nil end
 local stats=OH.Statistics:Collect('mains').roles; local have={T=stats.T or 0,H=stats.H or 0,D=(stats.D or 0)+(stats.M or 0)+(stats.R or 0)}; local out={}
 for _,k in ipairs({'T','H','D'}) do local target=p.targets[k] or 0; out[k]={have=have[k],target=target,missing=math.max(0,target-have[k])} end
 out.unknown=stats['?'] or 0; return out
end
function M:Summary()
 local out={announcements=0,unread=0,absences=#self:Absences(),applicants=0,trials=0,due=0}
 for _,e in ipairs(self:Announcements()) do out.announcements=out.announcements+1; if not self:IsRead(e.owner,e.slot,e.r.rev) and e.owner~=OH.playerName then out.unread=out.unread+1 end end
 if self:CanManage() then
  for _,e in ipairs(self:Applicants()) do if e.r.status=='NEW' or e.r.status=='REVIEW' then out.applicants=out.applicants+1 end end
  local p=self:Local(); if p then for name,r in pairs(p.records) do if member(name) and r.trial=='TRIAL' then out.trials=out.trials+1; if r.due<=U.Now() then out.due=out.due+1 end end end end
 end
 return out
end
function M:Purge()
 local p=self:Public(); if not p then return end
 for owner,list in pairs(p.announcements) do
  if not member(owner) or type(list)~='table' then p.announcements[owner]=nil else
   for slot,r in pairs(list) do if not announcement(r) then list[slot]=nil end end
   if not next(list) then p.announcements[owner]=nil end
  end
 end
 for owner,r in pairs(p.absences) do if not member(owner) or not absence(r) then p.absences[owner]=nil end end
 local l=self:Local(); if not l then return end
 for owner,slots in pairs(l.seen) do for slot in pairs(slots) do if not getNotice(self,owner,slot) then slots[slot]=nil end end; if not next(slots) then l.seen[owner]=nil end end
 for slot,row in pairs(l.receipts) do local r=getNotice(self,OH.playerName,slot); if not r or row.rev~=r.rev then l.receipts[slot]=nil else for n in pairs(row.names) do if not member(n) then row.names[n]=nil end end end end
 if self:CanManage() then
  for k,r in pairs(l.applicants) do if r.updated<U.Now()-90*self.DAY then l.applicants[k]=nil end end
  for n,r in pairs(l.records) do if not member(n) and r.updated<U.Now()-90*self.DAY then l.records[n]=nil end end
 end
end
function M:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 OH:Listen('ROSTER_UPDATED',function() if self:Ready() then self:Purge(); if not self.primed then self.primed=true; self:Request() end end end)
 OH.Every(120,function() if self:Ready() then self:Purge(); notify() end end)
end
function M:OnGuildReady() self.primed=nil; self.lastRequest=nil; self.replies={} end
function M:OnGuildLeft() self.primed=nil; self.lastRequest=nil; self.replies={}; notify() end
