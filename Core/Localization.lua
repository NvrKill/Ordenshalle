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
local function resolveLanguage()
 local wanted = OH.settings and OH.settings.language or "auto"
 if wanted == "auto" then wanted = GetLocale and GetLocale() or "enUS" end
 return OH.Locales[wanted] and wanted or "enUS"
end
function OH.InitLanguage()
 OH.activeLanguage = resolveLanguage()
end
function OH.GetLanguage()
 return OH.activeLanguage or resolveLanguage()
end
function OH.T(key)
 if type(key) ~= "string" then return key end
 local language = OH.GetLanguage()
 local vals = OH.Locales[language] or {}
 local base = language == "esMX" and OH.Locales.esES or language == "enGB" and OH.Locales.enUS
 return vals[key] or (base and base[key]) or (OH.Locales.enUS or {})[key] or key
end
function OH.SetLanguage(code)
 if type(code) ~= "string" or (code ~= "auto" and not OH.Locales[code]) then return false end
 if not OH.settings then return false end
 OH.settings.language = code
 return true
end
