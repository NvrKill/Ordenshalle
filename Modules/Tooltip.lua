-- Ordenshalle: guild knowledge in tooltips (players and items).
local _, OH = ...
local Tooltip = OH:NewModule("Tooltip")
local Util = OH.Util
local T = OH.T or function(k) return k end

local GOLD = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GREY = { 0.62, 0.62, 0.62 }

-- Lines about a guild member. withHeader adds the name (map pins, list rows).
function Tooltip:AddMemberLines(tooltip, name, withHeader)
    local member = OH.Roster:Get(name)
    if not member then
        if withHeader then tooltip:AddLine(Util.ShortName(name)) end
        return
    end
    if withHeader then
        tooltip:AddLine(OH.UI:NameText(name, true, true))
        tooltip:AddLine(string.format("Level %d  %s", member.level or 0, member.rankName or ""), unpack(WHITE))
        if member.zone and member.zone ~= "" then tooltip:AddLine(member.zone, unpack(GREY)) end
    end
    local main = OH.Players:MainOf(name)
    if main ~= name then
        tooltip:AddLine("Twink von " .. OH.UI:NameText(main, true), unpack(GOLD))
    else
        local group = OH.Players:GroupOf(name)
        if group and #group.chars > 1 then
            tooltip:AddLine(string.format("Main · %d Twinks", #group.chars - 1), unpack(GOLD))
        end
    end
    if OH.Immersion and OH.Immersion:Settings().extendedTips then
        local spec=OH.Specialization:Of(name)
        tooltip:AddLine(T("Skillung")..": "..spec.label..(spec.points and (" ("..table.concat(spec.points,"/")..")") or ""),unpack(GOLD))
        tooltip:AddLine(T("Rolle")..": "..T(OH.Specialization.ROLE_LABELS[spec.role] or "Unbekannt"),unpack(GREY))
        tooltip:AddLine(T("Raidbereit")..": "..T(spec.ready and "Ja" or "Nein"),unpack(GREY))
        local peer=OH.Sync.peers[name]; if peer and peer.ver then tooltip:AddLine("Ordenshalle v"..tostring(peer.ver),unpack(GREY)) end
    end
    local profile = OH.Profile:Get(name)
    if profile.c then tooltip:AddLine("„" .. profile.c .. "“", 0.9, 0.85, 0.6, true) end
    if profile.st then tooltip:AddLine(profile.st, unpack(GREY)) end
    local profs = OH.Professions:Of(name)
    if #profs > 0 then
        local parts = {}
        for _, prof in ipairs(profs) do parts[#parts + 1] = prof.rank and string.format("%s %d", prof.name or "?", prof.rank) or (prof.name or "?") end
        tooltip:AddLine(table.concat(parts, ", "), unpack(GREY))
    end
end

local function unitPostCall(tooltip, data)
    if not OH.guild or not OH.settings.tooltip.unit or tooltip ~= GameTooltip then return end
    local _, unit = tooltip:GetUnit()
    if not unit or not Util.Accessible(unit) or not UnitIsPlayer(unit) then return end
    local name = Util.UnitFullName(unit)
    if not name or not Util.Accessible(name) or not OH.Roster:Get(name) then return end
    Tooltip:AddMemberLines(tooltip, name, false)
end

local function itemPostCall(tooltip, data)
    if not OH.guild or not OH.settings.tooltip.item then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local itemID = data and data.id
    if not itemID or not Util.Accessible(itemID) then return end

    local crafters = OH.Professions:CraftersOf(itemID)
    if #crafters > 0 then
        local names, online = {}, 0
        for i, crafter in ipairs(crafters) do
            local member = OH.Roster:Get(crafter.name)
            if member and member.online then online = online + 1 end
            if i <= 4 then
                names[#names + 1] = member and Util.ClassColored(Util.BaseName(crafter.name), member.classFile) or Util.BaseName(crafter.name)
            end
        end
        local more = #crafters > 4 and string.format(" +%d", #crafters - 4) or ""
        tooltip:AddLine("Gilde kann herstellen: " .. table.concat(names, ", ") .. more, unpack(GOLD))
        if online > 0 then tooltip:AddLine(string.format("  %d davon online", online), unpack(GREY)) end
    end
    local inBank = OH.Bank:Count(itemID)
    if inBank > 0 then tooltip:AddLine(T("Gildenbank")..": " .. inBank, unpack(GOLD)) end
    if OH.Immersion and OH.Immersion:Settings().extendedTips then
        local wanted=0; for owner,r in pairs(OH.guild.records or {}) do if OH.Roster:Get(owner) and type(r.w)=="table" and (r.w[itemID] or r.w[tostring(itemID)]) then wanted=wanted+1 end end
        if wanted>0 then tooltip:AddLine(T("Auf Wunschlisten")..": "..wanted,unpack(GOLD)) end
        if OH.Economy then
            local demand,orders=OH.Economy:ItemDemand(itemID)
            if demand>0 then tooltip:AddLine(T("EC_DEMAND")..": "..demand,unpack(GOLD)) end
            if orders>0 then tooltip:AddLine(T("EC_OPEN_ORDER_QTY")..": "..orders,unpack(GOLD)) end
        end
    end
end

function Tooltip:OnInit()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(...) OH.SafeCall(unitPostCall, ...) end)
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(...) OH.SafeCall(itemPostCall, ...) end)
    end
end
