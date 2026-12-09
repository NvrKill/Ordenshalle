-- Reject malformed records instead of coercing or silently truncating tables.
local _, OH = ...
local V = {} OH.Validation = V
local function number(v,lo,hi,integer)
    return type(v)=="number" and v==v and v>=lo and v<=hi and (not integer or v%1==0)
end
V.Number=number
local function text(v,n) return type(v)=="string" and #v<=n end
local function name(v) return text(v,120) and v:find("-",1,true)~=nil end
V.Name=name
local function map(t,limit,check)
    if type(t)~="table" then return false end
    local n=0 for k,v in pairs(t) do n=n+1 if n>limit or not check(k,v) then return false end end
    return true
end
local function opt(v,f) return v==nil or f(v) end
local function bool(v) return type(v)=="boolean" end
local function int(v) return number(v,0,2147483647,true) end
local function id(v) return number(v,1,2147483647,true) end
local function points(t) return map(t,3,function(k,v) return number(k,1,3,true) and number(v,0,100,true) end) and t[1]~=nil and t[2]~=nil and t[3]~=nil end
local function profile(p)
    local bounds={c=80,st=80,b=400,t=60,o=120,s=120,d=40,bd=6,r=1}
    return map(p,12,function(k,v)
        if k=="sp" then return number(v,1,3,true) end
        if k=="rr" then return bool(v) end
        return bounds[k] and text(v,bounds[k])
    end)
end
function V.Bundle(r)
    local checks={v=int,ver=function(v) return text(v,32) end, main=name, mainChosen=bool,mainAt=int,
        accountKey=function(v) return text(v,120) end, alts=function(t) return map(t,200,function(k,v) return id(k) and name(v) end) end,
        lvl=function(v) return number(v,0,100,true) end,xp=int,race=function(v) return text(v,64) end,sex=function(v) return number(v,0,3,true) end,
        pr=profile,privateProfile=bool,privateContact=bool,ilvl=function(v) return number(v,0,1000) end,
        tal=function(t) return type(t)=="table" and points(t.p) and opt(t.q,points) and number(t.g,1,2,true) end,
        pf=function(t) return map(t,20,function(k,v) return id(k) and type(v)=="table" and id(v.id) and text(v.n,120) and opt(v.r,int) and opt(v.m,int) and opt(v.i,function(x) return int(x) or text(x,250) end) end) end,
        cd=function(t) return map(t,500,function(k,v) return id(k) and type(v)=="table" and int(v.r) and opt(v.n,function(x) return text(x,160) end) and opt(v.s,id) end) end,
        w=function(t) return map(t,500,function(k,v) return id(k) and number(v,1,1000000,true) end) end}
    return map(r,32,function(k,v) return checks[k] and checks[k](v) end)
end
function V.Recipes(r)
    return type(r)=="table" and map(r.p,30,function(k,v)
        return id(k) and map(v,5000,function(recipe,item) return id(recipe) and int(item) end)
    end)
end
function V.Config(r)
    if type(r)~="table" then return false end
    local allowed={v=true,by=true,officerRanks=true,emblem=true,permissions=true,publicTabs=true,rules=true}
    for k in pairs(r) do if not allowed[k] then return false end end
    if not opt(r.officerRanks,function(v) return number(v,1,20,true) end) then return false end
    if not opt(r.emblem,function(v) return text(v,60) end) then return false end
    if not opt(r.permissions,function(t) return map(t,20,function(k,row)
        return type(k)=="string" and number(tonumber(k),1,20,true) and map(row,10,function(key,val)
            for _,p in ipairs(OH.Permissions.RIGHTS) do if p[1]==key then return bool(val) end end return false
        end)
    end) end) then return false end
    if not opt(r.publicTabs,function(t) return map(t,8,function(k,v) return type(k)=="string" and number(tonumber(k),1,8,true) and bool(v) end) end) then return false end
    if not opt(r.rules,function(t) return map(t,3,function(k,row)
        if k~="probation" and k~="twinks" and k~="inactive" then return false end
        return map(row,8,function(key,val)
            if key=="on" then return bool(val) end
            return (key=="from" or key=="to" or key=="rank" or key=="days" or key=="kickDays") and number(val,0,3650,true)
        end)
    end) end) then return false end
    return true
end
function V.BankTab(r)
    return type(r)=="table" and text(r.n,120) and opt(r.i,function(v) return int(v) or text(v,250) end)
        and int(r.at) and name(r.by) and number(r.c,0,98,true)
        and map(r.items,98,function(k,v) return id(k) and number(v,1,10000000,true) end)
end
function V.Event(e)
    if type(e)~="table" or not text(e.k,120) or not text(e.ty,32) or not int(e.t) then return false end
    if e.ty~="join" and e.ty~="leave" and e.ty~="rank" and e.ty~="level" and e.ty~="boss" and e.ty~="first" and e.ty~="found" and e.ty~="note" then return false end
    return opt(e.n,function(v) return text(v,160) end) and opt(e.a,function(v) return text(v,600) or int(v) end) and opt(e.by,name)
end
