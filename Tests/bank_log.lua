-- Native bank query, 28-day retention, public sharing and private isolation.
local now=1700000000; function GetServerTime() return now end; function GetRealmName() return 'Realm' end
local n=0; local function eq(a,b,label) n=n+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local tab,query,visible=1,nil,{[1]=true,[2]=true,[3]=true}; local raw={}
function GetCurrentGuildBankTab() return tab end
function GetNumGuildBankTabs() return 3 end
function GetGuildBankTabInfo(i) return 'Tab '..i,123,visible[i]==true end
local hooks={}
function hooksecurefunc(k,f) hooks[#hooks+1]=f end
function QueryGuildBankLog(t) query=t; for _,f in ipairs(hooks) do f(t) end end
function GetNumGuildBankTransactions(t) return #(raw[t] or {}) end
local unpack=table.unpack or unpack
function GetGuildBankTransaction(t,i) return unpack(raw[t][i],1,10) end
local members={['Master-Realm']={rankOrder=1},['A-Realm']={rankOrder=2},['B-Realm']={rankOrder=2}}
local function client(name)
 local o={guildKey='Guild-Realm',guild={config={by='Master-Realm',v=1,publicTabs={['1']=true,['2']=true}}},charDB={},db={guilds={}},playerName=name,events={},listeners={},timers={},sent={}}
 o.db.guilds[o.guildKey]=o.guild
 function o:NewModule(k) local m={}; self[k]=m; return m end
 function o:RegisterEvent(k,f) self.events[k]=f end
 function o:Listen(k,f) self.listeners[k]=f end
 function o:Fire(k,...) if self.listeners[k] then self.listeners[k](...) end end
 function o.After(_,f) o.timers[#o.timers+1]=f end
 function o.Every(_,f) o.periodic=f end
 function o:Run() local t=self.timers; self.timers={}; for _,f in ipairs(t) do f() end end
 function o:Event(k,...) self.events[k](k,...) end
 o.Roster={IsLoaded=function() return true end,Get=function(_,p) return members[p] end}
 o.Guild={IsGuildMaster=function(_,p) return p=='Master-Realm' end,RankOrder=function(_,p) return members[p] and members[p].rankOrder end}
 o.Permissions={PublicTab=function(_,i) return o.guild.config.publicTabs[tostring(i)]==true end}
 o.Comm={Register=function(_,p,fn) o.receive=fn end,Pending=function() return 0 end,DiscardKind=function() o.discarded=true end,Send=function(_,p,d,ch,target,_,_,guard) o.sent[#o.sent+1]={p=p,d=d,ch=ch,target=target,guard=guard}; return true end}
 assert(loadfile('Core/Util.lua'))('Ordenshalle',o); assert(loadfile('Modules/BankLog.lua'))('Ordenshalle',o)
 o.BankLog:OnInit(); o.BankLog:OnGuildReady(); return o
end
local a,b=client('A-Realm'),client('B-Realm'); local A,B=a.BankLog,b.BankLog
local function row(kind,id,c,from,to,h) return {kind,'A','item:'..id,c,from,to,0,0,0,h or 0} end
raw[1]={row('deposit',100,5,0,0),row('deposit',100,5,0,0),row('withdrawal',101,1,0,0),row('move',102,2,1,2),row('move',103,2,1,3)}
raw[2]={row('move',102,2,1,2)}; raw[3]={row('deposit',104,1,0,0)}
a:Event('GUILDBANKLOG_UPDATE'); eq(#A:Rows(),0,'unsolicited event ignored')
a:Event('GUILDBANKFRAME_OPENED'); a:Run(); eq(query,1,'native visible tab requested'); a:Event('GUILDBANKLOG_UPDATE'); eq(#A:Rows(),5,'all visible transactions, including identical two and private move')
local packet=a.sent[#a.sent]; eq(packet.ch,'GUILD','public live publication'); eq(#packet.d.rows,3,'only public groups'); eq(packet.guard(),true,'valid transmission guard')
for _,r in ipairs(packet.d.rows) do eq(r.item~=103,true,'private move never sent') end
eq(B:Receive(packet.d,a.playerName,'GUILD'),true,'second client merged'); eq(#B:Rows(),4,'peer gets public only'); eq(B:Receive(packet.d,a.playerName,'GUILD'),false,'replay unchanged'); eq(#B:Rows(),4,'replay no duplication')
now=now+120; eq(A:Capture(1),true,'repeat observation'); eq(#A:Rows(),5,'overlapping time dedup preserves multiplicity')
tab=2; a:Event('GUILDBANKBAGSLOTS_CHANGED'); eq(query,2,'tab switch queries'); a:Event('GUILDBANKLOG_UPDATE'); eq(#A:Rows(),5,'move across tabs deduplicated')
tab=3; local before=#a.sent; a:Event('GUILDBANKBAGSLOTS_CHANGED'); a:Event('GUILDBANKLOG_UPDATE'); eq(#A:Rows(),6,'private tab local'); eq(#a.sent,before,'no private traffic')
a:Event('GUILDBANKFRAME_CLOSED'); eq(A:Capture(3),false,'closed bank cannot capture'); eq(#A:Rows(),6,'local archive still visible after verified visit')
local c=client('A-Realm'); c.guild=a.guild; c.charDB=a.charDB; eq(#c.BankLog:Rows(),4,'restart public retained, private hidden until access verified')
c:Event('GUILDBANKFRAME_OPENED'); c:Run(); c:Event('GUILDBANKLOG_UPDATE'); eq(#c.BankLog:Rows(),6,'private restored after native access')
local requestor=client('B-Realm'); eq(requestor.BankLog:Request(),true,'request'); eq(requestor.BankLog:Request(),false,'request cooldown'); local q=requestor.sent[#requestor.sent].d
local sentBefore=#a.sent; eq(A:Receive(q,'B-Realm','GUILD'),true,'request accepted'); a:Run(); eq(#a.sent>sentBefore,true,'history response'); local reply=a.sent[#a.sent]; eq(reply.ch,'WHISPER','targeted history'); eq(reply.target,'B-Realm','target correct'); eq(requestor.BankLog:Receive(reply.d,'A-Realm','WHISPER'),true,'history merged'); eq(#requestor.BankLog:Rows(),4,'old rows from peer')
eq(A:Receive(q,'B-Realm','GUILD'),false,'response cooldown')
local invalid={t='BL_S',g='Other-Realm',p=1,rows=packet.d.rows}; eq(B:Receive(invalid,'A-Realm','GUILD'),false,'wrong guild'); invalid.g=b.guildKey; invalid.p=2; eq(B:Receive(invalid,'A-Realm','GUILD'),false,'stale policy'); invalid.p=1; eq(B:Receive(invalid,'Unknown-Realm','GUILD'),false,'nonmember')
local private={tab=3,kind='deposit',name='A-Realm',item=104,count=1,from=0,to=0,times={{lo=now-20,hi=now}}}; invalid.rows={private}; eq(B:Receive(invalid,'A-Realm','GUILD'),false,'private inbound rejected'); invalid.rows={{tab=1,kind='deposit',name='|cffff0000Fake',item=1,count=1,from=0,to=0,times={{lo=now-20,hi=now}}}}; eq(B:Receive(invalid,'A-Realm','GUILD'),false,'markup rejected')
-- Disabling a public tab revokes queued transmissions and received history.
a.guild.config.publicTabs['1']=nil; a.guild.config.v=2; a:Fire('CONFIG_UPDATED'); eq(packet.guard(),false,'old queued packet forbidden'); eq(a.discarded,true,'queue cleared'); eq(#A:Rows(),2,'revoked shared rows removed; private records local')
visible[3]=false; tab=2; a:Event('GUILDBANKFRAME_OPENED'); a:Run(); a:Event('GUILDBANKLOG_UPDATE'); eq(#A:Rows(),1,'private inaccessible hidden or removed'); a:Event('GUILDBANKFRAME_CLOSED')
members['A-Realm'].rankOrder=3; a:Fire('ROSTER_UPDATED'); eq(#A:Rows(),0,'rank change private isolation')
-- Explicitly opened native money log stays local; no automatic money query.
local gold=client('A-Realm'); tab=1; visible[3]=true; GuildBankFrame={mode='moneylog'}; MAX_GUILDBANK_TABS=8
local moneyRows={{'deposit','A',12345,0,0,0,0},{'withdraw','A',100,0,0,0,0},{'repair','A',42,0,0,0,0}}
function GetNumGuildBankMoneyTransactions() return #moneyRows end
function GetGuildBankMoneyTransaction(i) return unpack(moneyRows[i]) end
gold:Event('GUILDBANKFRAME_OPENED'); query=nil; gold:Run(); eq(query,nil,'no automatic money query'); QueryGuildBankLog(9); gold:Event('GUILDBANKLOG_UPDATE'); eq(#gold.BankLog:Rows(),3,'gold log local'); eq(#gold.sent,0,'gold not transmitted'); for _,r in ipairs(gold.BankLog:Rows()) do eq(r.tab,0,'money tab'); eq(r.private,true,'money local marker') end
QueryGuildBankLog(9); gold:Event('GUILDBANKLOG_UPDATE'); eq(#gold.BankLog:Rows(),3,'gold dedup'); gold:Event('GUILDBANKFRAME_CLOSED'); GuildBankFrame=nil
local goldRow={tab=0,kind='deposit',name='A-Realm',item=0,count=12345,from=0,to=0,times={{lo=now-20,hi=now}}}; invalid.rows={goldRow}; eq(B:Receive(invalid,'A-Realm','GUILD'),false,'gold wire rejected')
-- Expired history cannot be revived by peers.
now=now+29*86400; B:Prune(); eq(#B:Rows(),0,'four week purge'); eq(B:Receive(packet.d,'A-Realm','GUILD'),false,'expired packet rejected')
local diag=A:Diagnostics(); eq(diag.queryAPI,true,'query API detected'); eq(diag.itemAPI,true,'item API detected'); eq(diag.merges>0,true,'public merge counted'); eq(diag.orphanEvents>0,true,'orphan log counted'); eq(diag.itemCaptures>0,true,'capture attempts counted'); print('PASS: '..n..' bank log assertions')
