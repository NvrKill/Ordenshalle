-- Ordenshalle: guild map. Guildies with the addon appear on the world map
-- and the minimap. Sharing and seeing are two separate switches; nothing is
-- sent inside instances.
local _, OH = ...
local Map = OH:NewModule("Map")
local Util = OH.Util

local PREFIX = "GildenhalleP3"
local SEND_INTERVAL = 4
local KEEPALIVE = 30
local MIN_MOVE = 4             -- yards before a new position is worth sending
local STALE = 75               -- seconds until a silent guildie disappears
local PIN_TEMPLATE = "OrdenshalleMapPinTemplate"

-- Minimap diameter in yards per zoom level (engine constants).
local MINIMAP_YARDS = {
    indoor = { [0] = 300, 240, 180, 120, 80, 50 },
    outdoor = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
}

Map.positions = {}             -- [name] = { m, x, y, X, Y, i, at }
local lastSent = { at = 0 }
local sharingAnnounced = false

local sqrt, cos, sin, floor = math.sqrt, math.cos, math.sin, math.floor

local function round(value, digits)
    local factor = 10 ^ digits
    return floor(value * factor + 0.5) / factor
end

---------------------------------------------------------------------------
-- Sending our own position
---------------------------------------------------------------------------
local function currentPosition()
    if IsInInstance() then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return nil end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    local worldX, worldY, _, instance = UnitPosition("player")
    if not x or not worldX or not Util.Accessible(x, worldX) then return nil end
    return { m = mapID, x = round(x, 4), y = round(y, 4), X = round(worldX, 1), Y = round(worldY, 1), i = instance }
end

local function sendPosition()
    if not OH.guild then return end
    if not OH.settings.map.share then
        if sharingAnnounced then
            OH.Comm:Send(PREFIX, { off = true }, "GUILD")
            sharingAnnounced = false
        end
        return
    end
    local pos = currentPosition()
    if not pos then
        if sharingAnnounced then
            OH.Comm:Send(PREFIX, { off = true }, "GUILD")
            sharingAnnounced = false
        end
        return
    end
    local now = GetTime()
    local moved = not lastSent.X or lastSent.i ~= pos.i
        or sqrt((pos.X - lastSent.X) ^ 2 + (pos.Y - lastSent.Y) ^ 2) >= MIN_MOVE
    if not moved and now - lastSent.at < KEEPALIVE then return end
    pos.l = UnitLevel("player")
    OH.Comm:Send(PREFIX, pos, "GUILD")
    lastSent = { at = now, X = pos.X, Y = pos.Y, i = pos.i }
    sharingAnnounced = true
end

local function onPosition(data, sender, channel)
    if channel~="GUILD" or not OH.guild or not OH.Roster:IsLoaded() or not OH.Roster:Get(sender) or type(data) ~= "table" then return end
    if data.off then
        Map.positions[sender] = nil
    elseif OH.Validation.Number(data.m,1,100000,true) and OH.Validation.Number(data.x,0,1) and OH.Validation.Number(data.y,0,1) and OH.Validation.Number(data.X,-10000000,10000000) and OH.Validation.Number(data.Y,-10000000,10000000) and OH.Validation.Number(data.i,0,1000000,true) then
        data.at = GetTime()
        Map.positions[sender] = data
    end
    Map:RefreshWorldMap()
end

local function fresh(pos)
    return pos and GetTime() - (pos.at or 0) < STALE
end

---------------------------------------------------------------------------
-- Projection onto the displayed world map
---------------------------------------------------------------------------
function Map:Project(pos, mapID)
    if pos.m == mapID then return pos.x, pos.y end
    local continent, world = C_Map.GetWorldPosFromMapPos(pos.m, CreateVector2D(pos.x, pos.y))
    if not continent or not world then return nil end
    local _, mapPos = C_Map.GetMapPosFromWorldPos(continent, world, mapID)
    if not mapPos then return nil end
    local x, y = mapPos:GetXY()
    if not x or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return x, y
end

---------------------------------------------------------------------------
-- World map pins (Blizzard data provider + XML pin template)
---------------------------------------------------------------------------
-- Filled in once the map canvas exists; the XML template only needs the name early.
OrdenshalleMapPinMixin = {}

local provider

-- Blizzard_WorldMap may load after us; build the pin mixin and provider once it exists.
local function setupWorldMap()
    if provider or not WorldMapFrame or not MapCanvasPinMixin or not MapCanvasDataProviderMixin then return end
    Mixin(OrdenshalleMapPinMixin, MapCanvasPinMixin)

    function OrdenshalleMapPinMixin:OnLoad()
        self:SetScalingLimits(1, 1.0, 1.25)
    end

    function OrdenshalleMapPinMixin:OnAcquired(name, pos)
        self:UseFrameLevelType("PIN_FRAME_LEVEL_TOPMOST")
        self.name, self.pos = name, pos
        local member = OH.Roster:Get(name)
        local classFile = member and member.classFile
        if classFile then
            self.Icon:SetAtlas("groupfinder-icon-class-" .. classFile:lower())
        else
            self.Icon:SetTexture(OH.UI:EmblemTexture())
        end
        self:SetPosition(Map:Project(pos, self:GetMap():GetMapID()))
    end

    -- The default passthrough handling calls a protected function; pins only need hover.
    function OrdenshalleMapPinMixin:CheckMouseButtonPassthrough() end

    function OrdenshalleMapPinMixin:OnMouseEnter()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        OH.Tooltip:AddMemberLines(GameTooltip, self.name, true)
        GameTooltip:Show()
    end

    function OrdenshalleMapPinMixin:OnMouseLeave()
        GameTooltip:Hide()
    end

    provider = CreateFromMixins(MapCanvasDataProviderMixin)

    function provider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(PIN_TEMPLATE)
    end

    function provider:RefreshAllData()
        self:RemoveAllData()
        if not OH.guild or not OH.settings.map.world then return end
        local mapID = self:GetMap():GetMapID()
        if not mapID then return end
        for name, pos in pairs(Map.positions) do
            if fresh(pos) and OH.Roster:Get(name) and Map:Project(pos, mapID) then
                self:GetMap():AcquirePin(PIN_TEMPLATE, name, pos)
            end
        end
    end

    function provider:OnMapChanged()
        self:RefreshAllData()
    end

    WorldMapFrame:AddDataProvider(provider)
