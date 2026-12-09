-- Ordenshalle: locally observed bank data and explicit GM-approved public tabs.
-- Private tabs and money are never sent. Members can still use wish lists.
local _, OH = ...
local Bank = OH:NewModule("Bank")
local Util = OH.Util

local SLOTS_PER_TAB = 98
local GUILD_BANKER = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker or 10

local scanning=false
local scanned={}
local localBank,localRank,visitGuild,visitToken,visitRank
local function myRank() return OH.Guild:RankOrder(OH.playerName) end

local function itemIDFromLink(link)
    if not link then return nil end
    if C_Item and C_Item.GetItemInfoInstant then
        local id = C_Item.GetItemInfoInstant(link)
        if id then return id end
    end
    return tonumber(link:match("item:(%d+)"))
end

local function scanTab(tab)
    local name, icon, isViewable = GetGuildBankTabInfo(tab)
    if not isViewable or not scanning or visitGuild~=OH.guild then return end
    local items, count = {}, 0
    for slot = 1, SLOTS_PER_TAB do
        local link = GetGuildBankItemLink(tab, slot)
        local texture,stack=GetGuildBankItemInfo(tab,slot)
        local itemID=itemIDFromLink(link)
        -- Occupied slots without a readable item link are incomplete, not empty.
        if (link or texture or (type(stack)=="number" and stack>0)) and not itemID then return end
        if itemID then
            if type(stack)~="number" or stack<=0 then return end
            items[itemID]=(items[itemID] or 0)+stack
            count=count+1
        end
    end
    scanned[tab] = { n = name, i = icon, items = items, at = Util.Now(), by = OH.playerName, c = count }
end

-- Forever's slot event has no tab payload. Query only the visible tab;
-- other tabs are captured when the player opens them. Never treat a timeout as empty.
local function startVisit()
    if not OH.guild or not GetCurrentGuildBankTab or not QueryGuildBankTab then return end
    scanning=true visitGuild=OH.guild visitToken={} visitRank=myRank() scanned={}
    local token=visitToken
    if localBank and GetNumGuildBankTabs then
        for index in pairs(localBank.tabs) do
            local _,_,view=GetGuildBankTabInfo(index)
            if not view then localBank.tabs[index]=nil end
        end
    end
    OH.After(0.5,function()
        if not scanning or visitToken~=token or visitGuild~=OH.guild then return end
        local tab=GetCurrentGuildBankTab()
        if type(tab)=="number" and tab>=1 and tab<=GetNumGuildBankTabs() then
            local _,_,view=GetGuildBankTabInfo(tab)
            if view then QueryGuildBankTab(tab) end
        end
    end)
end

local function finishVisit()
    if not scanning then return end
    scanning, visitToken = false, nil
    if not next(scanned) then return end
    if not OH.guild or visitGuild~=OH.guild or not myRank() or myRank()~=visitRank then return end
    if not localBank or localRank~=myRank() then localBank={tabs={},by=OH.playerName} end
    localRank=myRank()
    for index,tab in pairs(scanned) do
        local previous=localBank.tabs[index]
        if not previous or tab.at>=previous.at then localBank.tabs[index]=tab end
        if OH.Guild:AmIGuildMaster() and OH.Permissions:PublicTab(index) then OH.Sync:PublishBankTab(index,tab) end
    end
    localBank.money=GetGuildBankMoney and GetGuildBankMoney() or 0
    OH:Fire("BANK_UPDATED")
end

OH:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
    if kind == GUILD_BANKER then startVisit() end
end)
OH:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
    if kind == GUILD_BANKER then finishVisit() end
end)
OH:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED",function()
    if not scanning or not GetCurrentGuildBankTab then return end
    local tab=GetCurrentGuildBankTab()
    if type(tab)~="number" or tab<1 or tab>GetNumGuildBankTabs() then return end
    -- Read immediately while the event's visible tab is still current.
    scanTab(tab)
end)

