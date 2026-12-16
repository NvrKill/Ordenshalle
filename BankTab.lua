-- Ordenshalle: "Gildenbank" tab – browse the last bank snapshot from anywhere
-- and keep a wish list.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util

local function money(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(copper or 0) end
    copper=copper or 0
    return string.format("%dg %ds %dc",math.floor(copper/10000),math.floor(copper/100)%100,copper%100)
end

local function itemLabel(itemID)
    local name = C_Item.GetItemNameByID(itemID)
    local icon = C_Item.GetItemIconByID(itemID)
    local quality = C_Item.GetItemQualityByID(itemID)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if not name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    local text = name or (T("Gegenstand") .. " #" .. itemID)
    if color and color.hex then text = color.hex .. text .. "|r" end
    return (icon and Util.Texture(icon, 14) .. " " or "") .. text
end

local function wishMenu(owner, itemID)
    if not MenuUtil then return end
    local current = OH.Bank:MyWishes()[itemID]
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(T("Auf die Wunschliste"))
        for _, amount in ipairs({ 1, 5, 10, 20, 50 }) do
            root:CreateRadio(amount .. "×", function() return current == amount end,
                function() OH.Bank:SetWish(itemID, amount) end)
        end
        if current then
            root:CreateDivider()
            root:CreateButton(T("Wunsch löschen"), function() OH.Bank:SetWish(itemID, nil) end)
        end
    end)
end

