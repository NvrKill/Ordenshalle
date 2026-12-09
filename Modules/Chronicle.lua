-- Ordenshalle: the guild chronicle. Turns roster changes and other moments
-- into shared, de-duplicated history entries.
local _, OH = ...
local Chronicle = OH:NewModule("Chronicle")
local Util = OH.Util

local MILESTONES = { 10, 20, 30, 40, 50, 60 }
local MAX_LEVEL = 60
local RECENT = 14 * 86400

Chronicle.TYPES = {
    join   = { icon = "Interface\\Icons\\INV_Misc_Note_02", text = "%s ist der Gilde beigetreten." },
    leave  = { icon = "Interface\\Icons\\Ability_Rogue_Sprint", text = "%s hat die Gilde verlassen." },
    rank   = { icon = "Interface\\Icons\\INV_Misc_Token_ArgentDawn", text = "%s ist jetzt %s." },
    level  = { icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight", text = "%s hat Level %s erreicht." },
    first  = { icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", text = "%s ist der erste 60er der Gilde!" },
    boss   = { icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", text = "Die Gilde hat %s besiegt (%s Mitglieder dabei)." },
    found  = { icon = "Interface\\Icons\\INV_Misc_Book_09", text = "Die Ordenshalle öffnet ihre Tore: %s schreibt den ersten Eintrag." },
    note   = { icon = "Interface\\Icons\\INV_Misc_Note_01", text = "%s" },
}

local function day()
    return date("!%Y%m%d", Util.Now())
end

local function recentEventFor(kind, name, extra)
    local events = OH.guild.events
    local cutoff = Util.Now() - RECENT
    for i = #events, 1, -1 do
        local event = events[i]
        if event.t < cutoff then break end
        if event.ty == kind and event.n == name and (extra == nil or event.a == extra) then return true end
    end
    return false
end

function Chronicle:Add(kind, name, arg, announce, key)
    local event = { k = key or (kind .. ":" .. tostring(name) .. ":" .. day()), t = Util.Now(), ty = kind, n = name, a = arg }
    return OH.Sync:AddEvent(event, announce ~= false)
end

function Chronicle:Text(event)
    local info = self.TYPES[event.ty]
    if not info then return tostring(event.ty) end
    local name = event.n and OH.UI and OH.UI.NameText and OH.UI:NameText(event.n, true) or Util.ShortName(event.n or "?")
    if event.ty == "rank" then return info.text:format(name, tostring(event.a or "?")) end
    if event.ty == "level" then return info.text:format(name, tostring(event.a or "?")) end
    if event.ty == "boss" then return info.text:format(tostring(event.n or "?"), tostring(event.a or "?")) end
    if event.ty == "note" then return info.text:format(tostring(event.a or "")) end
    return info.text:format(name)
end

function Chronicle:Icon(event)
    local info = self.TYPES[event.ty]
    return info and info.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- Roster changes -> events
---------------------------------------------------------------------------
local function onRosterDiff(diff)
    if not OH.guild then return end
    for _, name in ipairs(diff.joined) do
        if not recentEventFor("join", name) then Chronicle:Add("join", name) end
        local facts = OH.guild.members[name]
        if facts and not facts.joined then facts.joined = Util.Now() end
    end
    for _, name in ipairs(diff.left) do
        if not recentEventFor("leave", name) then Chronicle:Add("leave", name) end
    end
    for _, change in ipairs(diff.ranks) do
        local rankName = OH.Guild:RankName(change.to)
        if not recentEventFor("rank", change.name, rankName) then
            Chronicle:Add("rank", change.name, rankName, true, "rank:" .. change.name .. ":" .. change.to .. ":" .. day())
        end
    end
    for _, change in ipairs(diff.levels) do
        for _, milestone in ipairs(MILESTONES) do
            if change.from < milestone and change.to >= milestone then
                Chronicle:Add("level", change.name, milestone, true, "lvl:" .. change.name .. ":" .. milestone)
            end
        end
        if change.to >= MAX_LEVEL and not OH.Sync:HasEvent("first60") then
            Chronicle:Add("first", change.name, nil, true, "first60")
        end
    end
end

---------------------------------------------------------------------------
-- Boss kills with guild members in the group
---------------------------------------------------------------------------
local function guildMembersInGroup()
    local count = 0
    local prefix = IsInRaid() and "raid" or "party"
    local size = IsInRaid() and GetNumGroupMembers() or GetNumSubgroupMembers()
    if UnitIsInMyGuild and UnitIsInMyGuild("player") ~= false then count = 1 end
    for i = 1, size do
        local unit = prefix .. i
        if UnitExists(unit) and not UnitIsUnit(unit, "player") and UnitIsInMyGuild and UnitIsInMyGuild(unit) then
            count = count + 1
        end
    end
    return count
end

OH:RegisterEvent("ENCOUNTER_END", function(_, encounterID, encounterName, _, groupSize, success)
    if not OH.guild or success ~= 1 and success ~= true then return end
    if not Util.Accessible(encounterID, encounterName) then return end
    local members = guildMembersInGroup()
    local needed = math.max(3, math.floor((tonumber(groupSize) or 5) * 0.6))
    if members < needed then return end
    Chronicle:Add("boss", encounterName, members, true, "boss:" .. tostring(encounterID) .. ":" .. day())
end)

function Chronicle:OnInit()
    OH:Listen("ROSTER_DIFF", onRosterDiff)
end

function Chronicle:OnGuildReady()
    OH.After(20, function()
        if OH.guild and #OH.guild.events == 0 and not OH.Sync.partner then
            Chronicle:Add("found", OH.playerName, nil, true, "found")
        end
    end)
end
