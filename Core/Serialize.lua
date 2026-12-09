-- Ordenshalle: compact serializer for addon messages.
-- Strings are length-prefixed, so payloads need no escaping. The only byte
-- the addon channel refuses is \0, which user text never contains (Util.Clip
-- strips control characters anyway).
local _, OH = ...
local Serialize = {}
OH.Serialize = Serialize

local type, tostring, tonumber, pairs = type, tostring, tonumber, pairs
local concat, byte, sub, find, floor = table.concat, string.byte, string.sub, string.find, math.floor

local B_TRUE, B_FALSE = byte("T"), byte("F")
local B_STR, B_NUM, B_INT = byte("s"), byte("n"), byte("i")
local B_OPEN, B_CLOSE = byte("{"), byte("}")

local function encodeNumber(out, value)
    if value ~= value or value == math.huge or value == -math.huge then
        out[#out + 1] = "i0;"
    elseif value == floor(value) and value > -2^52 and value < 2^52 then
        out[#out + 1] = "i" .. string.format("%d", value) .. ";"
    else
        out[#out + 1] = "n" .. string.format("%.7g", value) .. ";"
    end
end

local function encode(out, value, depth)
    local kind = type(value)
    if kind == "string" then
        value = value:gsub("%z", "")
        out[#out + 1] = "s" .. #value .. ":" .. value
    elseif kind == "number" then
        encodeNumber(out, value)
    elseif kind == "boolean" then
        out[#out + 1] = value and "T" or "F"
    elseif kind == "table" then
        if depth > 12 then error("Ordenshalle: table nested too deep") end
        out[#out + 1] = "{"
        local keys = {}
        for key in pairs(value) do
            if type(key) == "string" or type(key) == "number" then keys[#keys + 1] = key end
        end
        table.sort(keys, function(a, b)
            if type(a) ~= type(b) then return type(a) < type(b) end
            return a < b
        end)
        for _, key in ipairs(keys) do
            local item = value[key]
            local keyKind, itemKind = type(key), type(item)
            if (keyKind == "string" or keyKind == "number") and
                (itemKind == "string" or itemKind == "number" or itemKind == "boolean" or itemKind == "table") then
                encode(out, key, depth + 1)
                encode(out, item, depth + 1)
            end
        end
        out[#out + 1] = "}"
    else
        error("Ordenshalle: cannot serialize " .. kind)
    end
end

function Serialize.Encode(value)
    local out = {}
    encode(out, value, 0)
    return concat(out)
end

local decode

local function decodeTable(text, pos, depth)
    if depth > 12 then return nil, nil end
    local result, count = {}, 0
    while true do
        local b = byte(text, pos)
        if not b then return nil, nil end
        if b == B_CLOSE then return result, pos + 1 end
        local key, item
        key, pos = decode(text, pos, depth + 1)
        if key == nil or pos == nil then return nil, nil end
        item, pos = decode(text, pos, depth + 1)
        if item == nil or pos == nil then return nil, nil end
        count=count+1
        if count>10000 or (type(key)~="string" and type(key)~="number") or result[key]~=nil then return nil,nil end
        result[key] = item
    end
end

decode = function(text, pos, depth)
    local b = byte(text, pos)
    if b == B_STR then
        local colon = find(text, ":", pos + 1, true)
        if not colon then return nil, nil end
        local length = tonumber(sub(text, pos + 1, colon - 1))
        if not length or length<0 or length%1~=0 or colon + length > #text then return nil, nil end
        return sub(text, colon + 1, colon + length), colon + length + 1
    elseif b == B_INT or b == B_NUM then
        local semicolon = find(text, ";", pos + 1, true)
        if not semicolon then return nil, nil end
        local number = tonumber(sub(text, pos + 1, semicolon - 1))
        if not number or number~=number or number==math.huge or number==-math.huge then return nil, nil end
        return number, semicolon + 1
    elseif b == B_TRUE then
        return true, pos + 1
    elseif b == B_FALSE then
        return false, pos + 1
    elseif b == B_OPEN then
        return decodeTable(text, pos + 1, depth)
    end
    return nil, nil
end

-- Returns the decoded value, or nil for malformed input (never errors).
function Serialize.Decode(text)
    if type(text) ~= "string" or text == "" or #text>101600 then return nil end
    local ok, value, pos = pcall(decode, text, 1, 0)
    if not ok or pos ~= #text + 1 then return nil end
    return value
end