UI:RegisterTab({
    name = "bank",
    label = "Gildenbank",
    build = function(panel)
        local filter, tabFilter, logMode = "", nil, false
        local history, toggle, syncButton
        local context=OH.guildKey
        local function tabName(index, snapshot)
            if index==-1 then return T("BL_GOLD") end
            local t=snapshot and snapshot.tabs and snapshot.tabs[index]
            return t and t.n or (T("Fach") .. " " .. index)
        end

        local search = UI.Search(panel, 180, function(text)
            filter = Util.Trim(text)
            panel.refresh()
        end)
        search:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -2)

        local tabButton = UI.Button(panel, T("Alle Fächer"), 130, function(self)
            local snapshot = OH.Bank:Snapshot()
            local choices = { { label = T("Alle Fächer"), value = 0 } }
            local seen={}
            if logMode then
                for _,r in ipairs(OH.BankLog:Rows()) do seen[r.tab==0 and -1 or r.tab]=true; if r.to>0 then seen[r.to]=true end end
            else
                for index in pairs(snapshot and snapshot.tabs or {}) do seen[index]=true end
            end
            for index in pairs(seen) do choices[#choices+1]={label=tabName(index,snapshot),value=index} end
            table.sort(choices, function(a, b) return a.value < b.value end)
            UI.ChoiceMenu(self, T("Fach"), choices, function() return tabFilter or 0 end, function(value)
                tabFilter = value ~= 0 and value or nil
                self:SetText(value == 0 and T("Alle Fächer") or tabName(value,snapshot))
                panel.refresh()
            end)
        end)
        tabButton:SetPoint("LEFT", search, "RIGHT", 8, 0)

        toggle = UI.Button(panel, T("BL_LOG"), 170, function(self)
            logMode=not logMode; tabFilter=nil; tabButton:SetText(T("Alle Fächer"))
            self:SetText(T(logMode and "BL_STOCK" or "BL_LOG"))
            if logMode then OH.BankLog:Request() end
            panel.refresh()
        end)
        toggle:SetPoint("LEFT",tabButton,"RIGHT",8,0)
        syncButton=UI.Button(panel,T("BL_SYNC"),145,function() OH.BankLog:Request(); panel.refresh() end)
        syncButton:SetPoint("LEFT",toggle,"RIGHT",8,0); syncButton:Hide()

        panel.status = UI.Label(panel, "", "GameFontHighlightSmall")
        panel.status:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 6, 6)
        panel.status:SetPoint("RIGHT", panel, "RIGHT", -8, 0)

        local items = UI.List(panel, {
            sortKey = "name",
            columns = {
                { key = "name", title = T("Gegenstand"), width = 300, sort = function(a, b) return (a.name or "") < (b.name or "") end },
                { key = "count", title = T("Anzahl"), width = 60, align = "CENTER", sort = function(a, b) return a.count < b.count end },
                { key = "tabs", title = T("Fach"), width = 150, sort = false },
            },
            render = function(row, entry)
                local wish = OH.Bank:MyWishes()[entry.itemID]
                row.cells.name:SetText(itemLabel(entry.itemID) .. (wish and Util.Colored("  ★" .. wish, "ffd100") or ""))
                row.cells.count:SetText(entry.count)
                row.cells.tabs:SetText(Util.Colored(table.concat(entry.tabs, ", "), Util.GREY))
            end,
            onClick = function(entry, mouse, row)
                if mouse == "RightButton" then wishMenu(row, entry.itemID)
                elseif IsModifiedClick("CHATLINK") then
                    local _, link = C_Item.GetItemInfo(entry.itemID)
                    if link and ChatFrameUtil and ChatFrameUtil.InsertLink then ChatFrameUtil.InsertLink(link) end
                end
            end,
            onEnter = function(entry, row)
                GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(entry.itemID)
                GameTooltip:AddLine(T("Rechtsklick: auf die Wunschliste"), 0.6, 0.6, 0.6)
                GameTooltip:Show()
            end,
        })
        items:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -28)
        items:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -256, 24)

        local wishTitle = UI.Label(panel, T("Wunschliste der Gilde"), "GameFontNormal")
        wishTitle:SetPoint("TOPLEFT", panel, "TOPRIGHT", -248, -6)
        local wishes = UI.List(panel, {
            columns = {
                { key = "item", title = T("Wunsch"), width = 150, sort = false },
                { key = "who", title = T("Wer"), width = 84, sort = false },
            },
            render = function(row, entry)
                local have = OH.Bank:Count(entry.itemID)
                row.cells.item:SetText(itemLabel(entry.itemID) .. Util.Colored(" ×" .. entry.count, Util.GREY))
                row.cells.who:SetText(UI:NameText(entry.name, true) .. (have > 0 and Util.Colored(" (" .. have .. " da)", Util.GREEN) or ""))
            end,
            onClick = function(entry, mouse, row)
                if Util.IsMe(entry.name) and mouse == "RightButton" then wishMenu(row, entry.itemID) end
            end,
            onEnter = function(entry, row)
                GameTooltip:SetOwner(row, "ANCHOR_LEFT")
                GameTooltip:SetItemByID(entry.itemID)
                GameTooltip:Show()
            end,
        })
        wishes:SetPoint("TOPLEFT", panel, "TOPRIGHT", -252, -28)
        wishes:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 24)

        local function action(r) return T("BL_"..string.upper(r.kind)) end
        history=UI.List(panel,{
            sortKey="at",sortAsc=false,
            columns={
                {key="at",title=T("BL_TIME"),width=155,sort=function(a,b) return a.at<b.at end},
                {key="name",title=T("Wer"),width=165,sort=function(a,b) return a.name<b.name end},
                {key="kind",title=T("RE_TYPE"),width=110,sort=false},
                {key="item",title=T("Gegenstand"),width=240,sort=false},
                {key="count",title=T("Anzahl"),width=120,sort=false},
                {key="tab",title=T("Fach"),width=110,sort=false},
            },
            render=function(row,r)
                row.cells.at:SetText("~ "..date("%Y-%m-%d %H:%M",r.at))
                row.cells.name:SetText(Util.ShortName(r.name))
                row.cells.kind:SetText(action(r))
                row.cells.item:SetText(r.tab==0 and T("BL_GOLD") or itemLabel(r.item))
                row.cells.count:SetText(r.tab==0 and money(r.count) or r.count)
                row.cells.tab:SetText((r.kind=="move" and (r.from.." → "..r.to) or (r.tab==0 and T("BL_GOLD") or tostring(r.tab)))..(r.private and (" · "..T("BL_LOCAL")) or ""))
            end,
            onEnter=function(r,row) if r.tab==0 then return end; GameTooltip:SetOwner(row,"ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.item); GameTooltip:Show() end,
        })
        history:SetPoint("TOPLEFT",panel,"TOPLEFT",0,-28)
        history:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,24)
        history.frame:Hide()
        panel.inputContext=function() return OH.BankLog:AccessStamp() end
        panel.refresh = function()
            if context~=OH.guildKey then context=OH.guildKey; tabFilter=nil; tabButton:SetText(T("Alle Fächer")) end
            if not OH.guild then history:SetItems({}); items:SetItems({}); wishes:SetItems({}); panel.status:SetText(""); return end
            items.frame:SetShown(not logMode); wishes.frame:SetShown(not logMode); wishTitle:SetShown(not logMode)
            history.frame:SetShown(logMode); syncButton:SetShown(logMode)
            if logMode then
                local rows={}; local q=Util.Lower(filter)
                for _,r in ipairs(OH.BankLog:Rows()) do
                    local name=r.tab==0 and T("BL_GOLD") or C_Item.GetItemNameByID(r.item)
                    if (not tabFilter or r.tab==tabFilter or r.to==tabFilter or (r.tab==0 and tabFilter==-1)) and Util.Contains(table.concat({r.name,name or tostring(r.item),action(r)}," "),q) then rows[#rows+1]=r end
                end
                history:SetItems(rows)
                panel.status:SetText(#rows==0 and filter=="" and not tabFilter and T("BL_EMPTY") or (T("BL_INFO").." · "..#rows))
                return
            end
            local snapshot = OH.Bank:Snapshot()
            items:SetItems(OH.Bank:Items(filter, tabFilter))
            local wishList = OH.Bank:AllWishes()
            table.sort(wishList, function(a, b) return a.name < b.name end)
            wishes:SetItems(wishList)
            if snapshot then
                local newest = 0
                for _, tab in pairs(snapshot.tabs or {}) do newest = math.max(newest, tab.at or 0) end
                panel.status:SetText(string.format("Lokales Gold: %s · Stand %s von %s",
                    snapshot.money~=nil and money(snapshot.money) or "nicht erfasst", Util.Ago(newest), Util.ShortName(snapshot.by or "?")))
            else
                panel.status:SetText(T("Kein Bestand. Bank öffnen; nur freigegebene Fächer werden geteilt."))
            end
        end
    end,
    refresh = function(panel) panel.refresh() end,
})
