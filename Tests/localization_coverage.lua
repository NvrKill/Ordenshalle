-- Check direct translation coverage separately from fallback coverage.
-- Run from addon root with lua or texlua.
local OH={settings={language='auto'}}
local client='enUS'; function GetLocale() return client end
local n=0
local function check(ok,label) n=n+1; assert(ok,label) end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
load('Core/Localization.lua')
for _,entry in ipairs(OH.LanguageChoices) do if entry[1]~='auto' then load('Localization/'..entry[1]..'.lua') end end
local ref=OH.Locales.enUS
local function count(t) local i=0; for _ in pairs(t) do i=i+1 end; return i end
local function formats(s)
 local sig,args={},{}; local i=1
 while true do
  local p=s:find('%',i,true); if not p then break end
  if s:sub(p+1,p+1)=='%' then sig[#sig+1]='%%'; i=p+2
  else
   local spec=s:sub(p):match('^%%[-+ #0]*%d*%.?%d*[cdiouxXeEfgGqs]')
   if spec then
    local c=spec:sub(-1); sig[#sig+1]=spec; args[#args+1]=(c=='s' or c=='q') and 'Test' or 42; i=p+#spec
   else i=p+1 end
  end
 end
 return table.concat(sig,';'),args
end
function OH:NewModule(name) local m={} self[name]=m; return m end
load('Modules/DungeonBrowser.lua')
local cat=OH.DungeonBrowser.catalog
check(#cat==35,'35 dungeons')
local roleKeys={'DB_EXTERNAL','DB_OCCUPIED','DB_PARTY_LISTING','DB_PARTY_STATUS','DB_ROLE_ASSIGN_PROMPT','DB_ROLE_CHECK','DB_ROLE_LATER','DB_ROLE_PENDING','DB_ROLE_PICK','DB_ROLE_PROMPT','DB_ROLE_QUERY','DB_ROLE_SENT','DB_ROLE_UNAVAILABLE'}
local unpackArgs=table.unpack or unpack
local function exact(t,k) return type(t[k])=='string' and t[k]~='' end
local function colors(s)
 local out={}; local i=1
 while true do
  local p=s:find('|',i,true); if not p then break end
  local tag=s:sub(p):match('^|c%x%x%x%x%x%x%x%x') or s:sub(p):match('^|r')
  if tag then out[#out+1]=tag; i=p+#tag else i=p+1 end
 end
 return table.concat(out,';')
end
local function newlineCount(s) local _,n=s:gsub('\n',''); return n end
local seen={}
for _,entry in ipairs(OH.LanguageChoices) do
 local l=entry[1]
 if l~='auto' then
  check(not seen[l],'unique locale '..l); seen[l]=true
  local t=OH.Locales[l]; check(type(t)=='table',l..' table')
  client=l; OH.InitLanguage(); check(OH.GetLanguage()==l,l..' automatic locale')
  local direct=0
  for k,v in pairs(ref) do
   local resolved=OH.T(k)
   check(type(resolved)=='string' and resolved~='',l..' resolution '..k)
   local s,args=formats(v); local actual=formats(resolved)
   check(actual==s,l..' format arguments '..k)
   check(colors(resolved)==colors(v),l..' color markup '..k)
   check(newlineCount(resolved)==newlineCount(v),l..' newline count '..k)
   check(resolved==t[k],l..' direct resolution '..k)
   if #args>0 then check(pcall(string.format,resolved,unpackArgs(args)),l..' Lua string.format '..k) end
   if t[k]~=nil then direct=direct+1; check(exact(t,k),l..' direct string '..k) end
  end
  check(direct==count(ref),l..' complete direct coverage')
  check(count(t)==count(ref),l..' no orphan keys')
  for _,row in ipairs(cat) do
   check(exact(t,row[1]),l..' dungeon '..row[1]); check(exact(t,row[4]),l..' location '..row[4])
   check(OH.T(row[1])==t[row[1]],l..' dungeon display '..row[1]); check(OH.T(row[4])==t[row[4]],l..' location display '..row[4])
  end
  for _,k in ipairs(roleKeys) do check(exact(t,k),l..' role prompt '..k) end
  print(string.format('COVERAGE: %s %d/%d direct',l,direct,count(ref)))
 end
end
check(count(seen)==16,'16 locale variants')
check(OH.Locales.enGB['CO_FAVORITES']=='Favourites','British spelling')
check(OH.Locales.enGB['Scharlachrote Waffenkammer']=='Scarlet Monastery (Armoury)','British dungeon label')
check(OH.Locales.enGB['Synchronisationscenter · Protokoll 3']=='Synchronisation centre · Protocol 3','British sync label')
check(OH.Locales.enUS['CO_FAVORITES']=='Favorites','US unchanged')
check(OH.Locales.esMX['Dungeonbrowser']=='Buscador de calabozos','Mexico override')
check(OH.Locales.esMX['Gruppen finden']=='Buscar grupos','Mexico override retained')
check(OH.Locales.esMX['Dungeon']=='Calabozo','Mexico new regional term')
check(OH.Locales.esES['Dungeon']=='Mazmorra','Spain new term')
-- Simulate missing translation to prove regional and ultimate fallback still work.
OH.settings.language='enGB'; OH.InitLanguage(); local saved=OH.Locales.enGB.Mitglieder; OH.Locales.enGB.Mitglieder=nil
check(OH.T('Mitglieder')==ref.Mitglieder,'enGB fallback'); OH.Locales.enGB.Mitglieder=saved
OH.settings.language='esMX'; OH.InitLanguage(); saved=OH.Locales.esMX.Mitglieder; OH.Locales.esMX.Mitglieder=nil
check(OH.T('Mitglieder')==OH.Locales.esES.Mitglieder,'esMX fallback'); OH.Locales.esMX.Mitglieder=saved
check(OH.T('missing_test_key')=='missing_test_key','source fallback')
print('PASS: '..n..' translation coverage and format assertions')
