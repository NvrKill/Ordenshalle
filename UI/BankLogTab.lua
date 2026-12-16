-- Dedicated, lazily built bank history page; independent of the stock view.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI, U = OH.UI, OH.Util
local function money(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(copper or 0) end
    copper=copper or 0
    return string.format("%dg %ds %dc",math.floor(copper/10000),math.floor(copper/100)%100,copper%100)
end
local function itemName(id)
    return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or (T("Gegenstand").." #"..id)
end
local function itemLabel(id)
    local name=itemName(id)
    local icon=C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    if C_Item and C_Item.RequestLoadItemDataByID and not (C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) then C_Item.RequestLoadItemDataByID(id) end
    return (icon and U.Texture(icon,14).." " or "")..name
end
local function action(r) return T("BL_"..string.upper(r.kind)) end
local function log() return OH.BankLog end
UI:RegisterTab({name="banklog",label="BL_LOG",visible=function() return OH.guild~=nil end,
    build=function(panel)
        local filter,tabFilter,context="",nil,OH.guildKey
        local function rows() return log() and log():Rows() or {} end
        local function tabName(index)
            if index==-1 then return T("BL_GOLD") end
            local s=OH.Bank and OH.Bank:Snapshot()
            local t=s and s.tabs and s.tabs[index]
            return t and t.n or (T("Fach").." "..index)
        end
        local stock=UI.FlatButton(panel,T("BL_STOCK"),200,24,function() UI:Toggle("bank") end)
        stock:SetPoint("TOPLEFT",panel,"TOPLEFT",8,0)
        local sync=UI.FlatButton(panel,T("BL_SYNC"),220,24,function() if log() then log():Request() end; panel.refresh() end)
        sync:SetPoint("TOPLEFT",panel,"TOPLEFT",216,0)
        local search=UI.Search(panel,240,function(text) filter=U.Trim(text); panel.refresh() end)
        search:SetPoint("TOPLEFT",panel,"TOPLEFT",8,-34)
        local tabButton=UI.Button(panel,T("Alle Fächer"),190,function(self)
            local choices={{label=T("Alle Fächer"),value=0},{label=T("BL_GOLD"),value=-1}}
            local seen={}
            for _,r in ipairs(rows()) do if r.tab>0 then seen[r.tab]=true end; if r.to>0 then seen[r.to]=true end end
            for i in pairs(seen) do choices[#choices+1]={label=tabName(i),value=i} end
            table.sort(choices,function(a,b) return a.value<b.value end)
            UI.ChoiceMenu(self,T("Fach"),choices,function() return tabFilter or 0 end,function(value)
                tabFilter=value~=0 and value or nil
                self:SetText(value==0 and T("Alle Fächer") or tabName(value)); panel.refresh()
            end)
        end)
        tabButton:SetPoint("LEFT",search,"RIGHT",8,0)
        local info=UI.Label(panel,T("BL_INFO"),"GameFontHighlightSmall")
        info:SetPoint("TOPLEFT",panel,"TOPLEFT",8,-62)
        info:SetPoint("RIGHT",panel,"RIGHT",-8,0)
        local status=UI.Label(panel,"","GameFontHighlightSmall")
        status:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",8,6)
        status:SetPoint("RIGHT",panel,"RIGHT",-8,0)
        panel.status=status
        local history=UI.List(panel,{
            sortKey="at",sortAsc=false,adaptive={name=1,item=2,tab=1},
            columns={
                {key="at",title=T("BL_TIME"),width=155,sort=function(a,b) return a.at<b.at end},
                {key="name",title=T("Wer"),width=165,sort=function(a,b) return a.name<b.name end},
                {key="kind",title=T("RE_TYPE"),width=125,sort=false},
                {key="item",title=T("Gegenstand"),width=220,sort=false},
                {key="count",title=T("Anzahl"),width=120,sort=false},
                {key="tab",title=T("Fach"),width=150,sort=false},
            },
            render=function(row,r)
                row.cells.at:SetText("~ "..date("%Y-%m-%d %H:%M",r.at))
                row.cells.name:SetText(U.ShortName(r.name))
                row.cells.kind:SetText(action(r))
                row.cells.item:SetText(r.tab==0 and T("BL_GOLD") or itemLabel(r.item))
                row.cells.count:SetText(r.tab==0 and money(r.count) or r.count)
                row.cells.tab:SetText((r.kind=="move" and (r.from.." → "..r.to) or (r.tab==0 and T("BL_GOLD") or tostring(r.tab)))..(r.private and (" · "..T("BL_LOCAL")) or ""))
            end,
            onEnter=function(r,row) if r.tab==0 then return end; GameTooltip:SetOwner(row,"ANCHOR_RIGHT"); GameTooltip:SetItemByID(r.item); GameTooltip:Show() end,
        })
        history:SetPoint("TOPLEFT",panel,"TOPLEFT",0,-86)
        history:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,34)
        panel.inputContext=function() return log() and log():AccessStamp() or tostring(OH.guildKey) end
        panel.refresh=function()
            if context~=OH.guildKey then context=OH.guildKey; tabFilter=nil; tabButton:SetText(T("Alle Fächer")) end
            if not OH.guild then history:SetItems({}); status:SetText(""); return end
            if not log() then history:SetItems({}); status:SetText(T("Ansicht konnte nicht geladen werden.").." (Modules/BankLog.lua)"); return end
            local filtered={}; local q=U.SearchKey(filter)
            for _,r in ipairs(rows()) do
                local name=r.tab==0 and T("BL_GOLD") or itemName(r.item)
                if (not tabFilter or r.tab==tabFilter or r.to==tabFilter or (r.tab==0 and tabFilter==-1)) and U.Contains(table.concat({r.name,name,action(r)}," "),q) then filtered[#filtered+1]=r end
            end
            history:SetItems(filtered)
            status:SetText(#filtered==0 and filter=="" and not tabFilter and T("BL_EMPTY") or (T("BL_LOG").." · "..#filtered))
        end
        -- Request on first display and subsequent explicit reopens, subject to the existing cooldown.
        panel:HookScript("OnShow",function() if OH.guild and log() then log():Request() end end)
    end,
    refresh=function(panel) panel.refresh() end,
})
