-- Ordenshalle: shared helpers (names, time, colors, text).
local _, OH = ...
local Util = {}
OH.Util = Util

local floor, max, min, format = math.floor, math.max, math.min, string.format

---------------------------------------------------------------------------
-- Names: internally every character is "Name-Realm".
---------------------------------------------------------------------------
local myRealm

function Util.MyRealm()
    if not myRealm then
        myRealm = GetNormalizedRealmName and GetNormalizedRealmName()
        if not myRealm or myRealm == "" then
            local realm = GetRealmName and GetRealmName() or "Unbekannt"
            myRealm = realm:gsub("[%s%-]", "")
        end
    end
    return myRealm
end

function Util.FullName(name, realm)
    if type(name) ~= "string" or name == "" then return nil end
    if name:find("-", 1, true) then return name end
    if realm and realm ~= "" then return name .. "-" .. realm:gsub("[%s%-]", "") end
    return name .. "-" .. Util.MyRealm()
end

-- Full name of a unit. Forever uses regionally unique names: UnitName returns
-- first name and surname there, and the roster and chat use "First Surname".
function Util.UnitFullName(unit)
    local name
    if NameUtil and NameUtil.GetUnmodifiedUnitFullName then
        name = NameUtil.GetUnmodifiedUnitFullName(unit)
    else
        name = UnitName(unit)
    end
    return Util.FullName(name)
end

-- First name only ("Tolna" for "Tolna Ironbark-Realm"), for @mentions and notes.
function Util.FirstName(name)
    return (Util.BaseName(name):match("^(%S+)"))
end

-- Drops the realm suffix for characters on our own realm.
function Util.ShortName(name)
    if type(name) ~= "string" then return "?" end
    local base, realm = name:match("^(.-)%-(.*)$")
    if not base then return name end
    if realm == Util.MyRealm() then return base end
    return name
end

-- Bare character name without any realm, e.g. for display in tight spots.
function Util.BaseName(name)
    if type(name) ~= "string" then return "?" end
    return name:match("^(.-)%-") or name
end

function Util.IsMe(name)
    return name ~= nil and name == OH.playerName
end

---------------------------------------------------------------------------
-- Time: all synced timestamps are server time (same clock for everybody).
---------------------------------------------------------------------------
function Util.Now()
    return GetServerTime()
end

function Util.Ago(timestamp)
    local T=OH.T or function(k) return k end
    if not timestamp or timestamp <= 0 then return T("unbekannt") end
    local diff = Util.Now() - timestamp
    if diff < 90 then return T("gerade eben") end
    if diff < 3600 then return format(T("vor %d Min."), floor(diff / 60)) end
    if diff < 86400 then return format(T("vor %d Std."), floor(diff / 3600)) end
    local days = floor(diff / 86400)
    if days == 1 then return T("gestern") end
    if days < 60 then return format(T("vor %d Tagen"), days) end
    return format(T("vor %d Monaten"), floor(days / 30))
end

function Util.Date(timestamp)
    if not timestamp then return "?" end
    return date("%d.%m.%Y", timestamp - (OH.serverOffset or 0))
end

function Util.DateTime(timestamp)
    if not timestamp then return "?" end
    return date("%d.%m. %H:%M", timestamp - (OH.serverOffset or 0))
end

function Util.DaysSince(timestamp)
    if not timestamp then return nil end
    return floor((Util.Now() - timestamp) / 86400)
end

---------------------------------------------------------------------------
-- Colors
---------------------------------------------------------------------------
function Util.ClassColor(classFile)
    if not classFile or classFile=="?" then return nil end
    local color = classFile and (C_ClassColor and C_ClassColor.GetClassColor(classFile) or RAID_CLASS_COLORS[classFile])
    return color
end

function Util.ClassColored(text, classFile)
    local color = Util.ClassColor(classFile)
    if color and color.WrapTextInColorCode then return color:WrapTextInColorCode(text) end
    if color then return format("|cff%02x%02x%02x%s|r", color.r * 255, color.g * 255, color.b * 255, text) end
    return text
end

function Util.Colored(text, hex)
    return "|cff" .. hex .. text .. "|r"
end

Util.GOLD = "ffd100"
Util.GREY = "9d9d9d"
Util.GREEN = "40ff40"
Util.RED = "ff5050"
Util.BLUE = "70b8ff"

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
function Util.Trim(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Cuts user text to a byte budget without splitting a UTF-8 character.
function Util.Clip(text, maxBytes)
    if type(text) ~= "string" then return nil end
    text = text:gsub("[%z\1-\8\11\12\14-\31]", ""):gsub("|", "/")
    if #text <= maxBytes then return text end
    local cut = maxBytes
    while cut > 0 do
        local byte = text:byte(cut + 1)
        if not byte or byte < 0x80 or byte >= 0xC0 then break end
        cut = cut - 1
    end
    return text:sub(1, cut)
end

function Util.Lower(text)
    if type(text) ~= "string" then return "" end
    if strlower then text = strlower(text) else text = text:lower() end
    return (text:gsub("\195[\128-\158]", function(c)
        local b = c:byte(2)
        return b == 151 and c or string.char(195, b + 32)
    end))
end

function Util.Contains(haystack, needle)
    if not needle or needle == "" then return true end
    return Util.Lower(haystack):find(needle, 1, true) ~= nil
end

function Util.Texture(path, size, coords)
    size = size or 14
    if coords then
        -- coords: texWidth, texHeight, left, right, top, bottom (pixels)
        return format("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d|t", path, size, size, unpack(coords))
    end
    return format("|T%s:%d:%d|t", path, size, size)
end

function Util.Atlas(atlas, size)
    return format("|A:%s:%d:%d|a", atlas, size or 14, size or 14)
end

function Util.Print(...)
    print("|cffffd100Ordenshalle:|r", ...)
end

---------------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------------
function Util.Count(t)
    local n = 0
    if t then for _ in pairs(t) do n = n + 1 end end
    return n
end

function Util.Keys(t)
    local keys = {}
    if t then for key in pairs(t) do keys[#keys + 1] = key end end
    return keys
end

function Util.Clamp(value, low, high)
    return max(low, min(high, value))
end

-- Secret values (Midnight engine) must never reach string functions.
function Util.Accessible(...)
    if canaccessvalue then for i=1,select("#",...) do local v=select(i,...); if not canaccessvalue(v) then return false end end end
    return true
end
