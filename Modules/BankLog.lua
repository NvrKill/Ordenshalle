-- Best-effort 28-day archive: explicitly public item tabs are shared;
-- private item logs stay on the observing character and require native access.
-- Native ages are hour-granular, not transaction IDs. Merge overlapping time
-- intervals one-to-one within a transaction signature, preserving multiplicity.
local _,OH=...
local L=OH:NewModule('BankLog'); local U=OH.Util
L.PREFIX='OHBankLog3'; L.TTL=28*86400; L.MAX_GROUPS=400; L.MAX_ROWS=2000; L.MAX_PER_GROUP=100; L.BATCH=8
local function int(v,a,b) return type(v)=='number' and v>=a and v<=b and v%1==0 end
local function policy()
 local c=OH.guild and OH.guild.config
 return c and OH.Roster:IsLoaded() and OH.Guild:IsGuildMaster(c.by) and c.v or nil
end
local function public(tab) return int(tab,1,8) and OH.Permissions:PublicTab(tab) end
local function signature(r) return table.concat({r.tab,r.kind,r.name,r.item,r.count,r.from,r.to},'\31') end
local function valid(r,now,allowed)
 allowed=allowed or public
 if type(r)~='table' or not allowed(r.tab) or type(r.name)~='string' or #r.name<1 or #r.name>120 or r.name:find('[%c|]') then return nil end
 if r.tab==0 then
  if not ({deposit=true,withdraw=true,repair=true})[r.kind] or r.item~=0 or not int(r.count,1,1000000000000) or r.from~=0 or r.to~=0 then return nil end
 else
  if not ({deposit=true,withdraw=true,move=true})[r.kind] or not int(r.item,1,100000000) or not int(r.count,1,1000000) then return nil end
  if r.kind=='move' then if not allowed(r.from) or not allowed(r.to) or r.from==r.to or r.tab~=r.from then return nil end
  elseif r.from~=0 or r.to~=0 then return nil end
 end
 if type(r.times)~='table' or #r.times<1 or #r.times>L.MAX_PER_GROUP then return nil end
 local times={}; local n=0
 for k,v in pairs(r.times) do
  n=n+1; if not int(k,1,#r.times) or type(v)~='table' or not int(v.lo,1,now+60) or not int(v.hi,v.lo,now+60) or v.hi-v.lo>3600 then return nil end
  if v.hi>now-L.TTL then times[#times+1]={lo=v.lo,hi=v.hi} end
 end
 if n~=#r.times or #times==0 then return nil end
 table.sort(times,function(a,b) if a.hi==b.hi then return a.lo<b.lo end return a.hi<b.hi end)
 return {tab=r.tab,kind=r.kind,name=r.name,item=r.item,count=r.count,from=r.from,to=r.to,times=times}
end
local function trim(store,now,allowed)
 local all={}; local groups={}
 for k,r in pairs(store) do
  if type(r)~='table' or type(r.times)~='table' or (allowed and (not allowed(r.tab) or (r.kind=='move' and (not allowed(r.from) or not allowed(r.to))))) then store[k]=nil
  else
   local times={}; for _,v in ipairs(r.times) do if type(v)=='table' and type(v.hi)=='number' and v.hi>now-L.TTL then times[#times+1]=v end end
   r.times=times; if #times==0 then store[k]=nil else groups[#groups+1]={k=k,hi=times[#times].hi}; for _,v in ipairs(times) do all[#all+1]={k=k,v=v} end end
  end
 end
 table.sort(groups,function(a,b) if a.hi==b.hi then return a.k<b.k end return a.hi>b.hi end)
 for i=L.MAX_GROUPS+1,#groups do store[groups[i].k]=nil end
 table.sort(all,function(a,b) if a.v.hi==b.v.hi then return a.k<b.k end return a.v.hi>b.v.hi end)
 local keep={}; local n=0
 for _,e in ipairs(all) do if store[e.k] and n<L.MAX_ROWS then keep[e.v]=true; n=n+1 end end
 for k,r in pairs(store) do local t={}; for _,v in ipairs(r.times) do if keep[v] then t[#t+1]=v end end; r.times=t; if #t==0 then store[k]=nil end end
end
function L:Store()
 if not policy() then return nil end
 if type(OH.guild.bankLog)~='table' then OH.guild.bankLog={} end
 return OH.guild.bankLog
end
local access,accessRank,accessGuild={},nil,nil
local function localAllowed(tab)
 return int(tab,0,8) and OH.Roster:IsLoaded() and accessGuild==OH.guildKey and accessRank~=nil and accessRank==OH.Guild:RankOrder(OH.playerName) and access[tab]==true
end
local function privateStore(create)
 if not OH.guildKey or not OH.charDB or not OH.Roster:IsLoaded() then return nil end
 local rank=OH.Guild:RankOrder(OH.playerName); if not rank then return nil end
 if type(OH.charDB.bankLogPrivate)~='table' then if not create then return nil end; OH.charDB.bankLogPrivate={} end
 local root=OH.charDB.bankLogPrivate; local rec=root[OH.guildKey]
 if rec and rec.rank~=rank then root[OH.guildKey]=nil; rec=nil end
 if not rec and create then rec={rank=rank,rows={}}; root[OH.guildKey]=rec end
 return rec and rec.rows
end
function L:AccessStamp()
 local parts={tostring(OH.guildKey),tostring(accessRank)}
 for i=0,8 do parts[#parts+1]=tostring(public(i)); parts[#parts+1]=tostring(localAllowed(i)) end
 return table.concat(parts,':')
end
function L:Prune()
 local s=self:Store(); if s then trim(s,U.Now(),public) end
 local p=privateStore(false); if p then trim(p,U.Now()) end
end
local function merge(s,raw,allowed)
 if not s then return false end
 local r=valid(raw,U.Now(),allowed); if not r then return false end
 local k=signature(r); local old=s[k]; if old then old=valid(old,U.Now(),allowed) end
 if not old then s[k]=r; return true,k end
 local used,merged={},{}; local changed=false
 for _,v in ipairs(r.times) do
  local best,dist
  for i,w in ipairs(old.times) do if not used[i] and math.max(v.lo,w.lo)<=math.min(v.hi,w.hi) then local d=math.abs(v.hi-w.hi); if not best or d<dist then best,dist=i,d end end end
  if best then local w=old.times[best]; used[best]=true; local lo,hi=math.max(w.lo,v.lo),math.min(w.hi,v.hi); if lo~=w.lo or hi~=w.hi then changed=true end; merged[#merged+1]={lo=lo,hi=hi}
  else merged[#merged+1]=v; changed=true end
 end
 for i,w in ipairs(old.times) do if not used[i] then merged[#merged+1]=w end end
 table.sort(merged,function(a,b) if a.hi==b.hi then return a.lo<b.lo end return a.hi<b.hi end)
 while #merged>L.MAX_PER_GROUP do table.remove(merged,1) end
 r.times=merged; s[k]=r; return changed,k
end
function L:Merge(raw) local changed,key=merge(self:Store(),raw,public); if changed then self.diag.merges=self.diag.merges+1 end; return changed,key end
function L:Rows()
 self:Prune(); local out={}
 local function append(store,allowed,private)
  for _,r in pairs(store or {}) do
   -- Never duplicate public records; private observations remain local.
   local clean=valid(r,U.Now(),allowed)
   if clean and (not private or not (self:Store() and self:Store()[signature(clean)] and valid(r,U.Now(),public))) then for _,v in ipairs(clean.times) do out[#out+1]={tab=clean.tab,kind=clean.kind,name=clean.name,item=clean.item,count=clean.count,from=clean.from,to=clean.to,at=v.hi,private=private} end end
  end
 end
 append(self:Store(),public,false); append(privateStore(false),localAllowed,true)
 table.sort(out,function(a,b) if a.at==b.at then return signature(a)<signature(b) end return a.at>b.at end); return out
end
function L:SendGroups(keys,channel,target)
 local s=self:Store(); local p=policy(); local g=OH.guildKey; if not s or not p then return false end
 local batch={}; local sent=false
 local function flush()
  if #batch==0 then return end
  local rows=batch; batch={}
  if OH.Comm:Pending(self.PREFIX)>=60 then return end
  if OH.Comm:Send(self.PREFIX,{t='BL_S',g=g,p=p,rows=rows},channel,target,false,nil,function()
   if OH.guildKey~=g or policy()~=p then return false end
   for _,r in ipairs(rows) do if not public(r.tab) or (r.kind=='move' and (not public(r.from) or not public(r.to))) then return false end end
   return true
  end) then sent=true end
 end
 for _,k in ipairs(keys) do local r=valid(s[k],U.Now()); if r then batch[#batch+1]=r; if #batch>=self.BATCH then flush() end end end; flush(); return sent
end
-- Compact, non-authoritative digest: suppress retransmission of unchanged
-- groups. The hash is only a bandwidth optimization, never authorization.
local function digest(r)
 local a,b=1,0; local text=signature(r)
 for _,v in ipairs(r.times) do text=text..':'..v.lo..':'..v.hi end
 for i=1,#text do a=(a+text:byte(i))%65521; b=(a+b)%65521 end
 return string.format('%08x',b*65536+a)
end
function L:Request()
 self.diag.requests=self.diag.requests+1
 local p=policy(); local any=false; for i=1,8 do if public(i) then any=true; break end end
 if not any or not p or (self.requestAt and U.Now()-self.requestAt<300) then return false end
 self:Prune(); local known={}; for _,r in pairs(self:Store() or {}) do local clean=valid(r,U.Now()); if clean then known[digest(clean)]=true end end
 if not OH.Comm:Send(self.PREFIX,{t='BL_Q',g=OH.guildKey,p=p,known=known},'GUILD') then return false end
 self.requestAt=U.Now(); return true
end
function L:Receive(d,sender,ch)
 if type(d)~='table' or not policy() or d.g~=OH.guildKey or d.p~=policy() or sender==OH.playerName or not OH.Roster:Get(sender) then return false end
 if d.t=='BL_Q' and ch=='GUILD' then
  local known={}; local n=0; if type(d.known)~='table' then return false end; for k,v in pairs(d.known) do n=n+1; if n>self.MAX_GROUPS or type(k)~='string' or not k:match('^%x%x%x%x%x%x%x%x$') or v~=true then return false end; known[k]=true end
  self.replies=self.replies or {}; local now=U.Now(); if self.replies[sender] and now-self.replies[sender]<300 then return false end
  self.replies[sender]=now; local g=OH.guildKey; local p=policy()
  OH.After(2+math.random(0,8),function() if OH.guildKey~=g or policy()~=p then return end; self:Prune(); local keys={}; for k,r in pairs(self:Store() or {}) do local clean=valid(r,U.Now()); if clean and not known[digest(clean)] then keys[#keys+1]=k end end; table.sort(keys); self:SendGroups(keys,'WHISPER',sender) end); return true
 end
 if d.t~='BL_S' or (ch~='GUILD' and ch~='WHISPER') or type(d.rows)~='table' or #d.rows>self.BATCH or #d.rows<1 then return false end
 local n=0; for k,r in pairs(d.rows) do n=n+1; if not int(k,1,#d.rows) or not valid(r,U.Now()) then return false end end; if n~=#d.rows then return false end
 local changed=false; for _,r in ipairs(d.rows) do if self:Merge(r) then changed=true end end
 self:Prune(); if changed then OH:Fire('BANK_UPDATED') end; return changed
end
-- Read only an explicitly requested, currently visible tab during a bank visit.
local opened,pending,visit,lastQuery,lastTab,visitToken,queryQueued
local function verifyAccess()
 local wasMoney=localAllowed(0)
 access={}; accessGuild=OH.guildKey; accessRank=OH.Guild:RankOrder(OH.playerName)
 if not opened or visit~=OH.guildKey or not accessRank or not GetGuildBankTabInfo or not GetNumGuildBankTabs then return end
 local n=GetNumGuildBankTabs(); if not int(n,1,8) then return end
 access[0]=wasMoney
 local denied={}
 for i=1,n do local _,_,canView=GetGuildBankTabInfo(i); access[i]=canView==true or canView==1; denied[i]=canView==false or canView==0 end
 -- Unknown/not-yet-loaded tab info hides local records without deleting them.
 local p=privateStore(false); if p then trim(p,U.Now(),function(i) return not denied[i] end) end
end
local function view(tab)
 if not opened or visit~=OH.guildKey or not GetCurrentGuildBankTab or GetCurrentGuildBankTab()~=tab or not GetGuildBankTabInfo or not int(tab,1,8) then return false end
 local _,_,canView=GetGuildBankTabInfo(tab); return canView==true or canView==1
end
function L:Capture(tab)
 self.diag.itemCaptures=self.diag.itemCaptures+1
 if not view(tab) or not GetNumGuildBankTransactions or not GetGuildBankTransaction then return false end
 verifyAccess(); if not localAllowed(tab) then return false end
 local count=GetNumGuildBankTransactions(tab); if not int(count,0,500) then return false end
 local now=U.Now(); local observed={}
 for i=1,count do
  local kind,name,link,amount,from,to,y,m,d,h=GetGuildBankTransaction(tab,i)
  if kind=='withdrawal' then kind='withdraw' end
  local item=type(link)=='string' and tonumber(link:match('item:(%d+)'))
  if type(name)=='string' and int(y,0,0) and int(m,0,0) and int(d,0,27) and int(h,0,23) then
   -- Canonicalize moves to the source tab so the same move isn't stored twice.
   local r={tab=kind=='move' and from or tab,kind=kind,name=U.FullName(name),item=item,count=amount,from=kind=='move' and from or 0,to=kind=='move' and to or 0,times={{lo=now-(d*24+h+1)*3600,hi=now-(d*24+h)*3600}}}
   local clean=valid(r,now,localAllowed); if clean and (kind~='move' or tab==from or tab==to) then local k=signature(clean); local group=observed[k]; if not group then observed[k]=clean elseif #group.times<self.MAX_PER_GROUP then group.times[#group.times+1]=clean.times[1] end end
  end
 end
 local keys={}; local updated=false
 for _,r in pairs(observed) do
  if policy() and valid(r,now,public) then local changed,k=self:Merge(r); if changed then keys[#keys+1]=k; updated=true end
  elseif merge(privateStore(true),r,localAllowed) then updated=true end
 end
 self:Prune(); if #keys>0 then self:SendGroups(keys,'GUILD') end; if updated then OH:Fire('BANK_UPDATED') end; return true
end
-- Gold logs are local-only. Read only after the player explicitly opens
-- the native money log; never query it automatically or transmit it.
local function moneyView(tab)
 return opened and visit==OH.guildKey and GuildBankFrame and GuildBankFrame.mode=='moneylog' and tab==(MAX_GUILDBANK_TABS or 8)+1
end
function L:CaptureMoney(tab)
 self.diag.moneyCaptures=self.diag.moneyCaptures+1
 if not moneyView(tab) or not GetNumGuildBankMoneyTransactions or not GetGuildBankMoneyTransaction then return false end
 verifyAccess(); if not accessRank then return false end; access[0]=true
 local n=GetNumGuildBankMoneyTransactions(); if not int(n,0,500) then return false end
 local observed={}; local now=U.Now()
 for i=1,n do
  local kind,name,amount,y,m,d,h=GetGuildBankMoneyTransaction(i)
  if kind=='withdrawal' then kind='withdraw' end
  if type(name)=='string' and int(y,0,0) and int(m,0,0) and int(d,0,27) and int(h,0,23) then
   local r={tab=0,kind=kind,name=U.FullName(name),item=0,count=amount,from=0,to=0,times={{lo=now-(d*24+h+1)*3600,hi=now-(d*24+h)*3600}}}
   local clean=valid(r,now,localAllowed); if clean then local k=signature(clean); local g=observed[k]; if not g then observed[k]=clean elseif #g.times<self.MAX_PER_GROUP then g.times[#g.times+1]=clean.times[1] end end
  end
 end
 local updated=false; for _,r in pairs(observed) do if merge(privateStore(true),r,localAllowed) then updated=true end end
 self:Prune(); if updated then OH:Fire('BANK_UPDATED') end; return true
end
local function queryVisible()
 if not opened or not GetCurrentGuildBankTab or not QueryGuildBankLog then return end
 local tab=GetCurrentGuildBankTab(); if not view(tab) or (GuildBankFrame and GuildBankFrame.mode=='moneylog') then return end
 if lastQuery and lastTab==tab and U.Now()-lastQuery<10 then
  if not queryQueued then
   queryQueued=true; local token=visitToken
   OH.After(math.max(1,10-(U.Now()-lastQuery)),function() if visitToken~=token then return end; queryQueued=false; queryVisible() end)
  end
  return
 end
 pending=tab; lastQuery=U.Now(); lastTab=tab; QueryGuildBankLog(tab)
end
local function start() if opened then return end; opened=true; visit=OH.guildKey; visitToken={}; queryQueued=false; pending=nil; lastQuery=nil; lastTab=nil; local token=visitToken; OH.After(1,function() if opened and visitToken==token then queryVisible() end end) end
local function stop() opened=false; pending=nil; visit=nil; visitToken=nil; queryQueued=false end
local banker=Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker or 10
OH:RegisterEvent('PLAYER_INTERACTION_MANAGER_FRAME_SHOW',function(_,kind) if kind==banker then start() end end)
OH:RegisterEvent('PLAYER_INTERACTION_MANAGER_FRAME_HIDE',function(_,kind) if kind==banker then stop() end end)
OH:RegisterEvent('GUILDBANKFRAME_OPENED',start); OH:RegisterEvent('GUILDBANKFRAME_CLOSED',stop)
OH:RegisterEvent('GUILDBANK_UPDATE_TABS',function() if opened then verifyAccess(); OH:Fire('BANK_UPDATED') end end)
OH:RegisterEvent('GUILD_RANKS_UPDATE',function() access={}; accessGuild=nil; accessRank=nil; if opened then verifyAccess() end; OH:Fire('BANK_UPDATED') end)
OH:RegisterEvent('GUILDBANKBAGSLOTS_CHANGED',function() if opened then queryVisible() end end)
OH:RegisterEvent('GUILDBANKLOG_UPDATE',function() L.diag.logEvents=L.diag.logEvents+1; local tab=pending; pending=nil; if not tab then L.diag.orphanEvents=L.diag.orphanEvents+1 end; if tab then if moneyView(tab) then L:CaptureMoney(tab) else L:Capture(tab) end end end)
L.diag={requests=0,itemCaptures=0,moneyCaptures=0,merges=0,logEvents=0,orphanEvents=0}
function L:Diagnostics()
 local d={itemAPI=type(GetGuildBankTransaction)=="function" and type(GetNumGuildBankTransactions)=="function",moneyAPI=type(GetGuildBankMoneyTransaction)=="function" and type(GetNumGuildBankMoneyTransactions)=="function",queryAPI=type(QueryGuildBankLog)=="function",bankOpen=opened==true}
 for k,v in pairs(self.diag) do d[k]=v end
 return d
end
function L:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 if hooksecurefunc and QueryGuildBankLog then hooksecurefunc('QueryGuildBankLog',function(tab) pending=(view(tab) or moneyView(tab)) and tab or nil end) end
 OH:Listen('CONFIG_UPDATED',function() self:Prune(); OH.Comm:DiscardKind('BL_S','BL_Q'); OH:Fire('BANK_UPDATED') end)
 OH:Listen('ROSTER_UPDATED',function() if accessRank~=OH.Guild:RankOrder(OH.playerName) then access={}; accessGuild=nil; accessRank=nil; privateStore(false) end end)
 OH.Every(1800,function() self:Prune() end)
end
function L:OnGuildReady() self.requestAt=nil; self.replies={}; self:Prune() end
function L:OnGuildLeft() stop(); access={}; accessRank=nil; accessGuild=nil; self.requestAt=nil; self.replies={} end
function L:OnLogin() for _,g in pairs(OH.db and OH.db.guilds or {}) do if type(g.bankLog)=='table' then trim(g.bankLog,U.Now()) end end; for _,r in pairs(OH.charDB and OH.charDB.bankLogPrivate or {}) do if type(r)=='table' and type(r.rows)=='table' then trim(r.rows,U.Now()) end end end
