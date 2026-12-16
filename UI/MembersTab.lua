-- Ordenshalle: "Mitglieder" tab – the classic roster, much richer.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

local function viewSettings()
    OH.charDB.view = OH.charDB.view or { offline = true, mainsOnly = false }
    return OH.charDB.view
end

local function professionsText(name)
    local profs = OH.Professions:Of(name)
    local parts = {}
    for i = 1, math.min(2, #profs) do
        local prof = profs[i]
        parts[#parts + 1] = Util.Texture(UI:ProfessionIcon(prof), 13) .. (prof.rank and Util.Colored(tostring(prof.rank), "d0d0d0") or "")
    end
    return table.concat(parts, " ")
end

local function searchable(member)
    local parts = { member.name, member.zone or "", member.rankName or "", member.note or "", Util.ShortName(OH.Players:MainOf(member.name)) }
    local profile = OH.Profile:Get(member.name)
    parts[#parts + 1] = profile.c or ""
    parts[#parts + 1] = profile.o or ""
    for _, prof in ipairs((OH.Professions:Of(member.name))) do parts[#parts + 1] = prof.name or "" end
    return Util.SearchKey(table.concat(parts, " "))
end

UI:RegisterTab({
    name = "members",
    label = "Mitglieder",
    build = function(panel)
        local filter = ""
        local classFilter, roleFilter, specFilter = "*", "*", "*"

        local search = UI.Search(panel, 170, function(text)
            filter = Util.SearchKey(Util.Trim(text))
            panel.refresh()
        end)
        search:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -2)

        local offline = UI.Check(panel, T("Offline zeigen"), function() return viewSettings().offline end,
            function(value) viewSettings().offline = value panel.refresh() end)
        offline:SetPoint("LEFT", search, "RIGHT", 10, 0)
        local mains = UI.Check(panel, T("Nur Mains"), function() return viewSettings().mainsOnly end,
            function(value) viewSettings().mainsOnly = value panel.refresh() end,
            "Twinks ausblenden, jeder Spieler erscheint nur einmal.")
        mains:SetPoint("LEFT", offline, "RIGHT", 80, 0)
        local nearMe = UI.Check(panel, T("Levelbereich"), function() return viewSettings().nearMe end,
            function(value) viewSettings().nearMe = value panel.refresh() end,
            "Nur Gildies, die höchstens 5 Level von dir entfernt sind.")
        nearMe:SetPoint("LEFT", mains, "RIGHT", 62, 0)
        panel.nearMe = nearMe

        panel.count = UI.Label(panel, "", "GameFontNormalSmall", "RIGHT")
        panel.count:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -244, -33)

        local S=OH.Specialization
        local specButton
        local classButton=UI.Button(panel,T("Alle Klassen"),145,function(owner)
            UI.ChoiceMenu(owner,T("Klasse"),S:ClassChoices(),function() return classFilter end,function(v)
                classFilter=v specFilter="*" specButton:SetText(T("Alle Skillungen"))
                owner:SetText(v=="*" and T("Alle Klassen") or S:ClassLabel(v)) panel.refresh()
            end)
        end)
        classButton:SetPoint("TOPLEFT",8,-28)
        local roleButton=UI.Button(panel,T("Alle Rollen"),145,function(owner)
            local choices={{label=T("Alle Rollen"),value="*"}}
            for _,r in ipairs(S.ROLE_ORDER) do choices[#choices+1]={label=T(S.ROLE_LABELS[r]),value=r} end
            UI.ChoiceMenu(owner,T("Rolle"),choices,function() return roleFilter end,function(v)
                roleFilter=v owner:SetText(v=="*" and T("Alle Rollen") or T(S.ROLE_LABELS[v])) panel.refresh()
            end)
        end)
        roleButton:SetPoint("LEFT",classButton,"RIGHT",5,0)
        specButton=UI.Button(panel,T("Alle Skillungen"),160,function(owner)
            local choices={{label=T("Alle Skillungen"),value="*"},{label=T("Unbekannt"),value="?"},{label=T("Hybrid"),value="hybrid"}}
            if classFilter~="*" and classFilter~="?" then
                for i=1,3 do choices[#choices+1]={label=S:SpecLabel(classFilter,i),value=tostring(i)} end
            else
                for _,c in ipairs(S.CLASSES) do for i=1,3 do choices[#choices+1]={label=S:ClassLabel(c[1])..": "..S:SpecLabel(c[1],i),value=c[1]..":"..i} end end
            end
            UI.ChoiceMenu(owner,T("Skillung"),choices,function() return specFilter end,function(v)
                specFilter=v
                for _,c in ipairs(choices) do if c.value==v then owner:SetText(c.label) break end end
                panel.refresh()
            end)
        end)
        specButton:SetPoint("LEFT",roleButton,"RIGHT",5,0)
        local card
        local list = UI.List(panel, {
            adaptive = { name=3, zone=2, rank=1, spec=2, role=2, comment=2 },
            sortKey = "rank",
            identity = function(member) return member.name end,
            columns = {
                { key = "name", title = T("Name"), width = 156, sort = function(a, b) return a.name < b.name end },
                { key = "level", title = "Lvl", width = 34, align = "CENTER", sort = function(a, b)
                    if a.level ~= b.level then return a.level < b.level end
                    return a.name < b.name end },
                { key = "zone", title = T("Zone / Zuletzt"), width = 94, sort = function(a, b)
                    if a.online ~= b.online then return a.online end
                    if a.online then return (a.zone or "") < (b.zone or "") end
                    return (a.lastSeen or 0) > (b.lastSeen or 0) end },
                { key = "rank", title = T("Rang"), width = 72, sort = function(a, b)
                    if a.rankOrder ~= b.rankOrder then return (a.rankOrder or 99) < (b.rankOrder or 99) end
                    return a.name < b.name end },
                { key = "profs", title = T("Berufe"), width = 76, sort = function(a, b)
                    local pa, pb = OH.Professions:Of(a.name), OH.Professions:Of(b.name)
                    return (pa[1] and pa[1].rank or 0) < (pb[1] and pb[1].rank or 0) end },
                { key = "spec", title = T("Skillung"), width = 95, sort = function(a,b) return S:Of(a.name).label < S:Of(b.name).label end },
                { key = "role", title = T("Rolle"), width = 90, sort = function(a,b) return S:Of(a.name).role < S:Of(b.name).role end },
                { key = "comment", title = T("Kommentar"), width = 78, sort = function(a, b)
                    return (OH.Profile:Comment(a.name) or "~") < (OH.Profile:Comment(b.name) or "~") end },
            },
            render = function(row, member)
                local name = UI:NameText(member.name, member.online, true)
                if OH.Players:IsTwink(member.name) then
                    name = name .. Util.Colored(" ↳" .. Util.BaseName(OH.Players:MainOf(member.name)), "7f7f7f")
                end
                if not member.online then
                    name = Util.Colored(Util.ShortName(member.name), Util.GREY)
                    if OH.Players:IsTwink(member.name) then name=name..Util.Colored(" ↳"..Util.BaseName(OH.Players:MainOf(member.name)),"7f7f7f") end
                end
                row.cells.name:SetText(name)
                local spec=S:Of(member.name)
                row.cells.spec:SetText(spec.label)
                row.cells.role:SetText(T(S.ROLE_LABELS[spec.role]))
                row.cells.level:SetText(member.online and member.level or Util.Colored(member.level, Util.GREY))
                if member.online then
                    local state = member.away and Util.Colored("AFK ", "ffd100") or member.busy and Util.Colored("DND ", "ff5050") or ""
                    row.cells.zone:SetText(state .. (member.zone or ""))
                else
                    row.cells.zone:SetText(Util.Colored(Util.Ago(member.lastSeen), Util.GREY))
                end
                row.cells.rank:SetText(member.online and (member.rankName or "") or Util.Colored(member.rankName or "", Util.GREY))
                row.cells.profs:SetText(professionsText(member.name))
                local comment = OH.Profile:Comment(member.name)
                row.cells.comment:SetText(comment and Util.Colored(comment, "e6d9a6") or "")
            end,
            onClick = function(member, mouse, row)
                panel.select(member.name)
                if mouse == "RightButton" and OH.Permissions:Any() then UI.OfficerMenu(row, member.name) end
            end,
            onEnter = function(member, row)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                OH.Tooltip:AddMemberLines(GameTooltip, member.name, true)
                GameTooltip:Show()
            end,
        })
        list:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -55)
        list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -236, 0)

        card = UI.MemberCard(panel, function(name) panel.select(name) end)
        card:SetPoint("TOPLEFT", panel, "TOPRIGHT", -232, 0)
        card:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)

        panel.select = function(name)
            panel.selected = name
            list:Select(name)
            card:SetMember(name)
        end

        panel.refresh = function()
            if not OH.guild then list:SetItems({}) card:SetMember(nil) panel.count:SetText(T("0 angezeigt")) return end
            local view = viewSettings()
            local myLevel = UnitLevel("player")
            local items = {}
            for _, member in ipairs(OH.Roster:All()) do
                local spec=S:Of(member.name)
                local specMatch=specFilter=="*" or (specFilter=="?" and spec.index==nil) or (specFilter=="hybrid" and spec.index==0)
                    or (spec.index and (specFilter==tostring(spec.index) or specFilter==spec.class..":"..spec.index))
                local visible = (view.offline or member.online)
                    and (classFilter=="*" or classFilter==spec.class)
                    and (roleFilter=="*" or roleFilter==spec.role) and specMatch
                    and (not view.mainsOnly or not OH.Players:IsTwink(member.name))
                    and (not view.nearMe or math.abs((member.level or 0) - myLevel) <= 5)
                    and (filter == "" or searchable(member):find(filter, 1, true))
                if visible then items[#items + 1] = member end
            end
            list:SetItems(items)
            panel.count:SetText(string.format("%d angezeigt", #items))
            if panel.selected and OH.Roster:Get(panel.selected) then card:SetMember(panel.selected)
            elseif not panel.selected then card:SetMember(OH.playerName) panel.selected = OH.playerName list:Select(OH.playerName) end
        end
    end,
    refresh = function(panel) panel.refresh() end,
})

-- Lets other tabs jump to a member.
function UI:ShowMember(name)
    self:Toggle("members")
    for _, def in ipairs(self.tabs) do
        if def.name == "members" and def.panel then def.panel.select(name) end
    end
end
