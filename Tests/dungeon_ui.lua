-- Offline frame/widget contract test: exercises real browser UI callbacks.
-- It does not emulate rendering, game templates, protected calls or WoW layout.
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local now=1000000
function GetServerTime() return now end
local level=40
function UnitLevel() return level end
local OH={guild={},playerName='Self-Realm',listeners={}}
function OH:RegisterEvent(k,f) self.events=self.events or {}; self.events[k]=f end
function OH:Listen(k,f) self.listeners[k]=self.listeners[k] or {}; table.insert(self.listeners[k],f) end
function OH:Fire(k,...) for _,f in ipairs(self.listeners[k] or {}) do f(...) end end
function OH.SafeCall(f,...) f(...); return true end
local buttons,edits,lists,frames,prints={},{},{},{},{}
local methods={}; local focused; local timers={}
function OH.After(_,fn) timers[#timers+1]=fn end
local function tick() local jobs=timers; timers={}; for _,fn in ipairs(jobs) do fn() end end
local function widget(parent,name)
 local w=setmetatable({parent=parent,name=name,shown=true,enabled=true,text='',scripts={},width=920,level=1},{__index=methods})
 frames[#frames+1]=w; return w
end
function methods:SetText(s) self.text=s end
function methods:GetText() return self.text end
function methods:SetEnabled(v) self.enabled=v end
function methods:SetParent(p) self.parent=p end
function methods:GetParent() return self.parent end
function methods:HasFocus() return focused==self end
function methods:ClearFocus() if focused==self then focused=nil; for _,fn in ipairs(self.scripts.OnEditFocusLost or {}) do fn(self) end end end
function methods:SetFocus() if focused then focused:ClearFocus() end; focused=self end
function methods:GetFrameStrata() return 'HIGH' end
function methods:GetFrameLevel() return self.level end
function methods:SetFrameLevel(n) self.level=n end
function methods:GetWidth() return self.width end
function methods:SetWidth(n) self.width=n end
function methods:SetSize(w,h) self.width=w; self.height=h end
function methods:SetAllPoints(p) if p then self.width=p.width end end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetShown(v)
 local old={}; for _,f in ipairs(frames) do old[f]=f:IsVisible() end
 self.shown=v
 if focused and not focused:IsVisible() then focused:ClearFocus() end
 for _,f in ipairs(frames) do local visible=f:IsVisible(); if visible~=old[f] then for _,cb in ipairs(f.scripts[visible and 'OnShow' or 'OnHide'] or {}) do cb(f) end end end
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:HookScript(k,f) self.scripts[k]=self.scripts[k] or {}; table.insert(self.scripts[k],f) end
function methods:SetScript(k,f) self.scripts[k]={f} end
function methods:CreateTexture() return widget(self) end
for _,k in ipairs({'SetPoint','ClearAllPoints','SetFrameStrata','SetToplevel','SetMovable','EnableMouse','SetClampedToScreen','RegisterForDrag','StartMoving','StopMovingOrSizing','SetTitle','SetHeight','SetJustifyV','SetWordWrap','SetNumeric','SetAtlas','SetResizable','SetResizeBounds','SetNormalTexture','SetHighlightTexture','SetPushedTexture'}) do methods[k]=function() end end
UIParent=widget(nil,'UIParent'); UISpecialFrames={}; tinsert=table.insert
function CreateFrame(_,name,parent) local f=widget(parent,name); if name then _G[name]=f end; return f end
local UI={}; OH.UI=UI
function UI.Label(p,t) local w=widget(p); w:SetText(t); return w end
function UI.Button(p,t,_,cb) local w=widget(p); w:SetText(t); w.cb=cb; buttons[#buttons+1]=w; return w end
function UI.Check(p,t,get,set) local w=widget(p); w:SetText(t); w.get=get; w.set=set; return w end
function UI.Edit(p) local w=widget(p); edits[#edits+1]=w; return UI.TrackInput(w) end
function UI.List(p,opts)
 local l={frame=widget(p),opts=opts,headers={},rows={},items={}}
 for i in ipairs(opts.columns) do l.headers[i]=widget(l.frame) end
 function l:SetPoint() end
 function l:SetItems(items)
  self.renderCount=(self.renderCount or 0)+1; self.items=items
  -- Exercise the production row renderer, not just the list model.
  for _,item in ipairs(items) do local row={cells={}}; for _,col in ipairs(opts.columns) do row.cells[col.key]=widget(l.frame) end; opts.render(row,item) end
 end
 function l:Select(s) self.selected=s end
 lists[#lists+1]=l; return l
end
function UI:NameText(n) return n end
function UI:ShowMember(n) self.profile=n end
function UI:RegisterTab(def) self.def=def end
function UI:Toggle(name) self.opened=name; self.panel:Show() end
OH.Util={Now=function() return now end,Count=function(t) local n=0 for _ in pairs(t) do n=n+1 end return n end,Trim=function(t) return t end,Print=function(t) prints[#prints+1]=t end,ShortName=function(t) return t end}
local B={TTL=180,roles={{key='T',label='Tank'},{key='H',label='Heiler'},{key='D',label='Schaden'}},styles={'Entspannt','Normal'},voices={'Keiner','Discord'},catalog={{'Gnomeregan',30,45,nil,'DUNGEON_GNOMEREGAN'}},listings={},applications={},pending={},queries=0}
OH.DungeonBrowser=B
function B:DungeonLabel(value) return (OH.T or function(k) return k end)(value=="DUNGEON_GNOMEREGAN" and "Gnomeregan" or value) end
function B:Query() self.queries=self.queries+1 end
function B.Counts(r) local c={T=0,H=0,D=0}; for _,v in pairs(r.members) do c[v]=c[v]+1 end return c end
function B.Slots(r) return OH.Util.Count(r.members or {})+OH.Util.Count(r.party or {})+(r.outside or 0) end
function B:CanApplyRole(r,role) return self.Slots(r)<5 and self.Counts(r)[role]<({T=1,H=1,D=3})[role] end
local actualParty={}
function B:IsPartyPeer(n) return actualParty[n] end
function B:FindRoleRequest() return self.manualOwner,self.manualID end
function B:ReplyPartyRole(owner,role) self.reply={owner,role}; return true end
function B:SetPartyRole(name,role) self.own.party[name]=nil; self.own.members[name]=role; OH:Fire('DUNGEON_UPDATED'); return true end
local function listing(owner,id) return {id=id,at=now,dungeons={'Gnomeregan'},lo=30,hi=45,style=2,voice=1,note='',members={[owner]='T'}} end
function B:Create(dungeons,role,lo,hi,style,voice,note) self.own=listing(OH.playerName,'self'); self.own.dungeons=dungeons; self.own.members[OH.playerName]=role; self.own.note=note; self.listings[OH.playerName]=self.own; OH:Fire('DUNGEON_UPDATED'); return true end
function B:Close() self.own.closed=true; self.pending={}; OH:Fire('DUNGEON_UPDATED') end
function B:Apply(owner,role) self.applications[owner]={id=self.listings[owner].id,status='Angefragt',at=now,role=role}; OH:Fire('DUNGEON_UPDATED'); return true end
function B:Withdraw(owner) self.applications[owner]=nil; OH:Fire('DUNGEON_UPDATED') end
-- Optional locale run exercises the same UI callbacks under a real translation table.
local locale=arg and arg[1]
if locale then
 OH.settings={language=locale}
 assert(loadfile('Core/Localization.lua'))('Ordenshalle',OH)
 for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then assert(loadfile('Localization/'..entry[1]..'.lua'))('Ordenshalle',OH) end end
 OH.InitLanguage()
end
local T=OH.T or function(k) return k end
assert(loadfile('UI/Focus.lua'))('Ordenshalle',OH)
assert(loadfile('UI/DungeonBrowser.lua'))('Ordenshalle',OH)
eq(UI.def.name,'dungeons','tab registered'); eq(UI.def.visible(),true,'guild tab visible')
eq(UI:DungeonTabLabel(),T('Dungeonbrowser')..' (0)','empty count')
local panel=widget(UIParent); panel:Hide(); UI.panel=panel; UI.def.build(panel); panel:Show(); UI.def.refresh(panel)
local function get(text) text=text:sub(1,2)=='* ' and ('* '..T(text:sub(3))) or T(text); for _,b in ipairs(buttons) do if b.text==text and b:IsVisible() then return b end end error('visible button missing: '..text) end
local function click(text) local b=get(text); assert(b.enabled,'disabled '..text); b.cb(b) end
local content=get('Herauslösen').parent; eq(content.parent,panel,'initially docked')
B.listings['Leader-Realm']=listing('Leader-Realm','leader'); B.listings['Other-Realm']=listing('Other-Realm','other'); OH:Fire('DUNGEON_UPDATED')
eq(#lists[2].items,2,'browse lists two groups'); eq(UI:DungeonTabLabel(),T('Dungeonbrowser')..' (2)','tab count')
click('Meine Gruppe'); eq(#lists[2].items,0,'my group excludes strangers')
click('Gruppen finden'); lists[2].opts.onClick(lists[2].items[1],'LeftButton'); eq(lists[2].selected,'Leader-Realm','selection'); lists[2].opts.onClick(lists[2].items[1],'RightButton'); eq(UI.profile,'Leader-Realm','right click profile')
click('Heiler'); click('Bewerben'); click('Meine Gruppe'); eq(#lists[2].items,1,'my group includes application'); eq(lists[2].selected,'Leader-Realm','application selection')
click('Zurückziehen'); eq(#lists[2].items,0,'withdraw removes application')
click('Gruppe erstellen'); edits[1]:SetText('Custom'); edits[4]:SetText('Draft'); click('Herauslösen'); eq(content.parent,OrdenshalleDungeonBrowser,'same content moved'); eq(edits[4]:GetText(),'Draft','draft preserved'); eq(#lists,3,'no duplicate lists'); eq(OrdenshalleDungeonBrowser:IsShown(),true,'floating shown')
-- The detached browser also receives native events independently of Main.
edits[4]:SetFocus(); local before=lists[1].renderCount
for i=1,20 do OH:Fire('DUNGEON_UPDATED'); OH.events.GROUP_ROSTER_UPDATE(); UI.def.refresh(panel) end
eq(lists[1].renderCount,before,'detached background refresh deferred'); eq(edits[4]:HasFocus(),true,'detached editor retains focus'); eq(edits[4]:GetText(),'Draft','detached draft retained')
edits[4]:ClearFocus(); tick(); eq(lists[1].renderCount,before+1,'detached events coalesced after blur')
panel:Hide(); eq(content:IsVisible(),true,'floating independent of main'); click('Integrieren'); eq(content.parent,panel,'redocked'); eq(panel:IsShown(),true,'main opened'); eq(edits[1]:GetText(),'Custom','custom destination preserved')
click('* Heiler'); click('Gruppe ausschreiben'); eq(lists[2].selected,OH.playerName,'publish selects own group'); eq(#lists[2].items,1,'my group excludes unrelated'); eq(B.own.note,'Draft','published draft')
B.pending['Applicant-Realm']={role='D',at=now}; OH:Fire('DUNGEON_UPDATED'); eq(#prints,1,'new applicant alert'); OH:Fire('DUNGEON_UPDATED'); eq(#prints,1,'no repeat alert'); eq(UI:DungeonTabLabel(),T('Dungeonbrowser')..' (3) !','pending indicator'); eq(#lists[3].items,2,'applicant visible')
local applicant=lists[3].items[1]; if applicant.name~='Applicant-Realm' then applicant=lists[3].items[2] end
lists[3].opts.onClick(applicant,'RightButton'); eq(UI.profile,'Applicant-Realm','applicant profile'); eq(get('Annehmen').enabled,true,'accept enabled')
click('Herauslösen'); OrdenshalleDungeonBrowser:Hide(); eq(content.parent,panel,'close floating redocks'); eq(OrdenshalleDungeonBrowser:IsShown(),false,'floating closed')
click('Herauslösen'); UI.OpenDungeonBrowser(); eq(UI.opened,'dungeons','open dispatch'); eq(content.parent,panel,'slash-style open redocks'); eq(#lists[2].items,3,'browse restored')
-- Reproduce the reported mismatch: a remote listing exists, but its range differs.
local remote=listing('Higher-Realm','high'); remote.lo=55; remote.hi=60
B.listings['Higher-Realm']=remote; OH:Fire('DUNGEON_UPDATED')
eq(#lists[2].items,4,'default shows other level ranges')
local levelCheck
for _,f in ipairs(frames) do if f.get and f:IsVisible() and f.text==T('Alle Stufen anzeigen') then levelCheck=f end end
assert(levelCheck,'browse level checkbox'); eq(levelCheck.get(),true,'all levels default')
levelCheck.set(false); eq(#lists[2].items,3,'explicit level filter hides only mismatches')
local function hasText(text) for _,f in ipairs(frames) do if f:IsVisible() and f.text:find(text,1,true) then return true end end return false end
eq(hasText(string.format(T('%d durch Stufenfilter ausgeblendet'),1)),true,'hidden count is explicit')
UI.OpenDungeonBrowser('find','Higher-Realm'); eq(#lists[2].items,4,'toast clears restrictive filter'); eq(lists[2].selected,'Higher-Realm','toast selects exact listing'); eq(get('Bewerben').enabled,false,'out of range application remains blocked')
levelCheck.set(false); level=55; OH.events.PLAYER_LEVEL_UP(); eq(#lists[2].items,2,'level change refreshes filtered rows'); level=40; OH:Fire('ROSTER_UPDATED'); eq(#lists[2].items,3,'roster refresh re-evaluates filters')
UI.OpenDungeonBrowser('mine',OH.playerName,'Applicant-Realm'); eq(lists[2].selected,OH.playerName,'application toast selects own listing'); eq(lists[3].selected,'Applicant-Realm','application toast selects applicant'); eq(get('Annehmen').enabled,true,'accept actionable immediately'); eq(#lists[3].items,2,'pending application remains visible')
UI.OpenDungeonBrowser('find','Higher-Realm'); eq(lists[2].selected,'Higher-Realm','explicit group selection from mine')
-- A role prompt must appear even if the main window is closed.
local existing=B.listings['Leader-Realm']; existing.party={[OH.playerName]=true}; actualParty['Leader-Realm']=true
panel:Hide(); OH:Fire('DUNGEON_ROLE_REQUEST','Leader-Realm',existing.id)
local picker=OrdenshalleDungeonRolePicker
assert(picker,'role check created'); eq(picker:IsVisible(),true,'standalone role check visible')
eq(picker.roles[1].button.enabled,false,'already filled tank role disabled')
eq(picker.roles[2].button.enabled,true,'healer role available')
picker.roles[2].button.cb(); eq(B.reply[1],'Leader-Realm','reply sent to listing owner'); eq(B.reply[2],'H','healer selected'); eq(picker:IsShown(),false,'role check closes after send')
B.manualOwner='Leader-Realm'; B.manualID=existing.id; UI.OpenDungeonRoleCheck(); eq(picker:IsShown(),true,'manual role command reopens pending prompt'); picker:Hide()
UI.OpenDungeonBrowser('mine','Leader-Realm',OH.playerName)
eq(lists[2].selected,'Leader-Realm','unassigned party member sees own listing'); eq(#lists[3].items,2,'unassigned party member visible'); eq(get('DB_ROLE_PICK').enabled,true,'role picker can be reopened')
click('DB_ROLE_PICK'); eq(picker:IsShown(),true,'role check reopened'); existing.party=nil; existing.members[OH.playerName]='H'; OH:Fire('DUNGEON_UPDATED'); eq(picker:IsShown(),false,'confirmed role closes pending picker')
-- Organizer can assign a role manually for a party member without the addon.
actualParty['Other-Realm']=true; B.own.party={['Other-Realm']=true}; UI.OpenDungeonBrowser('mine',OH.playerName,'Other-Realm')
eq(get('DB_ROLE_PICK').enabled,true,'manual role assignment available'); click('DB_ROLE_PICK'); eq(picker:IsShown(),true,'manual role picker opens'); picker.roles[3].button.cb(); eq(B.own.members['Other-Realm'],'D','manual role applied')
now=now+181; OH:Fire('DUNGEON_UPDATED'); eq(UI:DungeonTabLabel(),T('Dungeonbrowser')..' (0) !','expired listings excluded'); eq(#lists[2].items,0,'expired rows removed'); eq(get('Bewerben').enabled,false,'stale selection disabled')
OH.guild=nil; OH:Fire('GUILD_LEFT'); eq(UI.def.visible(),false,'hidden outside guild'); eq(edits[1]:GetText(),'','custom cleared on guild leave'); eq(edits[4]:GetText(),'','note cleared on guild leave')
print('PASS: '..count..' dungeon UI assertions')
