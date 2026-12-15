-- Run from the addon directory with lua or texlua.
local OH={settings={language='auto'}}
local count=0
local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
local client='deDE'
function GetLocale() return client end
load('Core/Localization.lua')
for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then load('Localization/'..entry[1]..'.lua') end end
local seen={}
for _,entry in ipairs(OH.LanguageChoices) do
 local code=entry[1]
 if code~='auto' then
  eq(seen[code],nil,'unique locale '..code); seen[code]=true
  client=code; OH.settings.language='auto'; OH.InitLanguage()
  eq(OH.GetLanguage(),code,'auto '..code)
  for _,key in ipairs({'Mitglieder','Dungeonbrowser','Sprache','Heiler','Krieger','Schutz','Meine Position mit der Gilde teilen','Gruppen finden'}) do
   local value=OH.T(key); eq(type(value),'string',code..' '..key); eq(value~='',true,'nonempty '..code..' '..key)
  end
 end
end
client='frFR'; OH.settings.language='auto'; OH.InitLanguage(); eq(OH.T('Mitglieder'),'Membres','French')
eq(OH.SetLanguage('jaJP'),true,'manual language saved'); eq(OH.GetLanguage(),'frFR','current UI remains consistent until reload'); OH.InitLanguage(); eq(OH.GetLanguage(),'jaJP','manual overrides client'); eq(OH.T('Mitglieder'),'メンバー','Japanese')
local bankKey='Kein Bestand. Bank öffnen; nur freigegebene Fächer werden geteilt.'
local bankJA=OH.Locales.jaJP[bankKey]
eq(OH.T(bankKey),'在庫なし。銀行を開いてください。共有済みタブのみ同期されます。','Japanese bank message')
OH.Locales.jaJP[bankKey]=nil
eq(OH.T(bankKey),OH.Locales.enUS[bankKey],'English fallback with simulated missing key')
OH.Locales.jaJP[bankKey]=bankJA
eq(OH.SetLanguage('noSuchLocale'),false,'invalid locale rejected'); eq(OH.SetLanguage(nil),false,'nil rejected')
eq(OH.SetLanguage('auto'),true,'restore automatic'); client='unknown'; OH.InitLanguage(); eq(OH.GetLanguage(),'enUS','unknown client falls back'); eq(OH.T('Mitglieder'),'Members','English fallback')
OH.settings.language='esMX'; OH.InitLanguage(); eq(OH.T('Mitglieder'),'Miembros','regional fallback'); eq(OH.T('Dungeonbrowser'),'Buscador de calabozos','regional override')
OH.settings.language='enGB'; OH.InitLanguage(); eq(OH.T('Mitglieder'),'Members','English regional fallback'); eq(OH.T('untranslated test string'),'untranslated test string','source fallback'); eq(OH.T(42),42,'numeric pass-through'); eq(OH.T(nil),nil,'nil pass-through')
-- Presentation changes do not mutate stable role/class/spec indices.
function OH:NewModule(name) local m={} self[name]=m return m end
function OH:RegisterEvent() end
load('Modules/Specialization.lua')
eq(OH.Specialization:ClassLabel('PALADIN'),'Paladin','class English'); eq(OH.Specialization:SpecLabel('PALADIN',2),'Protection','spec English'); eq(OH.Specialization:TreeIndex({11,31,9}),2,'tree index')
OH.settings.language='zhCN'; OH.InitLanguage(); eq(OH.Specialization:ClassLabel('PALADIN'),'圣骑士','class Chinese'); eq(OH.Specialization:SpecLabel('PALADIN',2),'防护','spec Chinese'); eq(OH.Specialization:TreeIndex({11,31,9}),2,'unchanged tree index')
print('PASS: '..count..' localization assertions')
