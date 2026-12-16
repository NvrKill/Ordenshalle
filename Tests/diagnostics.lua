-- Report must work with missing/failed modules and contain no private user or guild text.
local OH={name='Ordenshalle',version='2.0.18',db={},guildKey='PRIVATE_GUILD',playerName='PRIVATE_PLAYER',runtimeStats={errors=2,eventRegistrationFailures=1},moduleHealth={BankLog={OnInit=false}}}
function OH:NewModule(n) local m={} self[n]=m return m end
OH.GetLanguage=function() return 'deDE' end
OH.LocaleStats=function() return 16,1,841 end
OH.Sync={protocol=3}; OH.Roster={}; OH.Bank={}; OH.BankLog={Diagnostics=function() return {itemAPI=true,moneyAPI=false,queryAPI=true,bankOpen=false,requests=3,itemCaptures=4,moneyCaptures=5,merges=6,logEvents=7,orphanEvents=8} end}
OH.Chat={trace={{s='PRIVATE_PLAYER',r='PRIVATE_CHAT'}}}
OH.UI={tabs={{name='banklog'},{name='dungeons',failed=true},{name='quality',panel={}}},PanelCounts=function() return 1,3 end,RefreshInputScope=function() end}
OH.Comm={Diagnostics=function() return 1,2,3 end,stats={sent=4,received=5,dropped=6,throttled=7,offlineRejected=8,offlineCancelled=9,nativeOffline=10}}
local printed={}; OH.Util={Print=function(s) printed[#printed+1]=s end,Accessible=function() return true end}
assert(loadfile('Core/Quality.lua'))('Ordenshalle',OH)
local n=0; local function check(ok,label) n=n+1; assert(ok,label) end
local report=OH.Quality:DiagnosticsReport()
for _,line in ipairs({'Ordenshalle 2.0.18','protocol=3','database=ready','language=deDE','eventRegistrationFailures=1','locales_registered=16','locales_cached=1','locale_entries_cached=841','module.BankLog=init_failed','module.RaidEvents=missing','ui.focus=loaded','tab.banklog=registered','tab.raidevents=missing','tab.dungeons=build_failed','tab.quality=ready','offlineRejected=8','offlineCancelled=9','nativeOffline=10','bank.itemAPI=true','bank.moneyAPI=false','bank.requests=3','bank.merges=6','bank.orphanEvents=8','memoryKB=unavailable'}) do check(report:find(line,1,true),line) end
check(not report:find('PRIVATE_',1,true),'no personal or guild data'); OH.Quality:PrintDiagnostics(); check(table.concat(printed,'\n')==report,'chat report same content'); OH.Comm=nil; OH.BankLog=nil; report=OH.Quality:DiagnosticsReport(); check(report:find('communication=missing',1,true),'missing comm safe'); check(report:find('module.BankLog=missing',1,true),'missing bank safe')
print('PASS: '..n..' diagnostics assertions')
