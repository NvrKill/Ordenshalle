-- Shared presentation primitives. Settings are local to the character, never synced.
local _, OH = ...
local UI = OH.UI
local T = OH.T or function(k) return k end
UI.Themes = {
 modern={bg={.055,.065,.08,1}, panel={.09,.105,.13,1}, raised={.13,.15,.18,1}, accent={.91,.76,.45,1}, muted={.67,.70,.75,1}, text={.93,.94,.96,1}, border={.23,.25,.29,1}, selected={.28,.22,.13,1}},
 classic={bg={.10,.075,.045,1}, panel={.15,.11,.07,1}, raised={.23,.17,.10,1}, accent={1,.79,.38,1}, muted={.78,.68,.52,1}, text={.96,.89,.76,1}, border={.42,.30,.15,1}, selected={.36,.25,.12,1}},
 alliance={bg={.04,.075,.14,1}, panel={.065,.12,.21,1}, raised={.105,.18,.29,1}, accent={.96,.77,.39,1}, muted={.64,.74,.87,1}, text={.92,.96,1,1}, border={.20,.33,.50,1}, selected={.18,.29,.45,1}},
 horde={bg={.115,.045,.055,1}, panel={.18,.07,.08,1}, raised={.26,.105,.12,1}, accent={1,.51,.36,1}, muted={.80,.65,.63,1}, text={.98,.91,.89,1}, border={.43,.19,.19,1}, selected={.40,.15,.13,1}},
}
UI.ThemeChoices={{value='modern',label='Modern Dark'},{value='classic',label='Classic Warcraft'},{value='alliance',label='Alliance'},{value='horde',label='Horde'},{value='auto',label='Automatisch'}}
local function clamp(v,lo,hi,default)
 v=tonumber(v); if not v or v~=v or v==math.huge or v==-math.huge then v=default end
 return math.max(lo,math.min(hi,v))
end
UI.Clamp=clamp
UI.MIN_WIDTH,UI.MIN_HEIGHT,UI.MAX_WIDTH,UI.MAX_HEIGHT=1220,660,1800,1000
function UI:Appearance()
 local db=OH.charDB or {}
 if type(db.appearance)~='table' then db.appearance={} end
 local p=db.appearance
 if not self.Themes[p.theme] and p.theme~='auto' then p.theme='modern' end
 p.scale=clamp(p.scale,.65,1.3,1)
 p.width=clamp(p.width,self.MIN_WIDTH,self.MAX_WIDTH,1280)
 p.height=clamp(p.height,self.MIN_HEIGHT,self.MAX_HEIGHT,690)
 p.sidebar=p.sidebar==true; p.locked=p.locked==true; p.hideCombat=p.hideCombat==true
 p.remember=p.remember~=false
 return p
end
function UI:Theme()
 local k=self:Appearance().theme
 if k=='auto' then k=(UnitFactionGroup and UnitFactionGroup('player')=='Horde') and 'horde' or 'alliance' end
 return self.Themes[k] or self.Themes.modern
end
local bindings=setmetatable({}, {__mode='k'})
function UI:Tint(object, key, kind)
 local binding=bindings[object]
 if binding then binding.key=key; binding.kind=kind
 else bindings[object]={key=key,kind=kind} end
 local c=self:Theme()[key]
 if kind=='text' then object:SetTextColor(c[1],c[2],c[3],c[4])
 elseif kind=='backdrop' then object:SetBackdropColor(c[1],c[2],c[3],c[4])
 elseif kind=='border' then object:SetBackdropBorderColor(c[1],c[2],c[3],c[4])
 else object:SetColorTexture(c[1],c[2],c[3],c[4]) end
 return object
end
function UI:ApplyTheme()
 for obj,b in pairs(bindings) do self:Tint(obj,b.key,b.kind) end
end
function UI.Surface(parent,key,layer)
 local t=parent:CreateTexture(nil,layer or 'BACKGROUND'); t:SetAllPoints(parent)
 return UI:Tint(t,key or 'panel')
end
function UI.Line(parent,key)
 return UI:Tint(parent:CreateTexture(nil,'ARTWORK'),key or 'border')
end
function UI.Text(parent,text,key,font)
 local l=UI.Label(parent,text,font or 'GameFontHighlightSmall'); return UI:Tint(l,key or 'text','text')
end
function UI.FlatButton(parent,text,width,height,callback)
 local b=CreateFrame('Button',nil,parent); b:SetSize(width or 110,height or 28)
 b.bg=UI.Surface(b,'raised'); b.label=UI.Text(b,text,'text'); b.label:SetPoint('LEFT',9,0); b.label:SetPoint('RIGHT',-9,0); b.label:SetJustifyH('CENTER'); b.label:SetWordWrap(false)
 function b:SetText(s) self.label:SetText(s) end
 function b:GetText() return self.label:GetText() end
 function b:SetSelected(v) self.selected=v; UI:Tint(self.bg,v and 'selected' or 'raised'); UI:Tint(self.label,v and 'accent' or 'text','text') end
 local hover=b:CreateTexture(nil,'HIGHLIGHT'); hover:SetAllPoints(); hover:SetColorTexture(1,1,1,.07)
 b:SetScript('OnClick',function(self) OH.SafeCall(callback,self) end)
 return b
end
function UI:FitScale(w,h,sw,sh,requested)
 return math.min(requested,math.max(.1,(sw-36)/w),math.max(.1,(sh-36)/h))
end
