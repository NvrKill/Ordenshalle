-- Offline raid events workspace UI smoke test (not a rendering test).
local now=1700000000; function GetServerTime() return now end; function GetRealmName() return 'Realm' end; date=os.date
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={guildKey='Guild-Realm',guild={events={}},charDB={},settings={language='enUS'},playerName='Officer',sent={}}
function OH:NewModule(n) local m={}; self[n]=m; return m end
function OH:Fire() end
local roster={Officer={name='Officer',rankOrder=2,level=60},Member={name='Member',rankOrder=3,level=42}}
OH.Roster={IsLoaded=function() return true end,Get=function(_,n) return roster[n] end,All=function() return {roster.Officer,roster.Member} end}
OH.Guild={IsOfficer=function(_,n) return n=='Officer' end,RankName=function(_,r) return 'Rank '..r end}; OH.Players={MainOf=function(_,n) return n end}; OH.Statistics={Collect=function() return {roles={T=1,H=1}} end}
OH.Comm={Send=function(_,p,d,c,target) OH.sent[#OH.sent+1]={p,d,c,target}; return true end}
OH.Guild.AmIGuildMaster=OH.Guild.AmIGuildMaster or function() return false end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Permissions.lua'); load('Modules/RaidEvents.lua'); local R=OH.RaidEvents
OH.Comm.Pending=function() return 0 end
local widgets={}; local W={}
local function widget(kind,parent,text)
 local f=setmetatable({kind=kind,parent=parent,text=text or '',shown=true},{__index=W}); widgets[#widgets+1]=f; return f
end
local focused; local timers={}
function OH.After(_,fn) timers[#timers+1]=fn end
function OH.SafeCall(fn,...) fn(...); return true end
local function tick() local jobs=timers; timers={}; for _,fn in ipairs(jobs) do fn() end end
function W:GetParent() return self.parent end
function W:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function W:HookScript(k,f) self.scripts=self.scripts or {}; self.scripts[k]=self.scripts[k] or {}; table.insert(self.scripts[k],f) end
function W:Run(k) for _,fn in ipairs((self.scripts or {})[k] or {}) do fn(self) end end
function W:ClearFocus() if focused==self then focused=nil; self:Run('OnEditFocusLost') end end
function W:HasFocus() return focused==self end
function W:SetFocus() if focused then focused:ClearFocus() end; focused=self end
function W:SetText(v) self.text=v end; function W:GetText() return self.text end
-- A strict client model: touching a focused field's visibility, even with its
-- current value, or touching an ancestor, interrupts keyboard input.
function W:SetShown(v)
 local f=focused; while f do if f==self then focused:ClearFocus(); break end; f=f.parent end
 self.shown=v; if not v then self:Run('OnHide') end
end
function W:Hide() self:SetShown(false) end; function W:Show() self:SetShown(true) end; function W:SetSelected(v) self.selected=v end
for _,k in ipairs({'SetPoint','SetWidth','SetHeight','SetWordWrap','SetJustifyH'}) do W[k]=function() end end
function W:IsShown() return self.shown end
function W:SetEnabled(v) self.enabled=v end
local UI={}; OH.UI=UI
load('UI/Focus.lua')
function CreateFrame(_,_,p) return widget('frame',p) end
function UI:RegisterTab(def) self.def=def end
function UI.Text(p,t) return widget('text',p,t) end
function UI.FlatButton(p,t,w,h,fn) local f=widget('button',p,t); f.label=widget('label',f,t); f.click=fn; return f end
function UI.Surface() end
function UI.Search(p,w,fn) local f=widget('search',p); f.change=fn; return UI.TrackInput(f) end
function UI.Edit(p) return UI.TrackInput(widget('edit',p)) end
function UI.MultiEdit(p) local scroll=widget('scroll',p); return scroll,UI.TrackInput(widget('note',scroll)) end
function UI:ShowMember(n) self.profile=n end
function UI.ChoiceMenu() end
local function active(label)
 for _,w in ipairs(widgets) do if w.kind=='button' and w.shown and w.text==label then return w end end
end
local function click(label) local w=assert(active(label),'Missing button '..label); w.click(w) end
local function edit(i,v)
 local n=0; for _,w in ipairs(widgets) do if w.kind=='edit' then n=n+1; if n==i then w:SetText(v); return end end end
end
local function note(v) for _,w in ipairs(widgets) do if w.kind=='note' then w:SetText(v); return end end end
local function textHas(s) for _,w in ipairs(widgets) do if w.kind=='text' and w.shown and w.text:find(s,1,true) then return true end end return false end
load('UI/RaidEventsTab.lua'); eq(UI.def.name,'raidevents','tab'); local p=widget('panel'); UI.def.build(p); UI.def.refresh(p)
eq(active('Save')~=nil,true,'officer form'); edit(1,'Molten Core'); edit(3,R.UTC(now+3600)); edit(4,'120'); edit(5,'1'); edit(6,'2'); edit(7,'2'); edit(8,'Bring potions'); click('Save'); eq(#R:List(),1,'created'); local e=R:List()[1]; eq(e.r.title,'Molten Core','title'); eq(e.r.start,now+3600-(now+3600)%60,'UTC input'); eq(e.r.t,1,'tanks'); local label=R.UTC(e.r.start)..' · '..e.r.title; click(label); eq(textHas('Bring potions'),true,'event detail'); click('Repeat +7 days'); eq(#R:List(),2,'repeat UI'); click('Registrations'); eq(active('Submit response')~=nil,true,'registration form'); edit(1,'T'); edit(2,'YES'); click('Submit response'); eq(R:Roster('Officer',e.r.id)[1].position,'CONFIRMED','RSVP UI'); eq(textHas('1/1'),true,'role count'); click('Raid journal (local)'); edit(2,'Member'); edit(3,'25'); edit(5,'Private note'); click('Save'); eq(R:Stats('Member').dkp,25,'DKP UI'); click('#1 · Award DKP · Member'); eq(textHas('Private note'),true,'journal detail'); click('Void entry'); eq(R:Stats('Member').dkp,0,'void UI'); eq(#R:History(),1,'history preserved'); click('Calendar / agenda'); click(label); now=now+4000; click('Registrations'); eq(active('Submit response')==nil,true,'registration closed'); click('Raid journal (local)'); edit(1,'ATTENDED'); edit(2,'Member'); click('Save'); eq(R:Stats('Member').attended,1,'attendance UI'); OH.guild.config={permissions={['2']={ranks=false}}}; UI.def.refresh(p); eq(active('Raid journal (local)')==nil,true,'journal rights'); eq(textHas('Private note'),false,'no private detail'); eq(active('Save')==nil,true,'no create rights'); OH.guild.config=nil; UI.def.refresh(p); click('Calendar / agenda'); click('Upcoming events'); eq(active('All events (incl. past)')~=nil,true,'history filter')
OH.guildKey='Other-Realm'; OH.guild={}; UI.def.refresh(p); eq(#R:History(),0,'guild isolate'); eq(active('Save')~=nil,true,'reset form'); eq(textHas('Private note'),false,'no stale note'); 
-- Reported regression: sync events during editing in every text-bearing view.
for _,locale in ipairs({'enUS','deDE'}) do
 OH.settings.language=locale; OH.InitLanguage(); OH.guildKey='Focus-'..locale; OH.guild={events={}}; widgets={}
 local panel=widget('panel'); UI.def.build(panel); UI.def.refresh(panel)
 local function redraw() UI.def.refresh(panel) end
 local function stamp() return UI.InputContext(panel) end
 for _,mode in ipairs({{'RE_AGENDA',nil},{'RE_JOURNAL',nil}}) do
  click(OH.T(mode[1])); if mode[2] then click(mode[2]) end
  for _,w in ipairs(widgets) do
   if (w.kind=='edit' or w.kind=='note' or w.kind=='search') and w:IsVisible() then
    local old=w:GetText(); local draft='Mehrsprachiger Entwurf – draft'; w:SetText(draft); w:SetFocus()
    -- Direct presentation refresh must not temporarily hide a valid input.
    for i=1,5 do redraw() end
    eq(w:HasFocus(),true,locale..' '..mode[1]..' '..w.kind..' direct refresh retains focus')
    eq(w:GetText(),draft,locale..' '..mode[1]..' '..w.kind..' direct refresh retains text')
    UI.RefreshInputScope(panel,redraw,stamp,true); local updates=0
    for i=1,20 do UI.RefreshInputScope(panel,function() updates=updates+1; redraw() end,stamp,false) end
    eq(updates,0,locale..' '..mode[1]..' background deferred'); eq(w:HasFocus(),true,'focus retained on repeated events')
    w:ClearFocus(); tick(); eq(updates,1,'one deferred refresh'); eq(w:GetText(),draft,'draft retained after release'); w:SetText(old)
   end
  end
 end
end
-- Persistent creation entry point from every event view and rights feedback.
OH.settings.language='enUS'; OH.InitLanguage(); OH.guildKey='New-Event-Realm'; OH.guild={}; widgets={}
local np=widget('panel'); UI.def.build(np); UI.def.refresh(np)
eq(active('New guild event')~=nil,true,'dedicated new event button')
eq(active('New guild event').enabled,true,'authorized button enabled')
click('New guild event'); edit(1,'First event'); edit(3,R.UTC(now+3600)); edit(4,'90'); edit(5,'1'); edit(6,'1'); edit(7,'3'); click('Save'); eq(#R:List(),1,'new event saved')
local first=R:List()[1]; click(R.UTC(first.r.start)..' · '..first.r.title); click('Registrations'); click('New guild event'); edit(1,'Second event'); edit(3,R.UTC(now+7200)); click('Save'); eq(#R:List(),2,'new event from roster view does not overwrite existing')
OH.guild.config={permissions={['2']={ranks=false}}}; UI.def.refresh(np); eq(active('New guild event')~=nil,true,'button still visible without rights'); eq(active('New guild event').enabled,false,'no rights disables button'); eq(textHas(OH.T('RE_NO_CREATE')),true,'explicit permissions hint'); eq(active('Save')==nil,true,'save absent without rights')
print('PASS: '..count..' raid event UI assertions')
