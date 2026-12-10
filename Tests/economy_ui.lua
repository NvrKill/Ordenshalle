-- Offline economy workspace UI smoke test (not a rendering test).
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
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua'); load('Core/Permissions.lua'); load('Modules/Economy.lua'); local E=OH.Economy
local wishes={}; local bank=nil
OH.Bank={MyWishes=function() return wishes end,SetWish=function(_,id,n) wishes[id]=n>0 and n or nil end,AllWishes=function() local t={}; for id,n in pairs(wishes) do t[#t+1]={name='Officer',itemID=id,count=n} end; return t end,Snapshot=function() return bank end,Count=function() return 5 end}
OH.Professions={CraftersOf=function() return {{name='Member'}} end}; OH.Comm.Pending=function() return 0 end
C_Item={GetItemNameByID=function(id) return id==123 and 'Thorium Bar' or nil end}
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
load('UI/EconomyTab.lua'); eq(UI.def.name,'economy','tab'); local p=widget('panel'); UI.def.build(p); UI.def.refresh(p)
eq(active('Save')~=nil,true,'officer project form'); edit(1,'Bank tabs'); edit(2,'350'); edit(3,'100'); edit(5,'Guild investment'); click('Save'); eq(#E:List('project'),1,'project UI'); eq(E:List('project')[1].r.goal,3500000,'gold UI'); eq(E:List('project')[1].r.funded,1000000,'funded UI'); click('Bank tabs · Officer'); eq(textHas('100.0000 g / 350.0000 g'),true,'funding display'); edit(3,'200'); click('Save'); eq(E:List('project')[1].r.funded,2000000,'funding update');
click('Material demand'); edit(1,'123'); edit(2,'25'); edit(5,'Need bars'); click('Save'); eq(#E:List('demand'),1,'demand UI'); click('Thorium Bar (#123) × 25 · Officer'); eq(textHas('Visible bank stock: Unknown'),true,'unknown stock'); bank={tabs={[1]={}}}; UI.def.refresh(p); eq(textHas('Demand less visible stock: 20'),true,'visible deficit');
click('Crafting orders'); edit(1,'123'); edit(2,'4'); click('Save'); eq(#E:List('order'),1,'crafting UI'); eq(E:List('order')[1].r.status,'OPEN','default open'); click('Thorium Bar (#123) × 4 · Officer · Open'); eq(textHas('Known crafters: Member'),true,'recipe match'); edit(3,'ASSIGNED'); edit(4,'Member'); click('Save'); eq(E:List('order')[1].r.crafter,'Member','assign crafter'); eq(E:List('order')[1].r.status,'ASSIGNED','assigned');
click('Wishlists'); edit(1,'123'); edit(2,'9'); click('Save'); eq(E:Wishes()[1].qty,9,'wishlist UI'); click('Thorium Bar (#123) · 9'); edit(2,'0'); click('Save'); eq(#E:Wishes(),0,'remove wish UI');
click('Ledger (local)'); edit(2,'100'); edit(3,'Member'); edit(4,'Bank tabs'); edit(5,'Private'); click('Record entry'); eq(#E:Ledger(),1,'donation UI'); eq(E:Totals().balance,1000000,'balance UI'); click('#1 · Donation · 100.0000 g · Member'); eq(textHas('Private'),true,'private note displayed'); click('Reverse entry'); eq(E:Totals().balance,0,'reverse UI'); eq(#E:Ledger(),2,'reversal appended');
OH.guild.config={permissions={['2']={ranks=false}}}; UI.def.refresh(p); eq(active('Ledger (local)')==nil,true,'ledger hidden'); eq(textHas('Private'),false,'private detail cleared'); eq(active('Save')==nil,true,'project rights lost'); click('Crafting orders'); eq(active('Save')~=nil,true,'members can order');
OH.guild.config=nil; UI.def.refresh(p); click('Ledger (local)'); edit(5,'Unsaved private'); OH.guildKey='Other-Realm'; OH.guild={}; UI.def.refresh(p); eq(active('Save')~=nil,true,'reset to project'); eq(#E:Ledger(),0,'guild isolation'); eq(textHas('Unsaved private'),false,'no stale detail');
print('PASS: '..count..' economy UI assertions')
