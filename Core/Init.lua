-- Ordenshalle: core namespace, event bus, timers and saved variables.
local ADDON, OH = ...
_G.Ordenshalle = OH

OH.name = ADDON
OH.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "dev"
OH.media = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
OH.modules = {}
OH.moduleHealth = {}

local unpack, select, type, pairs, ipairs = unpack, select, type, pairs, ipairs

---------------------------------------------------------------------------
-- Error-safe calls: one broken module must not take the others down.
---------------------------------------------------------------------------
OH.runtimeStats = { errors = 0, eventRegistrationFailures = 0, debounceScheduled = 0, debounceCancelled = 0, debounceExecuted = 0 }
local function errorHandler(err)
    OH.runtimeStats.errors = OH.runtimeStats.errors + 1
    local handler = geterrorhandler and geterrorhandler()
    if handler then return handler(err) end
    print("|cffff5555Ordenshalle Fehler:|r " .. tostring(err))
end

function OH.SafeCall(fn, ...)
    local n = select("#", ...)
    if n == 0 then return xpcall(fn, errorHandler) end
    local args = { ... }
    return xpcall(function() return fn(unpack(args, 1, n)) end, errorHandler)
end

---------------------------------------------------------------------------
-- Game events
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local eventHandlers = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = eventHandlers[event]
    if not list then return end
    for i = 1, #list do OH.SafeCall(list[i], event, ...) end
end)

