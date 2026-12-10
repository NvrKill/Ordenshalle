-- Guild event agenda, author-owned events, member-owned RSVPs, local raid ledger.
local _,OH=...
local R=OH:NewModule('RaidEvents'); local U=OH.Util
R.PREFIX='OHRaid3'; R.TTL=90*86400; R.SLOTS=12; R.MAX_SIGNUPS=48
R.KINDS={'RAID','DUNGEON','SOCIAL'}; R.ROLES={'T','H','D'}; R.STATES={'YES','MAYBE','NO'}; R.LOG_TYPES={'ATTENDED','ABSENT','LOOT','AWARD','SPEND'}
local function int(v,a,b) return type(v)=='number' and v==v and v>=a and v<=b and v%1==0 end
local function has(t,v) for _,x in ipairs(t) do if x==v then return true end end return false end
local function tbl(t,k) if type(t[k])~='table' then t[k]={} end; return t[k] end
local function member(n) return OH.guild and OH.Roster:IsLoaded() and type(n)=='string' and OH.Roster:Get(n)~=nil end
local function clean(v,n) return U.Trim(U.Clip(v,n) or '') end
local function text(v,n) return type(v)=='string' and #v<=n and U.Clip(v,n)==v end
local function fire() OH:Fire('RAID_EVENTS_UPDATED') end
local function key(owner,id) return owner..':'..string.format('%.0f',id) end
local function revision(old) return math.max(U.Now()*1000,(old or 0)+1) end
local function validRev(v) local n=U.Now(); return int(v,math.max(1,(n-R.TTL)*1000),(n+60)*1000+999) end
-- UTC input, independent of OS time zone; no DST ambiguity. Gregorian conversion.
local function leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
local function monthDays(y,m) return ({31,leap(y) and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m] end
function R.ParseUTC(s)
 if type(s)~='string' then return nil end
 local y,m,d,h,mi=s:match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$'); y,m,d,h,mi=tonumber(y),tonumber(m),tonumber(d),tonumber(h),tonumber(mi)
 if not y or y<2000 or y>2099 or not int(m,1,12) or not int(d,1,monthDays(y,m)) or not int(h,0,23) or not int(mi,0,59) then return nil end
 local days=0; for i=1970,y-1 do days=days+(leap(i) and 366 or 365) end; for i=1,m-1 do days=days+monthDays(y,i) end
 return (days+d-1)*86400+h*3600+mi*60
end
function R.UTC(ts) return date('!%Y-%m-%d %H:%M',ts) end
function R:Ready() return OH.guildKey~=nil and not not member(OH.playerName) end
function R:CanManage(n) return self:Ready() and member(n or OH.playerName) and OH.Permissions:Scoped(n or OH.playerName,'raid') end
function R:Store() if not self:Ready() then return nil end; local p=tbl(OH.guild,'raidEvents'); tbl(p,'events'); tbl(p,'signups'); return p end
local function event(r)
 if type(r)~='table' or not int(r.slot,1,R.SLOTS) or not validRev(r.rev) or not int(r.id,1,r.rev) or not validRev(r.id) or type(r.deleted)~='boolean' then return nil end
 local x={slot=r.slot,id=r.id,rev=r.rev,deleted=r.deleted}; if r.deleted then return x end
 local now=U.Now(); if not text(r.title,80) or r.title=='' or not text(r.note,160) or not has(R.KINDS,r.kind) or not int(r.start,now-R.TTL,now+60*86400) or not int(r.duration,15,720) or not int(r.t,0,40) or not int(r.h,0,40) or not int(r.d,0,40) or r.t+r.h+r.d<1 or r.t+r.h+r.d>40 then return nil end
 for _,k in ipairs({'title','note','kind','start','duration','t','h','d'}) do x[k]=r[k] end; return x
end
function R:Find(owner,id)
 local p=self:Store(); if not p or not self:CanManage(owner) then return nil end
 for _,r in pairs(p.events[owner] or {}) do if r.id==id and not r.deleted and event(r) then return r end end
end
function R:MergeEvent(owner,r)
 local p=self:Store(); if not p or not self:CanManage(owner) then return false end; r=event(r); if not r then return false end
 local rows=tbl(p.events,owner); local old=rows[r.slot]; if old and old.rev>=r.rev then return false end
 for slot,other in pairs(rows) do if slot~=r.slot and other.id==r.id then return false end end
 if old and old.id~=r.id then p.signups[key(owner,old.id)]=nil end
 rows[r.slot]=r; return true
end
function R:Send(t,d,channel,target)
 if not self:Ready() then return false end; d.t=t; d.g=OH.guildKey; return OH.Comm:Send(self.PREFIX,d,channel or 'GUILD',target)
end
function R:Save(data,slot)
 if not self:CanManage() or type(data)~='table' then return false end
 local own=tbl(self:Store().events,OH.playerName); local now=U.Now()
 if not slot then for i=1,self.SLOTS do local r=own[i]; if not r or not event(r) or r.deleted then slot=i; break end end end
 if not int(slot,1,self.SLOTS) then return false end
 local old=own[slot]; local rev=revision(old and old.rev); local id=old and not old.deleted and event(old) and old.id or rev
 -- IDs unique across slots even for events created in the same second.
 if id==rev then for _,r in pairs(own) do if r.id>=id then id=r.id+1 end end; rev=math.max(rev,id) end
 local r={slot=slot,id=id,rev=rev,deleted=false,title=clean(data.title,80),note=clean(data.note,160),kind=data.kind,start=data.start,duration=data.duration,t=data.t,h=data.h,d=data.d}
 if not event(r) or r.start<now then return false end
 if not self:Send('RE_E',{r=r}) or not self:MergeEvent(OH.playerName,r) then return false end; fire(); return true,r
end
function R:Repeat(r) if type(r)~='table' then return false end; local d={}; for k,v in pairs(r) do d[k]=v end; d.start=r.start+7*86400; return self:Save(d) end
-- Explicit finite weekly series, not an unattended scheduler. Existing matching occurrences are skipped.
function R:RepeatSeries(id,count)
 if not self:CanManage() or not int(count,1,8) then return 0,0,false end
 local source=self:Find(OH.playerName,id); if not source then return 0,0,false end
 local created,skipped=0,0; local now=U.Now(); local dates={}
 for _,e in ipairs(self:List()) do if e.owner==OH.playerName and e.r.title==source.title and e.r.kind==source.kind then dates[e.r.start]=true end end
 for i=1,count do
  local start=source.start+i*7*86400
  if dates[start] then skipped=skipped+1
  elseif start<now or start>now+60*86400 then return created,skipped,false
  else
   local d={}; for k,v in pairs(source) do d[k]=v end; d.start=start
   if not self:Save(d) then return created,skipped,false end
   created=created+1; dates[start]=true
  end
 end
 return created,skipped,true
end
function R:Cancel(slot)
 if not self:CanManage() or not int(slot,1,self.SLOTS) then return false end; local old=(self:Store().events[OH.playerName] or {})[slot]; if not old or old.deleted or not event(old) then return false end
 local r={slot=slot,id=old.id,rev=revision(old.rev),deleted=true}; if not self:Send('RE_E',{r=r}) or not self:MergeEvent(OH.playerName,r) then return false end; fire(); return true
end
function R:List()
 local p=self:Store(); local out={}; if not p then return out end
 for owner,rows in pairs(p.events) do if self:CanManage(owner) then for _,r in pairs(rows) do if event(r) and not r.deleted then out[#out+1]={owner=owner,r=r,key=key(owner,r.id)} end end end end
 table.sort(out,function(a,b) if a.r.start==b.r.start then return a.key<b.key end; return a.r.start<b.r.start end); return out
end
local function signup(d)
 if type(d)~='table' or not text(d.owner,120) or not validRev(d.id) or not validRev(d.rev) or not has(R.ROLES,d.role) or not has(R.STATES,d.status) then return nil end
 return {owner=d.owner,id=d.id,rev=d.rev,role=d.role,status=d.status}
end
function R:MergeSignup(sender,d)
 local p=self:Store(); d=signup(d); if not p or not d or not member(sender) or not self:CanManage(d.owner) then return false end
 -- Accept only known event IDs; periodic requests recover out-of-order snapshots.
 local ev=self:Find(d.owner,d.id); if not ev or d.rev>=ev.start*1000 then return false end
 local rows=tbl(p.signups,key(d.owner,d.id)); local old=rows[sender]; if old and old.rev>=d.rev then return false end
 if not old then local count=0; for _,list in pairs(p.signups) do if list[sender] then count=count+1 end end; if count>=R.MAX_SIGNUPS then return false end end
 rows[sender]=d; return true
end
function R:Respond(owner,id,role,status)
 local ev=self:Find(owner,id); if not ev or ev.start<=U.Now() then return false end
 local rows=tbl(self:Store().signups,key(owner,id)); local old=rows[OH.playerName]; local d={owner=owner,id=id,role=role,status=status,rev=revision(old and old.rev)}
 if not old then local count=0; for _,list in pairs(self:Store().signups) do if list[OH.playerName] then count=count+1 end end; if count>=self.MAX_SIGNUPS then return false end end
 if not signup(d) or not self:Send('RE_R',{r=d}) or not self:MergeSignup(OH.playerName,d) then return false end; fire(); return true
end
function R:Roster(owner,id)
 local out={}; local ev=self:Find(owner,id); if not ev then return out end
 for n,r in pairs(self:Store().signups[key(owner,id)] or {}) do if member(n) and signup(r) then out[#out+1]={name=n,role=r.role,status=r.status,rev=r.rev} end end
 table.sort(out,function(a,b) if a.rev==b.rev then return a.name<b.name end; return a.rev<b.rev end)
 local limits={T=ev.t,H=ev.h,D=ev.d}; local counts={T=0,H=0,D=0}
 for _,r in ipairs(out) do if r.status=='YES' then counts[r.role]=counts[r.role]+1; r.position=counts[r.role]<=limits[r.role] and 'CONFIRMED' or 'WAITLIST' else r.position=r.status end end
 return out
end
function R:Request()
 if not self:Ready() or (self.lastRequest and U.Now()-self.lastRequest<120) then return false end
 if not self:Send('RE_Q',{}) then return false end; self.lastRequest=U.Now(); return true
end
function R:ShareOwn(target)
 local p=self:Store(); if not p then return false end; local es,rs={},{}
 if self:CanManage() then for _,r in pairs(p.events[OH.playerName] or {}) do if event(r) then es[#es+1]=r end end end
 for _,rows in pairs(p.signups) do local r=signup(rows[OH.playerName]); if r and self:Find(r.owner,r.id) then rs[#rs+1]=r end end
 table.sort(rs,function(a,b) return a.rev>b.rev end); while #rs>self.MAX_SIGNUPS do table.remove(rs) end
 return self:Send('RE_S',{events=es,signups=rs},'WHISPER',target)
end
local function bounded(t,max) if type(t)~='table' then return false end; local n=0; for i,r in pairs(t) do n=n+1; if n>max or not int(i,1,max) or type(r)~='table' then return false end end; return true end
function R:Receive(d,sender,ch)
 if not self:Ready() or not member(sender) or sender==OH.playerName or type(d)~='table' or d.g~=OH.guildKey then return false end
 local changed=false
 if ch=='GUILD' and d.t=='RE_E' then changed=self:MergeEvent(sender,d.r)
 elseif ch=='GUILD' and d.t=='RE_R' then changed=self:MergeSignup(sender,d.r)
 elseif ch=='GUILD' and d.t=='RE_Q' then self.replies=self.replies or {}; local now=U.Now(); if (self.replies[sender] and now-self.replies[sender]<120) or OH.Comm:Pending(self.PREFIX)>20 then return false end; self.replies[sender]=now; return self:ShareOwn(sender)
 elseif ch=='WHISPER' and d.t=='RE_S' and bounded(d.events,self.SLOTS) and bounded(d.signups,self.MAX_SIGNUPS) then
  for _,r in pairs(d.events) do if self:MergeEvent(sender,r) then changed=true end end; for _,r in pairs(d.signups) do if self:MergeSignup(sender,r) then changed=true end end
 end
 if changed then fire() end; return changed
end
-- Local manual attendance, loot and DKP journal. No game actions, no network export.
function R:Journal() if not self:CanManage() or type(OH.charDB)~='table' then return nil end; return tbl(tbl(OH.charDB,'raidJournal'),OH.guildKey) end
function R:Log(kind,person,points,item,note,owner,id)
 local j=self:Journal(); if not j or not has(self.LOG_TYPES,kind) or not member(person) then return false end
 local rows=tbl(j,'rows'); if #rows>=2000 then return false end
 if kind=='AWARD' or kind=='SPEND' then if not int(points,1,1000000) then return false end else points=0 end
 if kind=='LOOT' then if not int(item,1,10000000) then return false end else item=0 end
 local ev=owner and id and self:Find(owner,id); if (kind=='ATTENDED' or kind=='ABSENT') and (not ev or ev.start>U.Now()) then return false end
 local ref=ev and key(owner,id) or ''; if kind=='ATTENDED' or kind=='ABSENT' then for _,r in ipairs(rows) do if r.ref==ref and r.person==person and (r.kind=='ATTENDED' or r.kind=='ABSENT') and not r.void then return false end end end
 rows[#rows+1]={id=#rows+1,kind=kind,person=person,points=points,item=item,note=clean(note,160),ref=ref,title=ev and ev.title or '',at=U.Now()}; fire(); return true
end
function R:Void(id)
 local j=self:Journal(); local r=j and j.rows and j.rows[id]; if not r or r.void then return false end; r.void=U.Now(); fire(); return true
end
function R:History() local j=self:Journal(); local out={}; if j then for i=#(j.rows or {}),1,-1 do out[#out+1]=j.rows[i] end end; return out end
function R:Stats(person)
 local x={dkp=0,attended=0,absent=0,loot=0}; for _,r in ipairs(self:History()) do if r.person==person and not r.void then if r.kind=='AWARD' then x.dkp=x.dkp+r.points elseif r.kind=='SPEND' then x.dkp=x.dkp-r.points elseif r.kind=='ATTENDED' then x.attended=x.attended+1 elseif r.kind=='ABSENT' then x.absent=x.absent+1 elseif r.kind=='LOOT' then x.loot=x.loot+1 end end end; return x
end
function R:Summary() local n=0; for _,e in ipairs(self:List()) do if e.r.start>=U.Now() then n=n+1 end end; return n end
function R:Purge()
 local p=self:Store(); if not p then return end; local live={}; for owner,rows in pairs(p.events) do if not member(owner) then p.events[owner]=nil else for s,r in pairs(rows) do if not event(r) then rows[s]=nil elseif not r.deleted then live[key(owner,r.id)]=true end end end end
 for k,rows in pairs(p.signups) do if not live[k] then p.signups[k]=nil else for n,r in pairs(rows) do if not member(n) or not signup(r) then rows[n]=nil end end end end
end
function R:Remind()
 if not self:Ready() or not OH.Herald or not OH.Herald.Show or (OH.Immersion and not OH.Immersion:CanToast()) then return end
 local p=tbl(tbl(OH.charDB,'raidReminders'),OH.guildKey); if not p.enabled then return end
 local seen=tbl(p,'seen'); local now=U.Now(); for k,ts in pairs(seen) do if ts<now-86400 then seen[k]=nil end end
 for _,e in ipairs(self:List()) do if e.r.start>now and e.r.start<=now+900 and not seen[e.key] then local r=(self:Store().signups[e.key] or {})[OH.playerName]; if r and r.status=='YES' then seen[e.key]=now; local g=OH.guildKey; OH.Herald:Show(OH.T('RE_REMINDER'),e.r.title,nil,nil,function() if OH.guildKey==g then OH.UI:Toggle('raidevents') end end); break end end end
end
function R:ReminderEnabled() return self:Ready() and not not tbl(tbl(OH.charDB,'raidReminders'),OH.guildKey).enabled end
function R:ToggleReminder() if not self:Ready() then return false end; local p=tbl(tbl(OH.charDB,'raidReminders'),OH.guildKey); p.enabled=not p.enabled; fire(); return true end
function R:OnInit()
 OH.Comm:Register(self.PREFIX,function(...) self:Receive(...) end)
 OH:Listen('ROSTER_UPDATED',function() if self:Ready() and not self.primed then self.primed=self:Request() end end)
 OH.Every(60,function() if self:Ready() then self:Remind(); fire() end end)
 OH.Every(300+math.random(0,90),function() if self:Ready() then self:Purge(); if OH.Comm:Pending(self.PREFIX)<20 then self:Request() end end end)
end
function R:OnGuildReady() self.primed=nil; self.lastRequest=nil; self.replies={} end
function R:OnGuildLeft() self:OnGuildReady(); if OH.Comm.DiscardKind then OH.Comm:DiscardKind('RE_E','RE_R','RE_Q','RE_S') end; fire() end
