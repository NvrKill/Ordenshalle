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
function W:Show() self:SetShown(true) end
function W:Hide() self:SetShown(false) end
function W:CreateTexture() return widget(self) end
function W:CreateFontString() return widget(self) end
function W:HasFocus() return self.focus==true end
function W:ClearFocus() self.focus=false end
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
OH.Util={Trim=function(s) return (s:gsub('^%s+',''):gsub('%s+$','')) end,Lower=function(s) return s:lower() end,Contains=function(s,q) return s:lower():find(q,1,true)~=nil end,ShortName=function(s) return s end,Colored=function(s) return tostring(s) end,Accessible=function() return true end,Count=function(t) local n=0 for _ in pairs(t) do n=n+1 end return n end,Now=function() return 1000 end,Ago=function() return 'now' end}

local now=1000; function GetTime() return now end; function UnitLevel() return 40 end
local combat,instance=false,false; function InCombatLockdown() return combat end; function IsInInstance() return instance end
function UnitPosition() return 100,200,0,1 end
function W:SetAlpha(v) self.alpha=v end
function W:EnableMouse(v) self.mouse=v end
local members={{name='Main',level=40,online=true,classFile='PALADIN'},{name='Alt',level=40,online=true,classFile='PRIEST',zone='Stormwind'},{name='Offline',level=40,online=false}}
OH.Roster={All=function() return members end,Get=function(_,n) for _,m in ipairs(members) do if m.name==n then return m end end end,OnlineCount=function() return 2 end,Count=function() return 3 end}
OH.Sync={pending={},peers={}}; OH.Specialization={Of=function(_,n) return {role=n=='Main' and 'H' or 'D'} end}
OH.Map={positions={Alt={X=130,Y=160,i=1,at=990},Offline={X=110,Y=200,i=1,at=800},Other={X=100,Y=200,i=1,at=990}}}
OH.DungeonBrowser={TTL=180,listings={Alt={id='one',at=990,lo=30,hi=50,dungeons={'Gnomeregan'},members={Alt='T'}},Offline={id='old',at=700}},pending={},applications={},Counts=function() return {T=1,H=0,D=0} end}
local notices={}; OH.Herald={Show=function(_,a,b,icon,sound,callback) if OH.Immersion:CanToast() then notices[#notices+1]={a,b,callback=callback} end end,Clear=function() end}
OH.Every=function() return {} end
function OH.DungeonBrowser.Slots(r) return OH.Util.Count(r.members or {})+OH.Util.Count(r.party or {})+(r.outside or 0) end
function OH.DungeonBrowser:CanApplyRole(r,role) return self.Slots(r)<5 and self.Counts(r)[role]<({T=1,H=1,D=3})[role] end
local opened,openedPage,openedOwner,openedPerson; UI.Toggle=function(_,p) opened=p end; UI.OpenDungeonBrowser=function(page,owner,person) opened='dungeons'; openedPage,openedOwner,openedPerson=page,owner,person end; UI.ShowMember=function(_,n) opened=n end; UI.NameText=function(_,n) return n end; UI.EmblemTexture=function() return 'emblem' end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Localization.lua'); for _,e in ipairs(OH.LanguageChoices) do if e[1]~='auto' then load('Localization/'..e[1]..'.lua') end end; OH.InitLanguage(); load('UI/Theme.lua'); load('UI/Immersion.lua')
local I=OH.Immersion; local p=I:Settings(); eq(p.hud,false,'opt in HUD'); eq(p.radar,false,'opt in radar'); eq(p.nameplates,false,'opt in nameplates'); eq(p.toasts,true,'legacy toasts'); eq(p.locked,true,'locked default'); eq(I:CanShow(),true,'guild visibility'); eq(#I:Online(),2,'online only'); eq(#I:Groups(),1,'expiry and membership'); eq(I:GroupText(I:Groups()[1].r),'Gnomeregan','group text')
local near=I:Nearby(100,200,1,100); eq(#near,1,'nearby fresh guild only'); eq(near[1].name,'Alt','correct character'); eq(near[1].d,50,'distance'); eq(near[1].x,.4,'east'); eq(near[1].y,.3,'north'); eq(#I:Nearby(100,200,2,100),0,'other map'); eq(#I:Nearby(100,200,1,20),0,'out of range'); eq(#I:Nearby(nil,200,1,100),0,'invalid coordinates')
p.scale=99;p.alpha=-1;p.duration=99;p.radius=0;p=I:Settings();eq(p.scale,1.3,'scale clamp');eq(p.alpha,.2,'alpha clamp');eq(p.duration,12,'duration clamp');eq(p.radius,100,'radius clamp')
I:NoticeGroups(); eq(#notices,1,'matching role notice'); notices[1].callback(); eq(openedPage,'find','group toast opens browse'); eq(openedOwner,'Alt','group toast selects owner'); I:NoticeGroups(); eq(#notices,1,'dedup group'); OH.DungeonBrowser.pending.Alt={role='D'}; I:NoticeGroups(); eq(#notices,2,'application notice'); notices[2].callback(); eq(openedPage,'mine','application toast opens own group'); eq(openedOwner,OH.playerName,'application toast targets self'); eq(openedPerson,'Alt','application toast targets applicant'); I:NoticeGroups(); eq(#notices,2,'dedup application'); OH.DungeonBrowser.applications.Alt={id='one',status='Angenommen'}; I:NoticeGroups(); eq(#notices,3,'decision notice'); notices[3].callback(); eq(openedPage,'mine','decision toast opens own/applied'); eq(openedOwner,'Alt','decision toast targets organizer'); I:NoticeGroups(); eq(#notices,3,'dedup decision'); OH.DungeonBrowser.applications.Alt.status='Abgelehnt'; I:NoticeGroups(); eq(#notices,4,'decline notification'); notices[4].callback(); eq(openedPage,'find','decline opens browse instead of excluded application'); eq(openedOwner,'Alt','decline targets organizer')
local before=#frames; I:Apply(); eq(#frames,before,'no disabled widget allocation'); p.hud=true;p.micro=true;p.roster=true;p.radar=true;I:Apply(); eq(#frames>before,true,'widgets created'); local countFrames=#frames; I:Apply(); eq(#frames,countFrames,'no duplicate widgets');
local function findButton(s) for _,f in ipairs(frames) do if f.label and f.label:GetText()==s then return f end end end
local b=findButton('Dungeon Finder'); assert(b,'HUD shortcut'); b:Run('OnClick'); eq(opened,'dungeons','HUD navigation'); p.clickThrough=true; I:Apply(); eq(b.mouse,false,'click-through'); p.clickThrough=false; I:Apply(); eq(b.mouse,true,'clicks restored');
combat=true;I:Apply();eq(I:CanShow(),false,'combat hide');eq(I:CanToast(),false,'combat silence');combat=false;I:Apply();eq(I:CanShow(),true,'combat end');p.hideInstance=true;instance=true;eq(I:CanShow(),false,'instance hide');instance=false;eq(I:CanShow(),true,'out of instance'); p.toasts=false;eq(I:CanToast(),false,'toast switch'); p.toasts=true
I:Reset();eq(p.scale,1,'reset scale');eq(p.alpha,.9,'reset opacity');eq(p.clickThrough,false,'reset mouse');eq(p.hud,true,'reset preserves enable');I:ToggleHUD();eq(p.hud,false,'HUD binding');I:ToggleHUD();eq(p.hud,true,'HUD binding again')
local panel=widget(UIParent); UI.RegisterTab=function(_,def) UI.def=def end; load('UI/ImmersionTab.lua'); UI.def.build(panel); UI.def.refresh(panel); eq(UI.def.name,'immersion','settings tab');
I:OnInit();eq(type(OH.events.NAME_PLATE_UNIT_ADDED),'function','plate events');eq(not not I:PlateAllowed(),false,'plate off');
local plate=widget(UIParent); local forbidden=false; function plate:IsForbidden() return forbidden end
C_NamePlate={GetNamePlateForUnit=function() return plate end}; function UnitIsPlayer() return true end; function UnitIsFriend() return true end; OH.Util.UnitFullName=function(unit) return unit=='nameplate1' and 'Alt' or 'Stranger' end
p.nameplates=true; eq(not not I:PlateAllowed(),true,'plate opt in'); local start=#frames; OH.events.NAME_PLATE_UNIT_ADDED(nil,'nameplate1'); eq(#frames,start+2,'plate badge and texture'); local badge=frames[start+1]; eq(badge:IsShown(),true,'badge visible'); eq(badge.parent,UIParent,'badge not parented to protected plate'); forbidden=true; I:RefreshPlates(); eq(badge:IsShown(),false,'forbidden plate hidden'); forbidden=false; combat=true; I:Apply(); eq(badge:IsShown(),false,'plate hidden in combat'); combat=false; I:Apply(); eq(badge:IsShown(),true,'plate restored'); OH.events.NAME_PLATE_UNIT_REMOVED(nil,'nameplate1'); eq(badge:IsShown(),false,'removed badge hidden'); start=#frames; OH.events.NAME_PLATE_UNIT_ADDED(nil,'nameplate2'); eq(#frames,start,'non guild badge ignored'); instance=true; eq(not not I:PlateAllowed(),false,'no badge in instance'); instance=false
OH.guild=nil;I:OnGuildLeft();eq(I:CanShow(),false,'guild leave hide');eq(#I:Groups(),0,'no groups after leave');eq(#I:Online(),0,'no roster after leave');eq(#I:Nearby(100,200,1,100),0,'no radar after leave');eq(OH.settings.map.share,false,'never enables sharing')
print('PASS: '..count..' immersion assertions')
