-- Offline rename regression checks. Run from add-on directory.
local OH={}
function CreateFrame() return {SetScript=function() end, RegisterEvent=function() end} end
C_AddOns={GetAddOnMetadata=function(addon,key) assert(addon=='Ordenshalle'); return '1.0.1' end}
local function loadModule(p) assert(loadfile(p))('Ordenshalle',OH) end
loadModule('Core/Init.lua')
loadModule('Core/Util.lua')
loadModule('Core/Maintenance.lua')
local count=0
local function check(x,label) assert(x,label); count=count+1 end
check(_G.Ordenshalle==OH,'global namespace')
check(OH.name=='Ordenshalle' and OH.version=='1.0.1','metadata')
check(OH.media=='Interface\\AddOns\\Ordenshalle\\Media\\','media path')
local old={schema=3,guilds={demo={records={test={v=3}}}},mains={demo='Main'}}
local char={example=true}
GildenhalleDB=old GildenhalleCharDB=char
OH:InitDB()
check(OrdenshalleDB==old and OH.db==old,'account migration')
check(OrdenshalleCharDB==char and OH.charDB==char,'character migration')
check(GildenhalleDB==nil and GildenhalleCharDB==nil,'old globals cleared')
GildenhalleDB={schema=3} GildenhalleCharDB={example=false}
OH:InitDB()
check(OH.db==old and OH.charDB==char,'new data takes precedence')
OrdenshalleDB=nil OrdenshalleCharDB=nil OH:InitDB()
check(OH.db.schema==3 and type(OH.charDB)=='table','fresh installation')
OH.UI={} SlashCmdList={}
loadModule('UI/Main.lua')
check(SLASH_ORDENSHALLE1=='/oh' and SLASH_ORDENSHALLE3=='/gh','slash aliases')
local opened=false OH.UI.Toggle=function() opened=true end
SlashCmdList.ORDENSHALLE('')
check(opened,'slash command dispatch')
check(OH.UI:EmblemTexture()=='Interface\\AddOns\\Ordenshalle\\Media\\Emblems\\ewiges-wappen.tga','emblem path')
local browserCalls=0 OH.UI.OpenDungeonBrowser=function() browserCalls=browserCalls+1 end
for _,command in ipairs({'dungeon','dungeons','browser','gruppe'}) do SlashCmdList.ORDENSHALLE(command) end
check(browserCalls==4,'all browser commands dispatch to same entry point')
local quickText OH.GroupSearch={Send=function(_,text) quickText=text end}
SlashCmdList.ORDENSHALLE('gruppe Scholomance')
check(quickText=='Scholomance' and browserCalls==4,'quick search remains intact')
print('PASS: '..count..' rename / command assertions')
