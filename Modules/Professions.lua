-- Ordenshalle: professions, recipes and crafting cooldowns.
--
-- Primary professions of every member come with the roster. The addon adds
-- secondary skills, the full recipe list (scanned when you open a profession)
-- and cooldowns, so the guild can answer "who can craft this?" for items.
local _, OH = ...
local Professions = OH:NewModule("Professions")
local Util = OH.Util

local itemIndex, indexDirty = {}, true   -- [itemID] = { { name, skillLine, recipeID }, ... }

---------------------------------------------------------------------------
-- Own professions
---------------------------------------------------------------------------
-- Forever's own profession book reads the skill from the profession info and
-- only falls back to GetProfessionInfo, which reports 1/1 there.
local function skillOf(skillLine, rank, maxRank)
    local info = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
        and C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLine)
    if type(info) == "table" and ((info.skillLevel or 0) > 0 or (info.maxSkillLevel or 0) > 0) then
        return info.skillLevel, info.maxSkillLevel
    end
    return rank, maxRank
end
Professions.SkillOf = skillOf

local function scanOwnSkills()
    if not GetProfessions then return end
    local list = {}
    local indices = { GetProfessions() }
    for i = 1, 7 do
        local index = indices[i]
        if index then
            local name, texture, rank, maxRank, _, _, skillLine = GetProfessionInfo(index)
            if name and skillLine then
                rank, maxRank = skillOf(skillLine, rank, maxRank)
                list[#list + 1] = { id = skillLine, n = name, r = rank, m = maxRank, i = texture }
            end
        end
    end
    OH.Sync:SetOwn("pf", list)
end

local function professionName(skillLine)
    local own = OH.guild and OH.guild.records[OH.playerName]
    for _, prof in ipairs(own and own.pf or {}) do
        if prof.id == skillLine then return prof.n end
    end
end

-- Reads the open profession window. Only our own, live profession counts.
local function scanRecipes()
    if not OH.guild or not C_TradeSkillUI or not C_TradeSkillUI.IsTradeSkillReady or not C_TradeSkillUI.IsTradeSkillReady() then return end
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuildMember and C_TradeSkillUI.IsTradeSkillGuildMember() then return end
    if C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end
    local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local skillLine = base and base.professionID
    if not skillLine or skillLine == 0 then return end

    local ids = (C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetAllRecipeIDs())
        or (C_TradeSkillUI.GetFilteredRecipeIDs and C_TradeSkillUI.GetFilteredRecipeIDs()) or {}
    local recipes, cooldowns = {}, {}
    local known = 0
    for _, recipeID in ipairs(ids) do
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if info and info.learned then
            local output = C_TradeSkillUI.GetRecipeOutputItemData and C_TradeSkillUI.GetRecipeOutputItemData(recipeID)
            recipes[recipeID] = output and output.itemID or 0
            known = known + 1
            if C_TradeSkillUI.GetRecipeCooldown then
                local remaining = C_TradeSkillUI.GetRecipeCooldown(recipeID)
                if remaining and remaining > 0 then
                    cooldowns[recipeID] = { r = Util.Now() + math.floor(remaining), n = info.name }
                end
            end
        end
    end
    if known == 0 then return end

    local current = OH.guild.recipes[OH.playerName]
    local professions = {}
    for id, list in pairs(current and current.p or {}) do professions[id] = list end
    professions[skillLine] = recipes
    OH.Sync:SetOwnRecipes(professions)

    -- Cooldowns: keep those of other professions, replace this one's.
    local own = OH.guild.records[OH.playerName]
    local merged = {}
    for recipeID, cd in pairs(own and own.cd or {}) do
        if cd.s ~= skillLine and (cd.r or 0) > Util.Now() then merged[recipeID] = cd end
    end
    for recipeID, cd in pairs(cooldowns) do cd.s = skillLine merged[recipeID] = cd end
    OH.Sync:SetOwn("cd", next(merged) and merged or nil)
    scanOwnSkills()
end

---------------------------------------------------------------------------
-- Guild-wide queries
---------------------------------------------------------------------------
-- Professions of a member: addon data when available, otherwise the roster.
function Professions:Of(name)
    local record = OH.guild and OH.guild.records[name]
    if record and type(record.pf) == "table" and #record.pf > 0 then
        local list = {}
        for _, prof in ipairs(record.pf) do
            list[#list + 1] = { id = prof.id, name = prof.n, rank = prof.r, max = prof.m, icon = prof.i }
        end
        return list, "addon"
    end
    -- Forever's guild list reports every profession at skill 1, so a roster
    -- rank of 1 or less means "unknown".
    local member = OH.Roster:Get(name)
    local list = {}
    for _, prof in ipairs(member and member.profs or {}) do
        local rank = (tonumber(prof.rank) or 0) > 1 and prof.rank or nil
        list[#list + 1] = { id = prof.id, name = prof.name, rank = rank }
    end
    return list, "roster"
end

-- All professions in the guild: { [name] = { members = { {name, rank} } } }
function Professions:Overview()
    local overview = {}
    for _, member in ipairs(OH.Roster:All()) do
        for _, prof in ipairs((self:Of(member.name))) do
            if prof.name then
                local entry = overview[prof.name] or { name = prof.name, id = prof.id, icon = prof.icon, members = {} }
                entry.icon = entry.icon or prof.icon
                entry.members[#entry.members + 1] = { name = member.name, rank = prof.rank or 0, max = prof.max }
                overview[prof.name] = entry
            end
        end
    end
    local list = {}
    for _, entry in pairs(overview) do
        table.sort(entry.members, function(a, b) return a.rank > b.rank end)
        list[#list + 1] = entry
    end
    table.sort(list, function(a, b) return #a.members > #b.members end)
    return list
end

local function rebuildIndex()
    itemIndex = {}
    for owner, record in pairs(OH.guild and OH.guild.recipes or {}) do
        if OH.Roster:Get(owner) or not OH.Roster:IsLoaded() then
            for skillLine, recipes in pairs(record.p or {}) do
                for recipeID, itemID in pairs(recipes) do
                    if itemID and itemID ~= 0 then
                        local list = itemIndex[itemID] or {}
                        list[#list + 1] = { name = owner, skillLine = skillLine, recipeID = recipeID }
                        itemIndex[itemID] = list
                    end
                end
            end
        end
    end
    indexDirty = false
end

-- Members (with the addon) who can craft an item.
function Professions:CraftersOf(itemID)
    if indexDirty then rebuildIndex() end
    return itemIndex[itemID] or {}
end

-- Searches recipe names known in the guild. Returns { {recipeID, itemID, name, skillLine, crafters = {...}} }
function Professions:Search(text)
    text = Util.Lower(Util.Trim(text))
    if #text < 2 then return {} end
    local results, seen = {}, {}
    for owner, record in pairs(OH.guild and OH.guild.recipes or {}) do
        for skillLine, recipes in pairs(record.p or {}) do
            for recipeID, itemID in pairs(recipes) do
                local entry = seen[recipeID]
                if not entry then
                    local name = itemID ~= 0 and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
                    if not name and C_Spell and C_Spell.GetSpellName then name = C_Spell.GetSpellName(recipeID) end
                    if name and Util.Contains(name, text) then
                        entry = { recipeID = recipeID, itemID = itemID, name = name, skillLine = skillLine, crafters = {} }
                        results[#results + 1] = entry
                    else
                        entry = false
                    end
                    seen[recipeID] = entry
                end
                if entry then entry.crafters[#entry.crafters + 1] = owner end
            end
        end
    end
    table.sort(results, function(a, b) return a.name < b.name end)
    return results
end

-- Blizzard's own guild recipe lookup also covers members without the addon.
local pendingQuery
function Professions:QueryNative(skillLine, recipeID, callback)
    if not (C_GuildInfo and C_GuildInfo.QueryGuildMembersForRecipe) then return false end
    local queried = C_GuildInfo.QueryGuildMembersForRecipe(skillLine, recipeID)
    if not queried then return false end
    pendingQuery = { recipeID = queried, callback = callback }
    return true
end

OH:RegisterEvent("GUILD_RECIPE_KNOWN_BY_MEMBERS", function()
    if not pendingQuery or not GetGuildRecipeInfoPostQuery then return end
    local _, recipeID, count = GetGuildRecipeInfoPostQuery()
    local query = pendingQuery
    if recipeID ~= query.recipeID then return end
    pendingQuery = nil
    local list = {}
    for i = 1, count or 0 do
        local _, fullName, classFileName, online = GetGuildRecipeMember(i)
        if fullName then list[#list + 1] = { name = Util.FullName(fullName), class = classFileName, online = online } end
    end
    query.callback(list)
end)

-- Cooldowns of everyone: { {name, recipeID, readyAt, label} }
function Professions:Cooldowns()
    local list = {}
    for owner, record in pairs(OH.guild and OH.guild.records or {}) do
        for recipeID, cd in pairs(type(record.cd) == "table" and record.cd or {}) do
            list[#list + 1] = { name = owner, recipeID = tonumber(recipeID), readyAt = cd.r, label = cd.n }
        end
    end
    table.sort(list, function(a, b) return (a.readyAt or 0) < (b.readyAt or 0) end)
    return list
end

Professions.ProfessionName = professionName

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
function Professions:OnInit()
    OH:Listen("RECIPES_UPDATED", function() indexDirty = true end)
    OH:Listen("ROSTER_UPDATED", function() indexDirty = true end)
end

function Professions:OnGuildReady()
    OH.After(4, scanOwnSkills)
    indexDirty = true
end

OH:RegisterEvent("SKILL_LINES_CHANGED", function() if OH.guild then OH.Debounce("Professions.skills", 3, scanOwnSkills) end end)
OH:RegisterEvent("TRADE_SKILL_SHOW", function() OH.Debounce("Professions.scan", 1.5, scanRecipes) end)
OH:RegisterEvent("TRADE_SKILL_LIST_UPDATE", function() OH.Debounce("Professions.scan", 2, scanRecipes) end)
OH:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", function() OH.Debounce("Professions.scan", 2, scanRecipes) end)
