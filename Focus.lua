-- Shared input protection: defer presentation work, never the data/event bus.
local _, OH = ...
local UI = OH.UI
local inputs = setmetatable({}, {__mode="k"})
local states = setmetatable({}, {__mode="k"})
local pending = {}
local scheduled = false
local function visible(frame)
    if frame.IsVisible then return frame:IsVisible() end
    return not frame.IsShown or frame:IsShown()
end
local function within(frame, scope)
    if not scope then return true end
    while frame do
        if frame == scope then return true end
        frame = frame.GetParent and frame:GetParent() or nil
    end
    return false
end
function UI.HasEditingFocus(scope)
    for box in pairs(inputs) do
        if box.HasFocus and box:HasFocus() and visible(box) and within(box,scope) then return true end
    end
    return false
end
-- No repeated Hide/Show calls on an already-correct editor or its parent.
function UI.SetInputShown(frame, show)
    show = not not show
    if not frame.IsShown or (not not frame:IsShown()) ~= show then frame:SetShown(show) end
end
local function run(scope, callback, context, force)
    local stamp = context and context() or false
    local state = states[scope]
    if not force and not visible(scope) then pending[scope]=nil; return false end
    -- Guild/permission changes bypass editing protection immediately.
    if not force and (not state or state.stamp == stamp) and UI.HasEditingFocus(scope) then
        states[scope] = state or {stamp=stamp}
        pending[scope] = {callback=callback,context=context}
        return false
    end
    pending[scope] = nil
    states[scope] = {stamp=stamp}
    OH.SafeCall(callback)
    return true
end
function UI.RefreshInputScope(scope, callback, context, force)
    if not scope then return false end
    return run(scope,callback,context,force)
end
function UI.CancelInputRefresh(scope)
    if scope then pending[scope]=nil; states[scope]=nil end
end
local function flush()
    scheduled=false
    -- Snapshot before callbacks, which may themselves queue another refresh.
    local jobs={}
    for scope,job in pairs(pending) do jobs[#jobs+1]={scope,job} end
    for _,pair in ipairs(jobs) do
        local scope,job=pair[1],pair[2]
        if pending[scope]==job then run(scope,job.callback,job.context,false) end
    end
end
local function onFocusReleased()
    if scheduled or not next(pending) then return end
    scheduled=true
    -- Let the native focus transfer and click handlers finish first.
    OH.After(0,flush)
end
function UI.TrackInput(box)
    if not box or inputs[box] then return box end
    inputs[box]=true
    box:HookScript("OnEditFocusLost",onFocusReleased)
    box:HookScript("OnHide",onFocusReleased)
    return box
end
-- Include all effective rights that can affect the visible editor. No revision
-- counters: ordinary roster/sync messages must not invalidate an active draft.
function UI.InputContext(scope)
    local parts={tostring(OH.guildKey),tostring(OH.playerName),tostring(OH.guild~=nil)}
    local function add(v) parts[#parts+1]=tostring(v) end
    local roster=OH.Roster
    if roster then
        if roster.IsLoaded then add(roster:IsLoaded()) end
        local m=roster.Get and roster:Get(OH.playerName); add(m and m.rankOrder)
    end
    if OH.Guild and OH.Guild.AmIGuildMaster then add(OH.Guild:AmIGuildMaster()) end
    local P=OH.Permissions
    if P and P.Me then for _,right in ipairs(P.RIGHTS or {}) do add(P:Me(right[1])) end end
    for _,name in ipairs({"Management","Community","RaidEvents","Economy"}) do
        local m=OH[name]
        if m then
            if m.Ready then add(m:Ready()) end
            if m.CanManage then add(m:CanManage()) end
        end
    end
    if OH.Community and OH.Community.CanPublish then
        for _,kind in ipairs({"POLL","TASK","LIBRARY","BOARD","MILESTONE"}) do add(OH.Community:CanPublish(OH.playerName,kind)) end
    end
    if scope and scope.inputContext then add(scope.inputContext()) end
    return table.concat(parts,"|")
end
