-- Presentation only: never translate wire values or player-entered text.
local _, OH = ...
OH.Locales = {}
local names = {
 {"auto","Automatic (WoW client)"}, {"enUS","English (US)"}, {"enGB","English (UK)"},
 {"deDE","Deutsch"}, {"frFR","Français"}, {"esES","Español"}, {"esMX","Español (Latinoamérica)"},
 {"ptBR","Português (Brasil)"}, {"itIT","Italiano"}, {"ruRU","Русский"},
 {"zhCN","简体中文"}, {"zhTW","繁體中文"}, {"koKR","한국어"}, {"jaJP","日本語"},
 {"plPL","Polski"}, {"ukUA","Українська"}, {"trTR","Türkçe"},
}
OH.LanguageChoices = names
-- Compact UTF-8 locale payloads; only active/fallback translation tables are decoded.
-- Keep packed text resident to support language selection after SavedVariables load.
local payloads, supported = {}, {}
for _,entry in ipairs(names) do if entry[1]~="auto" then supported[entry[1]]=true end end
local function resolveLanguage()
 local wanted = OH.settings and OH.settings.language or "auto"
 if wanted == "auto" then wanted = GetLocale and GetLocale() or "enUS" end
 return supported[wanted] and payloads[wanted] and wanted or "enUS"
end
local function regional(code) return code=="esMX" and "esES" or code=="enGB" and "enUS" or nil end
local function retained(code)
 local active=OH.activeLanguage or resolveLanguage()
 return code==active or code=="enUS" or code==regional(active)
end
function OH.RegisterLocale(code, payload)
 if not supported[code] or type(payload)~="string" then return false end
 payloads[code]=payload; rawset(OH.Locales,code,nil); return true
end
local escapes={n="\n",r="\r",t="\t",["\\"]="\\"}
local function decode(payload)
 local values={}
 for key,value in payload:gmatch("([^\t\n]+)\t([^\n]*)\n") do
  key=key:gsub("\\([nrt\\])",escapes)
  value=value:gsub("\\([nrt\\])",escapes)
  values[key]=value
 end
 return values
end
-- Explicit access to another locale (e.g. validation) is transient, not cached.
setmetatable(OH.Locales,{__index=function(t,code)
 local payload=payloads[code]; if not payload then return nil end
 local values=decode(payload)
 if retained(code) then rawset(t,code,values) end
 return values
end})
function OH.InitLanguage()
 OH.activeLanguage = resolveLanguage()
 for code in pairs(OH.Locales) do if not retained(code) then rawset(OH.Locales,code,nil) end end
 -- Prime only the active language; fallback tables load on demand.
 local active=OH.Locales[OH.activeLanguage]
end
function OH.GetLanguage() return OH.activeLanguage or resolveLanguage() end
function OH.LocaleStats()
 local registered,loaded,entries=0,0,0
 for _ in pairs(payloads) do registered=registered+1 end
 for _,values in pairs(OH.Locales) do loaded=loaded+1; for _ in pairs(values) do entries=entries+1 end end
 return registered,loaded,entries
end
function OH.T(key)
 if type(key) ~= "string" then return key end
 local language = OH.GetLanguage()
 local vals = OH.Locales[language]
 if vals and vals[key] then return vals[key] end
 local base=regional(language); local fallback=base and OH.Locales[base]
 if fallback and fallback[key] then return fallback[key] end
 local english=OH.Locales.enUS
 return (english and english[key]) or key
end
function OH.SetLanguage(code)
 if type(code) ~= "string" or (code ~= "auto" and not payloads[code]) then return false end
 if not OH.settings then return false end
 OH.settings.language = code
 return true
end
