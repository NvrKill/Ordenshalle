-- Guild economy: author-owned public records; local manual ledger, never sent.
local _,OH=...
local E=OH:NewModule('Economy')
local U=OH.Util
E.PREFIX='OHEcon3'; E.TTL=90*86400; E.SLOTS=5; E.MAX_COPPER=10000000000
E.KINDS={'project','demand','order'}
E.STATES={'OPEN','ASSIGNED','COMPLETED','CANCELLED'}
E.LEDGER_TYPES={'OPENING','DONATION','INCOME','EXPENSE'}
local function int(v,a,b) return type(v)=='number' and v==v and v>=a and v<=b and v%1==0 end
local function text(v,n) return type(v)=='string' and #v<=n and U.Clip(v,n)==v end
local function clean(v,n) return U.Trim(U.Clip(v,n) or '') end
local function has(list,v) for _,s in ipairs(list) do if s==v then return true end end return false end
local function tbl(t,k) if type(t[k])~='table' then t[k]={} end return t[k] end
local function member(n) return OH.guild and OH.Roster:IsLoaded() and type(n)=='string' and OH.Roster:Get(n)~=nil end
local function fire() OH:Fire('ECONOMY_UPDATED') end
function E:Ready() return OH.guildKey~=nil and not not member(OH.playerName) end
function E:CanManage() return self:Ready() and OH.Permissions:MeScoped('treasury') end
function E:CanOwn(kind,n) return has(self.KINDS,kind) and member(n) and (kind=='order' or OH.Permissions:Scoped(n,'treasury')) end
function E:Public() if not self:Ready() then return nil end; return tbl(OH.guild,'economy') end
-- Kept per character AND guild. Not included in messages or existing Sync bundles.
function E:LedgerStore()
 if not self:CanManage() or type(OH.charDB)~='table' then return nil end
 local p=tbl(tbl(OH.charDB,'economy'),OH.guildKey); tbl(p,'ledger'); return p
