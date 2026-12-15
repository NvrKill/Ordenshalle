-- Exercise author publication and historical retrieval via the real protocol-3 transport.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1700000000; function GetServerTime() return now end; function GetTime() return now end; function GetRealmName() return 'Realm' end; function IsInGuild() return true end
local names={['Agent Pencils-Realm']={name='Agent Pencils-Realm',rankOrder=3,online=true},['Other Member-Realm']={name='Other Member-Realm',rankOrder=3,online=true},['Hildeguard Maidenschild-Realm']={name='Hildeguard Maidenschild-Realm',rankOrder=3,online=true}}
local frames,active,status={},nil,0; local dual=false
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,SendAddonMessage=function(p,text,c,t) if status==0 then frames[#frames+1]={p,text,c,t,active} end; if dual then return status==0,status end; return status end}
C_Timer={NewTicker=function() return {Cancel=function() end} end}
C_Item={GetItemInfoInstant=function(v) if v=='Thorium Bar' then return 123 end end}
local function client(name)
 local OH={guildKey='Guild-Realm',guild={},playerName=name,events={}}
 function OH:NewModule(n) self[n]={}; return self[n] end; function OH:RegisterEvent() end; function OH:Listen() end; function OH:Fire() end; function OH.Every() end; function OH.SafeCall(f,...) return f(...) end
 OH.Roster={IsLoaded=function() return true end,Get=function(_,n) return names[n] end,All=function() return {names['Agent Pencils-Realm'],names['Other Member-Realm'],names['Hildeguard Maidenschild-Realm']} end}
 function OH.Roster:CanWhisper(n) local m=self:Get(n); return m~=nil and m.online==true end
 OH.Permissions={Scoped=function() return false end,MeScoped=function() return false end}
 for _,p in ipairs({'Core/Util.lua','Core/Serialize.lua','Core/Comm.lua','Modules/Economy.lua'}) do assert(loadfile(p))('Ordenshalle',OH) end
 OH.Economy:OnInit(); return OH
end
local a,b=client('Agent Pencils-Realm'),client('Other Member-Realm')
local function as(oh) active=oh.playerName end
local function deliver(from,to)
 local batch=frames; frames={}; as(to)
 for _,f in ipairs(batch) do if f[5]==from.playerName then to.Comm._receive(f[1],f[2],f[3],f[5]) end end
end
local E=a.Economy; as(a)
eq(E.ItemID('Thorium Bar'),123,'resolved item name'); eq(E.ItemID('unknown'),nil,'unknown name'); eq(E.ItemID('2.5'),nil,'invalid ID'); eq(E.ItemID('|cffffffff|Hitem:123:0|h[Thorium Bar]|h|r'),123,'item hyperlink')
local ok,why=E:Save('order',{qty=2,status='OPEN'}); eq(ok,false,'missing item'); eq(why,'EC_ERR_ITEM','missing item reason')
-- Reproduce the screenshot, including the optional multiword crafter.
status=9; dual=true; ok,why=E:Save('order',{item=2870,qty=1,status='OPEN',crafter='Hildeguard Maidenschild',note='Nur gegen Mats'})
eq(ok,true,'native failure does not block local save'); eq(why,'EC_PUBLIC_PENDING','native failure reason'); eq(#E:List('order'),1,'local record retained'); eq(E:PendingCount(),1,'outbox persisted'); eq(E.lastSendReason,'API_9','final API enum retained'); eq(#frames,0,'no native acceptance'); eq(E:List('order')[1].r.crafter,'Hildeguard Maidenschild-Realm','multiword crafter retained')
-- Simulate reload: restore the persisted guild store, not runtime queue state.
local old=a.guild; a=client(a.playerName); a.guild=old; E=a.Economy; as(a); E:OnGuildReady()
eq(E:PendingCount(),1,'pending survives reload'); status=0; local tried,queued=E:RetryPending(); eq(tried,1,'retry attempted'); eq(queued,1,'retry queued'); eq(E:PendingCount(),0,'native accepted'); deliver(a,b); eq(#b.Economy:List('order'),1,'peer receives retry'); eq(b.Economy:List('order')[1].r.item,2870,'peer receives exact item'); eq(b.Economy:List('order')[1].r.note,'Nur gegen Mats','peer receives exact note')
local d={item=123,qty=2,status='OPEN',crafter='',note=string.rep('x',160)}
eq(E:Save('order',d,1),true,'ordinary member edits order'); eq(#E:List('order'),1,'local order visible'); deliver(a,b); eq(#b.Economy:List('order'),1,'peer receives publication'); eq(b.Economy:List('order')[1].owner,a.playerName,'multiword owner retained')
b.guild={}; as(b); eq(b.Economy:Request(),true,'historical request'); deliver(b,a); deliver(a,b); eq(#b.Economy:List('order'),1,'historical order received'); eq(b.Economy:List('order')[1].r.qty,2,'quantity retained'); ok,why=b.Economy:Request(); eq(ok,false,'cooldown'); eq(why,'EC_SYNC_RECENT','specific cooldown status')
-- Async failure after a throttled queue; retain latest revision and retry it only.
as(a); status=3; eq(E:Save('order',{item=2870,qty=2,status='OPEN'},1),true,'queued edit saved'); eq(E:PendingCount(),1,'throttled pending'); eq(E:Save('order',{item=2870,qty=3,status='OPEN'},1),true,'newer edit saved'); eq(E:PendingCount(),1,'one latest revision pending'); status=9; now=now+100; a.Comm._pump(); eq(E:PendingCount(),1,'async native rejection retained'); eq(E.lastSendReason,'API_9','async code retained'); status=0; E:RetryPending(); deliver(a,b); eq(b.Economy:List('order')[1].r.qty,3,'only newest revision received')
-- A failed deletion must persist the tombstone and not resurrect the order.
as(a); status=9; local removed,reason=E:Delete('order',1); eq(removed,true,'local deletion retained'); eq(reason,'EC_PUBLIC_PENDING','delete pending feedback'); eq(#E:List('order'),0,'locally removed'); eq(E:PendingCount(),1,'tombstone pending'); status=0; E:RetryPending(); deliver(a,b); eq(#b.Economy:List('order'),0,'peer receives tombstone'); eq(E:PendingCount(),0,'tombstone submitted')
print('PASS: '..count..' economy transport assertions')
