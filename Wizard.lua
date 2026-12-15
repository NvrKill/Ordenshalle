-- Character setup. Nothing is published until the player explicitly saves.
local _, OH = ...
local T,UI,U=OH.T,OH.UI,OH.Util
local Wizard=OH:NewModule('Wizard')
local frame,choice,context,deferred,waiting
local function active() return OH.guild~=nil and context==OH.guildKey and choice~=nil end
local function mainText() return choice.main and choice.main~=OH.playerName and (T('HQ_ALT_OF')..' '..U.ShortName(choice.main)) or T('HQ_SELECT_MAIN') end
local function create()
 frame=CreateFrame('Frame','OrdenshalleWizard',UIParent)
 frame:SetSize(520,410); frame:SetPoint('CENTER'); frame:SetFrameStrata('DIALOG'); frame:SetToplevel(true); frame:SetClampedToScreen(true); frame:EnableMouse(true); frame:SetMovable(true); frame:RegisterForDrag('LeftButton'); frame:SetScript('OnDragStart',frame.StartMoving); frame:SetScript('OnDragStop',frame.StopMovingOrSizing); UI.Surface(frame,'bg')
 frame.emblem=frame:CreateTexture(nil,'ARTWORK'); frame.emblem:SetSize(48,48); frame.emblem:SetPoint('TOPLEFT',18,-15)
 frame.title=UI.Text(frame,'','accent','GameFontNormalLarge'); frame.title:SetPoint('TOPLEFT',78,-17); frame.title:SetPoint('RIGHT',-18,0); frame.title:SetWordWrap(false)
 frame.subtitle=UI.Text(frame,'','muted'); frame.subtitle:SetPoint('TOPLEFT',78,-42); frame.subtitle:SetPoint('RIGHT',-18,0)
 local function label(key,y) local l=UI.Text(frame,T(key),'accent'); l:SetPoint('TOPLEFT',20,y); return l end
 label('HQ_MAIN_QUESTION',-82)
 frame.isMain=UI.Check(frame,T('HQ_IS_MAIN'),function() return active() and choice.main==OH.playerName end,function(value) if not active() then return end; choice.main=value and OH.playerName or nil; frame.isMain:Refresh(); frame.twinkOf:SetText(mainText()) end); frame.isMain:SetPoint('TOPLEFT',20,-104)
 frame.twinkOf=UI.FlatButton(frame,T('HQ_SELECT_MAIN'),215,24,function(self)
  if not active() then return end; local oldContext,oldChoice=context,choice
  UI.OpenMainPicker(OH.playerName,function() local names={}; for _,name in ipairs(OH.Players:AccountChars()) do if name~=OH.playerName then names[#names+1]=name end end; return names end,choice.main~=OH.playerName and choice.main or nil,function(value)
   if not active() or oldContext~=context or oldChoice~=choice or not frame:IsShown() then return end; choice.main=value; frame.isMain:Refresh(); self:SetText(mainText())
  end,false,false)
 end); frame.twinkOf:SetPoint('TOPRIGHT',-20,-105)
 label('HQ_ROLE_QUESTION',-145); frame.roles={}
 for i,role in ipairs(OH.Profile.ROLES) do local check=UI.Check(frame,OH.Profile:RoleIcon(role.key,14)..' '..T(role.label),function() return active() and choice.role==role.key end,function(value) if not active() then return end; choice.role=value and role.key or nil; for _,other in pairs(frame.roles) do other:Refresh() end end); check:SetPoint('TOPLEFT',20+(i-1)*155,-166); frame.roles[role.key]=check end
 label('HQ_PROFILE_COMMENT',-207); frame.comment=UI.Edit(frame,468,80); frame.comment:SetPoint('TOPLEFT',26,-230)
 frame.profile=UI.Check(frame,T('HQ_SHARE_PROFILE'),function() return active() and choice.profile end,function(v) if active() then choice.profile=v end end); frame.profile:SetPoint('TOPLEFT',20,-267)
 frame.share=UI.Check(frame,T('HQ_SHARE_POSITION'),function() return active() and choice.share end,function(v) if active() then choice.share=v end end); frame.share:SetPoint('TOPLEFT',20,-296)
 local note=UI.Text(frame,T('HQ_PRIVACY_HINT'),'muted'); note:SetPoint('TOPLEFT',20,-326); note:SetPoint('RIGHT',-20,0); note:SetWordWrap(true)
 frame.status=UI.Text(frame,'','accent'); frame.status:SetPoint('BOTTOMLEFT',20,19); frame.status:SetWidth(235)
 local done=UI.FlatButton(frame,T('HQ_SAVE_SETUP'),135,27,function()
  if not active() then frame:Hide(); return end
  if choice.main and not OH.Players:SetMyMain(choice.main) then frame.status:SetText(T('HQ_INVALID_MAIN')); return end
  OH.settings.privacy.profile=choice.profile==true; OH.Profile:SetOwn({c=frame.comment:GetText() or '',r=choice.role or ''})
  OH.settings.map.share=choice.share==true; OH.Map:SettingsChanged(); OH.charDB.wizardDone=true; deferred=true; frame:Hide(); U.Print(T('HQ_SETUP_DONE'))
 end); done:SetPoint('BOTTOMRIGHT',-20,15)
 local later=UI.FlatButton(frame,T('HQ_LATER'),105,27,function() deferred=true; frame:Hide() end); later:SetPoint('RIGHT',done,'LEFT',-8,0)
 frame:Hide()
end
function Wizard:Open(force)
 if not OH.guild or (not force and (OH.charDB.wizardDone or deferred)) then return end
 if (InCombatLockdown and InCombatLockdown()) or (not force and UI.HasEditingFocus()) then
  if not waiting then local key=OH.guildKey; waiting=true; OH.After(10,function() waiting=false; if OH.guildKey==key then Wizard:Open(force) end end) end; return
 end
 if not frame then create() end
 if frame:IsShown() and context==OH.guildKey then return end
 local own=OH.Profile:Own(); context=OH.guildKey
 choice={main=OH.Players:MyMain(),role=own.r,share=OH.settings.map.share==true,profile=OH.settings.privacy.profile==true}
 frame.emblem:SetTexture(UI:EmblemTexture()); frame.title:SetText(T('HQ_WELCOME')); frame.subtitle:SetText(OH.Guild.name or ''); frame.status:SetText(''); frame.twinkOf:SetText(mainText()); frame.comment:SetText(own.c or ''); frame.isMain:Refresh(); frame.share:Refresh(); frame.profile:Refresh(); for _,check in pairs(frame.roles) do check:Refresh() end; frame:Show()
end
function Wizard:OnGuildReady() deferred=false; local key=OH.guildKey; OH.After(12,function() if OH.guildKey==key then Wizard:Open(false) end end) end
function Wizard:OnGuildLeft() context=nil; choice=nil; if frame then frame:Hide(); frame.comment:SetText('') end end
