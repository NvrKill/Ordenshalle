-- On-demand diagnostic cards. No background polling or changes to profiling CVars.
local _,OH=...
local UI,T=OH.UI,OH.T
local diagnosticFrame,diagnosticEdit
function UI.OpenDiagnostics()
 if not OH.Quality or not OH.Quality.DiagnosticsReport then return end
 if not diagnosticFrame then
  diagnosticFrame=CreateFrame('Frame','OrdenshalleDiagnostics',UIParent,'ButtonFrameTemplate')
  diagnosticFrame:SetSize(610,430); diagnosticFrame:SetPoint('CENTER'); diagnosticFrame:SetFrameStrata('DIALOG'); diagnosticFrame:SetClampedToScreen(true)
  if diagnosticFrame.SetTitle then diagnosticFrame:SetTitle(T('QA_TITLE')) end
  if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(diagnosticFrame) end
  if UISpecialFrames then table.insert(UISpecialFrames,'OrdenshalleDiagnostics') end
  local parent=diagnosticFrame.Inset or diagnosticFrame
  local hint=UI.Label(parent,T('I18N_DIAG_HINT'),'GameFontHighlightSmall'); hint:SetPoint('TOPLEFT',10,-12); hint:SetPoint('RIGHT',-10,0); hint:SetWordWrap(true)
  local scroll,edit=UI.MultiEdit(parent,560,310,8192); scroll:SetPoint('TOPLEFT',10,-48); scroll:SetPoint('BOTTOMRIGHT',-12,12); diagnosticEdit=edit
  diagnosticFrame:HookScript('OnHide',function() diagnosticEdit:ClearFocus(); diagnosticEdit:SetText('') end)
 end
 diagnosticFrame:Show(); diagnosticEdit:SetText(OH.Quality:DiagnosticsReport()); diagnosticEdit:SetFocus(); diagnosticEdit:HighlightText()
end
UI:RegisterTab({name='quality',label='QA_TITLE',build=function(panel)
 local rows={}; local sampled=false; local cards={{'HQ_MEMORY','memoryKB'},{'HQ_ERRORS','errors'},{'HQ_MESSAGES','messages'},{'HQ_CHUNKS','chunks'},{'HQ_BUFFERS','buffers'},{'HQ_SENT','sent'},{'HQ_RECEIVED','received'},{'HQ_DROPPED','dropped'},{'HQ_THROTTLED','throttled'},{'HQ_TIMERS','scheduled'},{'HQ_CANCELLED','cancelled'},{'HQ_EXECUTED','executed'}}
 local title=UI.Text(panel,T('QA_TITLE'),'accent','GameFontNormalLarge'); title:SetPoint('TOPLEFT',10,-12)
 local hint=UI.Text(panel,T('HQ_QA_HINT'),'muted'); hint:SetPoint('TOPLEFT',10,-38); hint:SetPoint('RIGHT',-10,0); hint:SetWordWrap(true)
 local refresh=UI.FlatButton(panel,T('Aktualisieren'),135,26,function() panel.refresh(true) end); refresh:SetPoint('TOPLEFT',10,-76)
 local back=UI.FlatButton(panel,T('Sync'),135,26,function() UI:SelectTabByName('sync') end); back:SetPoint('LEFT',refresh,'RIGHT',8,0)
 local print=UI.FlatButton(panel,T('HQ_PRINT'),150,26,function() OH.Quality:Print() end); print:SetPoint('LEFT',back,'RIGHT',8,0)
 local copy=UI.FlatButton(panel,T('I18N_DIAG_COPY'),260,26,function() UI.OpenDiagnostics() end); copy:SetPoint('LEFT',print,'RIGHT',8,0)
 for i,d in ipairs(cards) do
  local card=CreateFrame('Frame',nil,panel); card:SetSize(290,75); card:SetPoint('TOPLEFT',10+((i-1)%3)*300,-116-math.floor((i-1)/3)*82); UI.Surface(card,'panel')
  local label=UI.Text(card,T(d[1]),'muted'); label:SetPoint('TOPLEFT',10,-10); label:SetPoint('RIGHT',-10,0); label:SetWordWrap(false)
  local value=UI.Text(card,'–','accent','GameFontNormalLarge'); value:SetPoint('TOPLEFT',10,-34); rows[i]=value
 end
 panel.refresh=function(force)
  if sampled and not force then return end
  sampled=true
  local r=OH.Quality:Report()
  hint:SetText(T('HQ_QA_HINT')..(r.panels and ('\n'..string.format(T('QA_PANELS'),r.panels,r.totalPanels)) or ''))
  for i,d in ipairs(cards) do local value=r[d[2]]; rows[i]:SetText(value==nil and '–' or d[2]=='memoryKB' and OH.Util.Decimal(value,1)..' KiB' or tostring(value)) end
 end
end,refresh=function(panel) panel.refresh() end})
