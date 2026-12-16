-- Ordenshalle: the main window (portrait = guild emblem, tabs at the bottom
-- like the classic social frame).
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util
local Main = OH:NewModule("MainWindow")

UI.EMBLEMS = {
    { key = "ewiges-wappen", label = "Ewiges Wappen" },
    { key = "gekreuzte-klingen", label = "Gekreuzte Klingen" },
    { key = "metkrug", label = "Der Metkrug" },
    { key = "gezinkter-wuerfel", label = "Gezinkter W20" },
    { key = "ewige-sanduhr", label = "Die ewige Sanduhr" },
    { key = "pflaster-schild", label = "Das geflickte Schild" },
}
UI.DEFAULT_EMBLEM = "ewiges-wappen"

UI.tabs = {}

function UI:RegisterTab(def)
    self.tabs[#self.tabs + 1] = def
end

function UI:EmblemKey()
    local key = OH.guild and OH.Guild:Config().emblem
    for _, emblem in ipairs(self.EMBLEMS) do
        if emblem.key == key then return key end
    end
    return self.DEFAULT_EMBLEM
end

function UI:EmblemTexture()
    return OH.media .. "Emblems\\" .. self:EmblemKey() .. ".tga"
end

-- Name with class color; optional race icon and rank badge in front.
function UI:NameText(name, colored, withIcons)
    if not name then return "?" end
    local member = OH.Roster and OH.Roster:Get(name)
    local text = Util.ShortName(name)
    if colored ~= false and member and member.classFile then text = Util.ClassColored(text, member.classFile) end
    if withIcons and member then
        local race, sex = OH.Roster:RaceAndSex(name)
        text = OH.Chat:RankBadge(member.rankOrder) .. OH.Chat:RaceIcon(race, sex) .. text
    end
    return text
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local frame
local groups={
 {title='Orden',items={{'dashboard','Interface\\Icons\\INV_Misc_Book_11'},{'members','Interface\\Icons\\INV_Misc_GroupLooking'},{'players','Interface\\Icons\\INV_Misc_Book_09'},{'statistics','Interface\\Icons\\INV_Misc_Spyglass_03'}}},
 {title='Aktivitäten',items={{'raidevents','Interface\\Icons\\INV_Misc_Book_11'},{'dungeons','Interface\\Icons\\Ability_DualWield'},{'chronicle','Interface\\Icons\\INV_Scroll_03'},{'community','Interface\\Icons\\INV_Letter_15'}}},
 {title='Wirtschaft',items={{'economy','Interface\\Icons\\INV_Misc_Coin_01'},{'bank','Interface\\Icons\\INV_Misc_Coin_01'},{'banklog','Interface\\Icons\\INV_Scroll_03'},{'professions','Interface\\Icons\\Trade_BlackSmithing'}}},
 {title='Verwaltung',items={{'management','Interface\\Icons\\INV_Misc_Book_11'},{'officers','Interface\\Icons\\INV_Shield_04'},{'sync','Interface\\Icons\\INV_Misc_Gear_01'},{'adminsync','Interface\\Icons\\INV_Misc_Book_11'},{'options','Interface\\Icons\\INV_Misc_Wrench_01'},{'appearance','Interface\\Icons\\INV_Misc_Note_01'},{'immersion','Interface\\Icons\\INV_Misc_Spyglass_02'}}},
}
local function visible(def) return not def.visible or def.visible() end
local function findTab(name)
 for i,d in ipairs(UI.tabs) do if d.name==name then return i,d end end
end
function UI:AddonUserCount()
 if not OH.guild then return 0 end
 local count=0
 for _,m in ipairs(OH.Roster:All()) do
  if OH.guild.records[m.name] or OH.Sync.peers[m.name] or m.name==OH.playerName then count=count+1 end
 end
 return count
end
local function updateHeader()
 if not frame then return end
 frame.title:SetText('Ordenshalle  /  '..(OH.Guild.name or T('Keine Gilde')))
 frame.emblem:SetTexture(UI:EmblemTexture())
 frame.version:SetText('v'..tostring(OH.version))
 if not OH.guild then frame.summary:SetText(T('Du bist in keiner Gilde.')); frame.motd:SetText(''); frame.status:SetText(T('Keine Gilde')); return end
 local roster=OH.Roster
 frame.summary:SetText(string.format(T('%s online von %d Charakteren · %d Spieler · %d mit Addon'),Util.Colored(roster:OnlineCount(),Util.GREEN),roster:Count(),OH.Players:Count(),UI:AddonUserCount()))
 local motd=C_GuildInfo and C_GuildInfo.GetMOTD and C_GuildInfo.GetMOTD() or ''
 if not Util.Accessible(motd) or type(motd)~='string' then motd='' end
 frame.motd:SetText(motd)
 frame.status:SetText(string.format(T('Sync: %d ausstehend · %d bekannte Kontakte'),Util.Count(OH.Sync.pending or {}),Util.Count(OH.Sync.peers or {})))
end
-- WoW frames cannot be destroyed reliably during a session. Build each page
-- only when actually selected; retain it afterwards to preserve drafts and state.
local function ensurePanel(def)
 if def.panel then return def.panel end
 local panel=CreateFrame('Frame',nil,frame.content); panel:SetAllPoints(frame.content); panel:Hide(); def.panel=panel
 def.building=true
 local ok=OH.SafeCall(def.build,panel)
 def.building=nil
 if not ok then def.failed=true; local err=UI.Text(panel,T('Ansicht konnte nicht geladen werden.'),'accent'); err:SetPoint('TOPLEFT',8,-8) end
 return panel
end
function UI:PanelCounts()
 local count=0
 for _,def in ipairs(self.tabs) do if def.panel then count=count+1 end end
 return count,#self.tabs
end
local function refreshPanel(def, force)
 if def and def.panel and def.refresh and not def.failed and not def.building then
  UI.RefreshInputScope(def.panel,function() def.refresh(def.panel) end,function() return UI.InputContext(def.panel) end,force)
 end
end
local function selectTab(index)
 if not frame then return end
 local def=UI.tabs[index]
 if not def or not visible(def) then index,def=findTab('dashboard') end
 if not def or def.building then return end
 frame.selectedTabIndex=index
 UI:Appearance().lastPage=def.name
 ensurePanel(def)
 for i,d in ipairs(UI.tabs) do
  if d.panel then
   if i~=index then UI.CancelInputRefresh(d.panel) end
   UI.SetInputShown(d.panel,i==index)
  end
  if d.tab then d.tab:SetSelected(i==index) end
 end
 frame.pageTitle:SetText(def.tabLabel and def.tabLabel() or T(def.label))
 refreshPanel(def,true)
end
function UI:SelectTabByName(name)
 local i=findTab(name); if i then
  if frame and frame.minimized then UI:RestoreWindow() end
  selectTab(i)
 end
end
local function navLabel(def)
 return def.tabLabel and def.tabLabel() or T(def.label)
end
local function updateTabVisibility()
 if not frame then return end
 local compact=UI:Appearance().sidebar
 local y=-6
 for _,g in ipairs(groups) do
  local count=0
  for _,item in ipairs(g.items) do local _,d=findTab(item[1]); if d and visible(d) then count=count+1 end end
  g.heading:SetShown(count>0 and not compact)
  for _,item in ipairs(g.items) do local _,d=findTab(item[1]); if d and d.tab then d.tab:SetShown(visible(d)) end end
  if count>0 then
   if not compact then g.heading:ClearAllPoints(); g.heading:SetPoint('TOPLEFT',frame.sidebar,'TOPLEFT',12,y); y=y-22 else y=y-6 end
   for _,item in ipairs(g.items) do
    local _,d=findTab(item[1]); if d and d.tab then
     d.tab:SetShown(visible(d))
     if visible(d) then
      d.tab:ClearAllPoints(); d.tab:SetPoint('TOPLEFT',frame.sidebar,'TOPLEFT',6,y); d.tab:SetPoint('RIGHT',frame.sidebar,'RIGHT',-6,0)
      d.tab:SetText(compact and '' or navLabel(d)); y=y-22
     end
    end
   end
   y=y-7
  end
 end
 local d=UI.tabs[frame.selectedTabIndex or 0]
 if d and not visible(d) then selectTab(findTab('dashboard'))
 elseif d then frame.pageTitle:SetText(navLabel(d)) end
end
local function savePosition()
 if not frame then return end
 local point,_,rp,x,y=frame:GetPoint()
 if point and rp then OH.charDB.window={point,rp,x,y} end
end
local function applyGeometry()
 if not frame then return end
 local p=UI:Appearance()
 local sw,sh=UIParent:GetWidth(),UIParent:GetHeight()
 if not sw or sw<100 then sw=1280 end; if not sh or sh<100 then sh=720 end
 local scale=UI:FitScale(p.width,p.height,sw,sh,p.scale)
 frame:SetScale(scale)
 frame:SetSize(p.width,frame.minimized and 82 or p.height)
 frame.sidebar:SetWidth(p.sidebar and 50 or 190)
 frame.collapse:SetText(p.sidebar and '>' or '<')
 updateTabVisibility()
end
function UI:ApplyAppearance()
 self:ApplyTheme(); applyGeometry()
end
function UI:ResetLayout()
 if frame and frame.minimized then self:RestoreWindow() end
 local p=self:Appearance(); p.width=1280; p.height=690; p.scale=1; p.sidebar=false; p.locked=false
 p.restore=nil; OH.charDB.window=nil
 if frame then frame:ClearAllPoints(); frame:SetPoint('CENTER',UIParent,'CENTER',0,0) end
 self:ApplyAppearance()
end
local function setMinimized(value)
 if not frame then return end
 frame.minimized=value
 frame.sidebar:SetShown(not value); frame.footer:SetShown(not value); frame.titlebar:SetShown(not value); frame.content:SetShown(not value)
 if frame.grip then frame.grip:SetShown(not value) end
 applyGeometry()
 if not value and frame:IsShown() then refreshPanel(UI.tabs[frame.selectedTabIndex or 0],true) end
end
function UI:RestoreWindow() setMinimized(false) end
local function maximize()
 if frame.minimized then setMinimized(false) end
 local p=UI:Appearance()
 if p.restore then
  p.width=UI.Clamp(p.restore[1],UI.MIN_WIDTH,UI.MAX_WIDTH,1280); p.height=UI.Clamp(p.restore[2],UI.MIN_HEIGHT,UI.MAX_HEIGHT,690); p.restore=nil
 else
  p.restore={p.width,p.height}; p.width=UI.Clamp((UIParent:GetWidth()-36)/p.scale,UI.MIN_WIDTH,UI.MAX_WIDTH,1280); p.height=UI.Clamp((UIParent:GetHeight()-36)/p.scale,UI.MIN_HEIGHT,UI.MAX_HEIGHT,690)
 end
 frame:ClearAllPoints(); frame:SetPoint('CENTER',UIParent,'CENTER',0,0); applyGeometry(); savePosition()
end
-- Search local navigation and cached roster; never send a query on the wire.
function UI:SearchResults(query)
 local q=Util.SearchKey(Util.Trim(query or '')); local out={}
 if q=='' then return out end
 for _,g in ipairs(groups) do for _,item in ipairs(g.items) do
  local _,d=findTab(item[1]); if d and visible(d) and (Util.Contains(T(d.label),q) or Util.Contains(d.name,q)) then out[#out+1]={label=T(d.label),page=d.name} end
 end end
 for _,id in ipairs({'calendar','quality'}) do local _,d=findTab(id); if d and visible(d) and (Util.Contains(T(d.label),q) or Util.Contains(d.name,q)) then out[#out+1]={label=T(d.label),page=d.name} end end
 if OH.guild then
  for _,m in ipairs(OH.Roster:All()) do if Util.Contains(m.name,q) or Util.Contains(Util.ShortName(m.name),q) then out[#out+1]={label=UI:NameText(m.name,true),member=m.name} end end
 end
 return out
end
local function createFrame()
 frame=CreateFrame('Frame','OrdenshalleFrame',UIParent)
 frame:SetFrameStrata('HIGH'); frame:SetToplevel(true); frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
 frame:Hide()
 tinsert(UISpecialFrames,'OrdenshalleFrame')
 local p=UI:Appearance()
 frame:SetSize(p.width,p.height); frame:SetPoint('CENTER',UIParent,'CENTER',0,0)
 local saved=OH.charDB.window
 local points={TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true,CENTER=true}
 if type(saved)=='table' and points[saved[1]] and points[saved[2]] and type(saved[3])=='number' and type(saved[4])=='number' then
  frame:ClearAllPoints(); frame:SetPoint(saved[1],UIParent,saved[2],saved[3],saved[4])
 end
 frame.background=UI.Surface(frame,'bg')
 local header=CreateFrame('Frame',nil,frame); header:SetPoint('TOPLEFT'); header:SetPoint('TOPRIGHT'); header:SetHeight(82); UI.Surface(header,'panel'); header:EnableMouse(true); header:RegisterForDrag('LeftButton')
 header:SetScript('OnDragStart',function() if not UI:Appearance().locked then frame:StartMoving() end end)
 header:SetScript('OnDragStop',function() frame:StopMovingOrSizing(); savePosition() end)
 frame.emblem=header:CreateTexture(nil,'ARTWORK'); frame.emblem:SetSize(48,48); frame.emblem:SetPoint('TOPLEFT',12,-10)
 frame.title=UI.Text(header,'Ordenshalle','accent','GameFontNormalLarge'); frame.title:SetPoint('TOPLEFT',70,-10); frame.title:SetPoint('RIGHT',-415,0); frame.title:SetWordWrap(false)
 frame.summary=UI.Text(header,'','muted'); frame.summary:SetPoint('TOPLEFT',70,-37); frame.summary:SetPoint('RIGHT',-15,0); frame.summary:SetWordWrap(false)
 frame.motd=UI.Text(header,'','muted'); frame.motd:SetPoint('TOPLEFT',70,-57); frame.motd:SetPoint('RIGHT',-15,0); frame.motd:SetWordWrap(false)
 local close=UI.FlatButton(header,'X',30,26,function() frame:Hide() end); close:SetPoint('TOPRIGHT',-10,-9); UI.Tooltip(close,T('Schließen'))
 local max=UI.FlatButton(header,'[ ]',36,26,maximize); max:SetPoint('RIGHT',close,'LEFT',-5,0); UI.Tooltip(max,T('Maximieren / Wiederherstellen'))
 local min=UI.FlatButton(header,'–',30,26,function() setMinimized(not frame.minimized) end); min:SetPoint('RIGHT',max,'LEFT',-5,0); UI.Tooltip(min,T('Minimieren'))
 local settings=UI.FlatButton(header,'*',30,26,function() UI:SelectTabByName('appearance') end); settings:SetPoint('RIGHT',min,'LEFT',-5,0); UI.Tooltip(settings,T('Darstellung'))
 local sidebar=CreateFrame('Frame',nil,frame); sidebar:SetPoint('TOPLEFT',frame,'TOPLEFT',0,-83); sidebar:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',0,34); sidebar:SetWidth(190); UI.Surface(sidebar,'panel'); frame.sidebar=sidebar
 local footer=CreateFrame('Frame',nil,frame); frame.footer=footer; footer:SetPoint('BOTTOMLEFT'); footer:SetPoint('BOTTOMRIGHT'); footer:SetHeight(32); UI.Surface(footer,'panel')
 frame.collapse=UI.FlatButton(footer,'<',36,24,function() local cfg=UI:Appearance(); cfg.sidebar=not cfg.sidebar; applyGeometry() end); frame.collapse:SetPoint('LEFT',7,0); UI.Tooltip(frame.collapse,T('Navigation ein-/ausklappen'))
 frame.status=UI.Text(footer,'','muted'); frame.status:SetPoint('LEFT',50,0); frame.status:SetPoint('RIGHT',-150,0); frame.status:SetWordWrap(false)
 frame.version=UI.Text(footer,'','accent'); frame.version:SetPoint('RIGHT',-29,0)
 local titlebar=CreateFrame('Frame',nil,frame); frame.titlebar=titlebar; titlebar:SetPoint('TOPLEFT',sidebar,'TOPRIGHT',12,0); titlebar:SetPoint('TOPRIGHT',frame,'TOPRIGHT',-12,-83); titlebar:SetHeight(31)
 frame.pageTitle=UI.Text(titlebar,'','accent','GameFontNormalLarge'); frame.pageTitle:SetPoint('LEFT',0,0)
 local content=CreateFrame('Frame',nil,frame); content:SetPoint('TOPLEFT',titlebar,'BOTTOMLEFT',0,-5); content:SetPoint('BOTTOMRIGHT',frame,'BOTTOMRIGHT',-12,39); frame.content=content
 for _,g in ipairs(groups) do
  g.heading=UI.Text(sidebar,T(g.title),'muted','GameFontNormalSmall')
  for _,item in ipairs(g.items) do
   local index,def=findTab(item[1]); if def then
    local tab=UI.FlatButton(sidebar,T(def.label),176,21,function() selectTab(index) end)
    tab.label:ClearAllPoints(); tab.label:SetPoint('LEFT',31,0); tab.label:SetPoint('RIGHT',-4,0); tab.label:SetJustifyH('LEFT')
    local icon=tab:CreateTexture(nil,'ARTWORK'); icon:SetSize(17,17); icon:SetPoint('LEFT',8,0); icon:SetTexture(item[2]); tab.icon=icon
    UI.Tooltip(tab,T(def.label)); def.tab=tab
   end
  end
 end
 local results=CreateFrame('Frame',nil,frame); results:SetFrameStrata('DIALOG'); results:SetSize(295,36); results:SetPoint('TOPRIGHT',header,'TOPRIGHT',-163,-34); UI.Surface(results,'raised'); results:Hide(); results:EnableMouse(true)
 local resultButtons={}; local resultEntries={}; local search
 local function dismiss() results:Hide() end
 for i=1,10 do
  local btn=UI.FlatButton(results,'',283,27,function()
   local entry=resultEntries[i]; if not entry then return end
   dismiss(); search:SetText(''); search:ClearFocus()
   if entry.page then UI:SelectTabByName(entry.page) elseif entry.member and OH.guild and OH.Roster:Get(entry.member) then UI:ShowMember(entry.member) end
  end)
  btn:SetPoint('TOPLEFT',6,-6-(i-1)*29); btn:Hide(); resultButtons[i]=btn
 end
 search=UI.Search(header,242,function(text)
  resultEntries=UI:SearchResults(text)
  if not frame:IsShown() or not search:HasFocus() or Util.Trim(text)=='' then dismiss(); return end
  for i,b in ipairs(resultButtons) do local e=resultEntries[i]; b:SetShown(e~=nil or (i==1 and #resultEntries==0)); b:SetText(e and e.label or T('Keine Ergebnisse')) end
  results:SetHeight(12+math.max(1,math.min(10,#resultEntries))*29); results:Show()
 end)
 search:SetPoint('RIGHT',settings,'LEFT',-12,0)
 frame.clearSearch=function() dismiss(); search:SetText(''); search:ClearFocus() end
 search:HookScript('OnEscapePressed',dismiss)
 search:HookScript('OnEditFocusLost',function() OH.After(.15,function() if not search:HasFocus() then dismiss() end end) end)
 if frame.SetResizable and (frame.SetResizeBounds or frame.SetMinResize) then
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(UI.MIN_WIDTH,UI.MIN_HEIGHT,UI.MAX_WIDTH,UI.MAX_HEIGHT) else frame:SetMinResize(UI.MIN_WIDTH,UI.MIN_HEIGHT); if frame.SetMaxResize then frame:SetMaxResize(UI.MAX_WIDTH,UI.MAX_HEIGHT) end end
  local grip=CreateFrame('Button',nil,frame); frame.grip=grip; grip:SetSize(18,18); grip:SetPoint('BOTTOMRIGHT',-2,2); grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up'); grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight'); grip:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
  grip:SetScript('OnMouseDown',function(_,mouse) if mouse=='LeftButton' and not UI:Appearance().locked then frame:StartSizing('BOTTOMRIGHT') end end)
  grip:SetScript('OnMouseUp',function() frame:StopMovingOrSizing(); local cfg=UI:Appearance(); cfg.width=UI.Clamp(frame:GetWidth(),UI.MIN_WIDTH,UI.MAX_WIDTH,1280); cfg.height=UI.Clamp(frame:GetHeight(),UI.MIN_HEIGHT,UI.MAX_HEIGHT,690); cfg.restore=nil; applyGeometry(); savePosition() end)
 end
 frame:HookScript('OnShow',function()
  if OH.guild then OH.Roster:Request() end
  applyGeometry(); updateHeader()
  local index=frame.selectedTabIndex or findTab(p.remember and p.lastPage or 'dashboard') or findTab('dashboard'); selectTab(index)
 end)
 frame:HookScript('OnHide',function() dismiss(); search:ClearFocus(); frame:StopMovingOrSizing(); for _,d in ipairs(UI.tabs) do UI.CancelInputRefresh(d.panel) end end)
 applyGeometry()
end
function UI:Toggle(tabName)
 if not frame then createFrame() end
 if frame:IsShown() and not tabName then
  if frame.minimized then setMinimized(false) else frame:Hide() end; return
 end
 if frame.minimized then setMinimized(false) end
 if not frame:IsShown() then
  if tabName then frame.selectedTabIndex=findTab(tabName) or frame.selectedTabIndex
  elseif not self:Appearance().remember then frame.selectedTabIndex=nil end
  frame:Show() -- OnShow selects the requested page without building the dashboard first.
 elseif tabName then self:SelectTabByName(tabName) end
end
function UI:IsShown() return frame~=nil and frame:IsShown() end
function UI:Refresh()
 if not self:IsShown() then return end
 OH.Debounce('UI.refresh',.25,function()
  if not UI:IsShown() then return end
  updateHeader(); updateTabVisibility()
  local def=UI.tabs[frame.selectedTabIndex or 0]
  refreshPanel(def,false)
 end)
end
-- Item-cache callbacks can be very frequent. Only pages that render item data
-- need a repaint; selecting a different page already performs a fresh render.
local itemPages={bank=true,banklog=true,economy=true,professions=true}
function UI:RefreshItemInfo()
 if not self:IsShown() then return end
 local def=self.tabs[frame.selectedTabIndex or 0]
 if def and itemPages[def.name] then self:Refresh() end
end
function Main:OnInit()
    for _, message in ipairs({ "ROSTER_UPDATED", "PLAYERS_UPDATED", "RECORD_UPDATED", "RECIPES_UPDATED",
        "EVENTS_ADDED", "BANK_UPDATED", "CONFIG_UPDATED", "LINKS_UPDATED", "ONOTES_UPDATED", "RANKS_UPDATED", "CHATLOG_UPDATED", "SYNC_STATUS", "AUDIT_UPDATED", "DUNGEON_UPDATED", "MANAGEMENT_UPDATED", "ECONOMY_UPDATED", "RAID_EVENTS_UPDATED", "COMMUNITY_UPDATED", "BANK_WISHES_UPDATED", "ADMIN_SYNC_UPDATED" }) do
        OH:Listen(message, function() UI:Refresh() end)
    end
    OH:Listen("GUILD_READY", function() UI:Refresh() end)
    OH:Listen("GUILD_LEFT", function() if frame and frame.clearSearch then frame.clearSearch() end; UI:Refresh() end)
    OH:RegisterEvent("GET_ITEM_INFO_RECEIVED", function() UI:RefreshItemInfo() end)
    OH:RegisterEvent("DISPLAY_SIZE_CHANGED", function() if frame then applyGeometry() end end)
    OH:RegisterEvent("PLAYER_REGEN_DISABLED", function() if frame and frame:IsShown() and UI:Appearance().hideCombat then frame:Hide() end end)
end

---------------------------------------------------------------------------
-- /oh diagnose: raw client values for bug reports
---------------------------------------------------------------------------
local function diagnose()
    local function line(text) DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Ordenshalle|r " .. text) end
    local function yes(value) return value and "|cff40ff40ja|r" or "|cffff4040nein|r" end
    line(string.format("Diagnose %s, Gilde: %s, Roster geladen: %s", tostring(OH.version),
        tostring(OH.guildKey or "keine"), yes(OH.Roster:IsLoaded())))

    local _, raceFile, raceID = UnitRace("player")
    local sex = UnitSex("player")
    local me = OH.Roster:Get(OH.playerName)
    line(string.format("Rasse %s (ID %s), Geschlecht %s, laut Gildenliste %s / %s", tostring(raceFile), tostring(raceID),
        tostring(sex), tostring(me and me.raceID), tostring(me and me.raceFile)))
    if raceFile then
        for _, atlas in ipairs(OH.Chat:RaceAtlasCandidates(raceFile, sex)) do
            line("  " .. atlas .. ": " .. yes(OH.Chat.HasAtlas(atlas)))
        end
    end
    line("  Vergleich raceicon-human-male: " .. yes(OH.Chat.HasAtlas("raceicon-human-male")))
    local probe = OH.guild and OH.Chat.DecorateName("CHAT_MSG_GUILD", Util.BaseName(OH.playerName), OH.playerName)
    line("Chat-Probe: " .. tostring(probe or "(leer, nicht in der Gildenliste)") .. ", Rassen-Icons an: " .. yes(OH.settings.chat.raceIcons))
    if probe then line("  roh: " .. probe:gsub("|", "||")) end
    for _, entry in ipairs(OH.Chat.trace or {}) do
        line(string.format("Gildenchat %s von %s: %s", Util.DateTime(entry.t), entry.s, entry.r))
        line("  roh: " .. entry.r:gsub("|", "||"))
    end
    if not OH.Chat.trace then line("Noch keine Gildenchat-Zeile gesehen: Blizzards Namensfilter hat das Addon nie aufgerufen.") end

    -- Which icon combinations survive inside a real player link?
    local race = raceFile and OH.Chat:RaceIcon(raceFile, sex) or ""
    local crownT = Util.Texture("Interface\\GroupFrame\\UI-Group-LeaderIcon", 12)
    local crownA = Util.Atlas("groupfinder-icon-leader", 12)
    local variants = { { "A", crownT .. race }, { "B", crownT .. " " .. race }, { "C", race .. crownT }, { "D", crownA .. race } }
    for _, variant in ipairs(variants) do
        local text = "[" .. variant[2] .. Util.BaseName(OH.playerName) .. "]"
        line("Test " .. variant[1] .. ": " .. (GetPlayerLink and GetPlayerLink(Util.ShortName(OH.playerName), text) or text))
    end

    local indices = { GetProfessions() }
    for i = 1, 7 do
        if indices[i] then
            local name, _, rank, maxRank, _, _, skillLine = GetProfessionInfo(indices[i])
            local info = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID and skillLine
                and C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLine)
            line(string.format("Beruf %s (Linie %s): alt %s/%s, neu %s/%s", tostring(name), tostring(skillLine),
                tostring(rank), tostring(maxRank), tostring(info and info.skillLevel), tostring(info and info.maxSkillLevel)))
        end
    end
    for _, prof in ipairs(me and me.profs or {}) do
        line(string.format("Gildenliste: %s (ID %s) %s", tostring(prof.name), tostring(prof.id), tostring(prof.rank)))
    end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_ORDENSHALLE1 = "/oh"
SLASH_ORDENSHALLE2 = "/ordenshalle"
SLASH_ORDENSHALLE3 = "/gh"
SLASH_ORDENSHALLE4 = "/gildenhalle"
SlashCmdList.ORDENSHALLE = function(raw)
    raw = Util.Trim(raw)
    local message = Util.Lower(raw)
    if message == "profil" or message == "profile" then OH.ProfileEditor:Open()
    elseif message == "assistent" or message == "wizard" then OH.Wizard:Open(true)
    elseif message == "settings" or message == "optionen" then UI:Toggle("options")
    elseif message == "appearance" or message == "design" then UI:Toggle("appearance")
    elseif message == "dashboard" then UI:Toggle("dashboard")
    elseif message == "community" or message == "gemeinschaft" or message == "polls" or message == "tasks" then UI:Toggle("community")
    elseif message == "calendar" or message == "kalender" then UI:Toggle("calendar")
    elseif message == "events" or message == "raid" or message == "dkp" then UI:Toggle("raidevents")
    elseif message == "economy" or message == "wirtschaft" or message == "treasury" or message == "crafting" then UI:Toggle("economy")
    elseif message == "banklog" or message == "bankprotokoll" then
        if findTab("banklog") then UI:Toggle("banklog") else Util.Print(T("Ansicht konnte nicht geladen werden.").." (UI/BankLogTab.lua)") end
    elseif message == "management" or message == "verwaltung" or message == "recruitment" then UI:Toggle("management")
    elseif message == "overlay" or message == "interface" then UI:Toggle("immersion")
    elseif message == "hud" or message == "micro" or message == "roster" or message == "radar" then
        local p=OH.Immersion:Settings(); p[message]=not p[message]; OH.Immersion:Apply()
    elseif message == "resetoverlay" then OH.Immersion:Reset()
    elseif message == "resetui" then UI:ResetLayout()
    elseif message == "language" or message == "sprache" then UI:Toggle("options")
    elseif message:match("^language%s+") or message:match("^sprache%s+") then
        local requested = raw:match("^%S+%s+(%S+)$")
        local chosen
        for _, entry in ipairs(OH.LanguageChoices or {}) do
            if requested and entry[1]:lower() == requested:lower() then chosen = entry[1] break end
        end
        if chosen and OH.SetLanguage(chosen) then Util.Print(T("Sprache gespeichert. /reload zum Anwenden."))
        else Util.Print(T("I18N_UNKNOWN_LANGUAGE")) end
    elseif message == "sync" then local _,reason=OH.Sync:Manual(); Util.Print(T(reason or "SYNC_SEND_FAILED"))
    elseif message == "syncui" then UI:Toggle("sync")
    elseif message == "adminsync" or message == "officersync" then UI:Toggle("adminsync")
    elseif message == "sicherheit" or message == "security" then UI.OpenSecurityWindow()
    elseif message == "status" then
        local stats = OH.Comm.stats
        Util.Print(string.format("Version %s · %d Datensätze · gesendet %d, empfangen %d, gedrosselt %d · Partner: %s",
            OH.version, OH.Sync:RecordCount(), stats.sent, stats.received, stats.throttled, OH.Sync.partner or "keiner"))
    elseif message == "economystatus" then
        Util.Print(string.format(T("EC_STATUS_LINE"),OH.Economy:PendingCount(),OH.Economy.lastSendReason or T("EC_NO_SEND_ERROR")))
    elseif message == "mapstatus" then
        local n,state,provider=OH.Map:Status()
        Util.Print(string.format(T("MAP_STATUS"),n,T(state),T(provider and "an" or "aus")))
    elseif message == "karte" or message == "map" then
        OH.settings.map.share = not OH.settings.map.share
        OH.Map:SettingsChanged()
        Util.Print(T("Position teilen: ") .. T(OH.settings.map.share and "an" or "aus"))
    elseif message == "partystatus" then OH.DungeonBrowser:PrintPartyStatus()
    elseif message == "rolecheck" then UI.OpenDungeonRoleCheck()
    elseif message == "dungeon" or message == "dungeons" or message == "browser" then
        UI.OpenDungeonBrowser()
    elseif message:match("^gruppe") then
        local text = raw:match("^%S+%s+(.+)$")
        if text then OH.GroupSearch:Send(text) else UI.OpenDungeonBrowser() end
    elseif message == "perfui" or message == "quality" then UI:Toggle("quality")
    elseif message == "performance" or message == "perf" then
        if OH.Quality then OH.Quality:Print() end
    elseif message == "diagnosticcopy" then
        if UI.OpenDiagnostics then UI.OpenDiagnostics() end
    elseif message == "diagnostics" or message == "systemdiagnose" then
        if OH.Quality then OH.Quality:PrintDiagnostics() end
    elseif message == "diagnose" then
        diagnose()
    elseif message == "hilfe" or message == "help" then
        Util.Print(T("/oh – Fenster · /oh profil · /oh gruppe · /oh dungeon · /oh gruppe <wofür> · /oh karte (Position teilen an/aus) · /oh sync · /oh syncui · /oh sicherheit · /oh status · /oh assistent · /oh diagnose"))
        Util.Print("/oh diagnostics – " .. T("QA_TITLE"))
        Util.Print("/oh diagnosticcopy – " .. T("I18N_DIAG_COPY"))
        Util.Print("/oh performance – " .. T("QA_TITLE"))
        Util.Print("/oh perfui – " .. T("QA_TITLE"))
        Util.Print("/oh calendar – " .. T("HQ_CALENDAR"))
        Util.Print("/oh adminsync – " .. T("AS_TITLE"))
        Util.Print("/oh events – " .. T("RE_TITLE"))
        Util.Print("/oh economy – " .. T("EC_ECONOMY"))
        Util.Print("/oh economystatus – " .. T("EC_ECONOMY"))
        Util.Print("/oh banklog – " .. T("BL_LOG"))
        Util.Print("/oh management – " .. T("Gildenverwaltung"))
    else
        UI:Toggle()
    end
end
