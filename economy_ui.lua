-- Offline economy workspace UI smoke test (not a rendering test).
local now=1700000000; function GetServerTime() return now end; function GetRealmName() return 'Realm' end; date=os.date
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={guildKey='Guild-Realm',guild={events={}},charDB={},settings={language='enUS'},playerName='Officer',sent={}}
function OH:NewModule(n) local m={}; self[n]=m; return m end
function OH:Fire() end
local roster={Officer={name='Officer',rankOrder=2,level=60},Member={name='Member',rankOrder=3,level=42}}
OH.Roster={IsLoaded=function() return true end,Get=function(_,n) return roster[n] end,All=function() return {roster.Officer,roster.Member} end}
OH.Guild={IsOfficer=function(_,n) return n=='Officer' end,RankName=function(_,r) return 'Rank '..r end}; OH.Players={MainOf=function(_,n) return n end}; OH.Statistics={Collect=function() return {roles={T=1,H=1}} end}
local reject=false
OH.Comm={Send=function(_,p,d,c,target,urgent,done) if reject then if done then done(false,"API_9") end; return true end; OH.sent[#OH.sent+1]={p,d,c,target}; if done then done(true) end; return true end}
OH.Guild.AmIGuildMaster=OH.Guild.AmIGuildMaster or function() return false end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Permissions.lua'); load('Modules/Economy.lua'); local E=OH.Economy
local wishes={}; local bank=nil
OH.Bank={MyWishes=function() return wishes end,SetWish=function(_,id,n) wishes[id]=n>0 and n or nil end,AllWishes=function() local t={}; for id,n in pairs(wishes) do t[#t+1]={name='Officer',itemID=id,count=n} end; return t end,Snapshot=function() return bank end,Count=function() return 5 end}
OH.Professions={CraftersOf=function() return {{name='Member'}} end}; OH.Comm.Pending=function() return 0 end
C_Item={GetItemNameByID=function(id) return id==123 and 'Thorium Bar' or nil end}
local widgets={}; local W={}
local function widget(kind,parent,text)
 local f=setmetatable({kind=kind,parent=parent,text=text or '',shown=true},{__index=W}); widgets[#widgets+1]=f; return f
end
function W:SetText(v) self.text=v end; function W:GetText() return self.text end; function W:SetShown(v) self.shown=v; if not v then self:ClearFocus() end end; function W:Hide() self:SetShown(false) end; function W:Show() self:SetShown(true) end; function W:SetSelected(v) self.selected=v end
for _,k in ipairs({'SetPoint','SetWidth','SetHeight','SetWordWrap','SetJustifyH'}) do W[k]=function() end end
function W:HookScript(k,f) self[k]=f end
function W:IsShown() return self.shown end
function W:ClearFocus() self.focused=false end
function W:SetFocus() self.focused=true end
function W:HasFocus() return self.focused==true end
local UI={}; OH.UI=UI
load('UI/Focus.lua')
function OH.SafeCall(fn,...) fn(...); return true end
function OH.After(_,fn) fn() end
function W:GetParent() return self.parent end
function W:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function CreateFrame(_,_,p) return widget('frame',p) end
function UI:RegisterTab(def) self.def=def end
function UI.Text(p,t) return widget('text',p,t) end
function UI.FlatButton(p,t,w,h,fn) local f=widget('button',p,t); f.label=widget('label',f,t); f.click=fn; return f end
function UI.Surface() end
function UI.Search(p,w,fn) local f=widget('search',p); f.change=fn; return f end
function UI.Edit(p) return UI.TrackInput(widget('edit',p)) end
function UI.MultiEdit(p) return widget('scroll',p),widget('note',p) end
function UI:ShowMember(n) self.profile=n end
function UI.ChoiceMenu() end
local function active(label)
 for _,w in ipairs(widgets) do if w.kind=='button' and w.shown and w.text==label then return w end end
end
local function click(label) local w=assert(active(label),'Missing button '..label); w.click(w) end
local function edit(i,v)
 local n=0; for _,w in ipairs(widgets) do if w.kind=='edit' then n=n+1; if n==i then w:SetText(v); return w end end end
end
local function note(v) for _,w in ipairs(widgets) do if w.kind=='note' then w:SetText(v); return end end end
local function textHas(s) for _,w in ipairs(widgets) do if w.kind=='text' and w.shown and w.text:find(s,1,true) then return true end end return false end
load('UI/EconomyTab.lua'); eq(UI.def.name,'economy','tab'); local p=widget('panel'); UI.def.build(p); UI.def.refresh(p)
eq(active('Save')~=nil,true,'officer project form');
local draft=edit(1,'Bank tabs'); draft:SetFocus(); UI.def.refresh(p); eq(draft:HasFocus(),true,'project title retains focus on background refresh'); eq(draft:GetText(),'Bank tabs','title retained');
edit(2,'350'); edit(3,'100'); local memo=edit(5,'Guild investment'); draft:ClearFocus(); memo:SetFocus(); for i=1,5 do UI.def.refresh(p) end; eq(memo:HasFocus(),true,'note retains focus on repeated refresh'); eq(memo:GetText(),'Guild investment','note retained'); click('Save'); eq(#E:List('project'),1,'project UI'); eq(E:List('project')[1].r.goal,3500000,'gold UI'); eq(E:List('project')[1].r.funded,1000000,'funded UI'); click('Bank tabs · Officer'); eq(textHas('100.0000 g / 350.0000 g'),true,'funding display'); edit(3,'200'); click('Save'); eq(E:List('project')[1].r.funded,2000000,'funding update');
click('Material demand'); edit(1,'123'); local qty=edit(2,'25'); qty:SetFocus(); UI.def.refresh(p); eq(qty:HasFocus(),true,'material quantity retains focus'); edit(5,'Need bars'); click('Save'); eq(#E:List('demand'),1,'demand UI'); click('Thorium Bar (#123) × 25 · Officer'); eq(textHas('Visible bank stock: Unknown'),true,'unknown stock'); bank={tabs={[1]={}}}; UI.def.refresh(p); eq(textHas('Demand less visible stock: 20'),true,'visible deficit');
click('Crafting orders'); local item=edit(1,'123'); item:SetFocus(); UI.def.refresh(p); eq(item:HasFocus(),true,'order item retains focus'); edit(2,'4'); click('Save'); eq(#E:List('order'),1,'crafting UI'); eq(E:List('order')[1].r.status,'OPEN','default open'); click('Thorium Bar (#123) × 4 · Officer · Open'); eq(textHas('Known crafters: Member'),true,'recipe match'); edit(3,'ASSIGNED'); edit(4,'Member'); click('Save'); eq(E:List('order')[1].r.crafter,'Member','assign crafter'); eq(E:List('order')[1].r.status,'ASSIGNED','assigned');
click('Wishlists'); edit(1,'123'); local wish=edit(2,'9'); wish:SetFocus(); UI.def.refresh(p); eq(wish:HasFocus(),true,'wishlist quantity retains focus'); click('Save'); eq(E:Wishes()[1].qty,9,'wishlist UI'); click('Thorium Bar (#123) · 9'); edit(2,'0'); click('Save'); eq(#E:Wishes(),0,'remove wish UI');
click('Ledger (local)'); local amount=edit(2,'100'); amount:SetFocus(); UI.def.refresh(p); eq(amount:HasFocus(),true,'ledger amount retains focus'); eq(amount:GetText(),'100','amount retained'); edit(3,'Member'); edit(4,'Bank tabs'); edit(5,'Private'); click('Record entry'); eq(#E:Ledger(),1,'donation UI'); eq(E:Totals().balance,1000000,'balance UI'); click('#1 · Donation · 100.0000 g · Member'); eq(textHas('Private'),true,'private note displayed'); click('Reverse entry'); eq(E:Totals().balance,0,'reverse UI'); eq(#E:Ledger(),2,'reversal appended');
click('New'); local restricted=edit(5,'Draft'); restricted:SetFocus(); OH.guild.config={permissions={['2']={ranks=false}}}; UI.def.refresh(p); eq(active('Ledger (local)')==nil,true,'ledger hidden'); eq(restricted:HasFocus(),false,'focus cleared on permission loss'); eq(restricted:GetText(),'','private draft cleared on permission loss'); eq(textHas('Private'),false,'private detail cleared'); eq(active('Save')==nil,true,'project rights lost'); click('Crafting orders'); eq(active('Save')~=nil,true,'members can order');
OH.guild.config=nil; UI.def.refresh(p); click('Ledger (local)'); local stale=edit(5,'Unsaved private'); stale:SetFocus(); OH.guildKey='Other-Realm'; OH.guild={}; UI.def.refresh(p); eq(active('Save')~=nil,true,'reset to project'); eq(#E:Ledger(),0,'guild isolation'); eq(textHas('Unsaved private'),false,'no stale detail'); eq(stale:HasFocus(),false,'guild change clears focus'); eq(stale:GetText(),'','guild change clears draft');
-- Reproduce the reported user workflow as an ordinary guild member.
OH.playerName='Member'; UI.def.refresh(p); click('Crafting orders'); click('Save'); eq(textHas('Invalid item.'),true,'specific missing item feedback')
local input=edit(1,'123'); click('Save'); eq(textHas('Enter a whole quantity'),true,'specific missing quantity feedback')
local cleared=false; GetCursorInfo=function() return 'item',123,'item:123:0' end; ClearCursor=function() cleared=true end
input:OnReceiveDrag(); eq(input:GetText(),'123','dragged item ID'); eq(cleared,true,'accepted cursor cleared'); edit(2,'2'); click('Save'); eq(#E:List('order'),1,'ordinary member order'); eq(textHas('Saved locally.'),true,'publication feedback'); click('Start synchronization'); eq(textHas('Sync requested.'),true,'manual request feedback'); click('Start synchronization'); eq(textHas('Sync already requested'),true,'cooldown not generic error');
-- The live report: valid form, native rejection, local order must remain visible.
reject=true; edit(1,'2870'); edit(2,'1'); edit(4,'Officer'); edit(5,'Materials only'); click('Save')
eq(#E:List('order'),2,'failed transport still saves locally'); eq(E:PendingCount(),1,'pending publication visible'); eq(textHas('Saved locally. Transmission failed'),true,'accurate failure message'); eq(textHas('API_9'),true,'numeric API reason visible'); reject=false; click('Start synchronization'); eq(E:PendingCount(),0,'manual retry bypasses discovery cooldown'); eq(textHas('Retransmission requested'),true,'manual retry feedback')
-- Exercise each actual editor under both client languages. The stricter mock
-- simulates clients where touching visibility during focus can lose keyboard input.
local originalShown=W.SetShown
function W:SetShown(v) if self.kind=='edit' and self:HasFocus() then self:ClearFocus() end; originalShown(self,v) end
for _,locale in ipairs({'enUS','deDE'}) do
 OH.settings.language=locale; OH.InitLanguage(); OH.playerName='Officer'; OH.guildKey='Focus-'..locale; OH.guild={events={}}; wishes={}; widgets={}
 local panel=widget('panel'); UI.def.build(panel); UI.def.refresh(panel)
 for _,mode in ipairs({'EC_PROJECTS','EC_DEMAND','EC_ORDERS','EC_WISHES','EC_LEDGER'}) do
  click(OH.T(mode)); local input
  for _,w in ipairs(widgets) do if w.kind=='edit' and w.shown then input=w; break end end
  eq(input~=nil,true,locale..' '..mode..' editor visible')
  local draft=string.rep('x',65); input:SetText(draft); input:SetFocus()
  local updates=0; local function redraw() updates=updates+1; UI.def.refresh(panel) end
  local function stamp() return UI.InputContext(panel) end
  UI.RefreshInputScope(panel,redraw,stamp,true); updates=0
  for i=1,20 do UI.RefreshInputScope(panel,redraw,stamp,false) end
  eq(updates,0,locale..' '..mode..' shared background protection')
  eq(input:HasFocus(),true,locale..' '..mode..' repeated refresh retains keyboard focus')
  eq(input:GetText(),draft,locale..' '..mode..' draft unchanged')
  input:ClearFocus(); input:OnEditFocusLost(); eq(updates,1,locale..' '..mode..' deferred update resumes'); eq(input:GetText(),draft,locale..' '..mode..' deferred refresh retains draft')
 end
end
print('PASS: '..count..' economy UI assertions')
