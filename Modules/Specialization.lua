-- Ordenshalle 0.2: read-only Forever talent groups. Never changes talents.
local _, OH = ...
local T = OH.T or function(key) return key end
local S = OH:NewModule("Specialization")
local Util = OH.Util
S.CLASSES = {
    {"WARRIOR", "Krieger", {"Waffen", "Furor", "Schutz"}, {"M","M","T"}},
    {"PALADIN", "Paladin", {"Heilig", "Schutz", "Vergeltung"}, {"H","T","M"}},
    {"HUNTER", "Jäger", {"Tierherrschaft", "Treffsicherheit", "Überleben"}, {"R","R","R"}},
    {"ROGUE", "Schurke", {"Meucheln", "Kampf", "Täuschung"}, {"M","M","M"}},
    {"PRIEST", "Priester", {"Disziplin", "Heilig", "Schatten"}, {"H","H","R"}},
    {"SHAMAN", "Schamane", {"Elementar", "Verstärkung", "Wiederherstellung"}, {"R","M","H"}},
    {"MAGE", "Magier", {"Arkan", "Feuer", "Frost"}, {"R","R","R"}},
    {"WARLOCK", "Hexenmeister", {"Gebrechen", "Dämonologie", "Zerstörung"}, {"R","R","R"}},
    {"DRUID", "Druide", {"Gleichgewicht", "Wilder Kampf", "Wiederherstellung"}, {"R","?","H"}},
}
S.ROLE_LABELS = {T="Tank", H="Heiler", M="Nahkampf-DD", R="Fernkampf-DD", D="DD (offen)", ["?"]="Unbekannt"}
S.ROLE_ORDER = {"T","H","M","R","D","?"}
local byClass = {}
for _, c in ipairs(S.CLASSES) do byClass[c[1]] = c end
function S:ClassLabel(key) return T(byClass[key] and byClass[key][2] or "Unbekannt") end
function S:ClassChoices()
    local list = {{label=T("Alle Klassen"),value="*"}}
    for _, c in ipairs(self.CLASSES) do list[#list+1] = {label=self:ClassLabel(c[1]),value=c[1]} end
    list[#list+1] = {label=T("Unbekannt"),value="?"}
    return list
end
function S:SpecLabel(class, index)
    return T((byClass[class] and byClass[class][3][index]) or (index == 0 and "Hybrid" or "Unbekannt"))
end
local function validPoints(p)
    if type(p) ~= "table" then return false end
    for i=1,3 do if type(p[i]) ~= "number" or p[i] < 0 or p[i] > 100 or p[i] % 1 ~= 0 then return false end end
    return true
end
function S:TreeIndex(p)
    if not validPoints(p) then return nil end
    local best, max, tied = nil, 0, false
    for i=1,3 do
        if p[i] > max then best,max,tied=i,p[i],false
        elseif p[i] == max and max > 0 then tied=true end
    end
    if tied then return 0 end
    return best
end
local function readConfig(config)
    if not config or config == 0 then return nil end
    -- Keep the committed data when a player has un-applied edits.
    if C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(config) then return nil end
    local info = C_Traits.GetConfigInfo(config)
    for _, tree in ipairs(info and info.treeIDs or {}) do
        local groups = C_Traits.GetGroupDisplayInfoByTreeID(tree)
        if groups and #groups == 3 then
            local ordered, ids = {}, {}
            for i,g in ipairs(groups) do ordered[i]=g end
            table.sort(ordered,function(a,b) return a.orderIndex < b.orderIndex end)
            for i,g in ipairs(ordered) do ids[i]=g.groupID end
            local currencies = C_Traits.GetGroupCurrencyInfo(config, ids)
            if currencies then
                local p = {}
                for i,id in ipairs(ids) do
                    for _,g in ipairs(currencies) do
                        if g.traitNodeGroupID == id then
                            local currency = g.currencyInfos and g.currencyInfos[1]
                            if currency then p[i]=currency.spent end
                        end
                    end
                end
                if validPoints(p) then return p end
            end
        end
    end
end
local function readTalents()
    if not C_Traits or not C_SpecializationInfo then return nil end
    local api=C_SpecializationInfo
    if not api.GetActiveSpecGroup or not api.GetCombatConfigIDForSpecGroup then return nil end
    local active=api.GetActiveSpecGroup()
    if active ~= 1 and active ~= 2 then return nil end
    local a=readConfig(api.GetCombatConfigIDForSpecGroup(active))
    if not a then return nil end
    local b
    if GetNumSpecGroups and GetNumSpecGroups() > 1 then
        local ok, other=pcall(function() return readConfig(api.GetCombatConfigIDForSpecGroup(3-active)) end)
        if ok then b=other end
    end
    return {p=a, q=b, g=active}
end
function S:Publish()
    if not OH.guild then return end
    local ok, talents=pcall(readTalents)
    if ok and talents then OH.Sync:SetOwn("tal",talents) end
    if GetAverageItemLevel then
        local good, _, equipped=pcall(GetAverageItemLevel)
        if good and Util.Accessible(equipped) and type(equipped)=="number" and equipped>0 then
            OH.Sync:SetOwn("ilvl",math.floor(equipped*10+0.5)/10)
        end
    end
end
function S:Of(name)
    local m=OH.Roster:Get(name)
    local class=m and m.classFile
    local record=OH.guild and OH.guild.records[name] or {}
    local tal=type(record.tal)=="table" and record.tal or {}
    local profile=OH.Profile:Get(name)
    local p=validPoints(tal.p) and tal.p or nil
    local index=self:TreeIndex(p)
    local manual=profile.sp
    local isManual=type(manual)=="number" and manual>=1 and manual<=3 and manual%1==0
    if isManual then index=manual end
    local role=byClass[class] and byClass[class][4][index] or "?"
    -- Explicit preferred role is also the override for ambiguous / hybrid builds.
    local override=profile.r
    if override=="T" or override=="H" or override=="M" or override=="R" then role=override
    elseif override=="D" then
        if role~="M" and role~="R" then role="D" end
    end
    return {class=class or "?", index=index, label=self:SpecLabel(class,index), role=role,
        points=p, secondary=validPoints(tal.q) and tal.q or nil, active=tal.g,
        manual=isManual, override=self.ROLE_LABELS[override] and override or nil,
        itemLevel=type(record.ilvl)=="number" and record.ilvl>0 and record.ilvl<1000 and record.ilvl or nil,
        ready=profile.rr==true, updated=record.v}
end
local function queue()
    if OH.guild then OH.Debounce("Spec.publish",2,function() S:Publish() end) end
end
function S:OnGuildReady()
    queue()
    local guild=OH.guild
    OH.After(15,function() if OH.guild==guild then S:Publish() end end)
end
for _,event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_TALENT_UPDATE","ACTIVE_TALENT_GROUP_CHANGED","PLAYER_SPECIALIZATION_CHANGED","TRAIT_CONFIG_UPDATED","TRAIT_CONFIG_LIST_UPDATED","TRAIT_TREE_CURRENCY_INFO_UPDATED","PLAYER_EQUIPMENT_CHANGED","PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED"}) do
    OH:RegisterEvent(event,queue)
end
S._readConfig=readConfig
