local _,OH=...
local UI,T,I=OH.UI,OH.T,OH.Immersion
UI:RegisterTab({name='immersion',label='Interface & Overlay',build=function(panel)
 local title=UI.Text(panel,T('Interface & Overlay'),'accent','GameFontNormalLarge'); title:SetPoint('TOPLEFT',12,-10)
 local checks={}; local fields={{'hud','Hauptoverlay (HUD)'},{'micro','MicroBar'},{'roster','Online-Mitglieder'},{'radar','Ordensradar'},{'nameplates','Ordenssymbole auf Namensplaketten'},{'extendedTips','Erweiterte Tooltips'},{'toasts','Toast-Benachrichtigungen'},{'groupToasts','Passende Dungeongruppen melden'},{'applicationToasts','Bewerbungen und Entscheidungen melden'},{'hideCombat','Overlays im Kampf ausblenden'},{'hideInstance','Overlays in Instanzen ausblenden'},{'locked','Overlay-Positionen fixieren'},{'clickThrough','Klicks durch Overlays erlauben'},{'economyToasts','EC_TOAST_SETTING'}}
 for n,d in ipairs(fields) do local key=d[1]; local c=UI.Check(panel,T(d[2]),function() return I:Settings()[key] end,function(v) I:Settings()[key]=v; I:Apply() end); c:SetPoint('TOPLEFT',12+(n>7 and 465 or 0),-45-((n-1)%7)*29); checks[#checks+1]=c end
 local values={}; local specs={{'scale','UI-Skalierung',.05,.65,1.3,1,'%d%%',100},{'alpha','Deckkraft',.1,.2,1,.9,'%d%%',100},{'duration','Anzeigedauer (Sek.)',1,3,12,5,'%d',1},{'radius','Radar-Reichweite (Yards)',100,100,1000,300,'%d',1}}
 for n,d in ipairs(specs) do
  local x=12+((n-1)%2)*465; local y=-268-math.floor((n-1)/2)*62
  local l=UI.Text(panel,T(d[2]),'accent'); l:SetPoint('TOPLEFT',x,y)
  local v=UI.Text(panel,'','text'); v:SetPoint('TOPLEFT',x+48,y-25); values[n]=v
  local function change(delta) local p=I:Settings(); p[d[1]]=UI.Clamp(p[d[1]]+delta,d[3+1],d[5],d[6]); I:Apply(); panel.refresh() end
  local minus=UI.FlatButton(panel,'−',35,24,function() change(-d[3]) end); minus:SetPoint('TOPLEFT',x,y-20)
  local plus=UI.FlatButton(panel,'+',35,24,function() change(d[3]) end); plus:SetPoint('TOPLEFT',x+115,y-20)
 end
 local reset=UI.FlatButton(panel,T('Overlay-Layout zurücksetzen'),235,26,function() I:Reset(); panel.refresh() end); reset:SetPoint('BOTTOMLEFT',12,12)
 local preview=UI.FlatButton(panel,T('Testbenachrichtigung'),200,26,function() OH.Herald:Show('Ordenshalle',T('Testbenachrichtigung')) end); preview:SetPoint('LEFT',reset,'RIGHT',8,0)
 panel.refresh=function() for _,c in ipairs(checks) do c:Refresh() end; for n,d in ipairs(specs) do values[n]:SetText(string.format(d[7],math.floor(I:Settings()[d[1]]*d[8]+.5))) end end
end,refresh=function(panel) panel.refresh() end})
