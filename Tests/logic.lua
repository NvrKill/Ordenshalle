-- Run from Ordenshalle folder: lua Tests/logic.lua (or texlua Tests/logic.lua)
local OH={version="0.3.0", modules={}, listeners={}, playerName="Officer-Realm", guildKey="Test-Realm", db={chars={},mains={}},charDB={}}
local now=1000000
function GetServerTime() return now end
function GetTime() return now end
function GetRealmName() return "Realm" end
function OH:NewModule(name) local m={} self[name]=m return m end
OH.events={}
function OH:RegisterEvent(k,fn) OH.events[k]=OH.events[k] or {} table.insert(OH.events[k],fn) end
function OH:TestEvent(k,...) for _,fn in ipairs(self.events[k] or {}) do fn(k,...) end end
function OH:Listen(k,fn) self.listeners[k]=self.listeners[k] or {} table.insert(self.listeners[k],fn) end
function OH:Fire(k,...) for _,f in ipairs(self.listeners[k] or {}) do f(...) end end
function OH.Debounce() end
local timers={}
function OH.After(delay,fn) timers[#timers+1]={at=now+delay,fn=fn} end
local function advance(sec) now=now+sec local old=timers timers={} for _,x in ipairs(old) do if x.at<=now then x.fn() else timers[#timers+1]=x end end end
function OH.Every() return {Cancel=function() end} end
local sent={}
OH.Comm={Send=function(_,prefix,msg,channel,target,urgent,done) sent[#sent+1]={msg,channel,target,prefix,urgent} if done then done(true) end return true end,Register=function() end,Pending=function() return 0 end}
OH.guild={records={},recipes={},events={},eventKeys={},onotes={},linkEntries={}}
local function loadModule(path) assert(loadfile(path))("Ordenshalle",OH) end
loadModule("Core/Util.lua") loadModule("Core/Serialize.lua")
local members,byName={},{}
local function add(name,class,level,note,online)
    local m={name=name.."-Realm",classFile=class,level=level,note=note,online=online,lastSeen=now-300,rankOrder=3}
    members[#members+1]=m byName[m.name]=m return m.name
end
local officer=add("Officer","WARRIOR",60,nil,true)
local officer2=add("Z Officer","PRIEST",60)
local a=add("Nêvér Ret","PALADIN",60,nil,true)
local b=add("Nêvér Shock","PALADIN",45)
local c=add("Nêvér Hunt","HUNTER",40,"Twink: Nêvér Ret",true)
local d=add("Other Alt","MAGE",30,"Twink: Nêvér")
local e=add("Other Main","DRUID",60)
local f=add("Unknown","ROGUE",10)
OH.Roster={Get=function(_,n) return byName[n] end,All=function() return members end,IsLoaded=function() return true end}
byName[officer].rankOrder=1 byName[officer2].rankOrder=2
OH.Guild={AmIOfficer=function() return true end,IsOfficer=function(_,name) return name==officer or name==officer2 end,IsGuildMaster=function(_,name) return name==officer end,AmIGuildMaster=function() return OH.playerName==officer end,NumRanks=function() return 5 end,RankOrder=function(_,name) return byName[name] and byName[name].rankOrder end}
OH.Professions={Of=function() return {} end}
OH.settings={chat={log=false},privacy={profile=true,contact=false}}
OH.Comm.DiscardKind=function() end
loadModule("Core/Permissions.lua") loadModule("Core/Validation.lua") loadModule("Core/Maintenance.lua") loadModule("Core/Sync.lua") loadModule("Modules/Players.lua") loadModule("Modules/Profile.lua") loadModule("Modules/Specialization.lua") loadModule("Modules/Statistics.lua")
OH.Players:OnInit()
local P,S,Sync=OH.Players,OH.Specialization,OH.Sync
local n=0
local function eq(actual,expected,label) n=n+1 assert(actual==expected,label..": expected "..tostring(expected)..", got "..tostring(actual)) end
local function refresh() P:Invalidate() end
eq(P:MainOf(c),a,"full Forever name") eq(P:MainOf(d),d,"ambiguous first name")
byName[c].note="Twink: NÊVÉR RET" refresh() eq(P:MainOf(c),a,"accented uppercase")
OH.guild.records[c]={main=b,mainChosen=true,v=now} refresh() eq(P:MainOf(c),b,"own choice")
eq(P:SetOfficerLink(c,a),true,"officer override saved") eq(P:MainOf(c),a,"officer wins") eq(P:LinkDetails(c).by,officer,"audit author")
eq(P:SetOfficerLink(c,c),true,"self saved") eq(P:MainOf(c),c,"explicit main beats own choice")
eq(P:SetOfficerLink(c,nil),true,"reset saved") eq(P:MainOf(c),b,"reset restores automation")
OH.guild.links={map={[c]=a},v=now,by=officer} refresh() eq(P:MainOf(c),b,"reset shadows legacy")
OH.guild.linkEntries={} OH.guild.links=nil OH.guild.records={}
OH.guild.records[a]={main=a,mainChosen=true,mainAt=now-10,accountKey="same",alts={a,b,c},v=now-5}
OH.guild.records[b]={main=b,mainChosen=true,mainAt=now,accountKey="same",alts={a,b,c},v=now}
refresh() eq(P:MainOf(a),b,"new account main supersedes stale choice") eq(P:MainOf(c),b,"new account main propagated")
OH.guild.records={} refresh()
local function recv(who,name,main,v,channel,by)
    Sync._onMessage({pv=3,t="J",o=name,r={main=main,v=v,by=by or who}},who,channel or "GUILD")
end
recv(officer,c,a,now) recv(officer2,d,e,now) eq(P:MainOf(c),a,"independent link one") eq(P:MainOf(d),e,"independent link two")
recv(officer2,c,b,now) eq(P:MainOf(c),b,"timestamp tie breaks by author")
recv(officer,c,a,now) eq(P:MainOf(c),b,"old tie cannot overwrite")
recv(f,c,e,now+1) eq(P:MainOf(c),b,"unauthorized link rejected")
recv(officer,c,e,now+1,"GUILD",officer2) eq(P:MainOf(c),b,"forged author rejected")
recv(officer,c,false,now+2) eq(P:MainOf(c),a,"new tombstone restores note")
recv(officer,a,b,now+3) recv(officer2,b,a,now+3) eq(P:MainOf(a),a,"cycle A self") eq(P:MainOf(b),b,"cycle B self") eq(P:LinkSource(a),"cycle","cycle reported")
-- Repair missed messages by querying officers; already-known versions are skipped.
local count=#sent
Sync._onMessage({pv=3,t="JQ",d={}},f,"GUILD")
eq(#sent-count,4,"repair returns all independent entries")
count=#sent
Sync._onMessage({pv=3,t="JQ",d=OH.guild.linkEntries},f,"GUILD")
eq(#sent-count,0,"repair skips known entries")
OH.guild.linkEntries={} refresh()
local function testPoints(p,expected) eq(S:TreeIndex(p),expected,"tree classification") end
testPoints({11,31,9},2) testPoints({10,10,0},0) testPoints({0,0,0},nil) testPoints({1,-2,3},nil) testPoints({1,2},nil)
OH.guild.records[a]={tal={p={11,31,9},q={0,0,51},g=1},ilvl=62.5,pr={rr=true},v=now}
eq(S:Of(a).label,"Schutz","spec label") eq(S:Of(a).role,"T","tank detection") eq(S:Of(a).secondary[3],51,"secondary")
OH.guild.records[a].pr.r="H" eq(S:Of(a).role,"H","manual role")
OH.guild.records[a].pr.sp=3 eq(S:Of(a).label,"Vergeltung","manual spec")
eq(S:Of(f).index,nil,"unknown no addon") eq(S:Of(f).role,"?","unknown role")
C_Traits={ConfigHasStagedChanges=function() return false end,GetConfigInfo=function() return {treeIDs={99}} end,
 GetGroupDisplayInfoByTreeID=function() return {{orderIndex=2,groupID=30},{orderIndex=0,groupID=10},{orderIndex=1,groupID=20}} end,
 GetGroupCurrencyInfo=function() return {{traitNodeGroupID=20,currencyInfos={{spent=31}}},{traitNodeGroupID=30,currencyInfos={{spent=9}}},{traitNodeGroupID=10,currencyInfos={{spent=11}}}} end}
local points=S._readConfig(1) eq(points[1],11,"Forever groups ordered") eq(points[2],31,"Forever currency mapping") eq(points[3],9,"Forever third group")
C_Traits.ConfigHasStagedChanges=function() return true end eq(S._readConfig(1),nil,"staged edits ignored")
local all=OH.Statistics:Collect("all") eq(all.total,8,"total") eq(all.classes.PALADIN.n,2,"class count") eq(all.online,3,"online count") eq(all.twinks,1,"twink count") eq(all.players,7,"player count") eq(all.ready,1,"raid ready")
local mains=OH.Statistics:Collect("mains") eq(mains.selected,7,"mains filter") eq(mains.classes.HUNTER.n,0,"twink excluded")
local online=OH.Statistics:Collect("online") eq(online.selected,3,"online filter")
eq(OH.Serialize.Encode({z=1,a=2}),OH.Serialize.Encode({a=2,z=1}),"stable encoding")
local decoded=OH.Serialize.Decode(OH.Serialize.Encode({p={11,31,9},main=false})) eq(decoded.main,false,"tombstone serialization") eq(decoded.p[2],31,"talent serialization")
-- v0.3 security / protocol regression tests.
local V,Perm,M=OH.Validation,OH.Permissions,OH.Maintenance
local function msg(data,sender,channel) data.pv=data.pv or 3 Sync._onMessage(data,sender,channel or "GUILD") end
OH.guild.config={by=officer,v=now,permissions={["2"]={links=false,notesRead=true,notesWrite=false},["3"]={links=true}}}
eq(Perm:Can(officer2,"links"),false,"explicit RBAC denial") eq(Perm:Can(f,"links"),true,"delegated RBAC grant")
local old=OH.guild.linkEntries[d]
msg({t="J",o=d,r={main=a,by=officer2,v=now+5}},officer2) eq(OH.guild.linkEntries[d],old,"denied officer write rejected")
msg({t="J",o=d,r={main=a,by=f,v=now+5}},f) eq(OH.guild.linkEntries[d].main,a,"delegated member write accepted")
msg({t="J",pv=2,o=d,r={main=b,by=f,v=now+6}},f) eq(OH.guild.linkEntries[d].main,a,"old protocol rejected")
msg({t="J",o=d,r={main=b,by=f,v=now+6}},"Outside-Realm") eq(OH.guild.linkEntries[d].main,a,"nonmember rejected")
msg({t="G",r={by=officer,v=now+10,publicTabs={["1"]=true}}},officer2,"WHISPER") eq(OH.guild.config.v,now,"forged relayed config rejected")
msg({t="G",r={by=officer,v=now+10,publicTabs={["1"]=true}}},officer) eq(Perm:PublicTab(1),true,"GM direct public bank opt-in") eq(Perm:PublicTab(2),false,"private tab default")
local tab={n="Material",i=123,items={[100]=5},at=now,by=officer,c=1}
msg({t="K",tab=1,r=tab,policy=now+10},officer2) eq(OH.guild.bank,nil,"bank impostor rejected")
msg({t="K",tab=2,r=tab,policy=now+10},officer) eq(OH.guild.bank,nil,"unapproved tab rejected")
msg({t="K",tab=1,r=tab,policy=now+9},officer) eq(OH.guild.bank,nil,"old bank policy rejected")
msg({t="K",tab=1,r=tab,policy=now+10},officer) eq(OH.guild.bank.tabs[1].items[100],5,"public bank accepted")
msg({t="K",tab=1,r={n="Material",i=123,items={},at=now+1,by=officer,c=0},policy=now+10},officer) eq(OH.guild.bank.tabs[1].c,0,"confirmed empty tab replaces filled")
msg({t="K",tab=1,r=tab,policy=now+10},officer) eq(OH.guild.bank.tabs[1].c,0,"old bank scan cannot replace empty")
eq(V.BankTab({n="bad",at=now,by=officer,c=1,items={foo=5}}),false,"invalid item IDs rejected")
local bad={v=now,tal={p={1,2,-3},g=1}} eq(V.Bundle(bad),false,"invalid talents rejected")
msg({t="B",o=b,r=bad},b) eq(OH.guild.records[b],nil,"bad bundle not stored")
msg({t="B",o=b,r={v=now,pr={c="fake"}}},a) eq(OH.guild.records[b],nil,"spoofed direct bundle rejected")
msg({t="B",o=b,r={v=now+5,pr={c="relay"}}},a,"WHISPER") eq(OH.guild.records[b].pr.c,"relay","valid offline relay")
msg({t="B",o=b,r={v=now,pr={c="owner"}}},b) eq(OH.guild.records[b].pr.c,"owner","direct owner corrects forged higher relay")
byName[b].online=true
msg({t="B",o=b,r={v=now+1,pr={c="relay"}}},a,"WHISPER") eq(OH.guild.records[b].pr.c,"owner","relay cannot override online direct owner")
msg({t="B",o=b,r={v=now,pr={c="owner corrected"}}},b) eq(OH.guild.records[b].pr.c,"owner corrected","same-version owner resolves conflict")
local recipes={} for i=1,600 do recipes[i]=i end
msg({t="R",o=b,r={v=now,p={[164]=recipes}}},b) eq(OH.Util.Count(OH.guild.recipes[b].p[164]),600,"recipes no 400 entry truncation")
eq(V.Recipes({v=now,p={[1]={bad=3}}}),false,"invalid recipes rejected")
-- reliable transmission / ACK sender identity / retransmission / duplicate suppression
Sync.pending={} Sync.receivedIDs={} timers={}
Sync:Send({t="B",o=b,r=OH.guild.records[b]},"WHISPER",a)
local mid=next(Sync.pending) eq(mid~=nil,true,"reliable pending") eq(Sync.pending[mid].queued,false,"timeout starts after send completion")
msg({t="A",id=mid,ok=true},f,"WHISPER") eq(Sync.pending[mid]~=nil,true,"wrong sender ACK ignored")
local before=Sync.health.acked msg({t="A",id=mid,ok=true},a,"WHISPER") eq(Sync.pending[mid],nil,"correct ACK clears") eq(Sync.health.acked,before+1,"ACK count")
Sync:Send({t="B",o=b,r=OH.guild.records[b]},"WHISPER",a) mid=next(Sync.pending)
advance(91) Sync:Tick() eq(Sync.pending[mid].attempt,2,"timeout retries")
advance(91) Sync:Tick() eq(Sync.pending[mid].attempt,3,"second retry")
advance(91) Sync:Tick() eq(Sync.pending[mid],nil,"bounded retries terminate")
local received={t="B",mid="once",o=b,r={v=now,pr={c="fresh"}}}
msg(received,b,"WHISPER") eq(sent[#sent][1].t,"A","receipt acknowledged") eq(sent[#sent][1].ok,true,"success ACK")
received.r.pr.c="duplicate should not overwrite" msg(received,b,"WHISPER") eq(OH.guild.records[b].pr.c,"fresh","duplicate message id ignored")
msg({t="B",mid="invalid",o=b,r={v=now,pr={c={}}}},b,"WHISPER") eq(sent[#sent][1].ok,false,"malformed message negative ACK")
-- Multiple peer selection; includes GM and two distinct members.
Sync.pending={} timers={} Sync:Hello()
for _,peer in ipairs({b,a,a,officer2,e}) do msg({t="I",ver="0.3.0",n=10},peer,"WHISPER") end
advance(9) eq(#Sync.partners,3,"up to three distinct peers")
-- Officer notes and revocation.
OH.guild.config={v=now,by=officer,permissions={["2"]={notesRead=true,notesWrite=true}}}
local long=string.rep("x",1800)
msg({t="O",o=b,r={v=now,by=officer2,x=long}},officer2,"OFFICER") eq(#OH.guild.onotes[b].x,1800,"long notes not truncated")
msg({t="O",o=b,r={v=now+1,by=officer2,x="leak"}},officer2,"WHISPER") eq(#OH.guild.onotes[b].x,1800,"notes forbidden by whisper")
OH.playerName=officer2 C_GuildInfo={IsGuildOfficer=function() return true end,CanViewOfficerNote=function() return false end,CanEditOfficerNote=function() return false end}
eq(Perm:Me("notesRead"),false,"native note permission required") M:Purge() eq(next(OH.guild.onotes),nil,"revoked notes purged")
OH.playerName=officer C_GuildInfo=nil
-- Migration, administrative backups and retention.
OH.db.guilds={legacy={bank={tabs={}},chat={{t=now}},records={[b]={pr={d="discord",bd="01.01.",c="keep"}}},linkEntries={[b]={main=a}}}}
OH.db.settings=OH.settings M:Migrate(OH.db) eq(OH.db.schema,3,"schema migration") eq(OH.db.guilds.legacy.bank,nil,"unsafe legacy bank removed") eq(#OH.db.guilds.legacy.chat,0,"chat history removed by default") eq(OH.db.guilds.legacy.records[b].pr.d,nil,"legacy contact removed") eq(OH.db.guilds.legacy.records[b].pr.c,"keep","noncontact profile retained") eq(OH.db.guilds.legacy.linkEntries[b].main,a,"links retained")
M:Audit("test",b,officer) eq(OH.guild.audit[#OH.guild.audit].action,"test","audit stores metadata")
OH.guild.records["Former-Realm"]={v=now} OH.guild.departed={}
M:Purge() eq(OH.guild.records["Former-Realm"]~=nil,true,"missing roster grace period")
advance(31*86400) M:Purge() eq(OH.guild.records["Former-Realm"],nil,"departed data expires")
OH.guild.config={v=now,by=officer,publicTabs={["1"]=true}} OH.guild.linkEntries={}
Sync:SetLink(b,a) eq(M:Backup(),true,"admin backup") Sync:SetLink(b,b) eq(M:Restore(),true,"admin restore") eq(OH.guild.linkEntries[b].main,a,"restore reapplies link") eq(Perm:PublicTab(1),false,"restore does not silently publish bank")
-- Serializer rejects malformed and duplicate keys.
eq(OH.Serialize.Decode("s-1:a"),nil,"negative string length") eq(OH.Serialize.Decode("{s1:ai1;s1:ai2;}"),nil,"duplicate map key") eq(OH.Serialize.Decode("n1e999;"),nil,"infinite number")
-- Exercise bank module via mocked Forever slot events, not only Sync acceptance.
OH.guild.bank=nil OH.guild.config={by=officer,v=now,publicTabs={["1"]=true}}
local slotMode="filled" local currentTab=1
function GetCurrentGuildBankTab() return currentTab end
function GetNumGuildBankTabs() return 2 end
function QueryGuildBankTab() end
function GetGuildBankTabInfo(i) return "Fach "..i,123,true end
function GetGuildBankItemLink(_,slot) if slot==1 and slotMode=="filled" then return "item:100" end end
function GetGuildBankItemInfo(_,slot) if slot==1 and slotMode~="empty" then return 123,5 end return nil,0 end
function GetGuildBankMoney() return 12345 end
loadModule("Modules/Bank.lua") OH.Bank:OnInit()
local function visit(event)
    OH:TestEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",10)
    if event then OH:TestEvent("GUILDBANKBAGSLOTS_CHANGED") end
    OH:TestEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE",10)
end
visit(true) eq(OH.Bank:Count(100),5,"visible bank filled") eq(OH.guild.bank.tabs[1].c,1,"approved GM scan published")
slotMode="incomplete" visit(true) eq(OH.Bank:Count(100),5,"occupied missing link does not wipe bank")
slotMode="empty" visit(false) eq(OH.Bank:Count(100),5,"no slot event does not wipe bank")
advance(1) visit(true) eq(OH.Bank:Count(100),0,"confirmed empty scan clears bank")
currentTab=2 slotMode="filled" visit(true) eq(OH.Bank:Count(100),5,"private tab usable locally") eq(OH.guild.bank.tabs[2],nil,"private tab never published")
OH:TestEvent("GUILD_RANKS_UPDATE") eq(OH.Bank:Count(100),0,"rank change clears private local cache")
-- Chat privacy defaults and local deletion.
OH.guild.chat={} OH.db.guilds.test=OH.guild OH.settings.chat={log=false,shareHistory=false,missed=true}
loadModule("Modules/Chat.lua")
OH:TestEvent("CHAT_MSG_GUILD","message",b) eq(#OH.guild.chat,0,"default no chat logging")
OH.settings.chat.log=true OH:TestEvent("CHAT_MSG_GUILD","message",b) eq(#OH.guild.chat,1,"chat opt-in records")
OH.settings.chat.log=false OH.Chat:PrivacyChanged() eq(#OH.guild.chat,0,"opt-out clears local log")
OH.guild.records[b]={v=now,privateProfile=true,pr={c="secret"}} eq(next(OH.Profile:Get(b)),nil,"private profile not displayed")
print("PASS: "..n.." assertions")
