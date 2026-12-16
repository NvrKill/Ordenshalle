-- Statistics over the cached guild roster (no extra communication).
local _,OH=...
local T = OH.T or function(key) return key end
local UI,Util,S=OH.UI,OH.Util,OH.Specialization
UI:RegisterTab({name="statistics",label="Übersicht",build=function(panel)
    local mode,selected="all","PALADIN"
    local summary=UI.Label(panel,"", "GameFontNormal") summary:SetPoint("TOPLEFT",8,-5)
    local modeButton=UI.Button(panel,T("Alle Charaktere"),145,function(owner)
        UI.ChoiceMenu(owner,T("Auswertung"),{{label=T("Alle Charaktere"),value="all"},{label=T("Nur Mains"),value="mains"},{label=T("Nur Online"),value="online"}},function() return mode end,function(v)
            mode=v owner:SetText(T(({all="Alle Charaktere",mains="Nur Mains",online="Nur Online"})[v])) panel.refresh()
        end)
    end) modeButton:SetPoint("TOPRIGHT",-8,-2)
    local roles=UI.Label(panel,"", "GameFontHighlightSmall") roles:SetPoint("TOPLEFT",8,-32)
    roles:SetPoint("RIGHT",-8,0) roles:SetWordWrap(true)
    local classList=UI.List(panel,{identity=function(c) return c.key end,rowHeight=20,columns={
        {key="class",title=T("Klasse"),width=115,sort=false},{key="n",title=T("Anz."),width=46,sort=false},
        {key="bar",title=T("Anteil"),width=100,sort=false},{key="mains",title="Mains",width=45,sort=false},{key="online",title="On",width=40,sort=false}},
        onRowCreated=function(row)
            local bar=row:CreateTexture(nil,"ARTWORK") bar:SetHeight(9) bar:SetPoint("LEFT",row.cells.bar,"LEFT",0,0) row.bar=bar
        end,
        render=function(row,c)
            row.cells.class:SetText(Util.ClassColored(S:ClassLabel(c.key),c.key))
            row.cells.n:SetText(c.n) row.cells.mains:SetText(c.mains) row.cells.online:SetText(c.online)
            local color=Util.ClassColor(c.key)
            row.bar:SetColorTexture(color and color.r or .5,color and color.g or .5,color and color.b or .5,.85)
            row.bar:SetWidth(math.max(.1,86*c.n/math.max(1,c.total))) row.bar:SetShown(c.n>0)
        end,onClick=function(c) selected=c.key panel.refresh() end})
    classList:SetPoint("TOPLEFT",8,-65) classList:SetPoint("BOTTOMLEFT",8,158) classList.frame:SetWidth(370)
    local specInfo=UI.Label(panel,"", "GameFontHighlightSmall") specInfo:SetPoint("TOPLEFT",390,-65) specInfo:SetPoint("RIGHT",-8,0) specInfo:SetWordWrap(true)
    local members=UI.List(panel,{identity=function(x) return x.member.name end,columns={
        {key="name",title=T("Charakter"),width=180,sort=function(a,b) return a.member.name<b.member.name end},
        {key="level",title="Lvl",width=35,sort=function(a,b) return a.member.level<b.member.level end},
        {key="spec",title=T("Skillung"),width=120,sort=function(a,b) return a.spec.label<b.spec.label end},
        {key="role",title=T("Rolle"),width=115,sort=function(a,b) return a.spec.role<b.spec.role end},
        {key="type",title=T("Typ"),width=55,sort=false}},
        render=function(row,x)
            local m,s=x.member,x.spec
            row.cells.name:SetText(UI:NameText(m.name,m.online)) row.cells.level:SetText(m.level or 0)
            row.cells.spec:SetText(s.label) row.cells.role:SetText(T(S.ROLE_LABELS[s.role]))
            row.cells.type:SetText(OH.Players:IsTwink(m.name) and "Twink" or "Main")
        end,onClick=function(x) UI:ShowMember(x.member.name) end})
    members:SetPoint("TOPLEFT",390,-112) members:SetPoint("BOTTOMRIGHT",-8,158)
    local extra=UI.Label(panel,"", "GameFontHighlightSmall") extra:SetPoint("BOTTOMLEFT",8,10) extra:SetPoint("RIGHT",-8,0) extra:SetWordWrap(true)
    local section=UI.Section(panel,T("Weitere Statistiken (aktuelle Auswahl)")) section:SetPoint("BOTTOMLEFT",8,140)
    panel.refresh=function()
        local d=OH.Statistics:Collect(mode)
        summary:SetText(string.format("%d Charaktere  ·  %d Spieler*  ·  %d Twinks  ·  %d online",d.total,d.players,d.twinks,d.online))
        local parts={}
        for _,k in ipairs(S.ROLE_ORDER) do parts[#parts+1]=T(S.ROLE_LABELS[k])..": "..(d.roles[k] or 0) end
        roles:SetText(table.concat(parts,"   ·   ").."\nSkillung bekannt: "..d.known.." / "..d.selected)
        local rows={}
        for _,key in ipairs(S.CLASSES) do local c=d.classes[key[1]] c.total=d.selected rows[#rows+1]=c end
        local unknown=d.classes["?"] unknown.total=d.selected if unknown.n>0 or selected=="?" then rows[#rows+1]=unknown end
        classList:SetItems(rows) classList:Select(selected)
        local c=d.classes[selected]
        local breakdown={}
        if selected~="?" then for i=1,3 do breakdown[#breakdown+1]=S:SpecLabel(selected,i)..": "..(c.specs[i] or 0) end end
        breakdown[#breakdown+1]=T("Hybrid")..": "..(c.specs[0] or 0) breakdown[#breakdown+1]=T("Unbekannt")..": "..(c.specs[-1] or 0)
        specInfo:SetText(Util.ClassColored(S:ClassLabel(selected),selected).." ("..c.n..")\n"..table.concat(breakdown,"  ·  "))
        members:SetItems(c.members)
        local bands,prof={},{}
        for i=1,math.max(6,math.ceil((GetMaxPlayerLevel and GetMaxPlayerLevel() or 60)/10)) do bands[#bands+1]=((i-1)*10+1).."–"..(i*10)..": "..(d.levels[i] or 0) end
        for name,n in pairs(d.professions) do prof[#prof+1]=name..": "..n end table.sort(prof)
        local level=d.levelCount>0 and string.format("%.1f",d.levelSum/d.levelCount) or "–"
        local ilvl=d.ilvlCount>0 and string.format("%.1f (%d Chars)",d.ilvlSum/d.ilvlCount,d.ilvlCount) or "–"
        local itemBands,keys={},{}
        for k in pairs(d.ilvlBands) do keys[#keys+1]=k end table.sort(keys)
        for _,k in ipairs(keys) do itemBands[#itemBands+1]=k.."–"..(k+19)..": "..d.ilvlBands[k] end
        extra:SetText(T("Level")..": "..table.concat(bands,"  |  ").."  ·  Ø Level: "..level.."\nAktiv (7 / 14 / 30 Tage): "..table.concat(d.activity," / ").."  ·  "..T("Raidbereit")..": "..d.ready.."  ·  Ø Itemlevel: "..ilvl.."\nItemlevel-Gruppen: "..(#itemBands>0 and table.concat(itemBands,"  ·  ") or T("Unbekannt")).."\nGilde (Chronik, 7 / 30 Tage): +"..d.growth[1].." / -"..d.growth[2].."  |  +"..d.growth[3].." / -"..d.growth[4].."\n"..T("Berufe")..": "..(#prof>0 and table.concat(prof,"  ·  ") or T("Unbekannt")).."\n* Spielerzahl geschätzt anhand bekannter Main-/Twink-Zuordnungen. Rollen sind Schätzungen oder Selbstauskünfte.")
    end
end,refresh=function(panel) panel.refresh() end})
