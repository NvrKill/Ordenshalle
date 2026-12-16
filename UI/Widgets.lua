-- Ordenshalle: small UI building blocks on top of Blizzard templates.
local _, OH = ...
local UI = {}
OH.UI = UI
local Util = OH.Util

UI.ROW_HEIGHT = 18
UI.HEADER_HEIGHT = 22

---------------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------------
function UI.Label(parent, text, font, justify)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetText(text or "")
    label:SetJustifyH(justify or "LEFT")
    return label
end

function UI.Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 100, 22)
    button:SetText(text)
    button:SetScript("OnClick", function(self, mouse) OH.SafeCall(onClick, self, mouse) end)
    return button
end

function UI.Check(parent, label, getter, setter, tooltip)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check.Text:SetText(label)
    check.Text:SetFontObject("GameFontHighlightSmall")
    check.Refresh = function(self) self:SetChecked(getter() and true or false) end
    check:SetScript("OnShow", check.Refresh)
    check:SetScript("OnClick", function(self)
        OH.SafeCall(setter, self:GetChecked() and true or false)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
    end)
    if tooltip then
        check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1)
            GameTooltip:AddLine(tooltip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        check:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    check:Refresh()
    return check
end

function UI.Edit(parent, width, maxBytes)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(width, 20)
    edit:SetAutoFocus(false)
    if maxBytes then edit:SetMaxBytes(maxBytes + 1) end
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return UI.TrackInput(edit)
end

function UI.MultiEdit(parent, width, height, maxBytes)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "InputScrollFrameTemplate")
    scroll:SetSize(width, height)
    scroll.EditBox:SetWidth(width - 18)
    scroll.EditBox:SetFontObject("ChatFontNormal")
    if maxBytes then scroll.EditBox:SetMaxBytes(maxBytes + 1) end
    if scroll.CharCount then scroll.CharCount:Hide() end
    return scroll, UI.TrackInput(scroll.EditBox)
end

function UI.Search(parent, width, onChange)
    local box = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
    box:SetSize(width, 20)
    box:HookScript("OnTextChanged", function(self)
        OH.Debounce("UI.search." .. tostring(self), 0.15, function() onChange(self:GetText() or "") end)
    end)
    return UI.TrackInput(box)
end

function UI.Section(parent, text)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetText(text)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetColorTexture(1, 0.82, 0, 0.35)
    line:SetPoint("LEFT", label, "RIGHT", 6, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -8, 0)
    label.line = line
    return label
end

function UI.Tooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Menu with radio-style choices (uses the modern menu system).
function UI.ChoiceMenu(owner, title, choices, current, onPick)
    if not MenuUtil or not MenuUtil.CreateContextMenu then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        if title then root:CreateTitle(title) end
        if #choices>12 and root.SetScrollMode then root:SetScrollMode(260) end
        for _, choice in ipairs(choices) do
            root:CreateRadio(choice.label, function() return choice.value == current() end,
                function() OH.SafeCall(onPick, choice.value) end)
        end
    end)
end

---------------------------------------------------------------------------
-- Classic list: column header tabs, sortable, highlight bar, faux scrolling.
---------------------------------------------------------------------------
local List = {}
List.__index = List

-- columns: { { key, title, width, align, sort = function(a, b) or false } }
-- render(row, item): fill row.cells[key] (FontStrings) / row.icon
function UI.List(parent, opts)
    local list = setmetatable({}, List)
    list.opts = opts
    list.items = {}
    list.rowHeight = opts.rowHeight or UI.ROW_HEIGHT
    list.sortKey = opts.sortKey
    list.sortAsc = opts.sortAsc ~= false

    local frame = CreateFrame("Frame", nil, parent)
    list.frame = frame

    -- Column headers in the style of the classic guild/who window.
    list.headers = {}
    local x = 0
    for _, column in ipairs(opts.columns) do
        local header = CreateFrame("Button", nil, frame)
        header:SetSize(column.width, UI.HEADER_HEIGHT)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
        local left = header:CreateTexture(nil, "BACKGROUND")
        if UI.Tint then UI:Tint(left, "raised") else
            left:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
            left:SetTexCoord(0, 0.078125, 0, 0.59375)
        end
        left:SetSize(5, UI.HEADER_HEIGHT)
        left:SetPoint("TOPLEFT")
        local right = header:CreateTexture(nil, "BACKGROUND")
        if UI.Tint then UI:Tint(right, "raised") else
            right:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
            right:SetTexCoord(0.90625, 0.96875, 0, 0.59375)
        end
        right:SetSize(4, UI.HEADER_HEIGHT)
        right:SetPoint("TOPRIGHT")
        local middle = header:CreateTexture(nil, "BACKGROUND")
        if UI.Tint then UI:Tint(middle, "raised") else
            middle:SetTexture("Interface\\FriendsFrame\\WhoFrame-ColumnTabs")
            middle:SetTexCoord(0.078125, 0.90625, 0, 0.59375)
        end
        middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
        middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
        header:SetHighlightTexture("Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")
        local label = header:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", 8, 0)
        label:SetPoint("RIGHT", -4, 0)
        label:SetJustifyH("LEFT")
        label:SetText(column.title)
        if UI.Tint then UI:Tint(label, "accent", "text") end
        header.label = label
        if column.sort ~= false then
            header:SetScript("OnClick", function()
                if list.sortKey == column.key then list.sortAsc = not list.sortAsc
                else list.sortKey, list.sortAsc = column.key, true end
                PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
                list:Refresh()
            end)
        end
        list.headers[#list.headers + 1] = header
        x = x + column.width - 2
    end
    list.width = x + 2
    list.baseWidths = {}
    for i, column in ipairs(opts.columns) do list.baseWidths[i] = column.width end

    local scroll = CreateFrame("ScrollFrame", nil, frame, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -UI.HEADER_HEIGHT - 2)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 0)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        FauxScrollFrame_OnVerticalScroll(self, offset, list.rowHeight, function() list:Update() end)
    end)
    list.scroll = scroll
    list.rows = {}

    frame:SetScript("OnSizeChanged", function() list:Layout() end)
    return list