---------------------------------------------------------------------------
-- Queries
---------------------------------------------------------------------------
function Bank:Snapshot()
    if not OH.guild then return nil end
    local result={tabs={},by="?"}
    for index,tab in pairs(OH.guild.bank and OH.guild.bank.tabs or {}) do
        if OH.guild.config and OH.guild.bank.policy==OH.guild.config.v and OH.Permissions:PublicTab(index) then result.tabs[index]=tab result.by=tab.by end
    end
    if localBank and localRank~=nil and localRank==myRank() then
        for index,tab in pairs(localBank.tabs) do
            if not result.tabs[index] or tab.at>=result.tabs[index].at then result.tabs[index]=tab result.by=tab.by end
        end
        result.money=localBank.money or 0
    end
    if not next(result.tabs) then return nil end
    return result
end
OH:RegisterEvent("GUILD_RANKS_UPDATE",function() localBank=nil localRank=nil scanned={} scanning=false visitToken=nil OH:Fire("BANK_UPDATED") end)
function Bank:OnGuildLeft() localBank=nil localRank=nil visitGuild=nil scanning=false visitToken=nil end
function Bank:OnInit()
    OH:Listen("ROSTER_UPDATED",function() if localRank~=myRank() then localBank=nil localRank=nil end end)
    OH:Listen("CONFIG_UPDATED",function()
        if OH.guild then OH.guild.bank=nil OH.Sync:CancelKinds("K") OH:Fire("BANK_UPDATED") end
    end)
end

-- Flat item list: { {itemID, count, tabs = {tabName, ...}} }, optionally filtered.
function Bank:Items(filterText, tabIndex)
    local bank = self:Snapshot()
    if not bank or type(bank.tabs) ~= "table" then return {} end
    local totals, order = {}, {}
    for index, tab in pairs(bank.tabs) do
        if not tabIndex or tabIndex == index then
            for itemID, count in pairs(tab.items or {}) do
                itemID = tonumber(itemID)
                local entry = totals[itemID]
                if not entry then
                    entry = { itemID = itemID, count = 0, tabs = {} }
                    totals[itemID] = entry
                    order[#order + 1] = entry
                end
                entry.count = entry.count + count
                entry.tabs[#entry.tabs + 1] = tab.n or ("Fach " .. index)
            end
        end
    end
    local result = {}
    for _, entry in ipairs(order) do
        entry.name = C_Item.GetItemNameByID(entry.itemID)
        if not entry.name and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.itemID) end
        if Util.Contains(entry.name or "", Util.Lower(filterText or "")) then result[#result + 1] = entry end
    end
    table.sort(result, function(a, b) return (a.name or "") < (b.name or "") end)
    return result
end

function Bank:Count(itemID)
    local total = 0
    local snapshot=self:Snapshot()
    for _, tab in pairs(snapshot and snapshot.tabs or {}) do
        total = total + (tab.items and (tab.items[itemID] or 0) or 0)
    end
    return total
end

---------------------------------------------------------------------------
-- Wish list (lives in each member's own bundle)
---------------------------------------------------------------------------
function Bank:MyWishes()
    local own = OH.Sync:OwnBundle()
    return own and own.w or {}
end

function Bank:SetWish(itemID, count)
    local wishes = {}
    for id, amount in pairs(self:MyWishes()) do wishes[id] = amount end
    wishes[itemID] = (count and count > 0) and count or nil
    OH.Sync:SetOwn("w", next(wishes) and wishes or nil)
end

-- Everybody's wishes: { {name, itemID, count} }
function Bank:AllWishes()
    local list = {}
    for owner, record in pairs(OH.guild and OH.guild.records or {}) do
        if type(record.w) == "table" and OH.Roster:Get(owner) then
            for itemID, count in pairs(record.w) do
                list[#list + 1] = { name = owner, itemID = tonumber(itemID), count = count }
            end
        end
    end
    return list
end

OH:Listen("RECORD_UPDATED", function() OH:Fire("BANK_WISHES_UPDATED") end)
