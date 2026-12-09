local _, OH = ...
local Stats=OH:NewModule("Statistics")
local S=OH.Specialization
function Stats:Collect(mode)
    local out={total=0, mains=0, twinks=0, online=0, players=0, selected=0, classes={}, roles={}, levels={}, activity={0,0,0}, professions={}, ready=0, ilvlCount=0, ilvlSum=0, levelSum=0, levelCount=0, known=0, ilvlBands={}, growth={0,0,0,0}}
    for _,c in ipairs(S.CLASSES) do out.classes[c[1]]={key=c[1],n=0,mains=0,online=0,specs={},roles={},members={}} end
    out.classes["?"]={key="?",n=0,mains=0,online=0,specs={},roles={},members={}}
    if not OH.guild or not OH.Roster:IsLoaded() then return out end
    out.players=OH.Players:Count()
    local now=OH.Util.Now()
    for _,m in ipairs(OH.Roster:All()) do
        local main=not OH.Players:IsTwink(m.name)
        out.total=out.total+1
        if main then out.mains=out.mains+1 else out.twinks=out.twinks+1 end
        if m.online then out.online=out.online+1 end
        if (mode~="mains" or main) and (mode~="online" or m.online) then
            local spec=S:Of(m.name)
            local c=out.classes[m.classFile] or out.classes["?"]
            c.n=c.n+1
            if main then c.mains=c.mains+1 end
            if m.online then c.online=c.online+1 end
            local key=spec.index or -1
            c.specs[key]=(c.specs[key] or 0)+1
            c.roles[spec.role]=(c.roles[spec.role] or 0)+1
            c.members[#c.members+1]={member=m,spec=spec}
            out.roles[spec.role]=(out.roles[spec.role] or 0)+1
            out.selected=out.selected+1
            if spec.index~=nil then out.known=out.known+1 end
            if spec.ready then out.ready=out.ready+1 end
            if spec.itemLevel then
                out.ilvlCount=out.ilvlCount+1 out.ilvlSum=out.ilvlSum+spec.itemLevel
                local band=math.floor(spec.itemLevel/20)*20
                out.ilvlBands[band]=(out.ilvlBands[band] or 0)+1
            end
            local level=m.level or 0
            if level>0 then
                out.levelSum=out.levelSum+level out.levelCount=out.levelCount+1
                local band=math.floor((level-1)/10)+1
                out.levels[band]=(out.levels[band] or 0)+1
            end
            local age=m.online and 0 or (m.lastSeen and now-m.lastSeen)
            if age then for i,days in ipairs({7,14,30}) do if age<=days*86400 then out.activity[i]=out.activity[i]+1 end end end
            local seen={}
            for _,prof in ipairs(OH.Professions:Of(m.name)) do
                if prof.name and not seen[prof.name] then seen[prof.name]=true out.professions[prof.name]=(out.professions[prof.name] or 0)+1 end
            end
        end
    end
    for _,e in ipairs(OH.guild.events or {}) do
        if type(e.t)=="number" and (e.ty=="join" or e.ty=="leave") then
            local age=now-e.t
            local offset=e.ty=="join" and 1 or 2
            if age>=0 and age<=7*86400 then out.growth[offset]=out.growth[offset]+1 end
            if age>=0 and age<=30*86400 then out.growth[offset+2]=out.growth[offset+2]+1 end
        end
    end
    return out
end
