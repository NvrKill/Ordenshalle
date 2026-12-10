Ordenshalle 1.1.0 — Internationalization Preview (Beta)
Author: NvrKill | WoW Forever | Interface 16001
Based on Ordenshalle_v1.0.1.zip.

INSTALLATION
Close WoW, back up the old Ordenshalle addon folder and SavedVariables,
replace the addon folder with the one from this archive, then start WoW.
Do not delete existing SavedVariables. No database or protocol migration.

LANGUAGE
Default: Automatic, based on GetLocale(). Open /oh settings and use the
language selector at the lower right. Or type /oh language <locale>.
Examples: /oh language enUS, /oh language jaJP, /oh language auto.
Run /reload after changing language. The active language stays stable until
reload. Account-wide preference is stored in OrdenshalleDB.settings.language.

Locale codes: enUS, enGB, deDE, frFR, esES, esMX, ptBR, itIT, ruRU,
zhCN, zhTW, koKR, jaJP, plPL, ukUA, trTR. Some locales are manual-only.
enGB inherits enUS; esMX inherits esES with regional overrides.
Fallback: selected locale -> regional base if present -> enUS -> source text.
German and English dictionaries contain 296 keys each, including German
source entries. Twelve other dictionaries contain 99 direct entries each;
esMX adds 2 overrides. The translation tables are an initial coverage,
NOT a complete localization of all existing text. Some keys are intended
for future UI call sites. Several legacy detail texts, dynamic status lines,
notifications, tooltips, profession/chronicle texts and dungeon names remain
English or German. No native-speaker review or in-game font/layout test.

COMPATIBILITY
Core sync, transport, permission validation, DungeonBrowser module and
SavedVariables names unchanged. Role codes, class tokens, talent indexes,
wire status and catalogue values remain unchanged. The UI translates known
catalogue labels for display only; free-text notes and names are not translated.
A custom destination equal to an existing catalogue name is displayed as that
catalogue name. Legacy protocol does not distinguish these two cases.
The existing UI structure is retained; the sidebar/theme/HUD overhaul is not
part of this release. Long strings may require layout adjustments in-game.

PRIVACY
New users default to map position sharing OFF; existing stored choices remain.
Map/world and minimap display remain enabled by default. Change the setting
in Options or /oh map (/oh karte). No automatic consent reset for old users.

TESTS (offline, run from Ordenshalle directory using Lua or texlua)
Tests/logic.lua: 124 assertions
Tests/transport.lua: 22 assertions
Tests/rename.lua: 13 assertions
Tests/dungeon.lua: 27 assertions
Tests/dungeon_ui.lua: 40 assertions
Tests/localization.lua: 311 assertions
Tests/dungeon_ui.lua enUS: 40 assertions
Tests/dungeon_ui.lua zhCN: 40 assertions
Total: 617 passing assertions; syntax checks for 65 Lua files.
Tests use mocks; no actual WoW Forever runtime or live multi-client test.