end

function List:CreateRow(index)
    local opts = self.opts
    local row = CreateFrame("Button", nil, self.frame)
    row:SetHeight(self.rowHeight)
    row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 2, -UI.HEADER_HEIGHT - 2 - (index - 1) * self.rowHeight)
    row:SetPoint("RIGHT", self.scroll, "RIGHT", 0, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar")
    highlight:SetBlendMode("ADD")
    highlight:SetAllPoints()
    row.selected = row:CreateTexture(nil, "BACKGROUND")
    if UI.Tint then UI:Tint(row.selected,"selected") else
        row.selected:SetTexture("Interface\\FriendsFrame\\UI-FriendsFrame-HighlightBar-Blue")
        row.selected:SetBlendMode("ADD")
    end
    row.selected:SetAllPoints()
    row.selected:Hide()
    row.stripe = row:CreateTexture(nil, "BACKGROUND", nil, -1)
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0)

    row.cells = {}
    local x = 6
    for _, column in ipairs(opts.columns) do
        local cell = row:CreateFontString(nil, "OVERLAY", column.font or "GameFontHighlightSmall")
        cell:SetPoint("LEFT", row, "LEFT", x, 0)
        cell:SetWidth(column.width - 8)
        cell:SetJustifyH(column.align or "LEFT")
        cell:SetWordWrap(false)
        row.cells[column.key] = cell
        x = x + column.width - 2
    end
    row:SetScript("OnClick", function(self, mouse)
        if self.item and opts.onClick then OH.SafeCall(opts.onClick, self.item, mouse, self) end
    end)
    row:SetScript("OnEnter", function(self)
        if self.item and opts.onEnter then OH.SafeCall(opts.onEnter, self.item, self) end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if opts.onRowCreated then opts.onRowCreated(row) end
    self.rows[index] = row
    return row
end

function List:FitColumns()
    if not self.opts.adaptive then return end
    local available=math.floor(self.frame:GetWidth() or 0)-26
    if available<=0 then return end
    local baseTotal=0
    for _,w in ipairs(self.baseWidths) do baseTotal=baseTotal+w-2 end
    local extra=available-baseTotal-2
    -- Keep compact columns stable; distribute extra space across designated text columns.
    local flexible=self.opts.adaptive
    local weight=0
    for _,c in ipairs(self.opts.columns) do if flexible[c.key] then weight=weight+flexible[c.key] end end
    local x=0
    for i,c in ipairs(self.opts.columns) do
        c.width=math.max(35,self.baseWidths[i]+(flexible[c.key] and math.floor(extra*flexible[c.key]/math.max(1,weight)) or 0))
        local h=self.headers[i]; h:ClearAllPoints(); h:SetPoint("TOPLEFT",self.frame,"TOPLEFT",x,0); h:SetWidth(c.width)
        for _,r in ipairs(self.rows) do local cell=r.cells[c.key]; cell:ClearAllPoints(); cell:SetPoint("LEFT",r,"LEFT",x+6,0); cell:SetWidth(c.width-8) end
        x=x+c.width-2
    end
end

function List:Layout()
    self:FitColumns()
    local height = self.frame:GetHeight() - UI.HEADER_HEIGHT - 2
    local count = math.max(1, math.floor(height / self.rowHeight))
    -- Only allocate row frames for actual visible items (not empty slots).
    for i = count + 1, #self.rows do
        self.rows[i].item = nil
        self.rows[i]:Hide()
    end
    self.visibleRows = count
    self:Update()
end

function List:SetItems(items)
    self.items = items or {}
    self:Refresh()
end

function List:Refresh()
    local key = self.sortKey
    if key then
        local column
        for _, c in ipairs(self.opts.columns) do if c.key == key then column = c end end
        local compare = column and column.sort
        if type(compare) == "function" then
            local asc = self.sortAsc
            table.sort(self.items, function(a, b)
                if asc then return compare(a, b) end
                return compare(b, a)
            end)
        end
    end
    self:Update()
end

function List:Update()
    if not self.visibleRows then return end
    local offset = FauxScrollFrame_GetOffset(self.scroll)
    local total = #self.items
    if offset > 0 and offset > total - self.visibleRows then
        offset = math.max(0, total - self.visibleRows)
        FauxScrollFrame_SetOffset(self.scroll, offset)
        self.scroll:SetVerticalScroll(offset * self.rowHeight)
    end
    for i = 1, self.visibleRows do
        local row = self.rows[i]
        local item = self.items[offset + i]
        if item then
            row = row or self:CreateRow(i)
            row.item = item
            row.selected:SetShown(self.selected ~= nil and self.selected == (self.opts.identity and self.opts.identity(item) or item))
            self.opts.render(row, item)
            row:Show()
        elseif row then
            row.item = nil
            row:Hide()
        end
    end
    FauxScrollFrame_Update(self.scroll, total, self.visibleRows, self.rowHeight)
end

function List:Select(identity)
    self.selected = identity
    self:Update()
end

function List:SetPoint(...) self.frame:SetPoint(...) end
function List:SetSize(...) self.frame:SetSize(...) end
