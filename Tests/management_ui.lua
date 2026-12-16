-- Offline management workspace UI smoke test (not a rendering test).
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
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Permissions.lua'); load('Modules/Management.lua'); local M=OH.Management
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
load('UI/ManagementTab.lua'); eq(UI.def.name,'management','tab'); local p=widget('panel'); UI.def.build(p); UI.def.refresh(p)
eq(active('Publish')~=nil,true,'publish button'); edit(1,'Guild News'); note('Public body'); click('Publish'); eq(#M:Announcements(),1,'publish from UI'); eq(active('Guild News · Officer')~=nil,true,'new entry'); click('Guild News · Officer'); eq(textHas('Public body'),true,'body visible'); eq(active('Save')~=nil,true,'own edit'); edit(1,'Updated'); note('New text'); click('Save'); eq(M:Announcements()[1].r.title,'Updated','edit from UI'); click('Remove'); eq(#M:Announcements(),0,'delete from UI');
click('Absences'); eq(active('Publish')~=nil,true,'absence publish'); click('Publish'); eq(#M:Absences(),1,'default 7 days'); click('End absence'); eq(#M:Absences(),0,'end absence');
click('Recruitment'); edit(1,'Candidate'); edit(2,'Tank'); note('Private note'); click('Save'); eq(#M:Applicants(),1,'applicant from UI'); eq(M:Applicants()[1].r.status,'NEW','default state'); click('Candidate · New'); eq(active('New')~=nil,true,'status and new'); edit(3,'REVIEW'); click('Save'); eq(M:Applicants()[1].r.status,'REVIEW','edit state');
click('Member Records'); click('Member'); edit(1,'TRIAL'); edit(2,'14'); note('Local note'); click('Save'); eq(M:MemberRecord('Member').trial,'TRIAL','trial from UI'); click('Open profile'); eq(UI.profile,'Member','profile shortcut');
click('Recruitment Needs'); edit(1,'4'); edit(2,'3'); edit(3,'10'); click('Save'); eq(M:Demand().T.missing,3,'targets from UI');
click('Recruitment'); OH.guild.config={permissions={['2']={ranks=false}}}; UI.def.refresh(p); eq(active('Recruitment')==nil,true,'admin view hidden'); eq(active('Publish')==nil,true,'publish hidden'); eq(active('Absences')~=nil,true,'public view retained'); eq(M:CanManage(),false,'no local access');
OH.guild.config=nil; UI.def.refresh(p); click('Recruitment'); edit(1,'Unsaved'); note('Secret'); OH.guildKey='Other-Realm'; OH.guild={events={}}; UI.def.refresh(p); eq(active('Publish')~=nil,true,'reset on guild switch'); eq(#M:Applicants(),0,'guild isolation');

-- Reported regression: sync events during editing in every text-bearing view.
for _,locale in ipairs({'enUS','deDE'}) do
 OH.settings.language=locale; OH.InitLanguage(); OH.guildKey='Focus-'..locale; OH.guild={events={}}; widgets={}
 local panel=widget('panel'); UI.def.build(panel); UI.def.refresh(panel)
 local function redraw() UI.def.refresh(panel) end
 local function stamp() return UI.InputContext(panel) end
 for _,mode in ipairs({{'Ankündigungen',nil},{'Abwesenheiten',nil},{'Rekrutierung',nil},{'Spielerakten','Member'},{'Rekrutierungsbedarf',nil}}) do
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
print('PASS: '..count..' management UI assertions')
