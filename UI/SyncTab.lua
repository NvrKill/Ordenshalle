-- Monitor: explicit transport status, no claim of global convergence.
local _,OH=...
local T = OH.T or function(key) return key end
local UI,U=OH.UI,OH.Util
StaticPopupDialogs["OH3_FULL_SYNC"]={text="Alle verfügbaren Datensätze eines Partners erneut anfordern? Bei großen Gilden kann das länger dauern. Lokale Daten werden nicht gelöscht.",button1="Starten",button2=CANCEL or "Abbrechen",OnAccept=function() OH.Sync:Hello(true) end,timeout=0,whileDead=true,hideOnEscape=true}
local function ver(s)
    if type(s)~="string" then return nil end
    local a,b,c=s:match("^(%d+)%.(%d+)%.(%d+)$")
    if a then return tonumber(a)*1000000+tonumber(b)*1000+tonumber(c) end
end
UI:RegisterTab({name="sync",label="Sync",build=function(panel)
    local title=UI.Section(panel,T("Synchronisationscenter · Protokoll 3")) title:SetPoint("TOPLEFT",8,-5)
    local status=UI.Label(panel,"", "GameFontHighlightSmall") status:SetPoint("TOPLEFT",8,-31) status:SetPoint("RIGHT",-8,0) status:SetWordWrap(true)
    local counts=UI.Label(panel,"", "GameFontHighlightSmall") counts:SetPoint("TOPLEFT",8,-72) counts:SetPoint("RIGHT",-8,0) counts:SetWordWrap(true)
    local hint=UI.Label(panel,"", "GameFontDisableSmall") hint:SetPoint("TOPLEFT",8,-105) hint:SetPoint("RIGHT",-8,0) hint:SetWordWrap(true)
    local start=UI.Button(panel,T("Datenabgleich starten"),180,function() OH.Sync:Hello() end) start:SetPoint("TOPLEFT",8,-139)
    local full=UI.Button(panel,T("Vollabgleich …"),130,function() StaticPopup_Show("OH3_FULL_SYNC") end) full:SetPoint("LEFT",start,"RIGHT",5,0)
    local security=UI.Button(panel,T("Rechte …"),100,function() UI.OpenSecurityWindow() end) security:SetPoint("LEFT",full,"RIGHT",5,0)
    local officer=UI.Button(panel,T("AS_TITLE"),175,function() UI:SelectTabByName("adminsync") end) officer:SetPoint("TOPRIGHT",-10,-5)
    local quality=UI.Button(panel,T("QA_TITLE"),180,function() UI:SelectTabByName("quality") end) quality:SetPoint("RIGHT",officer,"LEFT",-8,0)
    local mode="peers"
    local peers=UI.Button(panel,T("Gildenmitglieder"),130,function() mode="peers" panel.refresh() end) peers:SetPoint("LEFT",security,"RIGHT",8,0)
    local audit=UI.Button(panel,"Audit-Log",110,function() mode="audit" panel.refresh() end) audit:SetPoint("LEFT",peers,"RIGHT",8,0)
    local query=""
    local search=UI.Search(panel,170,function(text) query=U.Lower(text) panel.refresh() end) search:SetPoint("TOPRIGHT",-10,-139)
    local list=UI.List(panel,{sortKey="name",columns={
        {key="name",title=T("Charakter"),width=220,sort=function(a,b) return a.name<b.name end},
        {key="version",title="Version",width=130,sort=function(a,b) return (a.version or "")<(b.version or "") end},
        {key="state",title=T("Status"),width=180,sort=false},
        {key="seen",title=T("Kontakt"),width=135,sort=function(a,b) return (a.seen or 0)<(b.seen or 0) end},
        {key="pending",title=T("Offen"),width=65,sort=function(a,b) return a.pending<b.pending end},
        {key="ack",title="ACK",width=65,sort=function(a,b) return a.ack<b.ack end},
        {key="failed",title=T("Fehler"),width=65,sort=function(a,b) return a.failed<b.failed end}},
        render=function(row,r)
            row.cells.name:SetText(UI:NameText(r.name,true)) row.cells.version:SetText(r.version or "–")
            row.cells.state:SetText(r.state) row.cells.seen:SetText(r.seen and U.Ago(r.seen) or "–")
            row.cells.pending:SetText(r.pending) row.cells.ack:SetText(r.ack) row.cells.failed:SetText(r.failed)
        end,onClick=function(r,mouse)
            if mouse=="RightButton" then
                if OH.Sync:RequestPeer(r.name) then U.Print("Direkter Abgleich mit "..U.ShortName(r.name).." angefordert.") else U.Print("Kein erreichbarer Partner für den direkten Abgleich.") end
            else UI:ShowMember(r.name) end
        end})
    local logs=UI.List(panel,{sortKey="at",sortAsc=false,columns={
        {key="at",title=T("Zeit"),width=135,sort=function(a,b) return a.at<b.at end},
        {key="action",title=T("Aktion"),width=235,sort=false}, {key="actor",title=T("Quelle"),width=180,sort=false},
        {key="target",title=T("Betroffen"),width=180,sort=false}, {key="detail",title="Details",width=165,sort=false}},
        render=function(row,r)
            row.cells.at:SetText(U.DateTime(r.at)) row.cells.action:SetText(r.action)
            row.cells.actor:SetText(U.ShortName(r.actor or "?")) row.cells.target:SetText(U.ShortName(r.target or "")) row.cells.detail:SetText(r.detail or "")
        end})
    for _,l in ipairs({list,logs}) do l:SetPoint("TOPLEFT",panel,"TOPLEFT",0,-175) l:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,2) end
    panel.refresh=function()
        local g,s=OH.guild,OH.Sync
        start:SetEnabled(g~=nil and OH.Roster:IsLoaded()) full:SetEnabled(g~=nil and OH.Roster:IsLoaded())
        local allowed=g~=nil and OH.Permissions:Me("audit") audit:SetEnabled(allowed)
        if not allowed then mode="peers" end
        list.frame:SetShown(mode=="peers") logs.frame:SetShown(mode=="audit")
        if not g then status:SetText(T("Keine Gilde.")) counts:SetText("") hint:SetText("") list:SetItems({}) logs:SetItems({}) return end
        local h=s.health
        local pendingBy={} for _,p in pairs(s.pending) do pendingBy[p.target]=(pendingBy[p.target] or 0)+1 end
        local rows,known,current,other,unknown,newer={},0,0,0,0,nil
        for _,m in ipairs(OH.Roster:All()) do
            local p=s.peers[m.name] or {} local record=g.records[m.name] or {}
            local version=m.name==OH.playerName and OH.version or p.ver or record.ver
            local state
            if version then known=known+1
                if version==OH.version then current=current+1 state="Aktuelle Version"
                else other=other+1 state="Andere Version" end
                if ver(version) and ver(OH.version) and ver(version)>ver(OH.version) then newer=version end
            else unknown=unknown+1 state="Unbekannt" end
            if m.online and p.seen and U.Now()-p.seen<600 then state=state.." · Kontakt" elseif m.online then state=state.." · online" else state=state.." · offline" end
            if query=="" or U.Contains(m.name,query) then rows[#rows+1]={name=m.name,version=version,state=state,seen=p.seen,pending=pendingBy[m.name] or 0,ack=p.acked or 0,failed=p.failed or 0} end
        end
        status:SetText(string.format("Bekannt: %d / %d · gleiche Version: %d · andere: %d · unbekannt: %d\nPartner: %d · letzter Empfang: %s · letzter ACK: %s",known,OH.Roster:Count(),current,other,unknown,#(s.partners or {}),U.Ago(s.lastReceived),U.Ago(s.lastAck)))
        counts:SetText(string.format("Profile: %d · Rezepte: %d · Zuordnungen: %d · Chronik: %d · Bankfächer: %d\nWarteschlange: %d · ACK offen: %d · bestätigt: %d · Wiederholungen: %d · Fehler: %d · abgelehnt: %d · Konflikte: %d",U.Count(g.records),U.Count(g.recipes),U.Count(g.linkEntries),#g.events,U.Count(g.bank and g.bank.tabs or {}),OH.Comm:Pending(s.PREFIX),U.Count(s.pending),h.acked,h.retries,h.failed,h.rejected,h.conflicts))
        hint:SetText((newer and ("Neuere Version beobachtet: "..newer..". ") or "").."ACK = Nachricht verarbeitet, nicht weltweiter Datenstand. Rechtsklick: direkter Abgleich. Audit lokal.")
        if mode=="audit" then
            local entries={} for _,r in ipairs(g.audit or {}) do if query=="" or U.Contains(r.action.." "..r.target.." "..(r.actor or ""),query) then entries[#entries+1]=r end end logs:SetItems(entries)
        else logs:SetItems({}) list:SetItems(rows) end
    end
end,refresh=function(panel) panel.refresh() end})
