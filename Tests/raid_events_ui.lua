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
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Permissions.lua'); load('Modules/RaidEvents.lua'); local R=OH.RaidEvents
OH.Comm.Pending=function() return 0 end
local widgets={}; local W={}
local function widget(kind,parent,text)
 local f=setmetatable({kind=kind,parent=parent,text=text or '',shown=true},{__index=W}); widgets[#widgets+1]=f; return f
end
function W:SetText(v) self.text=v end; function W:GetText() return self.text end; function W:SetShown(v) self.shown=v end; function W:Hide() self.shown=false end; function W:Show() self.shown=true end; function W:SetSelected(v) self.selected=v end
for _,k in ipairs({'SetPoint','SetWidth','SetHeight','SetWordWrap','SetJustifyH','ClearFocus','HookScript'}) do W[k]=function() end end
local UI={}; OH.UI=UI
function CreateFrame(_,_,p) return widget('frame',p) end
function UI:RegisterTab(def) self.def=def end
function UI.Text(p,t) return widget('text',p,t) end
function UI.FlatButton(p,t,w,h,fn) local f=widget('button',p,t); f.label=widget('label',f,t); f.click=fn; return f end
function UI.Surface() end
function UI.Search(p,w,fn) local f=widget('search',p); f.change=fn; return f end
function UI.Edit(p) return widget('edit',p) end
function UI.MultiEdit(p) return widget('scroll',p),widget('note',p) end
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
OH.guildKey='Other-Realm'; OH.guild={}; UI.def.refresh(p); eq(#R:History(),0,'guild isolate'); eq(active('Save')~=nil,true,'reset form'); eq(textHas('Private note'),false,'no stale note'); print('PASS: '..count..' raid event UI assertions')
