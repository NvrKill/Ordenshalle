-- Offline shell contract checks. Mocked frames do not prove actual client rendering.
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={media='Media/',charDB={},settings={language='enUS',map={share=false}},playerName='Main',version='1.2.0',guild={records={},events={}},listeners={},events={}}
function OH:NewModule(n) local m={} self[n]=m return m end
function OH:Listen(k,f) self.listeners[k]=self.listeners[k] or {}; table.insert(self.listeners[k],f) end
function OH:RegisterEvent(k,f) self.events[k]=f end
function OH.SafeCall(f,...) f(...); return true end
function OH.Debounce(_,_,f) f() end
function OH.After(_,f) f() end
local frames={}; local W={}
local function widget(parent,name)
 local f=setmetatable({parent=parent,name=name,shown=true,width=1040,height=500,scripts={},text='',points={}}, {__index=W})
 frames[#frames+1]=f; return f
end
function W:SetText(s) self.text=s end
function W:GetText() return self.text end
function W:SetPoint(...) self.points[#self.points+1]={...} end
function W:ClearAllPoints() self.points={} end
function W:GetPoint() return 'CENTER',UIParent,'CENTER',0,0 end
function W:SetWidth(v) self.width=v end
function W:SetHeight(v) self.height=v end
function W:SetSize(w,h) self.width=w; self.height=h end
function W:GetWidth() return self.width end
function W:GetHeight() return self.height end
function W:SetScale(v) self.scale=v end
function W:SetColorTexture(...) self.color={...} end
function W:SetTextColor(...) self.color={...} end
function W:SetTexture(t) self.texture=t end
function W:SetScript(k,f) self.scripts[k]={f} end
function W:HookScript(k,f) self.scripts[k]=self.scripts[k] or {}; table.insert(self.scripts[k],f) end
function W:Run(k,...) for _,f in ipairs(self.scripts[k] or {}) do f(self,...) end end
function W:SetShown(v) if self.shown==v then return end; self.shown=v; self:Run(v and 'OnShow' or 'OnHide') end
function W:IsShown() return self.shown end
function W:GetParent() return self.parent end
function W:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function W:Show() self:SetShown(true) end
function W:Hide() self:SetShown(false) end
function W:CreateTexture() return widget(self) end
function W:CreateFontString() return widget(self) end
function W:HasFocus() return self.focus==true end
function W:ClearFocus() local was=self.focus; self.focus=false; if was then self:Run('OnEditFocusLost') end end
function W:Refresh() self.refreshed=true end
function W:StartMoving() self.moving=true end
function W:StartSizing() self.sizing=true end
function W:StopMovingOrSizing() self.moving=false; self.sizing=false end
function W:SetResizeBounds(...) self.bounds={...} end
function W:SetAllPoints(p) self.all=p end
for _,k in ipairs({'SetFrameStrata','SetToplevel','SetMovable','EnableMouse','SetClampedToScreen','RegisterForDrag','SetJustifyH','SetWordWrap','SetResizable','SetNormalTexture','SetHighlightTexture','SetPushedTexture'}) do W[k]=function() end end
UIParent=widget(nil,'UIParent'); UIParent:SetSize(1920,1080); UISpecialFrames={}; tinsert=table.insert; SlashCmdList={}
function CreateFrame(_,name,parent) local f=widget(parent,name); if name then _G[name]=f end; return f end
local faction='Alliance'; function UnitFactionGroup() return faction end
local UI={}; OH.UI=UI
function UI.Label(p,t) local f=widget(p); f:SetText(t); return f end
function UI.Tooltip(f,t) f.tip=t end
function UI.Search(p,w,fn) local f=widget(p); f:SetWidth(w); f.change=fn; return f end
function UI.Section(p,t) return UI.Label(p,t) end
function UI.Check(p,t,get,set) local f=UI.Label(p,t); f.get=get; f.set=set; return f end
function UI.ChoiceMenu(_,_,_,_,pick) UI.pick=pick end
OH.Util={Trim=function(s) return (s:gsub('^%s+',''):gsub('%s+$','')) end,Lower=function(s) return s:lower() end,SearchKey=function(s) return s:lower() end,Contains=function(s,q) return s:lower():find(q,1,true)~=nil end,ShortName=function(s) return s end,Colored=function(s) return tostring(s) end,Accessible=function() return true end,Count=function(t) local n=0 for _ in pairs(t) do n=n+1 end return n end,Now=function() return 1000 end,Ago=function() return 'now' end}
OH.Guild={name='Test Guild',Config=function() return {} end}; local members={{name='Main',online=true},{name='Alt',online=false}}
OH.Roster={All=function() return members end,Get=function(_,n) for _,m in ipairs(members) do if m.name==n then return m end end end,OnlineCount=function() return 1 end,Count=function() return 2 end,Request=function() end}
OH.Players={Count=function() return 1 end}; OH.Sync={pending={},peers={}}
OH.Statistics={Collect=function(_,mode) return {players=OH.guild and 1 or 0,total=OH.guild and 2 or 0,online=OH.guild and 1 or 0,roles=OH.guild and {T=1,H=1,['?']=1} or {}} end}
OH.DungeonBrowser={TTL=180,listings={Main={at=950,dungeons={'Gnomeregan'},members={Main='T'}},Alt={at=700,dungeons={'Uldaman'},members={Alt='H'}},Closed={at=999,closed=true}},Counts=function() return {T=1,H=0,D=0} end}
function OH.DungeonBrowser.Slots(r) return OH.Util.Count(r.members or {})+OH.Util.Count(r.party or {})+(r.outside or 0) end
OH.Chronicle={Text=function(_,e) return e.n end}; OH.ProfileEditor={Open=function() end}
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Localization.lua'); for _,e in ipairs(OH.LanguageChoices) do if e[1]~='auto' then load('Localization/'..e[1]..'.lua') end end; OH.InitLanguage()
load('UI/Theme.lua'); load('UI/Focus.lua'); load('UI/Main.lua'); load('UI/Dashboard.lua'); load('UI/AppearanceTab.lua')
local officer=true
for _,d in ipairs({{'members','Mitglieder'},{'players','Spieler & Twinks'},{'statistics','Übersicht'},{'dungeons','Dungeonbrowser'},{'chronicle','Chronik'},{'bank','Gildenbank'},{'professions','Berufe'},{'officers','Offiziere'},{'sync','Sync'},{'options','Optionen'}}) do
 local id=d[1]; UI:RegisterTab({name=id,label=d[2],visible=id=='officers' and function() return OH.guild~=nil and officer end or id=='dungeons' and function() return OH.guild~=nil end or nil,build=function(p) p.built=true end,refresh=function(p) p.refreshed=true end})
end
-- Load the production bank history definition for integration with the real main shell.
function UI.Button(parent,text,width,fn) return UI.FlatButton(parent,text,width,22,fn) end
function UI.List(parent,opts)
 local l={frame=widget(parent),opts=opts,items={}}
 function l:SetPoint(...) self.frame:SetPoint(...) end
 function l:SetItems(items) self.items=items end
 return l
end
local logRequests=0
OH.BankLog={Rows=function() return {} end,Request=function() logRequests=logRequests+1 end,AccessStamp=function() return 'access' end}
load('UI/BankLogTab.lua')
local function def(n) for _,d in ipairs(UI.tabs) do if d.name==n then return d end end end
local function active(n) return def(n).panel~=nil and def(n).panel:IsShown() end
local function clickTip(t) for _,f in ipairs(frames) do if f.tip==t then f:Run('OnClick'); return end end error('missing '..t) end
local p=UI:Appearance(); eq(p.theme,'modern','default theme'); eq(p.width,1280,'default width'); eq(p.remember,true,'remember enabled')
p.width=20; p.height=99999; p.scale=99; p.theme='bad'; p=UI:Appearance(); eq(p.width,1220,'min width'); eq(p.height,1000,'max height'); eq(p.scale,1.3,'max scale'); eq(p.theme,'modern','invalid theme')
UI:ResetLayout(); eq(p.width,1280,'reset width'); eq(p.height,690,'reset height'); eq(p.scale,1,'reset scale')
p.theme='auto'; eq(UI:Theme(),UI.Themes.alliance,'alliance theme'); faction='Horde'; eq(UI:Theme(),UI.Themes.horde,'horde theme'); p.theme='modern'
eq(UI:FitScale(1280,690,1920,1080,1),1,'normal fit'); eq(UI:FitScale(1280,690,1024,768,1)<1,true,'small screen fit')
UI:Toggle(); eq(UI:IsShown(),true,'open'); eq(active('dashboard'),true,'dashboard default'); eq(#UISpecialFrames,1,'escape registration'); eq(def('members').panel,nil,'unvisited legacy module not built'); local loaded,total=UI:PanelCounts(); eq(loaded,1,'only dashboard loaded'); eq(total,#UI.tabs,'all registered tabs counted'); eq(OrdenshalleFrame.width,1280,'main geometry')
UI:SelectTabByName('members'); eq(def('members').panel.built,true,'legacy module built on demand'); local memberPanel=def('members').panel; eq(UI:PanelCounts(),2,'second panel loaded'); eq(active('members'),true,'members selected'); eq(active('dashboard'),false,'dashboard hidden'); eq(p.lastPage,'members','last page persisted')
-- Exercise the real Main refresh path, not just the standalone focus helper.
local pendingTimers={}; OH.After=function(_,fn) pendingTimers[#pendingTimers+1]=fn end
local function tick() local jobs=pendingTimers; pendingTimers={}; for _,fn in ipairs(jobs) do fn() end end
local input=UI.TrackInput(widget(memberPanel)); input:SetText('Unsaved draft'); input.focus=true; memberPanel.refreshed=false
for i=1,20 do UI:Refresh() end
eq(memberPanel.refreshed,false,'main refresh deferred while focused'); eq(input:HasFocus(),true,'main input stays focused'); eq(input:GetText(),'Unsaved draft','main draft unchanged')
input:ClearFocus(); tick(); eq(memberPanel.refreshed,true,'main queued refresh resumes on blur')
input.focus=true; memberPanel.refreshed=false; UI:Refresh(); UI:SelectTabByName('dashboard'); input:ClearFocus(); tick(); eq(memberPanel.refreshed,false,'tab switch discards hidden page refresh'); UI:SelectTabByName('members'); eq(memberPanel.refreshed,true,'reopen draws latest data')
OH.After=function(_,fn) fn() end
UI:Toggle(); eq(UI:IsShown(),false,'close'); UI:Toggle(); eq(active('members'),true,'reopen last page'); eq(def('members').panel,memberPanel,'panel reused'); eq(UI:PanelCounts(),2,'no new panel on reopen')
p.remember=false; UI:Toggle(); UI:Toggle(); eq(active('dashboard'),true,'remember disabled'); p.remember=true
UI:Toggle('dungeons'); eq(active('dungeons'),true,'direct navigation'); local dynamicCount=1; def('dungeons').tabLabel=function() return 'Dungeon Finder ('..dynamicCount..')' end; UI:Refresh(); eq(OrdenshalleFrame.pageTitle:GetText(),'Dungeon Finder (1)','dynamic page title matches navigation'); dynamicCount=2; UI:Refresh(); eq(OrdenshalleFrame.pageTitle:GetText(),'Dungeon Finder (2)','dynamic title updated after receipt'); UI:Toggle('officers'); eq(active('officers'),true,'officer permitted'); officer=false; UI:Refresh(); eq(def('officers').tab:IsShown(),false,'officer hidden'); eq(active('dashboard'),true,'permission loss fallback')
UI:SelectTabByName('officers'); eq(active('dashboard'),true,'direct unauthorized page rejected'); UI:Toggle(); local before=UI:PanelCounts(); UI:Toggle('sync'); eq(active('sync'),true,'direct open from closed window'); eq(UI:PanelCounts(),before+1,'only requested panel built'); eq(def('professions').panel,nil,'unvisited profession panel not built')
clickTip(OH.T('Navigation ein-/ausklappen')); eq(p.sidebar,true,'sidebar collapsed'); eq(OrdenshalleFrame.sidebar.width,50,'compact width'); clickTip(OH.T('Navigation ein-/ausklappen')); eq(OrdenshalleFrame.sidebar.width,190,'expanded width')
clickTip(OH.T('Minimieren')); eq(OrdenshalleFrame.height,82,'minimized'); eq(OrdenshalleFrame.content:IsShown(),false,'content hidden'); UI:Toggle(); eq(OrdenshalleFrame.content:IsShown(),true,'restore content'); eq(OrdenshalleFrame.height,690,'restore height')
clickTip(OH.T('Maximieren / Wiederherstellen')); eq(p.restore~=nil,true,'maximize stores dimensions'); clickTip(OH.T('Maximieren / Wiederherstellen')); eq(p.width,1280,'restore width'); eq(p.height,690,'restore height')
eq(def('banklog').tab:IsShown(),true,'bank log sidebar visible'); eq(def('banklog').tab:GetText(),'Bank log','localized bank log navigation'); eq(def('banklog').panel,nil,'bank log unvisited'); SlashCmdList.ORDENSHALLE('banklog'); eq(active('banklog'),true,'bank log slash opens dedicated page'); eq(OrdenshalleFrame.pageTitle:GetText(),'Bank log','bank log page title'); eq(logRequests,1,'real bank log request on first open'); eq(def('banklog').panel.status:GetText(),OH.T('BL_EMPTY'),'real empty state'); UI:Toggle('bank'); SlashCmdList.ORDENSHALLE('bankprotokoll'); eq(active('banklog'),true,'German command alias'); eq(UI:SearchResults('bank log')[1].page,'banklog','bank log global search'); eq(logRequests,2,'real bank log request on reopen'); OH.settings.language='deDE'; OH.InitLanguage(); UI:Refresh(); eq(def('banklog').tab:GetText(),'Bankprotokoll','German sidebar label'); eq(OrdenshalleFrame.pageTitle:GetText(),'Bankprotokoll','German page title'); OH.settings.language='enUS'; OH.InitLanguage(); UI:Refresh();
UI:Toggle('appearance'); eq(active('appearance'),true,'appearance page'); p.theme='horde'; UI:ApplyAppearance(); eq(OrdenshalleFrame.background.color[1],UI.Themes.horde.bg[1],'live theme')
UIParent:SetSize(900,600); UI:ApplyAppearance(); eq(OrdenshalleFrame.scale<1,true,'scale for small screen'); UIParent:SetSize(1920,1080)
local search=UI:SearchResults('members'); eq(search[1].page,'members','navigation search'); search=UI:SearchResults('Alt'); local found; for _,entry in ipairs(search) do if entry.member=='Alt' then found=entry.member end end; eq(found,'Alt','roster search'); eq(#UI:SearchResults('officers'),0,'search hides officer page'); eq(#UI:SearchResults(' '),0,'blank search')
local snap=UI:DashboardSnapshot(); eq(#snap.groups,1,'only live groups'); eq(snap.roles[1],1,'tank role'); eq(snap.roles[4],1,'unknown role')
UI:Toggle('dashboard'); local refreshCalls=0; local oldRefresh=UI.Refresh; UI.Refresh=function() refreshCalls=refreshCalls+1 end; UI:RefreshItemInfo(); eq(refreshCalls,0,'unrelated item callback ignored'); UI:Toggle('banklog'); UI:RefreshItemInfo(); eq(refreshCalls,1,'item page callback refreshes'); UI.Refresh=oldRefresh
OH.guild=nil; OH.Guild.name=nil; UI:Refresh(); local foundMember=false; for _,entry in ipairs(UI:SearchResults('Alt')) do if entry.member then foundMember=true end end; eq(foundMember,false,'no guild search'); eq(#UI:DashboardSnapshot().groups,0,'no stale groups'); eq(def('dungeons').tab:IsShown(),false,'no guild dungeon hidden'); eq(def('banklog').tab:IsShown(),false,'no guild log hidden'); UI:Toggle('dungeons'); eq(active('dashboard'),true,'no guild fallback')
OH.MainWindow:OnInit(); p.hideCombat=true; OH.events.PLAYER_REGEN_DISABLED(); eq(UI:IsShown(),false,'combat hide')
SlashCmdList.ORDENSHALLE('appearance'); eq(active('appearance'),true,'appearance command'); SlashCmdList.ORDENSHALLE('resetui'); eq(p.theme,'horde','layout reset retains theme'); eq(p.width,1280,'reset via command')
for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then OH.settings.language=entry[1]; OH.InitLanguage(); for _,k in ipairs({'Dashboard','Darstellung','Aktive Gruppen','Fensterverwaltung'}) do eq(type(OH.T(k)),'string','locale '..entry[1]..' '..k) end end end
print('PASS: '..count..' modern UI assertions')
