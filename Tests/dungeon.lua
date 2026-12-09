-- Mocked network, two clients; no game UI needed.
local now=1000000
function GetServerTime() return now end
function GetTime() return now end
function UnitLevel() return 40 end
local names={['Leader-Realm']={online=true,level=40},['Applicant-Realm']={online=true,level=40},['Other-Realm']={online=true,level=40},['Low-Realm']={online=true,level=10}}
local clients,packets={},{}
local function client(name)
 local OH={playerName=name,guild={},listeners={}}
 function OH:NewModule(n) local m={} self[n]=m return m end
 function OH:Fire(k,...) for _,f in ipairs(self.listeners[k] or {}) do f(...) end end
 function OH:Listen(k,f) self.listeners[k]=self.listeners[k] or {} table.insert(self.listeners[k],f) end
 function OH:RegisterEvent() end
 function OH.Every() end
 OH.Roster={Get=function(_,n) return names[n] end}
 for _,p in ipairs({'Core/Util.lua','Core/Validation.lua','Core/Serialize.lua','Modules/DungeonBrowser.lua'}) do assert(loadfile(p))('Ordenshalle',OH) end
 OH.Sync={Send=function(_,data,channel,target) packets[#packets+1]={from=name,data=OH.Serialize.Decode(OH.Serialize.Encode(data)),channel=channel,target=target}; return true end}
 OH.DungeonBrowser:OnInit(); clients[name]=OH; return OH.DungeonBrowser
end
local function deliver()
 while #packets>0 do local p=table.remove(packets,1); for n,c in pairs(clients) do if n~=p.from and (p.channel=='GUILD' or p.target==n) then c.DungeonBrowser:Receive(p.data.t,p.data,p.from,p.channel) end end end
end
local L,A,O,low=client('Leader-Realm'),client('Applicant-Realm'),client('Other-Realm'),client('Low-Realm')
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
eq(L:Create({},'T',30,50,2,1,''),false,'no dungeon')
eq(L:Create({'A'},'X',30,50,2,1,''),false,'invalid role')
eq(L:Create({'A'},'T',50,30,2,1,''),false,'invalid levels')
eq(L:Create({'A','B'},'T',30,50,2,1,'test'),true,'create'); deliver()
eq(L:Create({'A'},'T',30,50,2,1,''),false,'one listing')
eq(A.listings['Leader-Realm'].dungeons[2],'B','broadcast received')
eq(A:Apply('Leader-Realm','T'),false,'tank filled')
eq(A:Apply('Leader-Realm','H'),true,'apply'); eq(A:Apply('Leader-Realm','H'),false,'duplicate blocked'); deliver()
eq(L.pending['Applicant-Realm'].role,'H','host receives application')
eq(L:Decide('Applicant-Realm',true),true,'accepted'); deliver()
eq(A.applications['Leader-Realm'].status,'Angenommen','accept result')
eq(A.listings['Leader-Realm'].members['Applicant-Realm'],'H','member propagated')
eq(O:Apply('Leader-Realm','H'),false,'healer filled')
L:Receive('DA',{id=L.own.id,role='D'},'Low-Realm','WHISPER'); eq(L.pending['Low-Realm'],nil,'low level rejected')
L:Receive('DA',{id=L.own.id,role='D'},'Other-Realm','GUILD'); eq(L.pending['Other-Realm'],nil,'wrong channel rejected')
A:Withdraw('Leader-Realm'); deliver(); eq(L.own.members['Applicant-Realm'],nil,'withdraw frees slot')
eq(O:Apply('Leader-Realm','H'),true,'new application'); deliver(); eq(L:Decide('Other-Realm',false),true,'decline'); deliver(); eq(O.applications['Leader-Realm'].status,'Abgelehnt','decline result')
local old=L.own; L:Close(); deliver(); eq(A.listings['Leader-Realm'].closed,true,'close propagated'); A:Receive('DL',{r=old},'Leader-Realm','GUILD'); eq(A.listings['Leader-Realm'].closed,true,'old state cannot reopen')
eq(L:Create({'C'},'D',30,50,2,1,''),true,'recreate'); deliver(); A:Receive('DL',{r=old},'Leader-Realm','GUILD'); eq(A.listings['Leader-Realm'].dungeons[1],'C','retired state rejected')
local fresh=client('Late-Realm'); names['Late-Realm']={online=true,level=40}; now=now+6; fresh:Query(); deliver(); eq(fresh.listings['Leader-Realm'].dungeons[1],'C','late discovery')
now=now+181; fresh:Tick(); eq(fresh.listings['Leader-Realm'],nil,'expiry')
clients['Leader-Realm']:Fire('GUILD_LEFT'); eq(L.own,nil,'guild leave clears listing')
print('PASS: '..count..' dungeon assertions')
