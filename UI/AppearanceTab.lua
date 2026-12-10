local _,OH=...
local UI,T=OH.UI,OH.T
UI:RegisterTab({name='appearance',label='Darstellung',build=function(panel)
 local title=UI.Text(panel,T('Fenster & Design'),'accent','GameFontNormalLarge'); title:SetPoint('TOPLEFT',12,-10)
 local desc=UI.Text(panel,T('Einstellungen werden pro Charakter gespeichert.'),'muted'); desc:SetPoint('TOPLEFT',12,-38); desc:SetPoint('RIGHT',-12,0); desc:SetWordWrap(true)
 local label=UI.Section(panel,T('Design')); label:SetPoint('TOPLEFT',12,-75)
 local themeButton=UI.FlatButton(panel,'',270,30,function(owner)
  local choices={}; for _,c in ipairs(UI.ThemeChoices) do choices[#choices+1]={label=T(c.label),value=c.value} end
  UI.ChoiceMenu(owner,T('Design'),choices,function() return UI:Appearance().theme end,function(v) UI:Appearance().theme=v; UI:ApplyAppearance(); panel.refresh() end)
 end); themeButton:SetPoint('TOPLEFT',12,-99)
 local palette=CreateFrame('Frame',nil,panel); palette:SetSize(250,30); palette:SetPoint('LEFT',themeButton,'RIGHT',16,0)
 for i,k in ipairs({'bg','panel','raised','accent','selected'}) do local t=palette:CreateTexture(nil,'ARTWORK'); t:SetSize(46,27); t:SetPoint('LEFT',(i-1)*50,0); UI:Tint(t,k) end
 local scaleTitle=UI.Section(panel,T('UI-Skalierung')); scaleTitle:SetPoint('TOPLEFT',12,-153)
 local scaleLabel=UI.Text(panel,'','text'); scaleLabel:SetPoint('TOPLEFT',12,-183)
 local minus=UI.FlatButton(panel,'−',42,28,function() local p=UI:Appearance(); p.scale=UI.Clamp(p.scale-.05,.65,1.3,1); UI:ApplyAppearance(); panel.refresh() end); minus:SetPoint('TOPLEFT',12,-207)
 local plus=UI.FlatButton(panel,'+',42,28,function() local p=UI:Appearance(); p.scale=UI.Clamp(p.scale+.05,.65,1.3,1); UI:ApplyAppearance(); panel.refresh() end); plus:SetPoint('LEFT',minus,'RIGHT',6,0)
 local scaleReset=UI.FlatButton(panel,'100%',75,28,function() UI:Appearance().scale=1; UI:ApplyAppearance(); panel.refresh() end); scaleReset:SetPoint('LEFT',plus,'RIGHT',6,0)
 local actual=UI.Text(panel,T('Bei kleinen Bildschirmen wird die Oberfläche automatisch verkleinert.'),'muted'); actual:SetPoint('TOPLEFT',12,-243); actual:SetPoint('RIGHT',-12,0); actual:SetWordWrap(true)
 local settings=UI.Section(panel,T('Fensterverwaltung')); settings:SetPoint('TOPLEFT',12,-280)
 local checks={}; local fields={{'sidebar','Navigation einklappen'},{'locked','Fensterposition und Größe fixieren'},{'remember','Letzte Ansicht merken'},{'hideCombat','Fenster bei Kampfbeginn ausblenden'}}
 for i,f in ipairs(fields) do
  local k=f[1]; local c=UI.Check(panel,T(f[2]),function() return UI:Appearance()[k] end,function(v) UI:Appearance()[k]=v; UI:ApplyAppearance() end)
  c:SetPoint('TOPLEFT',12,-302-(i-1)*28); checks[#checks+1]=c
 end
 local reset=UI.FlatButton(panel,T('Fensterlayout zurücksetzen'),245,29,function() UI:ResetLayout(); panel.refresh() end); reset:SetPoint('BOTTOMLEFT',12,12)
 local language=UI.FlatButton(panel,T('Sprache'),150,29,function() UI:SelectTabByName('options') end); language:SetPoint('LEFT',reset,'RIGHT',8,0)
 panel.refresh=function()
  local p=UI:Appearance(); for _,c in ipairs(UI.ThemeChoices) do if c.value==p.theme then themeButton:SetText(T(c.label)..'  v') end end
  scaleLabel:SetText(string.format('%d%%',math.floor(p.scale*100+.5)))
  for _,c in ipairs(checks) do c:Refresh() end
 end
end,refresh=function(panel) panel.refresh() end})
