-- Shared scrollable chooser for officer links, wizard and own account settings.
local _, OH=...
local T = OH.T or function(key) return key end
local UI,Util=OH.UI,OH.Util
local frame,list,search,classButton,caption,status,save,selfButton,resetButton
local state
local function refresh()
    if not state or not frame:IsShown() then return end
    if OH.guildKey~=state.guild then frame:Hide() return end
    local query=Util.SearchKey(Util.Trim(search:GetText() or ""))
    local rows={}
    for _,name in ipairs(state.names()) do
        local m=OH.Roster:Get(name) or OH.db.chars[name] or {}
        local class=m.classFile or m.class or "?"
        if (state.class=="*" or state.class==class) and Util.Contains(name,query) then
            rows[#rows+1]={name=name,class=class,level=m.level or 0}
        end
    end
    table.sort(rows,function(a,b) return Util.Lower(a.name)<Util.Lower(b.name) end)
    list:SetItems(rows)
    list:Select(state.selected)
    caption:SetText(#rows.." "..T("Charaktere").." · "..T("Auswahl")..": "..(state.selected and Util.ShortName(state.selected) or "–"))
    save:SetEnabled(state.selected~=nil)
end
local function submit(value)
    if not state or state.guild~=OH.guildKey then return end
    local callback=state.callback
    if callback(value)~=false then frame:Hide() end
end
local function create()
    frame=CreateFrame("Frame","OrdenshalleMainPicker",UIParent,"ButtonFrameTemplate")
    frame:SetSize(490,410)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",frame.StartMoving)
    frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(frame) end
    if frame.SetTitle then frame:SetTitle(T("HQ_SELECT_MAIN")) end
    tinsert(UISpecialFrames,"OrdenshalleMainPicker")
    local parent=frame.Inset or frame
    status=UI.Label(parent,"", "GameFontNormalSmall")
    status:SetPoint("TOPLEFT",12,-9) status:SetPoint("RIGHT",-12,0) status:SetWordWrap(true)
    search=UI.Search(parent,240,refresh) search:SetPoint("TOPLEFT",12,-42)
    classButton=UI.Button(parent,T("Alle Klassen"),170,function(owner)
        UI.ChoiceMenu(owner,T("Klasse"),OH.Specialization:ClassChoices(),function() return state.class end,function(v)
            state.class=v owner:SetText(v=="*" and T("Alle Klassen") or OH.Specialization:ClassLabel(v)) refresh()
        end)
    end)
    classButton:SetPoint("LEFT",search,"RIGHT",8,0)
    list=UI.List(parent,{identity=function(r) return r.name end,columns={
        {key="name",title=T("Charakter"),width=220,sort=function(a,b) return a.name<b.name end},
        {key="class",title=T("Klasse"),width=135,sort=function(a,b) return a.class<b.class end},
        {key="level",title="Lvl",width=50,sort=function(a,b) return a.level<b.level end}},
        render=function(row,r)
            row.cells.name:SetText(Util.ClassColored(Util.ShortName(r.name),r.class))
            row.cells.class:SetText(OH.Specialization:ClassLabel(r.class)) row.cells.level:SetText(r.level)
        end,onClick=function(r) state.selected=r.name refresh() end})
    list:SetPoint("TOPLEFT",parent,"TOPLEFT",8,-70) list:SetPoint("BOTTOMRIGHT",parent,"BOTTOMRIGHT",-8,56)
    caption=UI.Label(parent,"") caption:SetPoint("BOTTOMLEFT",12,31)
    selfButton=UI.Button(parent,T("Als Main festlegen"),145,function() submit(state.subject) end)
    selfButton:SetPoint("BOTTOMLEFT",8,5)
    resetButton=UI.Button(parent,T("Automatisch"),105,function() submit(nil) end)
    resetButton:SetPoint("LEFT",selfButton,"RIGHT",4,0)
    save=UI.Button(parent,T("Speichern"),115,function() if state.selected then submit(state.selected) end end)
    save:SetPoint("BOTTOMRIGHT",-8,5)
    frame:Hide()
end
function UI.OpenMainPicker(subject,names,current,callback,officer,allowSelf)
    if not OH.guild then return end
    if not frame then create() end
    state={subject=subject,names=names,selected=current,callback=callback,guild=OH.guildKey,class="*"}
    status:SetText(Util.ShortName(subject).."\n"..T("I18N_CURRENT")..": "..(current and Util.ShortName(current) or "–"))
    selfButton:SetShown(allowSelf~=false) resetButton:SetShown(officer==true)
    classButton:SetText(T("Alle Klassen")) search:SetText("")
    frame:Show() list:Layout() refresh()
end
function UI.OpenOfficerMainPicker(name)
    if not OH.Permissions:Me("links") then return end
    UI.OpenMainPicker(name,function()
        local names={}
        for _,g in ipairs(OH.Players:All()) do if g.main~=name then names[#names+1]=g.main end end
        return names
    end,OH.Players:MainOf(name),function(v) return OH.Players:SetOfficerLink(name,v) end,true,true)
end
OH:Listen("ROSTER_UPDATED",refresh)
OH:Listen("PLAYERS_UPDATED",refresh)
OH:Listen("GUILD_LEFT",function() if frame then frame:Hide() end end)
