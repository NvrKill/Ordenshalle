-- Ordenshalle: rank maintenance. The guild master sets rules, officers get a
-- queue of suggestions and apply each one with a click. Nothing ever
-- promotes, demotes or removes anybody on its own.
local _, OH = ...
local Ranks = OH:NewModule("Ranks")
local Util = OH.Util

Ranks.DEFAULT_RULES = {
    probation = { on = false, from = 0, to = 0, days = 14 },
    twinks = { on = false, rank = 0 },
    inactive = { on = false, days = 30, to = 0, kickDays = 0 },
}

local DISMISS_DAYS = 14

function Ranks:Rules()
    local config = OH.Guild:Config()
    local rules = {}
    for key, defaults in pairs(self.DEFAULT_RULES) do
        rules[key] = {}
        for field, value in pairs(defaults) do rules[key][field] = value end
        local stored = type(config.rules) == "table" and config.rules[key]
        if type(stored) == "table" then
            for field, value in pairs(stored) do rules[key][field] = value end
        end
    end
    return rules
end

-- Only the guild master writes the guild config; officers read it.
function Ranks:SaveConfig(changes)
    if not OH.Guild:AmIGuildMaster() then return false end
    local config = {}
    for key, value in pairs(OH.Guild:Config()) do
        if key ~= "v" and key ~= "by" then config[key] = value end
    end
    for key, value in pairs(changes) do config[key] = value end
    return OH.Sync:SetShared("G", config)
end

local function dismissedStore()
    OH.guild.dismissed = OH.guild.dismissed or {}
    return OH.guild.dismissed
end

local function isDismissed(key)
    local untilTime = dismissedStore()[key]
    return untilTime and untilTime > Util.Now()
end

function Ranks:Dismiss(suggestion)
    dismissedStore()[suggestion.key] = Util.Now() + DISMISS_DAYS * 86400
    OH:Fire("RANKS_UPDATED")
end

local function memberSince(member)
    return member.joined or member.firstSeen
end

-- Builds the current suggestion list.
function Ranks:Suggestions()
    local list = {}
    if not OH.guild or not OH.Roster:IsLoaded() then return list end
    local rules = self:Rules()
    local officerLimit = OH.Guild:OfficerRankLimit()

    local function add(member, kind, to, reason)
        local key = member.name .. ":" .. kind .. ":" .. tostring(to)
        if isDismissed(key) then return end
        list[#list + 1] = { key = key, name = member.name, kind = kind, from = member.rankOrder, to = to, reason = reason }
    end

    for _, member in ipairs(OH.Roster:All()) do
        local order = member.rankOrder
        local isOfficer = order and order <= officerLimit
        local handled = false

        local inactive = rules.inactive
        if inactive.on and not isOfficer then
            local group = OH.Players:GroupOf(member.name)
            local lastSeen = group and group.lastSeen or member.lastSeen
            local days = lastSeen and Util.DaysSince(lastSeen)
            if days and inactive.kickDays > 0 and days >= inactive.kickDays then
                add(member, "kick", nil, string.format("seit %d Tagen nicht online (alle Chars)", days))
                handled = true
            elseif days and inactive.to > 0 and days >= inactive.days and order ~= inactive.to then
                add(member, "rank", inactive.to, string.format("seit %d Tagen nicht online (alle Chars)", days))
                handled = true
            end
        end

        local twinks = rules.twinks
        if not handled and twinks.on and twinks.rank > 0 and not isOfficer
            and OH.Players:IsTwink(member.name) and order ~= twinks.rank then
            add(member, "rank", twinks.rank, "Twink von " .. Util.ShortName(OH.Players:MainOf(member.name)))
            handled = true
        end

        local probation = rules.probation
        if not handled and probation.on and probation.from > 0 and probation.to > 0 and order == probation.from then
            local since = memberSince(member)
            local days = since and Util.DaysSince(since)
            if days and days >= probation.days then
                add(member, "rank", probation.to, string.format("Probezeit vorbei (%d Tage dabei)", days))
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

---------------------------------------------------------------------------
-- Applying (always from a click)
---------------------------------------------------------------------------
local function whisperName(name)
    return Util.ShortName(name)
end

function Ranks:CanChange(member, to)
    if not OH.Permissions:Me("ranks") or not member or not member.guid then return false end
    if C_GuildInfo.IsGuildRankAssignmentAllowed then
        return C_GuildInfo.IsGuildRankAssignmentAllowed(member.guid, to)
    end
    return CanGuildPromote() or CanGuildDemote()
end

function Ranks:SetRank(name, to)
    local member = OH.Roster:Get(name)
    if not OH.Permissions:Me("ranks") or not member or not to or to == member.rankOrder then return false end
    if C_GuildInfo.SetGuildRankOrder then
        if self:CanChange(member, to) then
            C_GuildInfo.SetGuildRankOrder(member.guid, to)
            OH.Maintenance:Audit("Rangänderung angefordert",name,nil,tostring(to))
            return true
        end
        Util.Print("Diesen Rang darfst du nicht vergeben.")
        return false
    end
    -- Clients without SetGuildRankOrder: one step per click.
    if to < member.rankOrder and CanGuildPromote() then
        C_GuildInfo.Promote(whisperName(name))
        OH.Maintenance:Audit("Beförderung angefordert",name)
        return true
    elseif to > member.rankOrder and CanGuildDemote() then
        C_GuildInfo.Demote(whisperName(name))
        OH.Maintenance:Audit("Degradierung angefordert",name)
        return true
    end
    Util.Print("Dazu fehlt dir die Berechtigung.")
    return false
end

StaticPopupDialogs["ORDENSHALLE_REMOVE"] = {
    text = "%s wirklich aus der Gilde entfernen?",
    button1 = YES or "Ja",
    button2 = NO or "Nein",
    OnAccept = function(_, data)
        local member = data and OH.Roster:Get(data)
        if not member or not OH.Permissions:Me("ranks") or not CanGuildRemove() then return end
        OH.Maintenance:Audit("Ausschluss angefordert",data)
        if C_GuildInfo.RemoveFromGuild and member.guid then
            C_GuildInfo.RemoveFromGuild(member.guid)
        else
            C_GuildInfo.Uninvite(whisperName(data))
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
}

function Ranks:Remove(name)
    if not OH.Permissions:Me("ranks") or not CanGuildRemove() then
        Util.Print("Dazu fehlt dir die Berechtigung.")
        return
    end
    StaticPopup_Show("ORDENSHALLE_REMOVE", Util.ShortName(name), nil, name)
end

function Ranks:Apply(suggestion)
    if suggestion.kind == "kick" then
        self:Remove(suggestion.name)
    else
        self:SetRank(suggestion.name, suggestion.to)
    end
end

function Ranks:OnInit()
    OH:Listen("ROSTER_UPDATED", function() OH:Fire("RANKS_UPDATED") end)
    OH:Listen("CONFIG_UPDATED", function() OH:Fire("RANKS_UPDATED") end)
end
