-- Real list allocation and reuse with offline mock frames.
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local W={}; local allocated=0
local function widget() allocated=allocated+1; return setmetatable({height=204,shown=true,width=500,offset=0}, {__index=W}) end
function CreateFrame() return widget() end
function W:CreateTexture() return widget() end
function W:CreateFontString() return widget() end
function W:SetHeight(h) self.height=h end
function W:GetHeight() return self.height end
function W:GetWidth() return self.width end
function W:SetSize(w,h) self.width=w; self.height=h end
function W:SetWidth(w) self.width=w end
function W:SetShown(v) self.shown=v end
function W:Show() self.shown=true end
function W:Hide() self.shown=false end
function W:SetText(t) self.text=t end
function W:SetScript(k,f) self[k]=f end
function W:SetVerticalScroll(v) self.scroll=v end
for _,k in ipairs({'SetPoint','ClearAllPoints','SetTexture','SetTexCoord','SetHighlightTexture','SetAllPoints','SetJustifyH','SetWordWrap','RegisterForClicks','SetBlendMode','SetColorTexture'}) do W[k]=function() end end
function FauxScrollFrame_GetOffset(f) return f.offset end
function FauxScrollFrame_SetOffset(f,v) f.offset=v end
function FauxScrollFrame_Update(f,total,visible) f.total=total; f.visible=visible end
local OH={Util={}}; assert(loadfile('UI/Widgets.lua'))('Ordenshalle',OH)
local L=OH.UI.List(widget(),{columns={{key='name',title='Name',width=100,sort=false}},identity=function(x) return x.name end,render=function(row,x) row.cells.name:SetText(x.name) end})
L:Layout(); eq(L.visibleRows,10,'viewport'); eq(#L.rows,0,'empty view allocates no rows'); local initial=allocated
local a,b,c={name='A'},{name='B'},{name='C'}; L:SetItems({a,b,c}); eq(#L.rows,3,'only actual entries allocated'); eq(L.rows[3].item,c,'third item rendered'); eq(L.rows[1].cells.name.text,'A','actual renderer'); eq(allocated>initial,true,'objects created when needed'); local row=L.rows[1]; local peak=allocated
L:Select('B'); eq(L.rows[2].selected.shown,true,'selection'); L:SetItems({c}); eq(allocated,peak,'no allocation on shrink'); eq(row.item,c,'first row reused'); eq(L.rows[2].item,nil,'unused item released'); eq(L.rows[2].shown,false,'unused row hidden'); L:SetItems({}); eq(row.item,nil,'empty list releases item'); eq(row.shown,false,'empty list hides row')
local items={}; for i=1,20 do items[i]={name=tostring(i)} end; L:SetItems(items); eq(#L.rows,10,'capped by viewport'); eq(L.rows[1],row,'existing row reused'); L.scroll.offset=10; L:Update(); eq(row.item,items[11],'scroll uses pooled rows'); local peak2=allocated; L.frame:SetHeight(60); L:Layout(); eq(L.visibleRows,2,'resize small'); eq(L.rows[3].item,nil,'resize releases hidden item'); eq(L.rows[3].shown,false,'resize hides excess'); L.frame:SetHeight(204); L:Layout(); eq(#L.rows,10,'resize reuses row pool'); eq(allocated,peak2,'resize allocates nothing')
print('PASS: '..count..' memory UI assertions')
