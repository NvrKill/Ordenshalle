-- Offline widget contract: actual UI callbacks, no client rendering.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1700000000; function GetServerTime() return now end; function GetRealmName() return 'Realm' end; date=os.date
local OH={guildKey='Guild-Realm',guild={},charDB={},settings={language='enUS'},playerName='GM',sent={}}
function OH:NewModule(n) local m={}; self[n]=m; return m end
function OH:Fire() end
local names={GM={name='GM',rankOrder=1},Officer={name='Officer',rankOrder=2},Member={name='Member',rankOrder=3}}
OH.Roster={IsLoaded=function() return true end,Get=function(_,n) return names[n] end}
OH.Guild={IsOfficer=function(_,n) return names[n] and names[n].rankOrder<=2 end,IsGuildMaster=function(_,n) return n=='GM' end,AmIGuildMaster=function() return OH.playerName=='GM' end,NumRanks=function() return 3 end,RankName=function(_,r) return 'Rank '..r end}
OH.Comm={Send=function(_,p,d,ch) OH.sent[#OH.sent+1]={p,d,ch}; return true end,Pending=function() return 0 end}
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
for _,p in ipairs({'Core/Util.lua','Core/Serialize.lua','Core/Localization.lua','Localization/enUS.lua','Localization/deDE.lua','Core/Permissions.lua','Modules/Management.lua','Modules/Economy.lua','Modules/RaidEvents.lua','Core/AdminSync.lua'}) do load(p) end
OH.Permissions.ServerOfficer=function() return OH.playerName~='Member' end
local A=OH.AdminSync; local widgets={}; local W={}
local function widget(kind,parent,text) local f=setmetatable({kind=kind,parent=parent,text=text or '',shown=true},{__index=W}); widgets[#widgets+1]=f; return f end
function W:SetText(v) self.text=v end; function W:SetShown(v) self.shown=v end; function W:SetSelected(v) self.selected=v end
for _,k in ipairs({'SetPoint','SetWidth','SetHeight','SetWordWrap','SetJustifyH'}) do W[k]=function() end end
local UI={}; OH.UI=UI
function UI:RegisterTab(def) self.def=def end
function UI.Text(p,t) return widget('text',p,t) end
function UI.FlatButton(p,t,w,h,fn) local f=widget('button',p,t); f.click=fn; return f end
StaticPopupDialogs={}; local popup
function StaticPopup_Show(id,a,b,data) popup={id=id,data=data} end
local function active(label) for _,w in ipairs(widgets) do if w.kind=='button' and w.shown and w.text==label then return w end end end
local function click(label) local w=assert(active(label),'Missing button '..label); w.click(w) end
local function textHas(s) for _,w in ipairs(widgets) do if w.kind=='text' and w.shown and w.text:find(s,1,true) then return true end end return false end
load('UI/AdminSyncTab.lua'); eq(UI.def.name,'adminsync','tab'); local p=widget('panel'); UI.def.build(p); UI.def.refresh(p)
eq(active('Publish snapshot')~=nil,true,'GM publish visible'); eq(active('Request snapshot'),nil,'GM no request'); eq(textHas('native officer channel'),true,'privacy warning'); click('Treasury'); click('Treasury: Legacy edit / no view'); eq(A:Policy().rows['2'].treasury,true,'grant UI'); eq(active('Treasury: Allow view / legacy edit')~=nil,true,'grant displayed');
local ledger=OH.Economy:LedgerStore().ledger; ledger[1]={id=1,kind='DONATION',person='Officer',amount=10000,project='',note='secret',at=now}; click('Publish snapshot'); eq(popup.id,'OH_AS_PUBLISH','confirmation required'); eq(A:Get('treasury'),nil,'not sent before confirmation'); StaticPopupDialogs[popup.id].OnAccept(nil,popup.data); UI.def.refresh(p); eq(#A:Get('treasury').rows,1,'confirmed publication'); eq(textHas('1.0000 g'),true,'balance rendered'); eq(textHas('secret'),false,'no private note');
local data=OH.sent[#OH.sent][2]; local policy=A:Policy(); OH.playerName='Officer'; OH.charDB={}; UI.def.refresh(p); eq(active('Publish snapshot'),nil,'officer cannot publish'); eq(active('Request snapshot')~=nil,true,'officer request'); eq(A:Receive(data,'GM','OFFICER'),true,'receive'); UI.def.refresh(p); eq(textHas('1.0000 g'),true,'read-only balance'); eq(active('Clear local copy')~=nil,true,'clear local visible'); click('Clear local copy'); eq(A:Get('treasury'),nil,'clear action'); click('Request snapshot'); eq(OH.sent[#OH.sent][2].t,'AS_Q','request action');
OH.playerName='Member'; UI.def.refresh(p); eq(active('Request snapshot'),nil,'member no request'); eq(textHas('No access'),true,'no access message'); eq(textHas('1.0000 g'),false,'no stale balance'); OH.playerName='GM'; UI.def.refresh(p); click('Publish empty snapshot'); eq(popup.data.clear,true,'empty confirmation'); OH.guildKey='Another'; OH.guild={}; StaticPopupDialogs[popup.id].OnAccept(nil,popup.data); UI.def.refresh(p); eq(A:Get('treasury'),nil,'stale confirmation blocked'); eq(textHas('1.0000 g'),false,'guild change clears view'); print('PASS: '..count..' admin sync UI assertions')
