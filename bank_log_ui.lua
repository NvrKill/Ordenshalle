-- Real BankTab wiring with mock list renderer and widgets.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={guildKey='Guild-Realm',guild={},settings={language='enUS'}}
function GetRealmName() return 'Realm' end; function GetServerTime() return 1700000000 end; date=os.date
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Util.lua'); load('Core/Localization.lua'); load('Localization/enUS.lua'); load('Localization/deDE.lua')
C_Item={GetItemNameByID=function(i) assert(i>0); return 'Item '..i end,GetItemIconByID=function() end,GetItemQualityByID=function() end}
OH.Bank={Snapshot=function() return nil end,Items=function() return {} end,AllWishes=function() return {} end}
local records={{at=1700000000,name='A-Realm',tab=1,kind='deposit',item=100,count=5,from=0,to=0},{at=1699999999,name='B-Realm',tab=0,kind='repair',item=0,count=12345,from=0,to=0,private=true}}
local requests=0; OH.BankLog={Rows=function() return records end,Request=function() requests=requests+1 end,AccessStamp=function() return 'access' end}
local UI={}; OH.UI=UI; local buttons,lists,search={},{}
local function widget(text)
 local w={text=text or '',shown=true}; function w:SetPoint() end; function w:SetText(v) self.text=tostring(v) end; function w:SetShown(v) self.shown=v end; function w:Hide() self.shown=false end; return w
end
function UI:RegisterTab(def) self.def=def end
function UI.Search(_,_,fn) search=widget(); search.fn=fn; return search end
function UI.Button(_,text,_,fn) local w=widget(text); w.fn=fn; buttons[#buttons+1]=w; return w end
function UI.Label(_,text) return widget(text) end
function UI.List(_,opts)
 local l={frame=widget(),opts=opts,items={}}
 function l:SetPoint() end
 function l:SetItems(items) self.items=items end
 lists[#lists+1]=l; return l
end
local choices; function UI.ChoiceMenu(_,_,opts,_,select) choices={opts=opts,select=select} end
local function button(text) for _,w in ipairs(buttons) do if w.text==text then return w end end end
local function click(text) local w=assert(button(text),text); w.fn(w) end
load('UI/BankTab.lua'); local panel=widget(); UI.def.build(panel); UI.def.refresh(panel)
eq(lists[1].frame.shown,true,'inventory initially visible'); eq(lists[3].frame.shown,false,'history initially hidden')
click('Bank log'); eq(lists[1].frame.shown,false,'inventory hidden'); eq(lists[3].frame.shown,true,'history shown'); eq(#lists[3].items,2,'history populated'); eq(requests,1,'request on opening'); eq(panel.inputContext(),'access','privacy context connected')
local r={cells={}}; for _,col in ipairs(lists[3].opts.columns) do r.cells[col.key]=widget() end
lists[3].opts.render(r,records[1]); eq(r.cells.item.text,'Item 100','item rendered'); eq(r.cells.count.text,'5','quantity rendered'); eq(r.cells.kind.text,'Deposit','action rendered')
lists[3].opts.render(r,records[2]); eq(r.cells.item.text,'Gold','gold rendered'); eq(r.cells.count.text,'1g 23s 45c','exact money'); eq(r.cells.kind.text,'Repair','repair rendered'); eq(r.cells.tab.text,'Gold · local','local marker')
search.fn('Item 100'); eq(#lists[3].items,1,'item search'); search.fn(''); click('All tabs'); eq(choices.opts[1].value,-1,'money filter choice'); choices.select(-1); eq(#lists[3].items,1,'gold filter'); eq(lists[3].items[1].tab,0,'gold filter result'); click('Sync log'); eq(requests,2,'manual sync'); click('Bank inventory'); eq(lists[1].frame.shown,true,'return inventory'); eq(lists[3].frame.shown,false,'log hidden')
click('Bank log'); OH.guild=nil; OH.guildKey=nil; UI.def.refresh(panel); eq(#lists[3].items,0,'guild leave clears history'); eq(panel.status.text,'','status cleared')
print('PASS: '..count..' bank log UI assertions')
