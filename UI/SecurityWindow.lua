-- A dedicated scroll-free settings window; per-rank matrix with rank selector.
local _,OH=...
local T = OH.T or function(key) return key end
local UI,U=OH.UI,OH.Util
local frame,rankButton,rank,controls,bankChecks,backup,restore,status,rankChecks
local function refresh()
    if not frame or not frame:IsShown() then return end
    local gm=OH.guild and OH.Guild:AmIGuildMaster()
    rank=math.max(1,math.min(rank or 2,OH.Guild:NumRanks() or 1))
    rankButton:SetText(OH.Guild:RankName(rank)) rankButton:SetEnabled(gm==true)
    for _,c in ipairs(controls) do c:Refresh() end
    for _,c in ipairs(rankChecks) do c:Refresh() c:SetEnabled(gm==true and rank>1) end
    for _,c in ipairs(bankChecks) do c:Refresh() c:SetEnabled(gm==true) end
    backup:SetEnabled(gm==true) restore:SetEnabled(gm==true and OH.db.adminBackups~=nil and OH.db.adminBackups[OH.guildKey]~=nil)
    local b=OH.db.adminBackups and OH.db.adminBackups[OH.guildKey]
    status:SetText(b and ("Verwaltungssicherung: "..U.DateTime(b.at)) or "Keine Verwaltungssicherung vorhanden.")
end
local function create()
    frame=CreateFrame("Frame","OrdenshalleSecurityWindow",UIParent,"ButtonFrameTemplate")
    frame:SetSize(750,535) frame:SetPoint("CENTER") frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true) frame:SetMovable(true) frame:EnableMouse(true) frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",frame.StartMoving) frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(frame) end
    if frame.SetTitle then frame:SetTitle(T("Ordenshalle · Datenschutz und Berechtigungen")) end
    tinsert(UISpecialFrames,"OrdenshalleSecurityWindow")
    local p=frame.Inset or frame
    local function label(text,x,y,w)
        local l=UI.Label(p,text,"GameFontHighlightSmall") l:SetPoint("TOPLEFT",x,y) l:SetWidth(w or 340) l:SetWordWrap(true) return l
    end
    local function heading(text,x,y) local l=UI.Label(p,text,"GameFontNormal") l:SetPoint("TOPLEFT",x,y) end
    controls={} rankChecks={} bankChecks={}
    heading(T("Persönlicher Datenschutz"),12,-12)
    local settings={{"chat","log","Gildenchat lokal speichern (30 Tage)"},{"chat","shareHistory","Gespeicherten Gildenchat weitergeben"},{"chat","missed","Verpassten Gildenchat abrufen / anzeigen"},{"privacy","profile","Mein persönliches Profil teilen"},{"privacy","contact","Discord und Geburtstag teilen"}}
    for i,e in ipairs(settings) do
        local c=UI.Check(p,T(e[3]),function() return OH.settings[e[1]][e[2]] end,function(v)
            OH.settings[e[1]][e[2]]=v
            if e[1]=="chat" then OH.Chat:PrivacyChanged() else if OH.guild then OH.Sync:CancelKinds("B") OH.Profile:Publish() OH.Sync:BroadcastOwn() end end
            refresh()
        end)
        c:SetPoint("TOPLEFT",10,-31-(i-1)*25) controls[#controls+1]=c
    end
    label("Profiländerungen werden neu veröffentlicht. Bereits empfangene Kopien bei anderen Spielern lassen sich nicht zuverlässig löschen.",12,-165,340)
    heading(T("Berechtigungen pro Gildenrang"),390,-12)
    rankButton=UI.Button(p,T("Rang auswählen"),220,function(owner)
        local choices={} for i=1,OH.Guild:NumRanks() do choices[#choices+1]={label=OH.Guild:RankName(i),value=i} end
        UI.ChoiceMenu(owner,T("Rang"),choices,function() return rank end,function(v) rank=v refresh() end)
    end) rankButton:SetPoint("TOPLEFT",390,-34)
    for i,right in ipairs(OH.Permissions.RIGHTS) do
        local c=UI.Check(p,right[2],function()
            if rank==1 then return true end
            local g=OH.guild local row=g and g.config and g.config.permissions and g.config.permissions[tostring(rank or 2)]
            if row and row[right[1]]~=nil then return row[right[1]] end
            return (rank or 2)<=OH.Guild:OfficerRankLimit()
        end,function(v) OH.Permissions:Set(rank,right[1],v) refresh() end)
        c:SetPoint("TOPLEFT",388,-62-(i-1)*25) rankChecks[#rankChecks+1]=c
    end
    label("Nur der Gildenmeister ändert Rechte. Blizzard-Rechte bleiben gültig. Notizen laufen über den Offizierskanal; dessen Empfänger kann das AddOn nicht kryptografisch beschränken.",390,-193,330)
    heading("Öffentlich synchronisierte Bankfächer",12,-235)
    label("Nur freigeben, wenn jedes Gildenmitglied dieses Fach sehen darf. Der Gildenmeister scannt und veröffentlicht; kein Goldtransfer.",12,-257,340)
    for i=1,8 do
        local c=UI.Check(p,"Fach "..i,function() return OH.Permissions:PublicTab(i) end,function(v) OH.Permissions:SetPublicTab(i,v) refresh() end)
        c:SetPoint("TOPLEFT",12+((i-1)%2)*150,-306-math.floor((i-1)/2)*25) bankChecks[#bankChecks+1]=c
    end
    heading("Lokale Verwaltungssicherung",390,-290)
    label("Sichert Konfiguration und Main-Zuordnungen. Keine Chatlogs, Offiziersnotizen oder Bankdaten. Für vollständige Sicherung SavedVariables kopieren.",390,-311,330)
    backup=UI.Button(p,T("Sicherung erstellen"),145,function() if OH.Maintenance:Backup() then U.Print("Verwaltungssicherung erstellt.") else U.Print("Sicherung fehlgeschlagen: Rechte oder Datenmenge prüfen.") end refresh() end) backup:SetPoint("TOPLEFT",390,-369)
    restore=UI.Button(p,T("Wiederherstellen …"),145,function() StaticPopup_Show("OH3_RESTORE_ADMIN") end) restore:SetPoint("LEFT",backup,"RIGHT",5,0)
    status=label("",390,-399,330)
    label("Alte AddOn-Versionen verwenden ein anderes Protokoll. Bitte alle Mitglieder aktualisieren.",12,-433,690)
    frame:Hide()
end
StaticPopupDialogs["OH3_RESTORE_ADMIN"]={text="Verwaltungssicherung als neue Konfiguration und Zuordnungen veröffentlichen? Bankfreigaben werden dabei zurückgesetzt.",button1="Wiederherstellen",button2=CANCEL or "Abbrechen",OnAccept=function() OH.Maintenance:Restore() refresh() end,timeout=0,whileDead=true,hideOnEscape=true}
function UI.OpenSecurityWindow()
    if not frame then create() end
    frame:Show() refresh()
end
OH:Listen("CONFIG_UPDATED",refresh) OH:Listen("ROSTER_UPDATED",refresh)
OH:Listen("GUILD_LEFT",function() if frame then frame:Hide() end end)
