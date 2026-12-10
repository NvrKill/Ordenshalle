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
