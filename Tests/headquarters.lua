-- Run from addon folder, with TZ=Europe/Berlin for explicit DST checks.
local count=0; local function eq(a,b,label) count=count+1; assert(a==b,label..': '..tostring(a)..' ~= '..tostring(b)) end
local OH={settings={language='enUS'},charDB={},guild={},guildKey='Guild',playerName='Officer'}
function OH:NewModule(n) local m={}; self[n]=m; return m end
local function load(p) assert(loadfile(p))('Ordenshalle',OH) end
date=os.date; time=os.time
load('Core/Util.lua'); load('Core/Localization.lua'); for _,l in ipairs(OH.LanguageChoices) do if l[1]~='auto' then load('Localization/'..l[1]..'.lua') end end
load('Modules/RaidEvents.lua'); load('Modules/Calendar.lua'); local C,R=OH.Calendar,OH.RaidEvents
local now=R.ParseUTC('2026-12-10 18:00'); function GetServerTime() return now end
local cells,days=C:Month(2026,12); eq(#cells,42,'six weeks'); eq(cells[1],false,'Monday before month'); eq(cells[2],'2026-12-01','Tuesday first'); eq(cells[32],'2026-12-31','last day'); eq(days,31,'December'); eq(cells[33],false,'next month excluded')
local _,leap=C:Month(2024,2); eq(leap,29,'leap month'); local _,normal=C:Month(2025,2); eq(normal,28,'normal month'); eq(C:Month(1999,12),nil,'year bounds'); eq(C:Month(2026,13),nil,'month bounds'); eq(C:Month(2026,1.5),nil,'integer month')
local y,m=C:Shift(2026,12,1); eq(y,2027,'next year'); eq(m,1,'next month'); y,m=C:Shift(2026,1,-1); eq(y,2025,'prior year'); eq(m,12,'prior month'); eq(C:Shift(2000,1,-1),nil,'lower bound'); eq(C:Shift(2099,12,1),nil,'upper bound')
eq(C:Zone(),'UTC','UTC default'); eq(C:Parse('2026-12-10 18:00'),now,'UTC parse'); eq(C:ToggleZone(),true,'opt in local'); eq(C:Zone(),'LOCAL','local setting'); eq(C:Parse(C:Format(now)),now,'local round trip'); eq(C:Parse('2026-02-30 12:00'),nil,'invalid civil date'); eq(C:Parse('foo'),nil,'invalid format'); eq(C:ToggleZone(),true,'return UTC'); eq(C:Zone(),'UTC','UTC setting')
if os.getenv('TZ')=='Europe/Berlin' then
 eq(C:Parse('2026-03-29 02:30','LOCAL'),nil,'spring DST gap'); eq(C:Parse('2026-10-25 02:30','LOCAL'),nil,'autumn DST ambiguity'); eq(C:Parse('2026-07-01 20:00','LOCAL'),R.ParseUTC('2026-07-01 18:00'),'summer offset'); eq(C:Parse('2026-12-01 20:00','LOCAL'),R.ParseUTC('2026-12-01 19:00'),'winter offset')
end
local midnight=R.ParseUTC('2026-12-31 23:30'); R.List=function() return {{owner='Officer',r={id=1,start=now,title='Raid'}},{owner='Officer',r={id=2,start=midnight,title='Dungeon'}}} end
local e=C:Events(2026,12,'UTC'); eq(#e['2026-12-10'],1,'group by day'); eq(#e['2026-12-31'],1,'UTC day'); eq(C:Events(2026,11)['2026-12-10'],nil,'month isolation'); if os.getenv('TZ')=='Europe/Berlin' then eq(#C:Events(2027,1,'LOCAL')['2027-01-01'],1,'local midnight crossover') end
local old=time; time=nil; OH.charDB.calendarZone='LOCAL'; eq(C:Zone(),'UTC','unsupported API fallback'); eq(C:ToggleZone(),false,'unsupported local setting'); eq(C:Parse('2026-12-10 18:00','LOCAL'),nil,'unsupported parse'); time=old; OH.charDB.calendarZone='UTC'
for _,l in ipairs(OH.LanguageChoices) do if l[1]~='auto' then OH.settings.language=l[1]; OH.InitLanguage(); for _,k in ipairs({'HQ_CALENDAR','HQ_LOCAL','HQ_NO_EVENTS','HQ_WELCOME','HQ_SAVE_SETUP','HQ_QA_HINT'}) do eq(type(OH.T(k)),'string','localized '..k); eq(OH.T(k)~=k,true,'nonmissing '..k) end end end
print('PASS: '..count..' headquarters assertions')
