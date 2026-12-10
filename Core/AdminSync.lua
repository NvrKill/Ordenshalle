-- Versioned, explicitly published officer snapshots. No peer can impersonate the GM.
-- This is NOT a confidential transport beyond the native OFFICER channel.
local _,OH=...
local A=OH:NewModule('AdminSync')
local U=OH.Util
A.PREFIX='OHAdmin3'; A.TTL=30*86400; A.PAGE=20
A.KINDS={'recruitment','treasury','raid'}
local limits={recruitment=1200,treasury=1000,raid=2000}
local function int(v,a,b) return type(v)=='number' and v>=a and v<=b and v%1==0 end
local function text(v,n) return type(v)=='string' and U.Clip(v,n)==v end
local function enum(v,values) for _,s in ipairs(values) do if v==s then return true end end return false end
local function tbl(t,k) if type(t[k])~='table' then t[k]={} end return t[k] end
local function now() return U.Now() end
local function revOK(v) return int(v,1,(now()+60)*1000+999) end
local function newer(r,old,owner) return not old or old.owner~=owner or r>old.rev end
local function hash(v)
 local s=OH.Serialize.Encode(v); local a,b=1,0
 for i=1,#s do a=(a+s:byte(i))%65521; b=(b+a)%65521 end
 return b*65536+a
end
local function clone(v) return OH.Serialize.Decode(OH.Serialize.Encode(v)) end
local function array(t,max)
 if type(t)~='table' then return nil end
 local n=0; for k in pairs(t) do if not int(k,1,max) then return nil end; n=n+1 end
 if n~=#t then return nil end
 for i=1,n do if t[i]==nil then return nil end end
 return n
end
local function member(n) return OH.Roster:IsLoaded() and type(n)=='string' and OH.Roster:Get(n)~=nil end
function A:Ready() return OH.guild~=nil and OH.guildKey~=nil and type(OH.charDB)=='table' and member(OH.playerName) end
function A:IsMaster(n) return self:Ready() and member(n) and OH.Guild:IsGuildMaster(n) end
function A:Master()
 if not self:IsMaster(OH.playerName) then return false end
 if IsGuildLeader then local ok,v=pcall(IsGuildLeader); return ok and v==true end
 return true
end
function A:Officer() return self:Ready() and OH.Permissions:ServerOfficer() end
function A:Store() if not self:Ready() then return nil end; return tbl(tbl(OH.charDB,'adminSync'),OH.guildKey) end
function A:Policy() local p=OH.guild and OH.guild.adminPolicy; if type(p)=='table' and type(p.rows)=='table' and self:IsMaster(p.owner) then return p end end
-- Legacy ranks still form the maximum set for administrative actions. A scoped false restricts 1.8+ clients only.
function A:ScopeAllowed(n,k)
 if not limits[k] or not member(n) then return false end
 if self:IsMaster(n) then return true end
 local p=self:Policy(); local m=OH.Roster:Get(n); local row=p and p.rows[tostring(m.rankOrder)]
 return not row or row[k]~=false
end
function A:CanView(k)
 if not limits[k] or not self:Officer() then return false end
 if self:Master() then return true end
 local p=self:Policy(); local m=OH.Roster:Get(OH.playerName); local row=p and p.rows[tostring(m.rankOrder)]
 return row~=nil and row[k]==true
end
local function audit(action,k,owner,detail)
 if OH.Maintenance then OH.Maintenance:Audit(action,k,owner,detail) end
end
local function fire() OH:Fire('ADMIN_SYNC_UPDATED') end
local function policyRows(rows)
 if type(rows)~='table' then return nil end
 local out={}; local n=0
 for rank,row in pairs(rows) do
  n=n+1; if n>20 or type(rank)~='string' or not int(tonumber(rank),2,20) or rank~=tostring(tonumber(rank)) or type(row)~='table' then return nil end
  local dest={}; for k,v in pairs(row) do if not limits[k] or type(v)~='boolean' then return nil end; dest[k]=v end
  out[rank]=dest
 end
 return out
end
function A:MergePolicy(owner,rev,rows)
 if not self:IsMaster(owner) or not revOK(rev) or not newer(rev,OH.guild.adminPolicy,owner) then return false end
 rows=policyRows(rows); if not rows then return false end
 OH.guild.adminPolicy={owner=owner,rev=rev,rows=rows}; self:Purge(); audit('Admin policy', 'permissions',owner,tostring(rev)); fire(); return true
