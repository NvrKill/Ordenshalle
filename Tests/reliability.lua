-- v2.0.4: cross-locale presence, profession records, manual sync, map and toasts.
local OH={version='2.0.4',guildKey='Guild-Realm',playerName='Self-Realm',settings={language='enUS',map={share=false,world=true,minimap=false},herald={login=true,logout=false,ding=true,sound=false}},guild={members={},snapshot={},records={},recipes={},events={},eventKeys={},onotes={},linkEntries={}}}
local now=1000000; function GetTime() return now end; function GetServerTime() return now end; function GetRealmName() return 'Realm' end
local n=0; local function eq(a,b,label) n=n+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local events,listeners,timers,tickers={},{},{},{}
function OH:NewModule(name) local m={}; self[name]=m; return m end
function OH:RegisterEvent(name,fn) events[name]=events[name] or {}; table.insert(events[name],fn) end
function OH:Listen(name,fn) listeners[name]=listeners[name] or {}; table.insert(listeners[name],fn) end
function OH:Fire(name,...) for _,f in ipairs(listeners[name] or {}) do f(...) end end
local function event(name,...) for _,f in ipairs(events[name] or {}) do f(name,...) end end
function OH.After(delay,fn) timers[#timers+1]={at=now+delay,fn=fn} end
function OH.Debounce(_,_,fn) fn() end
function OH.Every(_,fn) tickers[#tickers+1]=fn; return {Cancel=function() end} end
function OH.SafeCall(fn,...) return pcall(fn,...) end
local function advance(sec) now=now+sec; local before=timers; timers={}; for _,t in ipairs(before) do if t.at<=now then t.fn() else timers[#timers+1]=t end end end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Serialize.lua'); load('Core/Validation.lua')
local data={{name='Self',presence=1,guildRankOrder=3,profession1ID=164,profession1Name='Blacksmithing',profession1Rank=1},{name='Peer',presence=3,guildRankOrder=3,profession1ID=164,profession1Name='Schmiedekunst',profession1Rank=1},{name='Third',presence=1,guildRankOrder=3,profession1ID=197}}
C_Club={GetGuildClubId=function() return 1 end,GetClubMembers=function() return {1,2,3} end,GetMemberInfo=function(_,id) return data[id] end}
local requests=0; C_GuildInfo={GuildRoster=function() requests=requests+1 end}
load('Core/Roster.lua'); local R=OH.Roster
local login,logout=0,0; OH:Listen('MEMBER_ONLINE',function() login=login+1 end); OH:Listen('MEMBER_OFFLINE',function() logout=logout+1 end)
R:Rebuild(); eq(R:Count(),3,'initial roster'); eq(login,0,'no startup spam'); eq(R:OnlineCount(),2,'initial online count')
ERR_FRIEND_ONLINE_SS='|Hplayer:%s|h[%s]|h has come online.'; ERR_FRIEND_OFFLINE_S='%s has gone offline.'
event('CHAT_MSG_SYSTEM','|Hplayer:Peer|h[Peer]|h has come online.'); eq(login,1,'English system fallback'); eq(R:OnlineCount(),3,'presence applied')
event('CLUB_MEMBER_PRESENCE_UPDATED',1,2,1); eq(login,1,'duplicate system and club event suppressed'); R:Rebuild(); eq(R:OnlineCount(),3,'stale roster cannot undo immediate event')
data[2].presence=1; advance(6); data[2].presence=0; R:Rebuild(); eq(R:OnlineCount(),3,'unknown presence retains last known state'); eq(logout,0,'unknown is not logout')
ERR_FRIEND_OFFLINE_S='%s ist jetzt offline.'; event('CHAT_MSG_SYSTEM','Peer ist jetzt offline.'); eq(logout,1,'German system fallback'); eq(R:OnlineCount(),2,'offline count')
event('CHAT_MSG_SYSTEM','NonMember ist jetzt offline.'); eq(logout,1,'nonmember ignored'); event('CHAT_MSG_SYSTEM','Peer ist jetzt offline.'); eq(logout,1,'duplicate logout suppressed')
local selfRow=data[1]; data[1]=nil; R:Rebuild(); eq(R:Get('Self-Realm')~=nil,true,'temporary missing self does not wipe roster'); data[1]=selfRow
local sent,handlers={},{}; local failHello=false; local delayHello=false; local completion
OH.Comm={Send=function(_,prefix,msg,channel,target,urgent,done,guard)
 sent[#sent+1]={prefix=prefix,msg=msg,channel=channel,target=target,guard=guard}; if done then if msg.t=='H' and delayHello then completion=done else done(not (msg.t=='H' and failHello)) end end; return true
end,Register=function(_,p,f) handlers[p]=f end,Pending=function() return 0 end,DiscardKind=function() end}
OH.Guild={IsOfficer=function() return false end,IsGuildMaster=function() return false end,AmIGuildMaster=function() return false end}
load('Core/Permissions.lua'); load('Core/Sync.lua'); OH.Sync:OnInit(); local S=OH.Sync
local moduleRequests=0; for _,m in ipairs({'Economy','Management','RaidEvents','Community'}) do OH[m]={Request=function() moduleRequests=moduleRequests+1; return true end} end
local ok,why=S:Manual(); eq(ok,true,'manual sync accepted'); eq(why,'SYNC_DISCOVERING','discovery status'); eq(moduleRequests,4,'manual requests public module data')
ok,why=S:Manual(); eq(ok,false,'second discovery not duplicated'); eq(why,'SYNC_BUSY','busy status');
S._onMessage({t='I',pv=3,ver='2.0.4',n=1},'Third-Realm','WHISPER'); advance(9); eq(S.discoveryState,'SYNC_PARTNERS','peer found'); eq(S.partner,'Third-Realm','correct peer'); advance(1); eq(sent[#sent].msg.t,'Q','digest requested')
-- A known online peer is still usable if discovery replies are lost.
S:Hello(); advance(9); eq(S.partner,'Third-Realm','known online fallback'); advance(1)
S:OnGuildLeft(); failHello=true; ok,why=S:Hello(); eq(ok,false,'failed native send'); eq(why,'SYNC_SEND_FAILED','failed status'); failHello=false
S:OnGuildLeft(); delayHello=true; ok,why=S:Hello(); eq(ok,true,'queued hello'); advance(10); eq(S.discoveryState,'SYNC_DISCOVERING','discovery not timed from queue insertion'); completion(true); advance(9); eq(S.discoveryState,'SYNC_NO_PEERS','no peers status after send'); delayHello=false
-- Receive a German profile over the real Sync decoder/validator and group by canonical profession ID.
S._onMessage({t='B',pv=3,o='Peer-Realm',r={v=now,pf={{id=164,n='Schmiedekunst',r=200,m=300}}}},'Peer-Realm','GUILD')
eq(OH.guild.records['Peer-Realm'].pf[1].r,200,'peer profession bundle accepted')
load('Modules/Professions.lua'); local P=OH.Professions
for _,locale in ipairs({'enUS','deDE'}) do
 OH.settings.language=locale; OH.InitLanguage(); local overview=P:Overview(); eq(#overview,2,locale..' two professions'); eq(overview[1].id,164,locale..' group by ID'); eq(#overview[1].members,2,locale..' both crafters'); eq(overview[1].name,locale=='enUS' and 'Blacksmithing' or 'Schmiedekunst',locale..' display name'); eq(overview[1].members[1].rank,200,locale..' synced rank'); eq(overview[2].id,197,locale..' missing native label supported')
end
-- Normalized zone coordinates suffice for world map; UnitPosition is optional.
function IsInInstance() return false end; function UnitPosition() return nil end
C_Map={GetBestMapForUnit=function() return 1 end,GetPlayerMapPosition=function() return {GetXY=function() return .25,.75 end} end,GetMapInfo=function() return {name='Test zone'} end}
load('Modules/Map.lua'); local M=OH.Map; M:OnInit()
local before=#sent; M:SettingsChanged(); eq(#sent,before,'no location without consent')
OH.settings.map.share=true; M:SettingsChanged(); local packet=sent[#sent]; eq(packet.prefix,'GildenhalleP3','map prefix stable'); eq(packet.msg.m,1,'map-only location sent'); eq(packet.msg.x,.25,'normalized coordinate sent'); eq(packet.msg.X,nil,'no invented absolute coordinates'); eq(packet.guard(),true,'consented queued position')
OH.settings.map.share=false; M:SettingsChanged(); eq(packet.guard(),false,'queued position blocked after opt-out'); eq(sent[#sent].msg.off,true,'revocation sent')
-- World map loads later: verify provider creates a pin with the normalized coordinates.
MapCanvasPinMixin={}; MapCanvasDataProviderMixin={}; function Mixin(to,from) for k,v in pairs(from) do to[k]=v end end; function CreateFromMixins(m) local out={}; Mixin(out,m); return out end
local pins={}; WorldMapFrame={GetMapID=function() return 1 end,IsShown=function() return true end,RemoveAllPinsByTemplate=function() pins={} end,AcquirePin=function(_,template,name,pos,x,y) pins[#pins+1]={template,name,x,y} end,AddDataProvider=function(self,p) self.provider=p; p.GetMap=function() return self end end,HookScript=function() end}
handlers.GildenhalleP3({m=1,x=.3,y=.6},'Peer-Realm','GUILD'); advance(1); eq(#pins,1,'map-only pin rendered'); eq(pins[1][3],.3,'pin x'); eq(pins[1][4],.6,'pin y'); local count,status,provider=M:Status(); eq(count,1,'map diagnostic count'); eq(provider,true,'late provider ready')
handlers.GildenhalleP3({m=1,x=.4,y=.5,X=120,Y=150,i=0},'Third-Realm','GUILD'); advance(1); eq(#pins,2,'legacy full packet still accepted'); eq(M.positions['Third-Realm'].X,120,'legacy radar coordinate retained'); handlers.GildenhalleP3({off=true},'Peer-Realm','GUILD'); advance(1); eq(#pins,1,'revocation removes pin'); handlers.GildenhalleP3({m=1,x=2,y=.4},'Peer-Realm','GUILD'); advance(1); eq(#pins,1,'invalid position rejected')
-- Login toast queue: four rapid arrivals must not evict each other, even when hidden temporarily.
local frames={}; local W={}
function W:SetScript(k,f) self[k]=f end; function W:CreateTexture() return setmetatable({},{__index=W}) end; W.CreateFontString=W.CreateTexture
function W:SetText(t) self.text=t end; function W:IsShown() return self.shown end; function W:Show() self.shown=true end
function W:Hide() self.shown=false; if self.OnHide then self:OnHide() end end
for _,k in ipairs({'SetSize','SetPoint','SetFrameStrata','SetBackdrop','SetJustifyH','EnableMouse','ClearAllPoints','SetAtlas','SetTexture','SetAlpha'}) do W[k]=function() end end
function CreateFrame() local f=setmetatable({shown=true},{__index=W}); frames[#frames+1]=f; return f end
UIParent={}; OH.UI={NameText=function(_,name) return name end,EmblemTexture=function() return 'icon' end}; OH.Players={MainOf=function(_,name) return name end}; OH.Profile={Comment=function() return nil end}; local allowed=false; OH.Immersion={CanToast=function() return allowed end,Settings=function() return {toasts=true,duration=5} end}; OH.Community=nil
load('Modules/Herald.lua'); OH.Herald:OnInit(); local tick=tickers[#tickers]
for _,name in ipairs({'A-Realm','B-Realm','C-Realm','D-Realm'}) do OH:Fire('MEMBER_ONLINE',name) end; eq(#frames,0,'login alerts deferred when hidden'); allowed=true; tick(); eq(#frames,4,'anchor and three visible toasts'); local function visible() local out=0; for _,f in ipairs(frames) do if f.title and f.shown then out=out+1 end end; return out end
eq(visible(),3,'three active without eviction'); now=now+6; for _,f in ipairs(frames) do if f.title and f.shown then f:OnUpdate() end end; tick(); eq(visible(),1,'fourth login displayed after earlier toasts expire')
print('PASS: '..n..' reliability assertions')
