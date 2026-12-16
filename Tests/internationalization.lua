-- Lazy locale tables, search-only Unicode folding, presentation formatting and protocol-3 dungeon compatibility.
local OH={settings={language='auto'},guild={},playerName='Self-Realm',listeners={}}
local client='deDE'; function GetLocale() return client end
function GetServerTime() return 1700000000 end
function GetTime() return 123 end
function OH:NewModule(n) local m={} self[n]=m return m end
function OH:RegisterEvent() end
function OH:Listen() end
function OH:Fire() end
function OH.Every() end
OH.Roster={Get=function() return {online=true,level=40} end}
local packet
OH.Sync={Send=function(_,data) packet=data; return true end}
local n=0
local function eq(a,b,label) n=n+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Localization.lua')
for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then load('Localization/'..entry[1]..'.lua') end end
local registered,loaded,entries=OH.LocaleStats(); eq(registered,16,'all payloads registered'); eq(loaded,0,'no locale allocated at load'); eq(entries,0,'no entries allocated at load')
OH.InitLanguage(); eq(OH.GetLanguage(),'deDE','active client language'); registered,loaded,entries=OH.LocaleStats(); eq(loaded,1,'only active locale retained'); local activeEntries=entries; eq(activeEntries>0,true,'active entries')
eq(OH.T('Mitglieder'),'Mitglieder','active translation'); local other=OH.Locales.jaJP; eq(other.Mitglieder,'メンバー','transient locale available'); eq(rawget(OH.Locales,'jaJP'),nil,'inactive locale not retained')
local active=OH.Locales.deDE; local value=active.Mitglieder; active.Mitglieder=nil; eq(OH.T('Mitglieder'),'Members','fallback lazy'); active.Mitglieder=value; registered,loaded,entries=OH.LocaleStats(); eq(loaded,2,'English fallback retained')
eq(OH.SetLanguage('esMX'),true,'manual language saved'); eq(OH.GetLanguage(),'deDE','reload boundary'); OH.InitLanguage(); eq(rawget(OH.Locales,'deDE'),nil,'old table released'); eq(OH.T('Dungeonbrowser'),'Buscador de calabozos','regional translation'); local mx=OH.Locales.esMX; value=mx.Mitglieder; mx.Mitglieder=nil; eq(OH.T('Mitglieder'),'Miembros','regional fallback'); mx.Mitglieder=value; registered,loaded,entries=OH.LocaleStats(); eq(loaded,3,'regional and English fallback cached'); eq(entries,activeEntries*3,'three tables')
load('Core/Util.lua'); local U=OH.Util
for _,case in ipairs({{'NÊVÉR','nêvér'},{'STRASSE','Straße'},{'ŁÓDŹ','łódź'},{'КИЇВ','Київ'},{'МОСКВА','москва'},{'ΑΘΉΝΑ','αθήνα'},{'Σ','ς'},{'İSTANBUL','i̇stanbul'},{'CAFÉ','café'},{'漢字','漢字'},{'한국어','한국어'},{'Ａ','ａ'}}) do eq(U.SearchKey(case[1]),U.SearchKey(case[2]),case[1]); eq(U.Contains(case[1],case[2]),true,'contains '..case[2]) end
eq(U.Contains('abc.def','.'),true,'literal search'); eq(U.Contains('abc','.'),false,'not a pattern'); eq(U.SearchKey('\255x'),'\255x','malformed UTF8 preserved'); eq(U.Lower('Straße')==U.Lower('STRASSE'),false,'identity Lower unchanged')
-- Presentation formatting never modifies original timestamp or the event parser.
date=function(fmt,stamp) return fmt..':'..stamp end; OH.serverOffset=10
OH.settings.language='deDE'; OH.InitLanguage(); eq(U.Date(100),'%d.%m.%Y:90','German date'); eq(U.Decimal(12.5,1),'12,5','German decimal')
OH.settings.language='enUS'; OH.InitLanguage(); eq(U.Date(100),'%m/%d/%Y:90','US date'); eq(U.Decimal(12.5,1),'12.5','US decimal')
OH.settings.language='jaJP'; OH.InitLanguage(); eq(U.Date(100),'%Y-%m-%d:90','Japanese date')
load('Core/Validation.lua'); load('Modules/DungeonBrowser.lua'); local B=OH.DungeonBrowser; B:OnInit(); eq(#B.catalog,35,'catalog size'); local ids={}
for _,row in ipairs(B.catalog) do eq(ids[row[5]],nil,'unique ID'); ids[row[5]]=true; eq(B:DungeonID(row[1]),row[5],'legacy to ID'); eq(B:DungeonWireKey(row[5]),row[1],'ID to protocol-3 key'); eq(B:DungeonLabel(row[5]),OH.T(row[1]),'Japanese display') end
OH.settings.language='enUS'; OH.InitLanguage(); eq(B:Create({'DUNGEON_DEADMINES','Custom Destination'},'T',1,60,2,1,''),true,'create by ID'); eq(packet.r.dungeons[1],'Die Todesminen','legacy wire preserved'); eq(packet.r.dungeons[2],'Custom Destination','custom unchanged'); eq(B:DungeonLabel(packet.r.dungeons[1]),'The Deadmines','English display'); OH.settings.language='deDE'; OH.InitLanguage(); eq(B:DungeonLabel(packet.r.dungeons[1]),'Die Todesminen','German display'); eq(B:DungeonLabel('Custom Destination'),'Custom Destination','custom display unchanged'); eq(B:DungeonID('Custom Destination'),nil,'custom not mapped')
print('PASS: '..n..' internationalization assertions')