end
function A:Send(d,ch)
 if not self:Ready() or (ch=='OFFICER' and not self:Officer()) then return false end
 d.g=OH.guildKey; local g=OH.guildKey; local masterOnly=d.t=='AS_P' or d.t=='AS_S'
 -- Guard is re-evaluated immediately before every queued chunk.
 return OH.Comm:Send(self.PREFIX,d,ch,nil,false,nil,function() return OH.guildKey==g and self:Ready() and (not masterOnly or self:Master()) and (ch~='OFFICER' or self:Officer()) end)
end
function A:SetScope(rank,k,value)
 if not self:Master() or not int(rank,2,math.min(20,OH.Guild:NumRanks())) or not limits[k] or (value~=nil and type(value)~='boolean') then return false end
 local p=self:Policy(); local rows=p and clone(p.rows) or {}; tbl(rows,tostring(rank))[k]=value
 local rev=math.max(now()*1000,p and p.rev+1 or 1)
 if not self:MergePolicy(OH.playerName,rev,rows) then return false end
 return self:Send({t='AS_P',rev=rev,rows=rows},'GUILD')
end
-- Strict, allowlisted data: no freeform private notes, histories, titles or descriptions.
local function row(k,r)
 if type(r)~='table' then return nil end
 if k=='recruitment' then
  if not text(r.person,160) or r.person=='' then return nil end
  if r.kind=='APPLICANT' and enum(r.status,{'NEW','REVIEW','ACCEPTED','DECLINED'}) then return {kind=r.kind,person=r.person,status=r.status} end
  if r.kind=='TRIAL' and enum(r.status,{'NONE','TRIAL','PASSED','FAILED'}) and int(r.due,0,now()+91*86400) then return {kind=r.kind,person=r.person,status=r.status,due=r.due} end
 elseif k=='treasury' then
  if not int(r.id,1,1000) or not int(r.amount,1,10000000000) or not int(r.at,1,now()+60) or not text(r.person,120) or not enum(r.kind,{'OPENING','DONATION','INCOME','EXPENSE','REVERSAL'}) then return nil end
  if r.kind=='DONATION' and r.person=='' then return nil end
  if r.kind=='REVERSAL' and not int(r.reverses,1,r.id-1) then return nil end
  return {id=r.id,kind=r.kind,amount=r.amount,at=r.at,person=r.person,reverses=r.kind=='REVERSAL' and r.reverses or nil}
 elseif k=='raid' then
  if not int(r.id,1,2000) or not text(r.person,160) or r.person=='' or not text(r.ref,250) or not int(r.at,1,now()+60) or not enum(r.kind,{'AWARD','SPEND','LOOT','ATTENDED','ABSENT'}) then return nil end
  if not int(r.points,0,1000000) or not int(r.item,0,10000000) then return nil end
  if (r.kind=='AWARD' or r.kind=='SPEND')~=(r.points>0) or (r.kind=='LOOT')~=(r.item>0) then return nil end
  if r.void~=nil and not int(r.void,r.at,now()+60) then return nil end
  return {id=r.id,kind=r.kind,person=r.person,points=r.points,item=r.item,ref=r.ref,at=r.at,void=r.void}
 end
end
local function validate(k,rows)
 local n=array(rows,limits[k] or 0); if not n then return nil end
 local out,seen={},{}
 for i=1,n do
  local r=row(k,rows[i]); if not r then return nil end
  if k=='recruitment' then local key=r.kind..'\31'..U.Lower(r.person); if seen[key] then return nil end; seen[key]=true
  else if r.id~=i then return nil end end
  if k=='treasury' then
   if r.kind=='OPENING' and i~=1 then return nil end
   if r.kind=='REVERSAL' then local orig=out[r.reverses]; if not orig or orig.kind=='REVERSAL' or seen[r.reverses] or orig.amount~=r.amount or orig.person~=r.person then return nil end; seen[r.reverses]=true end
  elseif k=='raid' and not r.void and (r.kind=='ATTENDED' or r.kind=='ABSENT') then
   if r.ref=='' then return nil end; local key=r.ref..'\31'..r.person; if seen[key] then return nil end; seen[key]=true
  end
  out[i]=r
 end
 return out