function OH:RegisterEvent(event, fn)
    local list = eventHandlers[event]
    if not list then
        list = {}
        local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then OH.runtimeStats.eventRegistrationFailures=OH.runtimeStats.eventRegistrationFailures+1; return false end
        eventHandlers[event] = list
    end
    list[#list + 1] = fn
    return true
end

---------------------------------------------------------------------------
-- Internal messages between modules
---------------------------------------------------------------------------
local listeners = {}

function OH:Listen(message, fn)
    listeners[message] = listeners[message] or {}
    local list = listeners[message]
    list[#list + 1] = fn
end

function OH:Fire(message, ...)
    local list = listeners[message]
    if not list then return end
    for i = 1, #list do OH.SafeCall(list[i], ...) end
end

---------------------------------------------------------------------------
-- Timers
---------------------------------------------------------------------------
function OH.After(seconds, fn)
    C_Timer.After(seconds, function() OH.SafeCall(fn) end)
end

function OH.Every(seconds, fn)
    return C_Timer.NewTicker(seconds, function() OH.SafeCall(fn) end)
end

local debounced = {}
-- Runs fn once, `seconds` after the last call with the same key.
function OH.Debounce(key, seconds, fn)
    local previous = debounced[key]
    if previous then
        if previous.timer then previous.timer:Cancel() end
        OH.runtimeStats.debounceCancelled = OH.runtimeStats.debounceCancelled + 1
    end
    local entry = {}
    debounced[key] = entry
    OH.runtimeStats.debounceScheduled = OH.runtimeStats.debounceScheduled + 1
    local function run()
        if debounced[key] ~= entry then return end
        debounced[key] = nil
        OH.runtimeStats.debounceExecuted = OH.runtimeStats.debounceExecuted + 1
        OH.SafeCall(fn)
    end
    if C_Timer.NewTimer then entry.timer = C_Timer.NewTimer(seconds, run)
    else C_Timer.After(seconds, run) end
end

---------------------------------------------------------------------------
-- Modules: files register a table; Init/Enable run once the DB / guild exist.
---------------------------------------------------------------------------
function OH:NewModule(name)
    local module = { name = name }
    self.modules[#self.modules + 1] = module
    self[name] = module
    return module
end

local function forEachModule(method, ...)
    for _, module in ipairs(OH.modules) do
        if type(module[method]) == "function" then
            local ok = OH.SafeCall(module[method], module, ...)
            local health = OH.moduleHealth[module.name] or {}
            health[method] = ok==true
            OH.moduleHealth[module.name] = health
        end
    end
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local DEFAULT_SETTINGS = {
    language = "auto",
    minimap = { show = true, angle = 200 },
    chat = {
        classColors = true, raceIcons = true, rankBadges = true, mainNames = true,
        levels = false, mentions = true, mentionSound = true, missed = true, log = false, shareHistory = false,
    },
    herald = { login = true, logout = false, ding = true, sound = true, groups = true },
    map = { share = false, world = true, minimap = true },
    tooltip = { unit = true, item = true },
    privacy = { profile = true, contact = false },
}

local function applyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            applyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function newGuildStore()
    return {
        records = {},   -- [owner] = bundle published by that character
        recipes = {},   -- [owner] = { v, p = { [skillLineID] = { recipeID, ... } } }
        members = {},   -- [name] = locally observed facts (joined, lastSeen, ...)
        events = {},    -- chronicle, oldest first
        eventKeys = {}, -- [key] = true, for de-duplication
        chat = {},      -- recent guild chat lines for "what did I miss"
        snapshot = {},  -- last roster state, for diffing between sessions
        onotes = {},    -- officer-only long notes
        bank = nil,     -- last guild bank snapshot
        config = nil,   -- guild master settings
        audit = {},
        departed = {},
        linkEntries = {}, -- versioned per-character officer decisions
        links = nil,    -- officer-maintained alt -> main links
    }
end

function OH:InitDB()
    -- WoW loads SavedVariables by add-on folder name. If the previous
    -- Gildenhalle.lua was copied to Ordenshalle.lua, migrate its globals once.
    if type(OrdenshalleDB) ~= "table" then
        OrdenshalleDB = type(GildenhalleDB) == "table" and GildenhalleDB or {}
    end
    GildenhalleDB = nil
    local db = OrdenshalleDB
    db.schema = db.schema or 1
    db.guilds = db.guilds or {}
    db.chars = db.chars or {}
    db.mains = db.mains or {}
    db.settings = db.settings or {}
    applyDefaults(db.settings, DEFAULT_SETTINGS)
    db.trace = nil -- obsolete persisted diagnostic trace; new trace is session-local
    self.db = db
    self.settings = db.settings
    if OH.InitLanguage then OH.InitLanguage() end
    if OH.T then BINDING_NAME_GILDENHALLE_TOGGLE = OH.T("Ordenshalle öffnen/schließen") end
    OH.Maintenance:Migrate(db)

    if type(OrdenshalleCharDB) ~= "table" then
        OrdenshalleCharDB = type(GildenhalleCharDB) == "table" and GildenhalleCharDB or {}
    end
    GildenhalleCharDB = nil
    self.charDB = OrdenshalleCharDB
end

function OH:GuildStore(guildKey)
    local store = self.db.guilds[guildKey]
    if not store then
        store = newGuildStore()
        self.db.guilds[guildKey] = store
    end
    for key, value in pairs(newGuildStore()) do
        if store[key] == nil then store[key] = value end
    end
    return store
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
OH:RegisterEvent("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    OH:InitDB()
    forEachModule("OnInit")
end)

-- Version 0.1.0 stored our own data under "First-Surname" because it took
-- Forever's surname for a realm. Moves it to the real name once.
local function migrateOwnName(old, new)
    if not old or old == new then return end
    local db = OH.db
    if db.chars[old] then
        db.chars[new] = db.chars[new] or db.chars[old]
        db.chars[old] = nil
    end
    for guildKey, main in pairs(db.mains) do
        if main == old then db.mains[guildKey] = new end
    end
    for _, store in pairs(db.guilds) do
        for _, field in ipairs({ "records", "recipes" }) do
            local list = store[field]
            if type(list) == "table" and list[old] then
                list[new] = list[new] or list[old]
                list[old] = nil
            end
        end
        for _, event in ipairs(type(store.events) == "table" and store.events or {}) do
            if event.n == old then event.n = new end
            if event.by == old then event.by = new end
        end
        local record = store.records and store.records[new]
        if record then
            if record.main == old then record.main = new end
            for i, alt in ipairs(type(record.alts) == "table" and record.alts or {}) do
                if alt == old then record.alts[i] = new end
            end
        end
    end
end

OH:RegisterEvent("PLAYER_LOGIN", function()
    OH.playerName = OH.Util.UnitFullName("player")
    migrateOwnName(OH.Util.FullName(UnitName("player")), OH.playerName)
    OH.serverOffset = GetServerTime() - time()
    forEachModule("OnLogin")
    OH.Guild:Detect()
end)

-- Fired by Guild once we know which guild we are in.
OH:Listen("GUILD_READY", function(guildKey)
    OH.guild = OH:GuildStore(guildKey)
    OH.guildKey = guildKey
    forEachModule("OnGuildReady", guildKey)
end)

OH:Listen("GUILD_LEFT", function()
    if OH.guild then OH.guild.onotes = {} OH.guild.bank = nil end
    local oldGuildKey = OH.guildKey
    OH.guild, OH.guildKey = nil, nil
    forEachModule("OnGuildLeft", oldGuildKey)
end)

-- Key binding labels (Bindings.xml)
BINDING_HEADER_GILDENHALLE = "Ordenshalle"
BINDING_NAME_GILDENHALLE_TOGGLE = "Ordenshalle öffnen/schließen"
