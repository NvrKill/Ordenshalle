-- Monthly calendar, selected-day agenda, and explicit UTC/local display.
local _,OH=...
local UI,C,R,U,T=OH.UI,OH.Calendar,OH.RaidEvents,OH.Util,OH.T
UI:RegisterTab({name='calendar',label='HQ_CALENDAR',visible=function() return OH.guild~=nil end,build=function(panel)
 local year,month,selected,context,zone,page; local refresh; local cells,rows={},{}; local shown={}
 local title=UI.Text(panel,'','accent','GameFontNormalLarge'); title:SetPoint('TOPLEFT',10,-12)
 local prev=UI.FlatButton(panel,'<',36,25,function() local y,m=C:Shift(year,month,-1); if y then year,month,selected,page=y,m,nil,1; refresh() end end); prev:SetPoint('TOPLEFT',10,-38)
 local nextb=UI.FlatButton(panel,'>',36,25,function() local y,m=C:Shift(year,month,1); if y then year,month,selected,page=y,m,nil,1; refresh() end end); nextb:SetPoint('LEFT',prev,'RIGHT',5,0)
 local today=UI.FlatButton(panel,T('HQ_TODAY'),100,25,function() year,month,selected=nil,nil,nil; refresh() end); today:SetPoint('LEFT',nextb,'RIGHT',5,0)
 local tz=UI.FlatButton(panel,'',160,25,function() if C:ToggleZone() then year,month,selected=nil,nil,nil; refresh() end end); tz:SetPoint('LEFT',today,'RIGHT',5,0)
 local agenda=UI.FlatButton(panel,T('RE_AGENDA'),160,25,function() UI:SelectTabByName('raidevents') end); agenda:SetPoint('TOPRIGHT',-10,-38)
 local grid=CreateFrame('Frame',nil,panel); grid:SetPoint('TOPLEFT',10,-75); grid:SetSize(548,350); UI.Surface(grid,'panel')
 for i,k in ipairs({'MON','TUE','WED','THU','FRI','SAT','SUN'}) do local h=UI.Text(grid,T('HQ_'..k),'muted'); h:SetPoint('TOPLEFT',8+(i-1)*77,-8) end
 for i=1,42 do
  local b=UI.FlatButton(grid,'',72,45,function(self) if self.day then selected=self.day; page=1; refresh() end end)
  b:SetPoint('TOPLEFT',6+((i-1)%7)*77,-30-math.floor((i-1)/7)*52); cells[i]=b
 end
 local info=CreateFrame('Frame',nil,panel); info:SetPoint('TOPLEFT',grid,'TOPRIGHT',10,0); info:SetPoint('BOTTOMRIGHT',-10,10); UI.Surface(info,'panel')
 local daytitle=UI.Text(info,'','accent','GameFontNormal'); daytitle:SetPoint('TOPLEFT',10,-10)
 local hint=UI.Text(info,T('HQ_SELECT_EVENT'),'muted'); hint:SetPoint('TOPLEFT',10,-32); hint:SetPoint('RIGHT',-10,0); hint:SetWordWrap(true)
 for i=1,8 do local b=UI.FlatButton(info,'',300,28,function() local e=shown[(page-1)*8+i]; if e and context==OH.guildKey and R:Find(e.owner,e.r.id) and UI.OpenRaidEvent then UI:OpenRaidEvent(e.owner,e.r.id) end end); b:SetPoint('TOPLEFT',10,-65-(i-1)*32); b:SetPoint('RIGHT',-10,0); rows[i]=b end
 local paging=UI.Text(info,'','muted'); paging:SetPoint('BOTTOM',0,17)
 local back=UI.FlatButton(info,'<',36,25,function() page=math.max(1,page-1); refresh() end); back:SetPoint('BOTTOMLEFT',10,8)
 local more=UI.FlatButton(info,'>',36,25,function() if page*8<#shown then page=page+1; refresh() end end); more:SetPoint('BOTTOMRIGHT',-10,8)
 local footer=UI.Text(panel,T('HQ_CAL_HINT'),'muted'); footer:SetPoint('TOPLEFT',grid,'BOTTOMLEFT',0,-8); footer:SetWidth(548); footer:SetWordWrap(true)
 refresh=function()
  local current=C:Zone()
  if context~=OH.guildKey or zone~=current then context=OH.guildKey; zone=current; year,month,selected=nil,nil,nil end
  local todayKey=C:Date(U.Now()); if not year then year=tonumber(todayKey:sub(1,4)); month=tonumber(todayKey:sub(6,7)); selected=todayKey; page=1 end
  local days=C:Month(year,month) or {}; local byDay=C:Events(year,month)
  title:SetText(string.format('%04d-%02d',year,month)); tz:SetText(T(zone=='LOCAL' and 'HQ_LOCAL' or 'HQ_UTC'))
  for i,b in ipairs(cells) do local day=days[i]; b.day=day; b:SetShown(not not day); if day then local n=#(byDay[day] or {}); b:SetText(tostring(tonumber(day:sub(9,10)))..(n>0 and ('  ('..n..')') or '')); b:SetSelected(day==selected) end end
  shown=selected and byDay[selected] or {}; page=math.max(1,math.min(page or 1,math.max(1,math.ceil(#shown/8))))
  daytitle:SetText(selected or T('HQ_SELECT_DAY')); hint:SetText(#shown==0 and T('HQ_NO_EVENTS') or T('HQ_SELECT_EVENT'))
  for i,b in ipairs(rows) do local e=shown[(page-1)*8+i]; b:SetShown(e~=nil); b:SetText(e and (C:Format(e.r.start):sub(12)..'  '..e.r.title) or '') end
  paging:SetText(page..' / '..math.max(1,math.ceil(#shown/8)))
 end
 panel.refresh=refresh
end,refresh=function(panel) panel.refresh() end})
