-- Main dashboard, based on cached guild data only.
local _,OH=...
local UI,U,T=OH.UI,OH.Util,OH.T
local function text(p,s,key,x,y,font)
 local l=UI.Text(p,s,key,font); l:SetPoint('TOPLEFT',x,y); return l
end
local function card(parent)
 local f=CreateFrame('Frame',nil,parent); UI.Surface(f,'panel'); return f
end
local function heading(p,s)
 local l=text(p,T(s),'accent',12,-10,'GameFontNormal'); l:SetPoint('RIGHT',-12,0); l:SetWordWrap(false); return l
end
local function groupCount()
 local list={}; local b=OH.DungeonBrowser; local now=U.Now()
 if OH.guild and b then
  for owner,r in pairs(b.listings or {}) do if not r.closed and now-r.at<=b.TTL then list[#list+1]={owner=owner,r=r} end end
 end
 table.sort(list,function(a,b) if a.r.at~=b.r.at then return a.r.at>b.r.at end return a.owner<b.owner end)
 return list
end
function UI:DashboardSnapshot()
 local stats=OH.Statistics:Collect('all'); local main=OH.Statistics:Collect('mains'); local groups=groupCount()
 local roles=main.roles; local out={stats=stats,groups=groups,roles={roles.T or 0,roles.H or 0,(roles.M or 0)+(roles.R or 0)+(roles.D or 0),roles['?'] or 0},events={}}
 if OH.guild then
  for _,e in ipairs(OH.guild.events or {}) do out.events[#out.events+1]=e end
  table.sort(out.events,function(a,b) return (a.t or 0)>(b.t or 0) end)
 end
 return out
end
UI:RegisterTab({name='dashboard',label='Dashboard',build=function(panel)
 local welcome=text(panel,'','muted',4,-4); welcome:SetPoint('RIGHT',-5,0)
 local metrics={}; local cards={}; local defs={{'Spieler','players'},{'Charaktere','members'},{'Online','members'},{'Aktive Gruppen','dungeons'}}
 local band=CreateFrame('Frame',nil,panel); band:SetPoint('TOPLEFT',4,-26); band:SetPoint('TOPRIGHT',-4,-26); band:SetHeight(76)
 for i,d in ipairs(defs) do
  local f=card(band); f:SetHeight(76); cards[i]=f
  text(f,T(d[1]),'muted',12,-9)
  metrics[i]=text(f,'–','accent',12,-31,'GameFontNormalLarge')
  local jump=UI.FlatButton(f,'>',26,23,function() UI:SelectTabByName(d[2]) end); jump:SetPoint('BOTTOMRIGHT',-7,7); UI.Tooltip(jump,T(d[1]))
 end
 local function layout()
  local w=band:GetWidth(); if w<100 then return end
  local cw=(w-24)/4
  for i,f in ipairs(cards) do f:ClearAllPoints(); f:SetPoint('TOPLEFT',band,'TOPLEFT',(i-1)*(cw+8),0); f:SetWidth(cw) end
 end
 band:HookScript('OnSizeChanged',layout); layout()
 local roles=card(panel); roles:SetPoint('TOPLEFT',4,-114); roles:SetPoint('BOTTOMLEFT',4,64); roles:SetWidth(300); heading(roles,'Rollenverteilung der Mains')
 local roleRows={}; local names={'Tank','Heiler','Schaden','Unbekannt'}; local colors={{.35,.61,.90,1},{.36,.74,.50,1},{.88,.41,.38,1},{.55,.57,.60,1}}
 for i,key in ipairs(names) do
  local y=-40-(i-1)*47
  local l=text(roles,T(key),'text',12,y); local val=UI.Text(roles,'0','accent'); val:SetPoint('TOPRIGHT',-12,y)
  local track=CreateFrame('Frame',nil,roles); track:SetPoint('TOPLEFT',12,y-18); track:SetPoint('TOPRIGHT',-12,y-18); track:SetHeight(7); UI.Surface(track,'raised')
  local bar=track:CreateTexture(nil,'ARTWORK'); bar:SetPoint('TOPLEFT'); bar:SetHeight(7); bar:SetColorTexture(unpack(colors[i])); bar:SetWidth(1)
  roleRows[i]={val=val,bar=bar,track=track}
 end
 local note=text(roles,T('Rollen basieren auf bekannten Skillungen und Selbstauskünften.'),'muted',12,-233); note:SetPoint('RIGHT',-12,0); note:SetWordWrap(true)
 local stats=UI.FlatButton(roles,T('Übersicht'),125,27,function() UI:SelectTabByName('statistics') end); stats:SetPoint('BOTTOMLEFT',12,12)
 local right=CreateFrame('Frame',nil,panel); right:SetPoint('TOPLEFT',roles,'TOPRIGHT',10,0); right:SetPoint('BOTTOMRIGHT',-4,64)
 local active=card(right); active:SetPoint('TOPLEFT'); active:SetPoint('TOPRIGHT'); active:SetHeight(144); heading(active,'Aktive Gruppen')
 local groupLines={}
 for i=1,3 do local l=text(active,'','text',12,-35-(i-1)*23); l:SetPoint('RIGHT',-12,0); l:SetWordWrap(false); groupLines[i]=l end
 local browse=UI.FlatButton(active,T('Dungeonbrowser'),175,25,function() UI.OpenDungeonBrowser() end); browse:SetPoint('BOTTOMRIGHT',-12,8)
 local recent=card(right); recent:SetPoint('TOPLEFT',active,'BOTTOMLEFT',0,-10); recent:SetPoint('BOTTOMRIGHT'); heading(recent,'Letzte Aktivitäten')
 local eventLines={}
 for i=1,4 do local l=text(recent,'','text',12,-36-(i-1)*23); l:SetPoint('RIGHT',-12,0); l:SetWordWrap(false); eventLines[i]=l end
 local history=UI.FlatButton(recent,T('Chronik'),125,25,function() UI:SelectTabByName('chronicle') end); history:SetPoint('BOTTOMRIGHT',-12,8)
 local raids=UI.FlatButton(recent,T('RE_TITLE'),155,25,function() UI:SelectTabByName('raidevents') end); raids:SetPoint('BOTTOMLEFT',12,8)
 local community=UI.FlatButton(recent,T('CO_TITLE'),145,25,function() UI:SelectTabByName('community') end); community:SetPoint('LEFT',raids,'RIGHT',8,0)
 local shortcut=card(panel); shortcut:SetPoint('BOTTOMLEFT',4,4); shortcut:SetPoint('BOTTOMRIGHT',-4,4); shortcut:SetHeight(49)
 local profile=UI.FlatButton(shortcut,T('Mein Profil …'),130,27,function() OH.ProfileEditor:Open() end); profile:SetPoint('LEFT',12,0)
 local sync=UI.FlatButton(shortcut,T('Datenabgleich starten'),165,27,function() local _,reason=OH.Sync:Manual(); U.Print(T(reason or "SYNC_SEND_FAILED")) end); sync:SetPoint('LEFT',profile,'RIGHT',8,0)
 local map=UI.FlatButton(shortcut,T('Positionsfreigabe'),155,27,function() UI:SelectTabByName('options') end); map:SetPoint('LEFT',sync,'RIGHT',8,0)
 local appearance=UI.FlatButton(shortcut,T('Darstellung'),125,27,function() UI:SelectTabByName('appearance') end); appearance:SetPoint('LEFT',map,'RIGHT',8,0)
 local management=UI.FlatButton(shortcut,T('Gildenverwaltung'),150,27,function() UI:SelectTabByName('management') end); management:SetPoint('LEFT',appearance,'RIGHT',8,0)
 local economy=UI.FlatButton(shortcut,T('EC_ECONOMY'),145,27,function() UI:SelectTabByName('economy') end); economy:SetPoint('LEFT',management,'RIGHT',8,0)
 panel.refresh=function()
  local data=UI:DashboardSnapshot(); local d=data.stats
  welcome:SetText(OH.guild and (T('Willkommen')..', '..U.ShortName(OH.playerName or '')..'  ·  '..(OH.Guild.name or '')) or T('Du bist in keiner Gilde.'))
  local values={d.players,d.total,d.online,#data.groups}
  for i,l in ipairs(metrics) do l:SetText(tostring(values[i])) end
  local total=0; for _,n in ipairs(data.roles) do total=total+n end
  for i,r in ipairs(roleRows) do local n=data.roles[i]; r.val:SetText(tostring(n)); r.bar:SetWidth(math.max(1,(r.track:GetWidth() or 0)*n/math.max(1,total))); r.bar:SetShown(n>0) end
  for i,l in ipairs(groupLines) do
   local g=data.groups[i]; if g then
    local c=OH.DungeonBrowser.Counts(g.r); local names={}; for _,name in ipairs(g.r.dungeons) do
     local display=name; for _,entry in ipairs(OH.DungeonBrowser.catalog or {}) do if entry[1]==name then display=T(name); break end end
     names[#names+1]=display
    end
    l:SetText(table.concat(names,', ')..'  ·  '..UI:NameText(g.owner,true)..'  ·  '..(c.T+c.H+c.D)..'/5')
   else l:SetText(i==1 and T('Keine aktiven Gruppen') or '') end
  end
  for i,l in ipairs(eventLines) do local e=data.events[i]; l:SetText(e and (U.Ago(e.t)..'  ·  '..OH.Chronicle:Text(e)) or (i==1 and T('Keine Aktivitäten vorhanden') or '')) end
  if OH.Management then local m=OH.Management:Summary(); management:SetText(T('Gildenverwaltung')..(m.unread>0 and (' ('..m.unread..')') or '')); management:SetShown(OH.guild~=nil) end
  if OH.Economy then local e=OH.Economy:Summary(); economy:SetText(T('EC_ECONOMY')..(e.projects>0 and (' ('..e.projects..')') or '')); economy:SetShown(OH.guild~=nil) else economy:Hide() end
  if OH.RaidEvents then raids:SetText(T('RE_TITLE')..' ('..OH.RaidEvents:Summary()..')'); raids:SetShown(OH.guild~=nil) else raids:Hide() end
  community:SetShown(OH.Community~=nil and OH.guild~=nil); if OH.Community and OH.guild then community:SetText(T('CO_TITLE')..' ('..#OH.Community:Entries('TASK')..')') end
  map:SetText(T('Positionsfreigabe')..': '..T(OH.settings.map.share and 'an' or 'aus'))
 end
end,refresh=function(panel) panel.refresh() end})
