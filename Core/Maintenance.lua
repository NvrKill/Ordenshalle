-- Bounded local audit, migration and data retention.
local _, OH=...
local M=OH:NewModule("Maintenance")
local function clone(t) return OH.Serialize.Decode(OH.Serialize.Encode(t)) end
function M:Migrate(db)
    if (tonumber(db.schema) or 1)>=3 then return end
    for _,g in pairs(db.guilds) do
        -- Legacy bank snapshots had no access policy. Never reuse them.
        g.bank=nil
        -- Historical public profiles predate explicit contact consent.
        for _,record in pairs(g.records or {}) do if type(record.pr)=="table" then record.pr.d=nil record.pr.bd=nil end end
        g.audit=g.audit or {} g.departed=g.departed or {}
        if not db.settings.chat.log then g.chat={} end
    end
    db.schema=3
end
function M:Audit(action,target,actor,detail)
    local g=OH.guild if not g then return end
    g.audit=g.audit or {}
    local entry={at=OH.Util.Now(), action=action, target=target or "", actor=actor or OH.playerName, detail=detail or ""}
    g.audit[#g.audit+1]=entry
    while #g.audit>500 do table.remove(g.audit,1) end
    OH:Fire("AUDIT_UPDATED")
end
function M:Purge()
    local g=OH.guild if not g then return end
    if OH.Roster:IsLoaded() and not OH.Permissions:Me("notesRead") then
        if StaticPopup_Hide then StaticPopup_Hide("ORDENSHALLE_OFFICER_NOTE") end
        if next(g.onotes or {}) then g.onotes={} OH:Fire("ONOTES_UPDATED") end
        if OH.Comm then OH.Comm:DiscardKind("O", "OQ") end
        for i=#(g.audit or {}),1,-1 do
            if g.audit[i].action:find("Offiziersnotiz",1,true) then table.remove(g.audit,i) end
        end
    end
    if not OH.settings.chat.log then g.chat={} end
    local now=OH.Util.Now()
    while g.audit and g.audit[1] and g.audit[1].at<now-90*86400 do table.remove(g.audit,1) end
    if not OH.Roster:IsLoaded() or not OH.Roster:Get(OH.playerName) then return end
    g.departed=g.departed or {}
    for _,m in ipairs(OH.Roster:All()) do g.departed[m.name]=nil end
    for _,field in ipairs({"records","recipes","members","linkEntries","onotes"}) do
        for name in pairs(g[field] or {}) do
            if not OH.Roster:Get(name) then
                g.departed[name]=g.departed[name] or now
                if now-g.departed[name]>30*86400 then g[field][name]=nil end
            end
        end
    end
    for name,at in pairs(g.departed) do
        if now-at>30*86400 then
            for _,src in pairs(g.sources or {}) do src[name]=nil end
            if g.links and g.links.map then g.links.map[name]=nil end
        end
        if now-at>31*86400 then g.departed[name]=nil end
    end
end
function M:Backup()
    if not OH.guild or not OH.Guild:AmIGuildMaster() then return false end
    OH.db.adminBackups=OH.db.adminBackups or {}
    local ok,config,links=pcall(function() return clone(OH.guild.config or {}),clone(OH.guild.linkEntries or {}) end)
    if not ok or not config or not links then return false end
    OH.db.adminBackups[OH.guildKey]={at=OH.Util.Now(),config=config,links=links}
    return true
end
function M:Restore()
    local b=OH.db.adminBackups and OH.db.adminBackups[OH.guildKey]
    if not b or not OH.guild or not OH.Guild:AmIGuildMaster() then return false end
    local config=clone(b.config) if not config or type(b.links)~="table" then return false end
    config.v=nil config.by=nil
    -- Restore as new administrative decisions, never roll back timestamps.
    -- Do not silently restore a public-bank authorization.
    config.publicTabs={} config.permissions=config.permissions or {}
    if not OH.Sync:SetShared("G",config) then return false end
    for name in pairs(OH.guild.linkEntries or {}) do if not b.links[name] and OH.Roster:Get(name) then OH.Sync:SetLink(name,nil) end end
    for name,entry in pairs(b.links or {}) do
        if OH.Roster:Get(name) and (entry.main==false or OH.Roster:Get(entry.main)) then OH.Sync:SetLink(name,entry.main or nil) end
    end
    self:Audit("Backup wiederhergestellt",OH.guildKey)
    return true
end
function M:OnInit()
    OH:Listen("ROSTER_UPDATED",function() M:Purge() end)
    OH:Listen("CONFIG_UPDATED",function() M:Purge() end)
    OH:Listen("ROSTER_DIFF",function(diff)
        for _,e in ipairs(diff.ranks or {}) do M:Audit("Rang beobachtet",e.name or e.n,"Unbekannt",tostring(e.to or e.r or "")) end
    end)
end
function M:OnGuildReady()
    if self.ticker then self.ticker:Cancel() end
    self.ticker=OH.Every(60,function() self:Purge() end)
end
function M:OnGuildLeft() if self.ticker then self.ticker:Cancel() self.ticker=nil end end
