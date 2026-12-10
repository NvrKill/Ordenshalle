-- Ordenshalle: the herald. Small toasts when guildies come online or level up.
local _, OH = ...
local Herald = OH:NewModule("Herald")
local Util = OH.Util
local T = OH.T or function(k) return k end

local MAX_TOASTS = 3
local SHOW_SECONDS = 5
local QUIET_AFTER_LOGIN = 20

local toasts, active = {}, {}
local loginTime = 0
local anchor
local loginQueue={}
local MAX_LOGIN_QUEUE=40
local function pumpLogins()
    if not OH.guild or not OH.settings.herald.login then loginQueue={}; return end
    if OH.Immersion and not OH.Immersion:CanToast() then
        if OH.Immersion.Settings and not OH.Immersion:Settings().toasts then loginQueue={} end
        return
    end
    while #active<MAX_TOASTS and #loginQueue>0 do
        local e=table.remove(loginQueue,1)
        if GetTime()-e.at<120 then Herald:Show(e.title,e.text,e.icon,e.sound) end
    end
end
local dings = {}   -- [name .. level] = true, so a ding is announced once

local function createAnchor()
    anchor = CreateFrame("Frame", "OrdenshalleHeraldAnchor", UIParent)
    anchor:SetSize(300, 1)
    anchor:SetPoint("TOP", UIParent, "TOP", 0, -140)
end

