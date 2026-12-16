-- Real stock/history definitions; mock the shell to check navigation and lazy loading.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={guildKey='Guild-Realm',guild={},settings={language='enUS'}}
function GetRealmName() return 'Realm' end; function GetServerTime() return 1700000000 end; date=os.date
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua')
C_Item={GetItemNameByID=function(i) assert(i>0); return 'Item '..i end,GetItemIconByID=function() end,GetItemQualityByID=function() end}
OH.Bank={Snapshot=function() return nil end,Items=function() return {} end,AllWishes=function() return {} end}
local records={{at=1700000000,name='A-Realm',tab=1,kind='deposit',item=100,count=5,from=0,to=0},{at=1699999999,name='B-Realm',tab=0,kind='repair',item=0,count=12345,from=0,to=0,private=true}}
local requests=0; OH.BankLog={Rows=function() return records end,Request=function() requests=requests+1 end,AccessStamp=function() return 'access' end}
local UI={defs={}}; OH.UI=UI; local buttons,lists,search={},{},{}
local function widget(text)
 local w={text=text or '',shown=true,scripts={},points={}}
 function w:SetPoint(...) self.points[#self.points+1]={...} end
 function w:SetText(v) self.text=tostring(v) end
 function w:HookScript(k,f) self.scripts[k]=f end
 function w:SetShown(v) if self.shown==v then return end; self.shown=v; local f=self.scripts[v and 'OnShow' or 'OnHide']; if f then f(self) end end
 function w:Hide() self:SetShown(false) end
 return w
end
function UI:RegisterTab(def) assert(not self.defs[def.name]); self.defs[def.name]=def end
function UI:Toggle(id)
 local d=assert(self.defs[id],id); if d.visible and not d.visible() then return end
 if not d.panel then d.panel=widget(); d.panel:Hide(); d.build(d.panel) end
 for _,v in pairs(self.defs) do if v.panel then v.panel:SetShown(v==d) end end
 self.selected=id; d.refresh(d.panel)
end
function UI.Search(parent,_,fn) local w=widget(); w.fn=fn; search[parent]=w; return w end
function UI.Button(parent,text,_,fn) local w=widget(text); w.fn=fn; w.parent=parent; buttons[#buttons+1]=w; return w end
function UI.FlatButton(parent,text,width,_,fn) return UI.Button(parent,text,width,fn) end
function UI.Label(_,text) return widget(text) end
function UI.List(parent,opts)
 local l={frame=widget(),opts=opts,items={},parent=parent}
 function l:SetPoint() end
 function l:SetItems(items) self.items=items end
 lists[#lists+1]=l; return l
end
local choices; function UI.ChoiceMenu(_,_,opts,_,select) choices={opts=opts,select=select} end
local function button(text) for _,w in ipairs(buttons) do if w.text==text and w.parent.shown then return w end end end
local function click(text) local w=assert(button(text),text); w.fn(w) end
load('UI/BankTab.lua'); load('UI/BankLogTab.lua')
eq(UI.defs.banklog.label,'BL_LOG','independent localized navigation entry'); eq(UI.defs.banklog.visible(),true,'visible with guild')
UI:Toggle('bank'); local stock=UI.defs.bank.panel
eq(stock.shown,true,'inventory initially visible'); eq(UI.defs.banklog.panel,nil,'history lazily built'); eq(#lists,2,'no history allocation yet'); eq(button('Bank log').points[1][2],stock,'explicit panel-relative anchor')
click('Bank log'); local panel=UI.defs.banklog.panel; eq(stock.shown,false,'inventory hidden'); eq(panel.shown,true,'history shown'); eq(UI.selected,'banklog','separate selected page'); eq(#lists[3].items,2,'history populated'); eq(requests,1,'request on opening'); eq(panel.inputContext(),'access','privacy context connected')
local r={cells={}}; for _,col in ipairs(lists[3].opts.columns) do r.cells[col.key]=widget() end
lists[3].opts.render(r,records[1]); eq(r.cells.item.text,'Item 100','item rendered'); eq(r.cells.count.text,'5','quantity rendered'); eq(r.cells.kind.text,'Deposit','action rendered')
lists[3].opts.render(r,records[2]); eq(r.cells.item.text,'Gold','gold rendered'); eq(r.cells.count.text,'1g 23s 45c','exact money'); eq(r.cells.kind.text,'Repair','repair rendered'); eq(r.cells.tab.text,'Gold · local','local marker')
search[panel].fn('Item 100'); eq(#lists[3].items,1,'item search'); search[panel].fn(''); click('All tabs'); eq(choices.opts[1].value,-1,'money filter choice'); choices.select(-1); eq(#lists[3].items,1,'gold filter'); eq(lists[3].items[1].tab,0,'gold filter result'); click('Sync log'); eq(requests,2,'manual sync'); click('Bank inventory'); eq(stock.shown,true,'return inventory'); eq(panel.shown,false,'log hidden')
UI:Toggle('banklog'); eq(requests,3,'request on reopening'); eq(UI.defs.banklog.panel,panel,'reuses dedicated panel'); eq(#lists[3].items,1,'filter retained')
local saved=OH.BankLog; OH.BankLog=nil; UI.defs.banklog.refresh(panel); eq(#lists[3].items,0,'missing module no stale rows'); eq(panel.status.text:find('Modules/BankLog.lua',1,true)~=nil,true,'missing module diagnostic'); click('Sync log'); eq(requests,3,'missing module sync safely ignored'); OH.BankLog=saved
OH.guild=nil; OH.guildKey=nil; UI.defs.banklog.refresh(panel); eq(#lists[3].items,0,'guild leave clears history'); eq(panel.status.text,'','status cleared'); eq(UI.defs.banklog.visible(),false,'hidden outside guild')
OH.guild={}; OH.guildKey='Guild-Realm'; OH.settings.language='deDE'; OH.InitLanguage(); eq(OH.T(UI.defs.banklog.label),'Bankprotokoll','German navigation label'); panel:Hide(); stock:Hide(); UI.defs.banklog.panel=nil; UI:Toggle('banklog'); eq(button('Bankbestand')~=nil,true,'German return control'); eq(button('Protokoll abgleichen')~=nil,true,'German sync control'); eq(button('Alle Fächer')~=nil,true,'German filter control');
print('PASS: '..count..' bank log UI assertions')
