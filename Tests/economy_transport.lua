-- Exercise author publication and historical retrieval via the real protocol-3 transport.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1700000000; function GetServerTime() return now end; function GetTime() return now end; function GetRealmName() return 'Realm' end; function IsInGuild() return true end
local names={['Agent Pencils-Realm']={name='Agent Pencils-Realm',rankOrder=3},['Other Member-Realm']={name='Other Member-Realm',rankOrder=3}}
local frames,active,status={},nil,0
C_ChatInfo={RegisterAddonMessagePrefix=function() return true end,SendAddonMessage=function(p,text,c,t) if status==0 then frames[#frames+1]={p,text,c,t,active} end; return status end}
C_Timer={NewTicker=function() return {Cancel=function() end} end}
C_Item={GetItemInfoInstant=function(v) if v=='Thorium Bar' then return 123 end end}
local function client(name)
 local OH={guildKey='Guild-Realm',guild={},playerName=name,events={}}
 function OH:NewModule(n) self[n]={}; return self[n] end; function OH:RegisterEvent() end; function OH:Listen() end; function OH:Fire() end; function OH.Every() end; function OH.SafeCall(f,...) return f(...) end
 OH.Roster={IsLoaded=function() return true end,Get=function(_,n) return names[n] end,All=function() return {names['Agent Pencils-Realm'],names['Other Member-Realm']} end}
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
status=5; ok,why=E:Save('order',{item=123,qty=2,status='OPEN'}); eq(ok,false,'native failure'); eq(why,'EC_ERR_SEND','native failure reason'); eq(#E:List('order'),0,'no false success'); status=0
local d={item=123,qty=2,status='OPEN',crafter='',note=string.rep('x',160)}
eq(E:Save('order',d),true,'ordinary member creates order'); eq(#E:List('order'),1,'local order visible'); deliver(a,b); eq(#b.Economy:List('order'),1,'peer receives publication'); eq(b.Economy:List('order')[1].owner,a.playerName,'multiword owner retained')
b.guild={}; as(b); eq(b.Economy:Request(),true,'historical request'); deliver(b,a); deliver(a,b); eq(#b.Economy:List('order'),1,'historical order received'); eq(b.Economy:List('order')[1].r.qty,2,'quantity retained'); ok,why=b.Economy:Request(); eq(ok,false,'cooldown'); eq(why,'EC_SYNC_RECENT','specific cooldown status')
print('PASS: '..count..' economy transport assertions')