local function createToast()
    local toast = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    toast:SetSize(300, 46)
    toast:SetFrameStrata("HIGH")
    toast:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    toast.icon = toast:CreateTexture(nil, "ARTWORK")
    toast.icon:SetSize(30, 30)
    toast.icon:SetPoint("LEFT", 10, 0)
    toast.title = toast:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    toast.title:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 8, -1)
    toast.title:SetPoint("RIGHT", -10, 0)
    toast.title:SetJustifyH("LEFT")
    toast.text = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    toast.text:SetPoint("BOTTOMLEFT", toast.icon, "BOTTOMRIGHT", 8, 1)
    toast.text:SetPoint("RIGHT", -10, 0)
    toast.text:SetJustifyH("LEFT")
    toast:EnableMouse(true)
    toast:SetScript("OnMouseUp", function(self)
        local onClick = self.onClick
        self.onClick = nil
        self.expires = 0
        if onClick then OH.SafeCall(onClick) end
    end)
    toast:SetScript("OnUpdate", function(self)
        local remaining = self.expires - GetTime()
        if remaining <= 0 then
            self:Hide()
        elseif remaining < 0.6 then
            self:SetAlpha(remaining / 0.6)
        else
            self:SetAlpha(math.min(1, (GetTime() - self.shown) / 0.25))
        end
    end)
    toast:SetScript("OnHide", function(self)
        -- Hidden only because UIParent hid (Alt+Z, cinematic): keep it, it comes back.
        if self:IsShown() or self.pooled then return end
        self.pooled = true
        for i, other in ipairs(active) do
            if other == self then table.remove(active, i) break end
        end
        toasts[#toasts + 1] = self
        Herald:Layout()
    end)
    toast.pooled = true
    toast:Hide()
    return toast
end

function Herald:Layout()
    for i, toast in ipairs(active) do
        toast:ClearAllPoints()
        toast:SetPoint("TOP", anchor, "TOP", 0, -(i - 1) * 50)
    end
end

-- icon: texture path/fileID or { atlas = "..." }; onClick runs when the toast is clicked.
function Herald:Clear()
    for i=#active,1,-1 do
        local toast=table.remove(active,i); toast.pooled=true; toast.onClick=nil; toast:Hide(); toasts[#toasts+1]=toast
    end
end

function Herald:Show(title, text, icon, sound, onClick)
    if OH.Immersion and not OH.Immersion:CanToast() then return end
    if not anchor then createAnchor() end
    if #active >= MAX_TOASTS then
        local oldest=table.remove(active,1); oldest.pooled=true; oldest.onClick=nil; oldest:Hide(); toasts[#toasts+1]=oldest
    end
    local toast = table.remove(toasts) or createToast()
    toast.title:SetText(title)
    toast.text:SetText(text or "")
    if type(icon) == "table" and icon.atlas then
        toast.icon:SetAtlas(icon.atlas)
    else
        toast.icon:SetTexture(icon or OH.UI:EmblemTexture())
    end
    toast.onClick = onClick
    toast.pooled = false
    toast.shown = GetTime()
    toast.expires = GetTime() + (OH.Immersion and OH.Immersion:Settings().duration or SHOW_SECONDS)
    toast:SetAlpha(0)
    active[#active + 1] = toast
    toast:Show()
    self:Layout()
    if OH.Community then OH.Community:RecordToast(title,text) end
    if sound and OH.settings.herald.sound then PlaySound(sound, "Master") end
end

local function classIcon(name)
    local member = OH.Roster:Get(name)
    if member and member.classFile then return { atlas = "groupfinder-icon-class-" .. member.classFile:lower() } end
end

---------------------------------------------------------------------------
-- Triggers
---------------------------------------------------------------------------
local function onOnline(name)
    if not OH.settings.herald.login or Util.IsMe(name) then return end
    local main = OH.Players:MainOf(name)
    local title = OH.UI:NameText(main, true) .. " " .. T("ist online")
    local text = main ~= name and (T("HERALD_ON_CHARACTER") .. " " .. OH.UI:NameText(name, false)) or (OH.Roster:Get(name) and OH.Roster:Get(name).zone or "")
    local comment = OH.Profile:Comment(main)
    if comment and main == name then text = comment end
    if #loginQueue>=MAX_LOGIN_QUEUE then table.remove(loginQueue,1) end
    loginQueue[#loginQueue+1]={name=name,title=title,text=text,icon=classIcon(name),sound=SOUNDKIT and SOUNDKIT.TELL_MESSAGE,at=GetTime()}
    pumpLogins()
end

local function onOffline(name)
    for i=#loginQueue,1,-1 do if loginQueue[i].name==name then table.remove(loginQueue,i) end end
    if not OH.settings.herald.logout or Util.IsMe(name) then return end
    Herald:Show(OH.UI:NameText(name, true) .. " " .. T("ist offline"), "", classIcon(name))
end

function Herald:Ding(name, level)
    local key = name .. ":" .. level
    if dings[key] or not OH.settings.herald.ding then return end
    dings[key] = true
    if Util.IsMe(name) then return end
    local main = OH.Players:MainOf(name)
    local suffix = main ~= name and (" (Twink von " .. OH.UI:NameText(main, false) .. ")") or ""
    Herald:Show(T("Ding! Level") .. " " .. level, OH.UI:NameText(name, true) .. suffix, classIcon(name), SOUNDKIT.UI_EPICLOOT_TOAST)
end

local function onRosterDiff(diff)
    if GetTime() - loginTime < QUIET_AFTER_LOGIN then return end
    for _, change in ipairs(diff.levels) do Herald:Ding(change.name, change.to) end
end

-- Our own level up is announced instantly to every addon user.
OH:RegisterEvent("PLAYER_LEVEL_UP", function(_, level)
    if not OH.guild or not Util.Accessible(level) then return end
    dings[OH.playerName .. ":" .. level] = true
    OH.Sync:Send({ t = "D", l = level }, "GUILD", nil, true)
end)

function Herald:OnInit()
    OH:Listen("MEMBER_ONLINE", onOnline)
    OH:Listen("GUILD_LEFT",function() loginQueue={} end)
    OH.Every(1,pumpLogins)
    OH:Listen("MEMBER_OFFLINE", onOffline)
    OH:Listen("ROSTER_DIFF", onRosterDiff)
    OH:Listen("SYNC_MESSAGE", function(kind, data, sender)
        if kind == "D" and tonumber(data.l) then Herald:Ding(sender, tonumber(data.l)) end
    end)
end

function Herald:OnLogin()
    loginTime = GetTime()
end