end

function Map:RefreshWorldMap()
    if provider and WorldMapFrame:IsShown() then
        OH.Debounce("Map.world", 0.3, function() provider:RefreshAllData() end)
    end
end

---------------------------------------------------------------------------
-- Minimap pins
---------------------------------------------------------------------------
local minimapPins = {}
local minimapFrame

local function minimapPin(index)
    local pin = minimapPins[index]
    if pin then return pin end
    pin = CreateFrame("Frame", nil, Minimap)
    pin:SetSize(12, 12)
    pin:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    pin.icon = pin:CreateTexture(nil, "OVERLAY")
    pin.icon:SetAllPoints()
    pin:EnableMouse(true)
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        OH.Tooltip:AddMemberLines(GameTooltip, self.name, true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    minimapPins[index] = pin
    return pin
end

local function updateMinimap()
    local used = 0
    if OH.guild and OH.settings.map.minimap and not IsInInstance() then
        local playerX, playerY, _, playerInstance = UnitPosition("player")
        if playerX and Util.Accessible(playerX) then
            local zoom = Minimap:GetZoom()
            local yards = (IsIndoors() and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor)[zoom] or 466
            local radius = yards / 2
            local rotate = GetCVar("rotateMinimap") == "1"
            local facing = rotate and (GetPlayerFacing() or 0) or 0
            local c, s = cos(facing), sin(facing)
            local halfWidth, halfHeight = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2

            for name, pos in pairs(Map.positions) do
                if fresh(pos) and pos.i == playerInstance and pos.X and OH.Roster:Get(name) then
                    -- UnitPosition: first value grows to the north, second to the west.
                    local east = playerY - pos.Y
                    local north = pos.X - playerX
                    if rotate then east, north = east * c + north * s, -east * s + north * c end
                    local dx, dy = east / radius, north / radius
                    local distance = sqrt(dx * dx + dy * dy)
                    local edge = distance > 0.92
                    if edge then dx, dy = dx / distance * 0.92, dy / distance * 0.92 end
                    used = used + 1
                    local pin = minimapPin(used)
                    pin.name = name
                    local member = OH.Roster:Get(name)
                    if member.classFile then
                        pin.icon:SetAtlas("groupfinder-icon-class-" .. member.classFile:lower())
                    end
                    pin:SetAlpha(edge and 0.55 or 1)
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", Minimap, "CENTER", dx * halfWidth, dy * halfHeight)
                    pin:Show()
                end
            end
        end
    end
    for i = used + 1, #minimapPins do minimapPins[i]:Hide() end
end

---------------------------------------------------------------------------
-- Queries + lifecycle
---------------------------------------------------------------------------
function Map:Where(name)
    local pos = self.positions[name]
    if not fresh(pos) then return nil end
    local info = C_Map.GetMapInfo(pos.m)
    return info and info.name, pos
end

function Map:CountByZone()
    local zones = {}
    for _, member in ipairs(OH.Roster:All()) do
        if member.online and member.zone and member.zone ~= "" then
            zones[member.zone] = (zones[member.zone] or 0) + 1
        end
    end
    return zones
end

function Map:SettingsChanged()
    lastSent = { at = 0 }
    sendPosition()
    self:RefreshWorldMap()
    updateMinimap()
end

function Map:OnInit()
    OH.Comm:Register(PREFIX, onPosition)
    setupWorldMap()
    if not provider then
        OH:RegisterEvent("ADDON_LOADED", function(_, name)
            if name == "Blizzard_WorldMap" then setupWorldMap() end
        end)
    end
end

function Map:OnGuildReady()
    if self.ticker then return end
    self.ticker = OH.Every(SEND_INTERVAL, sendPosition)
    minimapFrame = minimapFrame or CreateFrame("Frame")
    local elapsed = 0
    minimapFrame:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed < 0.1 then return end
        elapsed = 0
        OH.SafeCall(updateMinimap)
    end)
    OH.Every(20, function()
        for name, pos in pairs(Map.positions) do
            if not fresh(pos) then Map.positions[name] = nil end
        end
        Map:RefreshWorldMap()
    end)
end

OH:Listen("MEMBER_OFFLINE", function(name) Map.positions[name] = nil end)

-- Do not retain location caches across guild changes.
function Map:OnGuildLeft()
    self.positions = {}
    lastSent = { at = 0 }; sharingAnnounced = false
    self:RefreshWorldMap(); updateMinimap()
end
