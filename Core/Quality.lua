-- Session-local, aggregate diagnostics. No user text or profiling CVar changes.
local _, OH = ...
local Q = OH:NewModule('Quality')
function Q:Report()
    local messages,chunks,buffers=OH.Comm:Diagnostics()
    local s=OH.runtimeStats or {}
    local memory
    local update=UpdateAddOnMemoryUsage or (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage)
    local get=GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    if update and get then
        local ok,value=pcall(function() update(); return get(OH.name) end)
        if ok and OH.Util.Accessible(value) and type(value)=='number' and value>=0 and value<math.huge then memory=value end
    end
    local panels,totalPanels
    if OH.UI and OH.UI.PanelCounts then panels,totalPanels=OH.UI:PanelCounts() end
    return {panels=panels,totalPanels=totalPanels,messages=messages,chunks=chunks,buffers=buffers,memoryKB=memory,
        errors=s.errors or 0,scheduled=s.debounceScheduled or 0,cancelled=s.debounceCancelled or 0,executed=s.debounceExecuted or 0,
        sent=OH.Comm.stats.sent,received=OH.Comm.stats.received,dropped=OH.Comm.stats.dropped,throttled=OH.Comm.stats.throttled}
end
function Q:Print()
    local r=self:Report(); local T=OH.T or function(k) return k end
    OH.Util.Print(T('QA_TITLE')..' – '..OH.version)
    OH.Util.Print(string.format(T('QA_QUEUE'),r.messages,r.chunks,r.buffers))
    OH.Util.Print(string.format(T('QA_TRANSPORT'),r.sent,r.received,r.throttled,r.dropped))
    OH.Util.Print(string.format(T('QA_TIMERS'),r.scheduled,r.cancelled,r.executed,r.errors))
    OH.Util.Print(r.memoryKB and string.format(T('QA_MEMORY'),r.memoryKB) or T('QA_MEMORY_UNKNOWN'))
    if r.panels then OH.Util.Print(string.format(T('QA_PANELS'),r.panels,r.totalPanels)) end
end

-- Aggregate, copyable report; no names, guild keys, text, or outgoing requests.
function Q:DiagnosticsReport()
 local lines={"Ordenshalle "..tostring(OH.version), "protocol="..tostring(OH.Sync and OH.Sync.protocol or "unavailable"), "database="..(OH.db and "ready" or "pending")}
 local function field(k,v) lines[#lines+1]=k.."="..tostring(v==nil and "unavailable" or v) end
 field("language",OH.GetLanguage and OH.GetLanguage())
 field("eventRegistrationFailures",OH.runtimeStats and OH.runtimeStats.eventRegistrationFailures or 0)
 if OH.LocaleStats then local registered,loaded,entries=OH.LocaleStats(); field("locales_registered",registered); field("locales_cached",loaded); field("locale_entries_cached",entries) end
 local expected={"Roster","Sync","Bank","BankLog","DungeonBrowser","RaidEvents","Economy","Management","Quality"}
 for _,name in ipairs(expected) do
  local health=OH.moduleHealth and OH.moduleHealth[name]
  local state=not OH[name] and "missing" or health and health.OnInit==false and "init_failed" or health and health.OnLogin==false and "login_failed" or health and health.OnGuildReady==false and "guild_init_failed" or "loaded"
  field("module."..name,state)
 end
 field("ui.focus",OH.UI and type(OH.UI.RefreshInputScope)=="function" and "loaded" or "missing")
 local tabs={}; for _,tab in ipairs(OH.UI and OH.UI.tabs or {}) do tabs[tab.name]=tab end
 for _,name in ipairs({"banklog","raidevents","dungeons","quality"}) do local t=tabs[name]; field("tab."..name,not t and "missing" or t.failed and "build_failed" or t.panel and not t.building and "ready" or "registered") end
 if OH.Comm and OH.Comm.Diagnostics then
  local ok,r=pcall(self.Report,self); if not ok then r={} end
  for _,key in ipairs({"memoryKB","panels","totalPanels","messages","chunks","buffers","errors","sent","received","dropped","throttled"}) do field(key,r[key]) end
  for _,key in ipairs({"offlineRejected","offlineCancelled","nativeOffline"}) do field(key,(OH.Comm.stats or {})[key] or 0) end
 else field("communication","missing") end
 if OH.BankLog and OH.BankLog.Diagnostics then local ok,r=pcall(OH.BankLog.Diagnostics,OH.BankLog); if not ok then r={} end; for _,key in ipairs({"itemAPI","moneyAPI","queryAPI","bankOpen","requests","itemCaptures","moneyCaptures","merges","logEvents","orphanEvents"}) do field("bank."..key,r[key]) end end
 return table.concat(lines,"\n")
end
function Q:PrintDiagnostics()
 for line in self:DiagnosticsReport():gmatch("[^\n]+") do OH.Util.Print(line) end
end