end
function E.ParseGold(v)
 if type(v)~='string' then return nil end
 v=U.Trim(v):gsub(',','.'); local whole,frac=v:match('^(%d+)%.(%d+)$')
 if not whole then whole=v:match('^(%d+)$'); frac='' end
 if not whole or #whole>7 or #frac>4 then return nil end
 local n=tonumber(whole)*10000+tonumber(frac..string.rep('0',4-#frac)); if int(n,0,E.MAX_COPPER) then return n end
end
function E.Gold(v)
 v=math.floor(v or 0); local sign=v<0 and '-' or ''; v=math.abs(v)
 return sign..string.format('%d.%04d',math.floor(v/10000),v%10000)..' g'
end
function E.GoldInput(v) return (E.Gold(v):gsub(' g$','')) end
function E.ItemID(v)
 if type(v)=='string' then v=U.Trim(v) end
 local n=tonumber(v) or (type(v)=='string' and tonumber(v:match('item:(%d+)')))
 if n~=nil then if int(n,1,10000000) then return n end; return nil end
 -- Resolve names only if the client can actually identify the item.
 local lookup=(C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
 if type(v)=='string' and v~='' and type(lookup)=='function' then
  local ok,id=pcall(lookup,v); if ok and int(id,1,10000000) then return id end
 end
end
function E:ItemName(id)
 local n=C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
 if not n and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
 return n or ('#'..tostring(id))
end
function E:MemberName(v)
 v=U.Trim(v); if v=='' then return '' end
 if member(v) then return v end
 local match
 for _,m in ipairs(OH.Roster:All()) do if U.Lower(U.ShortName(m.name))==U.Lower(v) then if match then return nil end; match=m.name end end
 return match
end
local function valid(kind,r)
 local now=U.Now(); if type(r)~='table' or not int(r.slot,1,E.SLOTS) or not int(r.rev,math.max(1,(now-E.TTL)*1000),(now+60)*1000+999) or type(r.deleted)~='boolean' then return nil end
 local out={slot=r.slot,rev=r.rev,deleted=r.deleted}
 if r.deleted then return out end
 if not text(r.note,160) then return nil end; out.note=r.note
 if kind=='project' then
  if not text(r.title,80) or r.title=='' or not int(r.goal,1,E.MAX_COPPER) or not int(r.funded,0,E.MAX_COPPER) then return nil end
  out.title=r.title; out.goal=r.goal; out.funded=r.funded
 elseif kind=='demand' or kind=='order' then
  if not int(r.item,1,10000000) or not int(r.qty,1,1000000) then return nil end
  out.item=r.item; out.qty=r.qty
  if kind=='order' then
   if not has(E.STATES,r.status) or not text(r.crafter,120) then return nil end
   if r.status=='ASSIGNED' and r.crafter=='' then return nil end
   out.status=r.status; out.crafter=r.crafter
  end
 else return nil end
 return out
end
local function nextrev(old) local n=U.Now()*1000; if old and type(old.rev)=='number' and old.rev>=n then n=old.rev+1 end; return n end
function E:Merge(kind,owner,r)
 local p=self:Public(); if not p or not self:CanOwn(kind,owner) then return false end
 r=valid(kind,r); if not r then return false end
 local list=tbl(tbl(p,kind),owner); local old=list[r.slot]
 if old and type(old.rev)=='number' and old.rev>=r.rev then return false end
 list[r.slot]=r; return true
end
-- Persistent outbox contains only revision references, not duplicate records.
-- The records themselves already live in the per-guild public economy store.
function E:PendingStore(create)
 local p=self:Public(); if not p then return nil end
 if create then return tbl(tbl(p,'pending'),OH.playerName) end
 return type(p.pending)=='table' and p.pending[OH.playerName] or nil
end
function E:PendingCount()
 local p=self:Public(); local pending=self:PendingStore(); local n=0
 if p and type(pending)=='table' then for _,k in ipairs(self.KINDS) do
  local own=(p[k] or {})[OH.playerName] or {}
  for slot,rev in pairs(pending[k] or {}) do
   local row=valid(k,own[slot]); if row and row.rev==rev then n=n+1 end
  end
 end end
 return n
end
function E:Send(t,data,channel,target,onDone,guard)
 if not self:Ready() then return false end
 local guild=OH.guildKey; data.t=t; data.g=guild
 local delivered
 local function allowed() return OH.guildKey==guild and self:Ready() and (not guard or guard()) end
 local function complete(ok,reason)
  delivered=ok
  local failed=not ok and allowed()
  if failed then
   self.lastSendFailure=(self.lastSendFailure or 0)+1
   self.lastSendReason=reason or 'QUEUE_REJECTED'
   if t=='EC_Q' then self.lastRequest=nil end
  end
  if onDone then onDone(ok,reason) end
  if failed then fire() end
 end
 local accepted,reason=OH.Comm:Send(self.PREFIX,data,channel or 'GUILD',target,false,complete,allowed)
 if not accepted and delivered==nil then complete(false,reason) end
 return accepted and delivered~=false
end
function E:Publish(kind,r)
 local p=self:Public(); if not p or not self:CanOwn(kind,OH.playerName) then return false end
 local owner=OH.playerName; local pending=tbl(self:PendingStore(true),kind)
 local key=kind..':'..r.slot; self.inflight=self.inflight or {}; local inflight=self.inflight
 if inflight[key] and inflight[key].rev==r.rev then return true end
 pending[r.slot]=r.rev
 local token={rev=r.rev}; inflight[key]=token
 local function current()
  local own=(p[kind] or {})[owner]; local row=own and own[r.slot]
  return self:Public()==p and OH.playerName==owner and self:CanOwn(kind,owner)
    and row and row.rev==r.rev and valid(kind,row)~=nil and self.inflight==inflight and inflight[key]==token
 end
 return self:Send('EC_UP',{k=kind,r=r},nil,nil,function(ok)
  if inflight[key]~=token then return end
  local stillCurrent=current()
  inflight[key]=nil
  if ok and stillCurrent and pending[r.slot]==r.rev then pending[r.slot]=nil; fire() end
 end,current)
end
function E:RetryPending()
 local p=self:Public(); local pending=self:PendingStore(); local attempted,queued=0,0
 if not p or type(pending)~='table' then return attempted,queued end
 for _,k in ipairs(self.KINDS) do
  local own=(p[k] or {})[OH.playerName] or {}
  local slots=pending[k] or {}
  for slot,rev in pairs(slots) do
   local row=valid(k,own[slot]); local flight=self.inflight and self.inflight[k..':'..slot]
   if not row or row.rev~=rev then slots[slot]=nil
   elseif self:CanOwn(k,OH.playerName) and not (flight and flight.rev==rev) then
    attempted=attempted+1; if self:Publish(k,row) then queued=queued+1 end
   end
  end
 end
 return attempted,queued
end
-- An explicit user request also republishes own valid records (including
-- tombstones) at a bounded cadence: native acceptance is not a peer ACK.
function E:MarkOwnForRepublish()
 local p=self:Public(); if not p then return end
 local now=U.Now(); if self.lastRepublish and now-self.lastRepublish<30 then return end
 self.lastRepublish=now
 for _,k in ipairs(self.KINDS) do if self:CanOwn(k,OH.playerName) then
  local own=(p[k] or {})[OH.playerName] or {}; local pending=tbl(self:PendingStore(true),k)
  for i=1,self.SLOTS do local row=valid(k,own[i]); if row then pending[i]=row.rev end end
 end end
end
function E:Save(kind,data,slot)
 if not self:Ready() then return false,'EC_ERR_READY' end
 if not self:CanOwn(kind,OH.playerName) then return false,'EC_ERR_RIGHTS' end
 if type(data)~='table' then return false,'EC_ERROR' end
 local own=tbl(tbl(self:Public(),kind),OH.playerName)
 if slot==nil then for i=1,self.SLOTS do local r=own[i]; if not r or r.deleted or not valid(kind,r) then slot=i; break end end end
 if not int(slot,1,self.SLOTS) then return false,'EC_ERR_SLOTS' end
 local r={slot=slot,rev=nextrev(own[slot]),deleted=false,note=clean(data.note,160)}
 if kind=='project' then r.title=clean(data.title,80); r.goal=data.goal; r.funded=data.funded
 else
  r.item=data.item; r.qty=data.qty
  if not int(r.item,1,10000000) then return false,'EC_ERR_ITEM' end
  if not int(r.qty,1,1000000) then return false,'EC_ERR_QTY' end
  if kind=='order' then
   r.status=data.status; r.crafter=self:MemberName(data.crafter or '')
   if not has(self.STATES,r.status) then return false,'EC_ERR_STATUS' end
   if r.crafter==nil or (r.status=='ASSIGNED' and r.crafter=='') then return false,'EC_ERR_CRAFTER' end
  end
 end
 r=valid(kind,r); if not r then return false,'EC_ERROR' end
 if not self:Merge(kind,OH.playerName,r) then return false end
 local queued=self:Publish(kind,r); fire(); return true,queued and 'EC_PUBLIC_QUEUED' or 'EC_PUBLIC_PENDING'
end
function E:Delete(kind,slot)
 if not self:Ready() or not self:CanOwn(kind,OH.playerName) or not int(slot,1,self.SLOTS) then return false end
 local own=tbl(tbl(self:Public(),kind),OH.playerName); local old=own[slot]; if not old or old.deleted or not valid(kind,old) then return false end
 local r={slot=slot,rev=nextrev(old),deleted=true}
 if not self:Merge(kind,OH.playerName,r) then return false end
 local queued=self:Publish(kind,r); fire(); return true,queued and 'EC_PUBLIC_QUEUED' or 'EC_PUBLIC_PENDING'
end
function E:List(kind)
 local out={}; local p=self:Public(); if not p or not has(self.KINDS,kind) then return out end
 for owner,list in pairs(p[kind] or {}) do if self:CanOwn(kind,owner) and type(list)=='table' then
  for slot,r in pairs(list) do if int(slot,1,self.SLOTS) and valid(kind,r) and not r.deleted then out[#out+1]={owner=owner,slot=slot,r=r,key=owner..':'..slot} end end
 end end
 table.sort(out,function(a,b) if a.r.rev==b.r.rev then return a.key<b.key end; return a.r.rev>b.r.rev end); return out
end
function E:Request(manual)
 if not self:Ready() then return false,'EC_ERR_READY' end
 if manual then self:MarkOwnForRepublish() end
 local attempted,queued=self:RetryPending()
 local now=U.Now()
 if self.lastRequest and now-self.lastRequest<120 then
  if attempted>0 then return queued==attempted,queued==attempted and 'EC_RETRY_QUEUED' or 'EC_RETRY_FAILED' end
  return false,'EC_SYNC_RECENT'
 end
 if not self:Send('EC_Q',{}) then return false,'EC_ERR_SEND' end
 self.lastRequest=now
 if queued<attempted then return false,'EC_RETRY_FAILED' end
 return true,'EC_SYNC_REQUESTED'
end
function E:ShareOwn(target)
 local p=self:Public(); if not p then return false end
 local list={}; for _,k in ipairs(self.KINDS) do if self:CanOwn(k,OH.playerName) then
  local own=(p[k] or {})[OH.playerName] or {}; for i=1,self.SLOTS do local r=valid(k,own[i]); if r then list[#list+1]={k=k,r=r} end end
 end end
 if #list==0 then return true end; return self:Send('EC_S',{rows=list},'WHISPER',target)
end
function E:Receive(d,sender,channel)
 if not self:Ready() or not member(sender) or sender==OH.playerName or type(d)~='table' or d.g~=OH.guildKey then return false end
 local changed=false
 if d.t=='EC_UP' and channel=='GUILD' then
  local p=self:Public(); local old=type(d.r)=='table' and int(d.r.slot,1,self.SLOTS) and (p.order or {})[sender] and (p.order or {})[sender][d.r.slot]
  changed=self:Merge(d.k,sender,d.r)
  -- Only live assignment changes, not snapshot replays; optional and rate limited.
  if changed and d.k=='order' and not d.r.deleted and d.r.status=='ASSIGNED' and d.r.crafter==OH.playerName and (not old or old.deleted or old.status~='ASSIGNED' or old.crafter~=OH.playerName) then
   local now=U.Now(); if OH.Immersion and OH.Herald and OH.Immersion:Settings().economyToasts and (not self.lastToast or now-self.lastToast>=15) then
    self.lastToast=now; local guild=OH.guildKey; OH.Herald:Show(OH.T('EC_ASSIGNED_TO_YOU'),self:ItemName(d.r.item)..' × '..d.r.qty,nil,nil,function() if OH.guildKey==guild then OH.UI:Toggle('economy') end end)
   end
  end
 elseif d.t=='EC_Q' and channel=='GUILD' then
  self.replies=self.replies or {}; local now=U.Now(); local old=self.replies[sender]; if old and now-old<120 or OH.Comm:Pending(self.PREFIX)>20 then return false end
  self.replies[sender]=now; return self:ShareOwn(sender)
 elseif d.t=='EC_S' and channel=='WHISPER' and type(d.rows)=='table' then
  local n=0; for i,row in pairs(d.rows) do n=n+1; if n>15 or not int(i,1,15) or type(row)~='table' then return false end end
  for _,row in pairs(d.rows) do if self:Merge(row.k,sender,row.r) then changed=true end end
 end
 if changed then fire() end; return changed
end
-- Local manual ledger: immutable entries, corrections via one reversal per entry.
function E:AddEntry(kind,amount,person,project,note)
 local p=self:LedgerStore(); if not p or #p.ledger>=1000 or not has(self.LEDGER_TYPES,kind) or not int(amount,1,self.MAX_COPPER) then return false end
 if kind=='OPENING' and #p.ledger>0 then return false end
 person=clean(person,120); person=self:MemberName(person) or person; project=clean(project,120); note=clean(note,160)
 if kind=='DONATION' and person=='' then return false end
 p.ledger[#p.ledger+1]={id=#p.ledger+1,kind=kind,amount=amount,person=person,project=project,note=note,at=U.Now()}; fire(); return true
end
function E:Reverse(id)
 local p=self:LedgerStore(); if not p or not int(id,1,#p.ledger) or #p.ledger>=1000 then return false end
 local r=p.ledger[id]; if r.kind=='REVERSAL' then return false end
 for _,e in ipairs(p.ledger) do if e.reverses==id then return false end end
 p.ledger[#p.ledger+1]={id=#p.ledger+1,kind='REVERSAL',amount=r.amount,reverses=id,at=U.Now(),person=r.person,project=r.project,note=''}; fire(); return true
end
local function signed(r) return r.kind=='EXPENSE' and -r.amount or r.amount end
function E:Ledger()
 local p=self:LedgerStore(); local out={}; if not p then return out end
 for i=#p.ledger,1,-1 do out[#out+1]=p.ledger[i] end; return out
end
function E:Totals()
 local p=self:LedgerStore(); if not p then return nil end
 local out={balance=0,donations=0,income=0,expenses=0,opening=0,people={},projects={}}
 for _,r in ipairs(p.ledger) do
  local orig=r.kind=='REVERSAL' and p.ledger[r.reverses] or r; local m=r.kind=='REVERSAL' and -1 or 1
  if orig then
   out.balance=out.balance+m*signed(orig)
   local field=({OPENING='opening',DONATION='donations',INCOME='income',EXPENSE='expenses'})[orig.kind]; if field then out[field]=out[field]+m*orig.amount end
   if orig.kind=='DONATION' then out.people[orig.person]=(out.people[orig.person] or 0)+m*orig.amount end
   if orig.project~='' and orig.kind~='OPENING' then out.projects[orig.project]=(out.projects[orig.project] or 0)+m*signed(orig) end
  end
 end; return out
end
-- Reuse existing wishes and accessible bank snapshot, never publish bank data here.
function E:SetWish(id,qty)
 if not self:Ready() or not int(id,1,10000000) or not int(qty,0,1000000) then return false end
 local wishes=OH.Bank:MyWishes(); if qty>0 and not wishes[id] and U.Count(wishes)>=50 then return false end
 OH.Bank:SetWish(id,qty); fire(); return true
end
function E:Stock(id)
 local b=OH.Bank:Snapshot(); if not b or not next(b.tabs or {}) then return nil end
 return OH.Bank:Count(id)
end
function E:Wishes()
 local out,by,ownSeen={},{},{}; if not self:Ready() then return out end
 for _,w in ipairs(OH.Bank:AllWishes()) do if int(w.itemID,1,10000000) and int(w.count,1,1000000) then
  local r=by[w.itemID]; if not r then r={item=w.itemID,qty=0,people=0}; by[w.itemID]=r; out[#out+1]=r end; r.qty=r.qty+w.count; r.people=r.people+1; if w.name==OH.playerName then ownSeen[w.itemID]=true end
 end end
 for id,qty in pairs(OH.Bank:MyWishes()) do if int(id,1,10000000) and int(qty,1,1000000) and not ownSeen[id] then local r=by[id]; if not r then r={item=id,qty=0,people=0}; by[id]=r; out[#out+1]=r end; r.qty=r.qty+qty; r.people=r.people+1 end end
 table.sort(out,function(a,b) if a.qty==b.qty then return a.item<b.item end; return a.qty>b.qty end); return out
end
function E:Crafters(id)
 local out,seen={},{}; if not self:Ready() then return out end
 for _,r in ipairs(OH.Professions:CraftersOf(id)) do if member(r.name) and not seen[r.name] then seen[r.name]=true; out[#out+1]=r.name end end
 table.sort(out); return out
end
function E:ItemDemand(id)
 local demand,orders=0,0; if not self:Ready() then return demand,orders end
 for _,e in ipairs(self:List('demand')) do if e.r.item==id then demand=demand+e.r.qty end end
 for _,e in ipairs(self:List('order')) do if e.r.item==id and (e.r.status=='OPEN' or e.r.status=='ASSIGNED') then orders=orders+e.r.qty end end
 return demand,orders
end
function E:Summary() return {projects=#self:List('project'),demands=#self:List('demand'),orders=#self:List('order'),wishes=#self:Wishes()} end
function E:Purge()
 local p=self:Public(); if not p then return end
 for _,kind in ipairs(self.KINDS) do for n,list in pairs(p[kind] or {}) do if not member(n) or type(list)~='table' then p[kind][n]=nil else
  for slot,r in pairs(list) do if not valid(kind,r) then list[slot]=nil end end; if not next(list) then p[kind][n]=nil end
 end end end
 if type(p.pending)=='table' then for owner,kinds in pairs(p.pending) do
  if not member(owner) or type(kinds)~='table' then p.pending[owner]=nil else
   for _,k in ipairs(self.KINDS) do local slots=kinds[k]; if type(slots)=='table' then
    local own=(p[k] or {})[owner] or {}; for slot,rev in pairs(slots) do local row=valid(k,own[slot]); if not row or row.rev~=rev then slots[slot]=nil end end
    if not next(slots) then kinds[k]=nil end
   end end
   if not next(kinds) then p.pending[owner]=nil end
  end
 end end
end
function E:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 OH:Listen('ROSTER_UPDATED',function() if self:Ready() then self:Purge(); if not self.primed then self.primed=self:Request() end end end)
 OH.Every(120,function() if self:Ready() then self:Purge(); fire() end end)
 OH.Every(300+math.random(0,90),function() if self:Ready() and OH.Comm:Pending(self.PREFIX)<20 then self:Request() end end)
end
function E:OnGuildReady() self.primed=nil; self.lastRequest=nil; self.lastToast=nil; self.lastSendFailure=nil; self.lastSendReason=nil; self.inflight={}; self.lastRepublish=nil; self.replies={} end
function E:OnGuildLeft() self:OnGuildReady(); if OH.Comm.DiscardKind then OH.Comm:DiscardKind('EC_UP','EC_Q','EC_S') end; fire() end
