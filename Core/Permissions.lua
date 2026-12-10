-- AddOn RBAC. Server rights remain authoritative for native actions.
local _, OH = ...
local P = OH:NewModule("Permissions")
P.RIGHTS = {{"links","Main-/Twink-Zuordnung"},{"ranks","Rangverwaltung / Ausschluss"},
    {"notesRead","Lange Offiziersnotizen lesen"},{"notesWrite","Lange Offiziersnotizen schreiben"},
    {"audit","Administratives Protokoll lesen"}}
function P:Can(name, right)
    if not OH.guild or not OH.Roster:IsLoaded() then return false end
    local member = OH.Roster:Get(name)
    local order = member and member.rankOrder
    if not order then return false end
    if order == 1 then return true end
    local config = OH.guild.config or {}
    local row = type(config.permissions)=="table" and config.permissions[tostring(order)]
    if type(row)=="table" and row[right]~=nil then return row[right]==true end
    return OH.Guild:IsOfficer(name)
end
function P:ServerOfficer()
    -- Fail closed if there is no usable native officer indicator.
    if OH.Guild:AmIGuildMaster() then return true end
    if C_GuildInfo and C_GuildInfo.IsGuildOfficer and C_GuildInfo.CanViewOfficerNote then
        local ok, value = pcall(C_GuildInfo.IsGuildOfficer)
        local good,view = pcall(C_GuildInfo.CanViewOfficerNote)
        return ok and value==true and good and view==true
    end
    return false
end
function P:Me(right)
    if not self:Can(OH.playerName,right) then return false end
    if right=="notesRead" or right=="notesWrite" then
        if not self:ServerOfficer() then return false end
        if right=="notesWrite" then
            if not self:Can(OH.playerName,"notesRead") then return false end
            if not OH.Guild:AmIGuildMaster() then
                if not C_GuildInfo or not C_GuildInfo.CanEditOfficerNote then return false end
                local ok,edit=pcall(C_GuildInfo.CanEditOfficerNote)
                if not ok or edit~=true then return false end
            end
        end
    end
    return true
end
function P:Any()
    for _,r in ipairs(self.RIGHTS) do if self:Me(r[1]) then return true end end
    return false
end
function P:Set(order,right,allowed)
    if not OH.Guild:AmIGuildMaster() or order<=1 or order>OH.Guild:NumRanks() then return false end
    local valid=false
    for _,r in ipairs(self.RIGHTS) do if r[1]==right then valid=true end end
    if not valid then return false end
    local matrix={}
    for rank,row in pairs((OH.guild.config or {}).permissions or {}) do
        matrix[rank]={} for k,v in pairs(row) do matrix[rank][k]=v end
    end
    local key=tostring(order)
    matrix[key]=matrix[key] or {} matrix[key][right]=allowed==true
    return OH.Ranks:SaveConfig({permissions=matrix})
end
function P:PublicTab(index)
    local config=OH.guild and OH.guild.config
    if not config or not OH.Guild:IsGuildMaster(config.by) then return false end
    local tabs=config.publicTabs
    return type(tabs)=="table" and tabs[tostring(index)]==true
end
function P:SetPublicTab(index,allowed)
    if not OH.Guild:AmIGuildMaster() or index<1 or index>8 then return false end
    local tabs={}
    for k,v in pairs((OH.guild.config or {}).publicTabs or {}) do tabs[k]=v end
    tabs[tostring(index)]=allowed==true
    return OH.Ranks:SaveConfig({publicTabs=tabs})
end

-- Scoped 1.8 restrictions do not grant rights beyond the legacy ranks permission.
function P:Scoped(name,scope)
    return self:Can(name,"ranks") and (not OH.AdminSync or OH.AdminSync:ScopeAllowed(name,scope))
end
function P:MeScoped(scope) return self:Scoped(OH.playerName,scope) end
