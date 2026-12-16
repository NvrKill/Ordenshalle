-- Regression test for actual widget factories and shared focus protection.
-- Mock deliberately drops keyboard focus if a focused field or ancestor is hidden.
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={Util={},guildKey='Guild',guild={},playerName='Officer'}
local queue,focused={},nil
function OH.After(_,fn) queue[#queue+1]=fn end
function OH.Debounce(_,_,fn) queue[#queue+1]=fn end
function OH.SafeCall(fn,...) fn(...); return true end
local function tick() local jobs=queue; queue={}; for _,fn in ipairs(jobs) do fn() end end
local W={}; local widgets={}
local function widget(parent)
 local f=setmetatable({parent=parent,shown=true,scripts={},text='',cursor=0,visibilityCalls=0},{__index=W}); widgets[#widgets+1]=f; return f
end
function W:GetParent() return self.parent end
function W:IsShown() return self.shown end
function W:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function W:HookScript(k,f) self.scripts[k]=self.scripts[k] or {}; table.insert(self.scripts[k],f) end
function W:SetScript(k,f) self.scripts[k]={f} end
function W:Run(k,...) for _,f in ipairs(self.scripts[k] or {}) do f(self,...) end end
function W:SetText(t) self.text=t; self:Run('OnTextChanged',true) end
function W:GetText() return self.text end
function W:HasFocus() return focused==self end
function W:ClearFocus() if focused==self then focused=nil; self:Run('OnEditFocusLost') end end
function W:SetFocus() if focused then focused:ClearFocus() end; focused=self end
function W:SetShown(v)
 self.visibilityCalls=self.visibilityCalls+1; self.shown=v
 if focused and not focused:IsVisible() then focused:ClearFocus() end
 if not v then self:Run('OnHide') end
end
function W:Hide() self:SetShown(false) end
function W:Show() self:SetShown(true) end
for _,k in ipairs({'SetSize','SetWidth','SetAutoFocus','SetMaxBytes','SetFontObject'}) do W[k]=function() end end
function CreateFrame(kind,_,parent,template)
 local f=widget(parent)
 if template=='InputScrollFrameTemplate' then f.EditBox=widget(f); f.CharCount=widget(f) end
 return f
end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('UI/Widgets.lua'); load('UI/Focus.lua'); local UI=OH.UI
local panel,other=widget(),widget()
local a=UI.Edit(panel,100,80); local scroll,b=UI.MultiEdit(panel,100,60,400)
local searchText; local search=UI.Search(panel,100,function(t) searchText=t end)
local unrelated=UI.Edit(other,100,80)
local state='allowed'; local function context() return state end
local refreshed=0; local latest=0
local function redraw() refreshed=refreshed+1; UI.SetInputShown(a,true); UI.SetInputShown(scroll,true); latest=refreshed end
UI.RefreshInputScope(panel,redraw,context,true); eq(refreshed,1,'initial draw')
a:SetText('Änderung – draft'); a.cursor=4; a:SetFocus(); eq(UI.HasEditingFocus(panel),true,'single-line registered'); eq(UI.HasEditingFocus(other),false,'scope isolated')
for i=1,30 do UI.RefreshInputScope(panel,redraw,context,false) end
 eq(refreshed,1,'30 events coalesced'); eq(a:HasFocus(),true,'focus retained'); eq(a:GetText(),'Änderung – draft','text retained'); eq(a.cursor,4,'cursor retained'); eq(#queue,0,'no polling while typing')
 b:SetFocus(); tick(); eq(refreshed,1,'focus transfer does not flush prematurely'); eq(UI.HasEditingFocus(panel),true,'multiline registered')
 b:SetText('first line\nsecond line'); b:ClearFocus(); tick(); eq(refreshed,2,'one flush after typing ends'); eq(b:GetText(),'first line\nsecond line','multiline retained'); eq(b:HasFocus(),false,'does not steal focus back'); eq(#queue,0,'no refresh loop')
 search:SetFocus(); search:SetText('Paladin'); UI.RefreshInputScope(panel,redraw,context,false); tick(); eq(searchText,'Paladin','search remains interactive'); eq(refreshed,2,'background held during search'); eq(search:HasFocus(),true,'search focused')
 unrelated:SetFocus(); tick(); eq(refreshed,3,'other scope does not block refresh'); eq(unrelated:HasFocus(),true,'other input not disturbed')
 a:SetFocus(); UI.RefreshInputScope(panel,redraw,context,false); state='revoked'; local function denied() refreshed=refreshed+1; UI.SetInputShown(a,false) end
 UI.RefreshInputScope(panel,denied,context,false); eq(refreshed,4,'rights change not deferred'); eq(a:HasFocus(),false,'revoked input loses focus'); tick(); eq(refreshed,4,'old queued callback discarded')
 UI.SetInputShown(a,true); a:SetFocus(); state='allowed'; UI.RefreshInputScope(panel,redraw,context,true); UI.RefreshInputScope(panel,redraw,context,false); UI.CancelInputRefresh(panel); panel:Hide(); tick(); eq(refreshed,5,'closed panel has no stale refresh')
 panel:Show(); a:SetFocus(); UI.RefreshInputScope(panel,redraw,context,true); UI.RefreshInputScope(panel,redraw,context,false); local calls=a.visibilityCalls; UI.SetInputShown(a,true); eq(a.visibilityCalls,calls,'no redundant visibility call'); eq(a:HasFocus(),true,'unchanged visibility retains focus'); UI.RefreshInputScope(panel,redraw,context,true); eq(refreshed,7,'explicit user action immediate'); a:ClearFocus(); tick(); eq(refreshed,7,'explicit action cancels deferred refresh')
 -- Data changes can continue while presentation is deferred; only latest callback runs.
 a:SetFocus(); local seen; for i=1,10 do local revision=i; UI.RefreshInputScope(panel,function() seen=revision end,context,false) end
 eq(seen,nil,'no presentation before release'); a:ClearFocus(); tick(); eq(seen,10,'latest queued callback only')
 -- Hidden windows cannot retain pending jobs.
 a:SetFocus(); UI.RefreshInputScope(panel,redraw,context,false); panel:Hide(); tick(); eq(refreshed,7,'hidden scope skipped'); eq(UI.HasEditingFocus(panel),false,'hidden input not considered')
 -- The actual context signature distinguishes effective changes from ordinary events.
 local before=UI.InputContext(); OH.guildKey='Other'; eq(UI.InputContext()==before,false,'guild context changes'); OH.guildKey='Guild'; eq(UI.InputContext(),before,'stable context')
 print('PASS: '..count..' shared focus assertions')
