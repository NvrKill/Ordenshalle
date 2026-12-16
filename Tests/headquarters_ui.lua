local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={settings={language='enUS',map={share=false},privacy={profile=true}},charDB={},guild={},guildKey='Guild',playerName='Officer'}
function OH:NewModule(n) local m={}; self[n]=m; return m end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
date=os.date; time=os.time; load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); OH.InitLanguage(); load('Modules/RaidEvents.lua'); load('Modules/Calendar.lua')
local R=OH.RaidEvents; local now=R.ParseUTC('2026-12-10 18:00'); function GetServerTime() return now end
local event={owner='Officer',r={id=1,start=now,title='Raid'}}; R.List=function() return OH.guildKey=='Guild' and {event} or {} end; R.Find=function(_,o,i) if OH.guildKey=='Guild' and o=='Officer' and i==1 then return event.r end end
local widgets,defs={},{}; local W={}
local function widget(kind,parent,text) local f=setmetatable({kind=kind,parent=parent,text=text or '',shown=true},{__index=W}); widgets[#widgets+1]=f; return f end
function W:SetText(v) self.text=v end; function W:GetText() return self.text end; function W:SetShown(v) self.shown=v end; function W:Hide() self.shown=false end; function W:Show() self.shown=true end; function W:IsShown() return self.shown end; function W:SetSelected(v) self.selected=v end
function W:HookScript(k,f) self[k]=f end; function W:SetFocus() self.focus=true end; function W:HighlightText() self.highlighted=true end; function W:ClearFocus() self.focus=false end
function W:CreateTexture() return widget('texture',self) end
for _,k in ipairs({'SetPoint','SetWidth','SetHeight','SetSize','SetWordWrap','SetJustifyH','SetTexture','SetFrameStrata','SetToplevel','SetClampedToScreen','EnableMouse','SetMovable','RegisterForDrag','SetScript','StartMoving','StopMovingOrSizing'}) do W[k]=function() end end
function CreateFrame(_,name,parent) local f=widget('frame',parent); if name then _G[name]=f end; return f end
local UI={}; OH.UI=UI
function UI:RegisterTab(def) defs[def.name]=def end
function UI.Text(p,t) return widget('text',p,t) end
UI.Label=UI.Text
function UI.MultiEdit(p) local scroll=widget('scroll',p); local edit=widget('edit',scroll); OH.reportEdit=edit; return scroll,edit end
function UI.FlatButton(p,t,w,h,fn) local f=widget('button',p,t); f.click=fn; return f end
function UI.Surface() end
function UI.Check(p,t,get,set) local f=widget('check',p,t); f.get=get; f.set=set; f.Refresh=function(self) self.checked=get() end; return f end
function UI.Edit(p) return widget('edit',p) end
function UI:SelectTabByName(id) self.selected=id end
function UI:OpenRaidEvent(owner,id) self.opened={owner,id} end
function UI:EmblemTexture() return 'emblem' end
local function visible(w) return w.shown and (not w.parent or visible(w.parent)) end
local function find(p,kind,label) for _,w in ipairs(widgets) do if w.parent and visible(w) and w.kind==kind and w.text==label then local ancestor=w; while ancestor do if ancestor==p then return w end; ancestor=ancestor.parent end end end end
local function click(p,label) local w=assert(find(p,'button',label),'missing '..label); w.click(w) end
local function text(p,label) return find(p,'text',label)~=nil end
load('UI/CalendarTab.lua'); local p=widget('panel'); defs.calendar.build(p); defs.calendar.refresh(p); eq(text(p,'2026-12'),true,'current month'); eq(find(p,'button','10  (1)').selected,true,'today selected'); eq(find(p,'button','18:00  Raid')~=nil,true,'event shown'); click(p,'18:00  Raid'); eq(UI.opened[1],'Officer','event owner'); eq(UI.opened[2],1,'event id'); click(p,'11'); eq(text(p,'No events on this day.'),true,'empty day'); click(p,'Today'); eq(find(p,'button','18:00  Raid')~=nil,true,'today resets'); click(p,'UTC'); eq(OH.Calendar:Zone(),'LOCAL','timezone toggle'); click(p,'Local time'); eq(OH.Calendar:Zone(),'UTC','timezone toggle back'); OH.guildKey='Other'; defs.calendar.refresh(p); eq(find(p,'button','18:00  Raid'),nil,'guild change clears event')
OH.Quality={Report=function() return {memoryKB=123.4,errors=2,sent=40,panels=2,totalPanels=20} end,Print=function() OH.printed=true end}; load('UI/QualityTab.lua'); local q=widget('panel'); defs.quality.build(q); defs.quality.refresh(q); eq(text(q,'123.4 KiB'),true,'memory card'); eq(text(q,'40'),true,'sent card'); eq(text(q,OH.T('HQ_QA_HINT')..'\nLoaded tabs: 2 / 20'),true,'loaded tabs reported'); click(q,'Print in chat'); eq(OH.printed,true,'chat report'); OH.Quality.Report=function() return {errors=3} end; click(q,'Refresh'); eq(text(q,'123.4 KiB'),false,'unknown memory not stale'); eq(text(q,'3'),true,'refresh updates'); eq(text(q,OH.T('HQ_QA_HINT')),true,'optional count unavailable'); click(q,'Sync'); eq(UI.selected,'sync','back to sync'); OH.Quality.DiagnosticsReport=function() return 'report=aggregate' end; click(q,OH.T('I18N_DIAG_COPY')); eq(OrdenshalleDiagnostics:IsShown(),true,'diagnostic dialog opens'); eq(OH.reportEdit:GetText(),'report=aggregate','diagnostic report populated'); eq(OH.reportEdit.highlighted,true,'report selected for user copy')
OH.guildKey='Guild'; OH.Guild={name='Guild'}; OH.Players={MyMain=function() return nil end,SetMyMain=function(_,v) OH.main=v; return true end}; OH.Profile={ROLES={{key='T',label='Tank'}},Own=function() return {c='Old',r='T'} end,RoleIcon=function() return '' end,SetOwn=function(_,v) OH.saved=v end}; OH.Map={SettingsChanged=function() OH.mapChanged=true end}; OH.Util.Print=function() end; OH.After=function(_,f) f() end
load('UI/Focus.lua'); load('UI/Wizard.lua'); OH.Wizard:Open(true); local w=OrdenshalleWizard; eq(w:IsShown(),true,'wizard opens'); eq(find(w,'check','This is my main').checked,false,'does not assume main'); eq(find(w,'check','Share my position with the guild').checked,false,'position remains opt-in'); click(w,'Later'); eq(OH.charDB.wizardDone,nil,'later does not complete'); eq(OH.saved,nil,'later publishes nothing'); OH.Wizard:Open(false); eq(w:IsShown(),false,'deferred for session'); OH.Wizard:Open(true); eq(w:IsShown(),true,'manual reopen'); find(w,'check','This is my main').set(true); find(w,'check','Share my profile with the guild').set(false); click(w,'Save setup'); eq(OH.main,'Officer','main explicit'); eq(OH.settings.privacy.profile,false,'privacy choice saved'); eq(OH.settings.map.share,false,'position unchanged'); eq(OH.mapChanged,true,'map refreshed'); eq(OH.charDB.wizardDone,true,'completed'); OH.Wizard:Open(true); OH.Wizard:OnGuildLeft(); eq(w:IsShown(),false,'guild leave hides'); eq(find(w,'edit','Old'),nil,'stale editor not visible')
print('PASS: '..count..' headquarters UI assertions')
