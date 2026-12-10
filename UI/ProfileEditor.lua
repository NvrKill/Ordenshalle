-- Ordenshalle: edit your own profile card.
local _, OH = ...
local T = OH.T or function(key) return key end
local UI = OH.UI
local Util = OH.Util
local Editor = OH:NewModule("ProfileEditor")

local frame
local fields = {}
local roleChecks = {}
local selectedRole

local function setRole(role)
    selectedRole = role
    for key, check in pairs(roleChecks) do check:SetChecked(key == role) end
end

local function create()
    frame = CreateFrame("Frame", "OrdenshalleProfileEditor", UIParent, "ButtonFrameTemplate")
    frame:SetSize(460, 650)
    frame:SetPoint("CENTER", 120, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(frame) end
    if frame.SetTitle then frame:SetTitle(T("Mein Profil")) end
    if frame.SetPortraitTextureRaw then frame:SetPortraitTextureRaw(UI:EmblemTexture()) end
    tinsert(UISpecialFrames, "OrdenshalleProfileEditor")

    local parent = frame.Inset or frame
    local y = -10
    local hint = UI.Label(parent, "Das sieht die ganze Gilde. Kurzkommentar, Rolle und Status gelten nur für diesen Charakter, der Rest für alle deine Charaktere.", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y)
    hint:SetPoint("RIGHT", parent, "RIGHT", -12, 0)
    hint:SetWordWrap(true)
    y = y - 34

    local function addField(field)
        local label = UI.Label(parent, field.label, "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, y)
        if field.multiline then
            local scroll, edit = UI.MultiEdit(parent, 400, 64, field.max)
            scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y - 16)
            fields[field.key] = edit
            y = y - 90
        else
            local edit = UI.Edit(parent, 400, field.max)
            edit:SetPoint("TOPLEFT", parent, "TOPLEFT", 20, y - 14)
            if field.hint and edit.Instructions then edit.Instructions:SetText(field.hint) end
            if field.hint then UI.Tooltip(edit, field.label, field.hint) end
            fields[field.key] = edit
            y = y - 40
        end
    end

    for _, field in ipairs(OH.Profile.CHAR_FIELDS) do addField(field) end

    local roleLabel=UI.Label(parent,T("Rolle (automatisch oder manuell)"),"GameFontNormalSmall")
    roleLabel:SetPoint("TOPLEFT",14,y)
    frame.roleButton=UI.Button(parent,T("Automatisch"),170,function(owner)
        local choices={{label=T("Automatisch"),value=""}}
        for _,r in ipairs(OH.Specialization.ROLE_ORDER) do if r~="?" then choices[#choices+1]={label=T(OH.Specialization.ROLE_LABELS[r]),value=r} end end
        UI.ChoiceMenu(owner,T("Rolle"),choices,function() return selectedRole or "" end,function(v)
            setRole(v~="" and v or nil) owner:SetText(T(OH.Specialization.ROLE_LABELS[v]) or T("Automatisch"))
        end)
    end) frame.roleButton:SetPoint("TOPLEFT",18,y-16)
    frame.specButton=UI.Button(parent,T("Skillung: Automatisch"),205,function(owner)
        local class=select(2,UnitClass("player"))
        local choices={{label=T("Automatisch"),value=0}}
        for i=1,3 do choices[#choices+1]={label=OH.Specialization:SpecLabel(class,i),value=i} end
        UI.ChoiceMenu(owner,T("Skillung"),choices,function() return frame.spec or 0 end,function(v)
            frame.spec=v owner:SetText(T("Skillung")..": "..(v==0 and T("Automatisch") or OH.Specialization:SpecLabel(class,v)))
        end)
    end) frame.specButton:SetPoint("LEFT",frame.roleButton,"RIGHT",8,0)
    y=y-42
    frame.readyCheck=UI.Check(parent,T("Raidbereit (Selbstauskunft)"),function() return frame.ready end,function(v) frame.ready=v end)
    frame.readyCheck:SetPoint("TOPLEFT",14,y+3)
    y=y-29

    for _, field in ipairs(OH.Profile.ACCOUNT_FIELDS) do addField(field) end

    local save = UI.Button(frame, SAVE or "Speichern", 110, function()
        local values = {}
        for key, edit in pairs(fields) do values[key] = edit:GetText() or "" end
        values.r = selectedRole or ""
        values.sp=frame.spec or 0
        values.rr=frame.ready or false
        OH.Profile:SetOwn(values)
        Util.Print("Profil gespeichert und mit der Gilde geteilt.")
        frame:Hide()
    end)
    save:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 6)
    local cancel = UI.Button(frame, CANCEL or "Abbrechen", 110, function() frame:Hide() end)
    cancel:SetPoint("RIGHT", save, "LEFT", -6, 0)
end

function Editor:Open()
    if not OH.guild then
        Util.Print("Du bist in keiner Gilde.")
        return
    end
    if not frame then create() end
    local own = OH.Profile:Own()
    for key, edit in pairs(fields) do edit:SetText(own[key] or "") edit:SetCursorPosition(0) end
    setRole(own.r)
    frame.roleButton:SetText(T(OH.Specialization.ROLE_LABELS[own.r]) or T("Automatisch"))
    frame.spec=own.sp or 0
    frame.specButton:SetText(T("Skillung")..": "..(frame.spec==0 and T("Automatisch") or OH.Specialization:SpecLabel(select(2,UnitClass("player")),frame.spec)))
    frame.ready=own.rr==true frame.readyCheck:Refresh()
    frame:Show()
end