end
function A:Build(k)
 if not self:Master() or not limits[k] then return nil end
 local rows={}
 if k=='recruitment' then
  local p=OH.Management:Local(); if not p then return nil end
  for _,r in pairs(p.applicants) do if type(r)~='table' then return nil end; rows[#rows+1]={kind='APPLICANT',person=r.name,status=r.status} end
  for n,r in pairs(p.records) do if type(r)~='table' then return nil end; rows[#rows+1]={kind='TRIAL',person=n,status=r.trial,due=r.due} end
  for _,r in ipairs(rows) do if not row(k,r) then return nil end end
  table.sort(rows,function(a,b) if a.kind==b.kind then return a.person<b.person end; return a.kind<b.kind end)
 elseif k=='treasury' then local p=OH.Economy:LedgerStore(); if not p then return nil end; rows=p.ledger
 else local p=OH.RaidEvents:Journal(); if not p then return nil end; rows=p.rows or {} end
 return validate(k,rows)
end
function A:Get(k)
 if not self:CanView(k) then return nil end
 local s=self:Store(); local p=s and (s.snapshots or {})[k]
 if type(p)=='table' and self:IsMaster(p.owner) and revOK(p.rev) and math.floor(p.rev/1000)>=now()-self.TTL then
  local rows=validate(k,p.rows); if rows and hash(rows)==p.hash then return {owner=p.owner,rev=p.rev,hash=p.hash,rows=rows} end
 end
end
function A:Transmit(k,p)
 if not self:Master() or not self:Officer() or not self:IsMaster(p.owner) or not limits[k] or not revOK(p.rev) or math.floor(p.rev/1000)<now()-self.TTL or OH.Comm:Pending(self.PREFIX)>0 then return false end
 local rows=validate(k,p.rows); if not rows or hash(rows)~=p.hash then return false end
 local n=#rows; local pages=math.max(1,math.ceil(n/self.PAGE))
 for i=1,pages do
  local batch={}; for j=(i-1)*self.PAGE+1,math.min(i*self.PAGE,n) do batch[#batch+1]=rows[j] end
  if not self:Send({t='AS_S',k=k,rev=p.rev,h=p.hash,n=n,i=i,rows=batch},'OFFICER') then return false end
 end
 return true
end
function A:Publish(k,clear)
 if not self:Master() or not self:Officer() or not limits[k] or OH.Comm:Pending(self.PREFIX)>0 then return false end
 local s=self:Store(); local snapshots=tbl(s,'snapshots'); local marks=tbl(s,'marks'); local old=marks[k]
 local rows=clear and {} or self:Build(k); if not rows then return false end
 local rev=math.max(now()*1000,old and old.owner==OH.playerName and old.rev+1 or 1)
 local p={owner=OH.playerName,rev=rev,hash=hash(rows),rows=rows}; snapshots[k]=p; marks[k]={owner=p.owner,rev=rev,hash=p.hash}
 local ok=self:Transmit(k,p); audit(clear and 'Admin snapshot cleared' or 'Admin snapshot queued',k,OH.playerName,tostring(#rows)); fire(); return ok
end
function A:Request(k)
 if not self:CanView(k) or self:Master() then return false end
 self.requests=self.requests or {}; local prev=self.requests[k]; if prev and now()-prev<60 then return false end
 if not self:Send({t='AS_Q',k=k},'OFFICER') then return false end; self.requests[k]=now(); return true
end
function A:RequestPolicy()
 if not self:Ready() or self:Master() then return false end
 if self.policyRequest and now()-self.policyRequest<120 then return false end
 if not self:Send({t='AS_PQ'},'GUILD') then return false end; self.policyRequest=now(); return true
end
function A:MergePage(d,sender)
 local k=d.k; if not limits[k] or not self:CanView(k) or not self:IsMaster(sender) or not revOK(d.rev) or math.floor(d.rev/1000)<now()-self.TTL or not int(d.n,0,limits[k]) or not int(d.h,0,4294967295) then return false end
 local pages=math.max(1,math.ceil(d.n/self.PAGE)); if not int(d.i,1,pages) then return false end
 local expected=math.max(0,math.min(self.PAGE,d.n-(d.i-1)*self.PAGE)); if array(d.rows,self.PAGE)~=expected then return false end
 local rows={}; for i,r in ipairs(d.rows) do rows[i]=row(k,r); if not rows[i] then return false end end
 local s=self:Store(); local snapshots=tbl(s,'snapshots'); local marks=tbl(s,'marks'); local old=marks[k]
 if not newer(d.rev,old,sender) and (not old or old.rev~=d.rev or (old.hash and old.hash~=d.h) or snapshots[k]~=nil) then return false end
 self.staging=self.staging or {}; local st=self.staging[k]
 if st and (st.guild~=OH.guildKey or st.owner~=sender or now()-st.at>1800 or st.rev<d.rev) then st=nil; self.staging[k]=nil end
 if not st then st={guild=OH.guildKey,owner=sender,rev=d.rev,h=d.h,n=d.n,at=now(),parts={},count=0}; self.staging[k]=st end
 if st.rev~=d.rev or st.h~=d.h or st.n~=d.n then return false end
 if st.parts[d.i] then return false end
 st.parts[d.i]=rows; st.count=st.count+1; st.at=now()
 if st.count<pages then fire(); return true end
 local all={}; for i=1,pages do for _,r in ipairs(st.parts[i]) do all[#all+1]=r end end
 self.staging[k]=nil; all=validate(k,all); if not all or #all~=d.n or hash(all)~=d.h then return false end
 snapshots[k]={owner=sender,rev=d.rev,hash=d.h,rows=all}; marks[k]={owner=sender,rev=d.rev,hash=d.h}; audit('Admin snapshot received',k,sender,tostring(#all)); fire(); return true
end
function A:Receive(d,sender,ch)
 if not self:Ready() or not member(sender) or sender==OH.playerName or type(d)~='table' or d.g~=OH.guildKey then return false end
 if d.t=='AS_P' and ch=='GUILD' then return self:MergePolicy(sender,d.rev,d.rows) end
 if d.t=='AS_PQ' and ch=='GUILD' and self:Master() then
  local p=self:Policy(); if not p or (self.lastPolicyReply and now()-self.lastPolicyReply<30) then return false end
  self.lastPolicyReply=now(); return self:Send({t='AS_P',rev=p.rev,rows=p.rows},'GUILD')
 end
 if ch~='OFFICER' or not self:Officer() then return false end
 if d.t=='AS_S' then return self:MergePage(d,sender) end
 if d.t=='AS_Q' and self:Master() and limits[d.k] then
  local p=self:Policy(); local m=OH.Roster:Get(sender); local r=p and p.rows[tostring(m.rankOrder)]
  if not r or r[d.k]~=true then return false end
  self.replies=self.replies or {}; if self.replies[d.k] and now()-self.replies[d.k]<60 then return false end
  local s=self:Store(); local snap=(s.snapshots or {})[d.k]; if not snap then return false end
  if self:Transmit(d.k,snap) then self.replies[d.k]=now(); return true end
 end
 return false
end
function A:Purge()
 if not self:Ready() then self.staging={}; return end
 local s=self:Store(); local snapshots=tbl(s,'snapshots')
 for k,p in pairs(snapshots) do if not self:CanView(k) or not self:IsMaster(p.owner) or not revOK(p.rev) or math.floor(p.rev/1000)<now()-self.TTL then snapshots[k]=nil end end
 for k,p in pairs(self.staging or {}) do if not self:CanView(k) or not self:IsMaster(p.owner) or p.guild~=OH.guildKey or now()-p.at>1800 then self.staging[k]=nil end end
end
function A:ClearLocal(k)
 if self:Master() or not limits[k] or not self:Ready() then return false end
 local s=self:Store(); tbl(s,'snapshots')[k]=nil; if self.staging then self.staging[k]=nil end; fire(); return true
end
function A:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 OH:Listen('ROSTER_UPDATED',function() if self:Ready() then self:Purge(); self:RequestPolicy(); fire() end end)
 OH:Listen('CONFIG_UPDATED',function() self:Purge(); fire() end)
 OH.Every(120,function() if self:Ready() then self:Purge(); self:RequestPolicy(); fire() end end)
end
function A:OnGuildReady() self.staging={}; self.requests={}; self.replies={}; self.policyRequest=nil; self.lastPolicyReply=nil end
function A:OnGuildLeft(oldKey)
 local s=oldKey and OH.charDB and OH.charDB.adminSync and OH.charDB.adminSync[oldKey]
 if s then s.snapshots={} end
 self:OnGuildReady(); fire()
end
