-- Ordenshalle: which guild are we in, and who is guild master / officer.
local _, OH = ...
local Guild = OH:NewModule("Guild")
local Util = OH.Util

local DEFAULT_OFFICER_RANKS = 2   -- rank orders 1 (guild master) .. 2 count as officers

function Guild:Detect()
    if not IsInGuild() then
        if OH.guildKey then OH:Fire("GUILD_LEFT") end
        return
    end
    local name, _, _, realm = GetGuildInfo("player")
    if not name then
        -- Guild info arrives a little after login.
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        OH.After(2, function() Guild:Detect() end)
        return
    end
    local key = name .. "-" .. ((realm and realm ~= "") and realm or Util.MyRealm())
    if key ~= OH.guildKey then
        if OH.guildKey then OH:Fire("GUILD_LEFT") end
        self.name = name
        OH:Fire("GUILD_READY", key)
    end
end

OH:RegisterEvent("PLAYER_GUILD_UPDATE", function(_, unit)
    if unit == nil or unit == "player" then OH.After(1, function() Guild:Detect() end) end
end)

function Guild:Config()
    return OH.guild and OH.guild.config or {}
end

function Guild:OfficerRankLimit()
    return tonumber(self:Config().officerRanks) or DEFAULT_OFFICER_RANKS
end

-- Rank order is 1-based: 1 = guild master.
function Guild:RankOrder(name)
    local member = OH.Roster and OH.Roster:Get(name)
    return member and member.rankOrder or nil
end

function Guild:IsGuildMaster(name)
    if not OH.Roster or not OH.Roster:IsLoaded() then return false end
    return self:RankOrder(name) == 1
end

function Guild:IsOfficer(name)
    if not OH.Roster or not OH.Roster:IsLoaded() then return false end
    local order = self:RankOrder(name)
    return order ~= nil and order <= self:OfficerRankLimit()
end

function Guild:AmIOfficer()
    if C_GuildInfo and C_GuildInfo.IsGuildOfficer and C_GuildInfo.IsGuildOfficer() then return true end
    return self:IsOfficer(OH.playerName)
end

function Guild:AmIGuildMaster()
    if IsGuildLeader and IsGuildLeader() then return true end
    return OH.Roster and OH.Roster:IsLoaded() and self:RankOrder(OH.playerName) == 1 or false
end

-- Before the roster has loaded we cannot tell, so we do not reject anybody.
function Guild:IsMember(name)
    if not OH.Roster or not OH.Roster:IsLoaded() then return true end
    return OH.Roster:Get(name) ~= nil
end

function Guild:NumRanks()
    return GuildControlGetNumRanks and GuildControlGetNumRanks() or 10
end

-- Rank names by 1-based order.
function Guild:RankName(order)
    if GuildControlGetRankName then
        local name = GuildControlGetRankName(order)
        if name and name ~= "" then return name end
    end
    return "Rang " .. tostring(order)
end
