-- Presentation-only civil calendar; synchronized event timestamps remain UTC.
local _,OH=...
local C=OH:NewModule('Calendar')
local R=OH.RaidEvents
local function validInt(v,lo,hi) return type(v)=='number' and v%1==0 and v>=lo and v<=hi end
function C:LocalSupported() return type(date)=='function' and type(time)=='function' end
function C:Zone()
 return self:LocalSupported() and OH.charDB and OH.charDB.calendarZone=='LOCAL' and 'LOCAL' or 'UTC'
end
function C:ToggleZone()
 if not self:LocalSupported() or not OH.charDB then return false end
 OH.charDB.calendarZone=self:Zone()=='UTC' and 'LOCAL' or 'UTC'; return true
end
function C:Format(ts,zone)
 if (zone or self:Zone())=='LOCAL' and self:LocalSupported() then
  local ok,s=pcall(date,'%Y-%m-%d %H:%M',ts); if ok and type(s)=='string' then return s end
 end
 return R.UTC(ts)
end
function C:Parse(s,zone)
 local civil=R.ParseUTC(s); if not civil then return nil end
 if (zone or self:Zone())~='LOCAL' then return civil end
 if not self:LocalSupported() then return nil end
 local y,m,d,h,mi=s:match('^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$')
 local ok,ts=pcall(time,{year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h),min=tonumber(mi),sec=0})
 if not ok or type(ts)~='number' then return nil end
 -- Reject non-existent and ambiguous wall times (DST gaps/folds). UTC is always available.
 local matches=0; local match
 for offset=-180,180,15 do
  local t=ts+offset*60; local success,label=pcall(date,'%Y-%m-%d %H:%M',t)
  if success and label==s then matches=matches+1; match=t end
 end
 if matches==1 then return match end
end
function C:Date(ts,zone) return self:Format(ts,zone):sub(1,10) end
function C:Month(y,m)
 if not validInt(y,2000,2099) or not validInt(m,1,12) then return nil end
 local first=R.ParseUTC(string.format('%04d-%02d-01 00:00',y,m))
 if not first then return nil end
 local leap=y%4==0 and (y%100~=0 or y%400==0)
 local days=({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m]
 local offset=(math.floor(first/86400)+3)%7 -- 1970-01-01 was Thursday, Monday=0
 local cells={}
 for i=1,42 do
  local day=i-offset
  cells[i]=day>=1 and day<=days and string.format('%04d-%02d-%02d',y,m,day) or false
 end
 return cells,days
end
function C:Shift(y,m,step)
 if not self:Month(y,m) or not validInt(step,-12,12) then return nil end
 local n=y*12+m-1+step; local yy,mm=math.floor(n/12),n%12+1
 if yy<2000 or yy>2099 then return nil end
 return yy,mm
end
function C:Events(y,m,zone)
 local out={}; if not self:Month(y,m) then return out end
 local prefix=string.format('%04d-%02d-',y,m)
 for _,e in ipairs(R:List()) do
  local day=self:Date(e.r.start,zone)
  if day:sub(1,8)==prefix then out[day]=out[day] or {}; table.insert(out[day],e) end
 end
 return out
end
