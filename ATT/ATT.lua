--[[
Name: Ability Team Tracker
Author(s): Izy (inspired by the old Party Ability Bars (PAB))
Назначение: отслеживание восстановления способностей союзников.
--]]

local _G = _G
local addon, ATTdbs = ...
local match = string.match
local GetSpellInfo = GetSpellInfo
local UnitClass = UnitClass
local UnitGUID = UnitGUID
local UnitName = UnitName
local IsInInstance = IsInInstance
local IsInGroup = IsInGroup
local IsInRaid = IsInRaid
local UnitRace = UnitRace
local UnitLevel = UnitLevel
local CooldownFrame_Set = CooldownFrame_Set
local GetPvpTalentInfoByID = GetPvpTalentInfoByID
local GetSpecialization = GetSpecialization
local GetSpecializationInfo = GetSpecializationInfo
local GetInspectSpecialization = GetInspectSpecialization
local GetTalentInfo = GetTalentInfo
local ClearInspectPlayer = ClearInspectPlayer
local A = ATTdbs
local iFrame
local LGlows = ATTPrivateLibStub("LibATTButtonGlow")
local db
local selectedDB
local dbRacial=A.dbRacial
local dbImport=A.dbImport
local ATT = CreateFrame("Frame","ATT",UIParent)
local ATTIcons = CreateFrame("Frame",nil,UIParent)
local ATTAnchor = CreateFrame("Frame",nil,UIParent)
local ATTInspectFrame = CreateFrame("Frame")
local ATTInspectedFrame = CreateFrame("GameTooltip", "ATTInspectedFrame", nil, "GameTooltipTemplate")
ATTInspectedFrame:SetOwner(UIParent, "ANCHOR_NONE")
local ATTInspectedCheck = CreateFrame("GameTooltip", "ATTInspectedCheck", nil, "GameTooltipTemplate")
ATTInspectedCheck:SetOwner(UIParent, "ANCHOR_NONE")

local ATTDampframe = CreateFrame("Frame",nil,UIParent)
local NotifyInspect = NotifyInspect

local anchors = {}
local activeGUIDS = {}
local dbInspect = {}
local hookedframes = {}

local pairs = pairs

local function print(...)
	for i=1,select('#',...) do
		ChatFrame1:AddMessage("|cff33ff99ATT|r: " .. select(i,...))
	end
end

local validPartyUnits = { 
    ["player"] = 5, ["party1"] = 1, ["party2"] = 2, ["party3"] = 3, ["party4"] = 4,	["pet"] = 5, ["partypet1"] = 1, ["partypet2"] = 2, ["partypet3"] = 3, ["partypet4"] = 4,
}

local validRaidUnits = {
    ["raid1"] = 1, ["raid2"] = 2, ["raid3"] = 3, ["raid4"] = 4, ["raid5"] = 5, ["raid6"] = 6, ["raid7"] = 7, ["raid8"] = 8, ["raid9"] = 9,["raid10"] = 10,
    ["raid11"] = 11, ["raid12"] = 12, ["raid13"] = 13, ["raid14"] = 14, ["raid15"] = 15, ["raid16"] = 16, ["raid17"] = 17, ["raid18"] = 18, ["raid19"] = 19,["raid20"] = 20,
    ["raid21"] = 21, ["raid22"] = 22, ["raid23"] = 23, ["raid24"] = 24, ["raid25"] = 25, ["raid26"] = 26, ["raid27"] = 27, ["raid28"] = 28, ["raid29"] = 29,["raid30"] = 30,
    ["raid31"] = 31, ["raid32"] = 32, ["raid33"] = 33, ["raid34"] = 34, ["raid35"] = 35, ["raid36"] = 36, ["raid37"] = 37, ["raid38"] = 38, ["raid39"] = 39,["raid40"] = 40,

	["raidpet1"] = 1, ["raidpet2"] = 2, ["raidpet3"] = 3, ["raidpet4"] = 4, ["raidpet5"] = 5, ["raidpet6"] = 6, ["raidpet7"] = 7, ["raidpet8"] = 8,["raidpet9"] = 9,["raidpet10"] = 10,
	["raidpet11"] = 11, ["raidpet12"] = 12, ["raidpet13"] = 13, ["raidpet14"] = 14, ["raidpet15"] = 15, ["raidpet16"] = 16, ["raidpet17"] = 17, ["raidpet18"] = 18, ["raidpet19"] = 19,["raidpet20"] = 20,
    ["raidpet21"] = 21, ["raidpet22"] = 22, ["raidpet23"] = 23, ["raidpet24"] = 24, ["raidpet25"] = 25, ["raidpet26"] = 26, ["raidpet27"] = 27, ["raidpet28"] = 28, ["raidpet29"] = 29,["raidpet30"] = 30,
    ["raidpet31"] = 31, ["raidpet32"] = 32, ["raidpet33"] = 33, ["raidpet34"] = 34, ["raidpet35"] = 35, ["raidpet36"] = 36, ["raidpet37"] = 37, ["raidpet38"] = 38, ["raidpet39"] = 39,["raidpet40"] = 40,
}

--Info spells
local DampeningName = GetSpellInfo(110310)
local PlayerGUID = UnitGUID("player")


local dbVisibility = {
 {	["ability"] = "arena" , ["sname"] = A.L("Арена","Show in Arena"),},
 {	["ability"] = "dungeons" , ["sname"] = A.L("Подземелья","Show in Dungeons"),},
 {	["ability"] = "scenarios" , ["sname"] = A.L("Сценарии","Show in Scenarios"),},
 {	["ability"] = "inbg" , ["sname"] = A.L("Поля боя","Show in Battleground"),},
 {	["ability"] = "inraid" , ["sname"] = A.L("Рейды","Show in Raid Instance"),},
 {	["ability"] = "outside" , ["sname"] = A.L("Открытый мир","Show in Open World"),},
 }

-- Player Inspect
local inspect_queue = {}

local supportedPartyUnits = {"player", "party1", "party2", "party3", "party4",}
local supportedRaidUnits = {"raid1", "raid2", "raid3", "raid4", "raid5", "raid6", "raid7", "raid8", "raid9", "raid10","raid11", "raid12", "raid13", "raid14", "raid15", "raid16", "raid17", "raid18", "raid19", "raid20","raid21", "raid22", "raid23", "raid24", "raid25", "raid26", "raid27", "raid28", "raid29", "raid30","raid31", "raid32", "raid33", "raid34", "raid35", "raid36", "raid37", "raid38", "raid39", "raid40",}


-- Legion calculations, contained in the original ATT.lua.
do

local max,min,floor=math.max,math.min,math.floor
local function now() return GetTime() end
function A.advance(s,t)
 if s.endAt and t>=s.endAt then
  local d=max(.1,s.duration or .1); local k=1+floor((t-s.endAt)/d)
  s.charges=min(s.max,s.charges+k)
  if s.charges>=s.max then s.endAt=nil else s.endAt=s.endAt+k*d end
 end
 if s.lockEnd and s.lockEnd<=t then s.lockEnd=nil;s.lockDuration=nil end
 return s
end
function A.state(m,id,t)
 local e=A.index[id]; if not e then return end
 local d,n=A.model(m,e); if d<=0 then return end
 local s=m.states[id]
 if not s then s={charges=n,max=n,duration=d}; m.states[id]=s
 else
  A.advance(s,t or now())
  if s.authoritative and s.sampleAt and t and t-s.sampleAt>45 and not m.localPlayer then s.authoritative=false;s.sampleAt=nil end
  if not s.authoritative then
   if n~=s.max then local spent=s.max-s.charges; s.max=n;s.charges=max(0,n-spent); if s.charges==n then s.endAt=nil end end
   if not s.endAt then s.duration=d end
  end
 end
 return s
end
function A.spend(s,t,d)
 A.advance(s,t); d=d or s.duration
 if d<=0 then return end
 if s.max==1 then s.charges=0;s.endAt=t+d;s.duration=d
 elseif s.charges>0 then s.charges=s.charges-1; if not s.endAt then s.duration=d;s.endAt=t+d end
 else -- observed a cast before our estimate finished: at least one charge was available
  s.endAt=t+d;s.duration=d
 end
end
function A.reduce(m,id,sec,t)
 local s=m.states[A.canonical(m,id)]; if not s or not A.num(sec,0,3600) then return end
 t=t or now(); A.advance(s,t); if s.endAt then s.endAt=s.endAt-sec; A.advance(s,t) end
end
function A.reset(m,id,one)
 local s=m.states[A.canonical(m,id)]; if not s then return end
 if one then
  A.advance(s,now());s.charges=min(s.max,s.charges+1);if s.charges>=s.max then s.endAt=nil end
 else s.charges=s.max;s.endAt=nil end
end
function A.lock(m,id,sec,t)
 if id==208683 and A.medallionKind(m)==196029 then return end
 local s=A.state(m,id,t); if s and sec>0 and t+sec>(s.lockEnd or 0) then s.lockEnd=t+sec;s.lockDuration=sec end
end
-- Both Brewmaster buttons expose the same charge pool. Mirror the
-- authoritative fields, not the entire state (per-icon fields stay separate).
local function mirrorBrew(m,id,s)
 if m.spec~=268 or m.class~='MONK' then return end
 local otherID=id==115308 and 119582 or id==119582 and 115308
 if not otherID then return end
 local other=m.states[otherID] or {};m.states[otherID]=other
 other.max=s.max;other.charges=s.charges;other.endAt=s.endAt;other.duration=s.duration
 other.authoritative=s.authoritative;other.sampleAt=s.sampleAt
 if s.castAt then other.castAt=math.max(other.castAt or 0,s.castAt) end
end
function A.applySample(m,id,remaining,duration,c,n,t)
 if id==208683 then
  local kind=A.medallionKind(m);local expected=({[208683]=120,[214027]=60,[195710]=180})[kind or 0]
  if not expected or not A.num(duration,0,7200) or (duration>0 and math.abs(duration-expected)>1 and math.abs(duration-30)>1) then return false end
 end
 if not A.num(remaining,0,7200) or not A.num(duration,0,7200) or not A.num(c,0,20) or not A.num(n,1,20) or n%1~=0 or c%1~=0 or c>n or (c<n and (remaining<=0 or duration<=0 or remaining>duration+1)) or (c==n and remaining>0) then return false end
 -- A 30s shared racial/medallion lockout is not the spell's own cooldown.
 -- The API (and ATT735v1 peers) may expose only the currently visible timer.
 local sharedLock=(id==208683 or id==59752 or id==7744 or id==20594 or id==265221)
 if sharedLock and duration>0 and math.abs(duration-30)<.05 then
  local s=A.state(m,id,t)
  if not s then return false end
  if remaining>0 then
   if t+remaining>(s.lockEnd or 0) then s.lockEnd=t+remaining;s.lockDuration=duration end
  end
  return true
 end
 local s=m.states[id]
 -- A directly observed medallion cast is independent of a ready API sample.
 -- Clear it at expiry or on explicit context/talent/arena reset, not on a
 -- zero sample from a server that temporarily loses its main cooldown.
 if id==208683 and s and m.medallionEvent and s.endAt and s.endAt>t and c==n then
  return true
 end
 s=s or {}; m.states[id]=s
 s.duration=duration>0 and duration or s.duration or (A.index[id] and A.model(m,A.index[id])) or 1
 s.max=n;s.charges=c;s.endAt=c<n and t+remaining or nil;s.authoritative=true;s.sampleAt=t
 mirrorBrew(m,id,s)
 return true
end
function A.remaining(s,t) A.advance(s,t); return max(0,(s.endAt or t)-t,(s.lockEnd or t)-t) end
function A.newMember(guid,unit,class)
 return {guid=guid,unit=unit,class=class,states={},talents={},ranks={},observed={},dedup={},auras={},marks={},localPlayer=unit=='player'}
end
local function seenCast(m,raw,source,actor,t)
 local q=m.dedup; local id=A.canonical(m,raw)
 for i=#q,1,-1 do if t-q[i].at>.16 then table.remove(q,i) end end
 for i,v in ipairs(q) do if v.id==id and v.actor==actor and v.source~=source then table.remove(q,i);return true end end
 if #q>=32 then table.remove(q,1) end
 q[#q+1]={id=id,actor=actor,source=source,at=t};return false
end
local rank=A.modifierRank
local function selected(m,id) local r=rank(m,id);return r and r>0 end
local function red(m,id,n,t) A.reduce(m,id,n,t) end
-- Light of the Sun: only the direct interrupt trigger 97547 (SpellEffect
-- 104140, triggered by 78675) qualifies, not the area silence 81261.
-- The interrupt and cast-success events may arrive in either order.
local function solarInterrupt(m,t)
 if m.spec~=102 or not selected(m,202918) then return end
 local s=m.states[78675]
 if s and s.castAt and t>=s.castAt and t-s.castAt<=.6 then
  if s.solarReducedCast~=s.castAt then s.solarReducedCast=s.castAt;red(m,78675,15,t) end
 else m.solarPending=t end
end
-- Exact Holy Power costs are usable only when both cost-changing talent
-- rows are known and neither cost modifier is selected. Never invent a
-- spender cost for an unsynchronized ally with unknown/free-cast procs.
local retSpenders={[85256]=3,[53385]=3,[215661]=5,[213757]=3,[210191]=3}
local function fixedRetCost(m,id)
 local cost=retSpenders[id];if not cost or selected(m,203316) or selected(m,223817) then return end
 local row2,row7=false,false
 for tid,v in pairs(m.talents) do
  local r=v and A.talentRow(m,tid)
  if r and not r.pvp then if r.row==2 then row2=true elseif r.row==7 then row7=true end end
 end
 if row2 and row7 then return cost end
end
local function reductions(m,id,t)
 local spec=m.spec
 -- Client SpellEffect 299782 / 353965 / 301163; triggered only on successful casts.
 if spec==63 and id==133 and selected(m,203283) then red(m,190319,5,t) end
 if spec==70 and selected(m,234299) then local cost=fixedRetCost(m,id);if cost then red(m,853,cost*2.5,t) end end
 if spec==66 and id==53600 and selected(m,204074) then
  red(m,31884,3,t);red(m,184092,3,t)
 end
 -- Dark Infusion: the real pet aura must have ended; base duration alone
 -- is insufficient because artifact 208598 can extend Dark Transformation.
 if spec==252 then
  local st=m.states[63560]
  if st and id==63560 then st.darkEnded=nil
  elseif st and id==47541 and st.darkEnded and selected(m,198943) then red(m,63560,7,t) end
 end
 -- Defensive brews: base reductions from successful casts, not each hit.
 -- UWoW Jan 2017 explicitly includes Black Ox Brew as a reduction target.
 if spec==268 and (id==121253 or id==100780) then
  local sec=id==121253 and 4 or 1
  for _,sid in ipairs({115308,119582,115203,115399}) do red(m,sid,sec,t) end
 end
 if id==78675 and spec==102 then
  local pending=m.solarPending;m.solarPending=nil
  if pending and t>=pending and t-pending<=.6 then solarInterrupt(m,t) end
 end
 if id==35395 and spec==65 and selected(m,196926) then red(m,20473,1.5,t);red(m,85222,1.5,t) end
 -- UWoW May 2019 / 7.3.5 hotfix: only Protection has the 5s PvP reduction.
 if id==20271 and (spec==65 or spec==66) and selected(m,198054) then red(m,853,(spec==66 and m.pvp) and 5 or 10,t) end
 -- Retribution spender cost varies; local API and sync provide the actual result.
 if spec==253 and (id==120679 or id==217200) then red(m,19574,12,t) end
 if spec==262 and id==51505 and selected(m,191512) then red(m,198067,2,t);red(m,192249,2,t) end
 if spec==257 then
  local function holy(target,seconds) if selected(m,196985) then seconds=seconds+2 end; if (m.auras[200183] or 0)>t then seconds=seconds*3 end;red(m,target,seconds,t) end
  if id==2060 or id==2061 then holy(2050,6) elseif id==596 then holy(34861,6) elseif id==585 then holy(88625,6) elseif id==32546 then holy(2050,3);holy(34861,3) elseif id==33076 and selected(m,197034) then holy(34861,6) elseif id==200183 then m.auras[200183]=t+30 end
 end
 if id==235219 and spec==64 then for _,v in ipairs({122,120,11426,45438}) do A.reset(m,v) end end
 if (id==195676 or id==212801) and spec==62 then
  local blink=A.canonical(m,1953); A.reset(m,blink,blink==212653)
 end
 if id==191427 and spec==577 and selected(m,193897) then for _,v in ipairs({198013,179057,198589}) do A.reset(m,v) end end
 if id==236189 and spec==581 and not A.plusRetired(m,id) then A.reset(m,203720) end
 if id==115399 and spec==268 then A.reset(m,115308);A.reset(m,119582) end
 if id==122 and selected(m,206431) then A.reset(m,120) end
 if spec==72 and (m.auras[200986] or 0)>t and selected(m,200872) then
  local rotation={[23881]=true,[85288]=true,[184367]=true,[190411]=true,[100130]=true,[5308]=true,[163201]=true,[205545]=true,[118000]=true,[46924]=true}
  local e=A.index[id]; if rotation[id] or e and e.class=='WARRIOR' and e.type=='offensive' then for sid in pairs(m.states) do red(m,sid,1,t) end end
 end
 -- Fixed costs only; uncertain procs and variable rage/Holy Power are corrected by owner's API.
 if m.class=='WARRIOR' and selected(m,152278) then
  local costs=spec==71 and {[12294]=20,[772]=30,[1464]=20,[1715]=10,[1680]=30,[202168]=10} or spec==73 and {[2565]=15,[1715]=10,[202168]=10}
  local v=costs and costs[id]; if v and not (id==12294 and (m.auras[227847] or 0)>t) and not (id==202168 and (m.auras[32216] or 0)>t) then
   if spec==71 and selected(m,202297) then v=v*.9 end
   for _,sid in ipairs(spec==71 and {1719,227847} or {1719,12975,871,1160}) do red(m,sid,v/(spec==71 and 20 or 10),t) end
  end
 end
 if spec==261 and (id==196819 or id==1943 or id==2098) then
  -- Finisher combo points are not exposed for other players. Do not invent points.
 end
end
function A.medallionEvent(m,raw,t)
 if not m or not m.pvp or (raw~=195901 and raw~=195710 and raw~=208683) then return false end
 local kind=A.medallionKind(m)
 if kind==196029 then return true end
 local observed=raw==195901 and 214027 or raw==208683 and 208683 or (kind==214027 and 214027 or kind==208683 and 208683 or 195710)
 if kind and kind~=195710 and kind~=observed then return true end
 -- Не подменяем известный талант догадкой; неизвестный вариант уточняется событием.
 if not kind or kind==195710 then
  if observed==195710 then m.medallionFallback=195710
  else
   m.medallionFallback=observed
   if not m.localPlayer then m.talents[observed]='PVP' end
  end
  m.dirty=true
 end
 if kind~=observed then m.states[208683]=nil end
 local previous=m.medallionEvent
 if previous and t-previous.at<.5 and previous.kind==observed then return true end
 local d=observed==214027 and 60 or observed==195710 and 180 or 120
 local st=A.state(m,208683,t);if not st then return true end
 if observed==214027 and st.endAt and st.endAt>t+60 then return true end
 st.authoritative=false;st.sampleAt=nil;st.max=1;st.duration=d;st.charges=0;st.endAt=t+d;st.castAt=t
 m.medallionEvent={raw=raw,kind=observed,at=t};m.observed[208683]=true;m.dirty=true
 if A.onCast then A.onCast(m,208683) end
 if observed~=214027 then
  for _,sid in ipairs({59752,7744,20594,265221}) do
   if A.index[sid] and (m.states[sid] or A.applicable(m,A.index[sid])) then A.lock(m,sid,30,t) end
  end
 end
 return true
end
function A.cast(m,raw,source,actor,t,stamp,dest)
 if not m or not A.num(raw,1,10000000) then return end
 t=t or now()
 -- UNIT/CLEU pairing below handles different event sources. Repeated
 -- identical CLEU packets need a separate bounded history; recording
 -- before pairing also covers a CLEU already consumed by a UNIT event.
 if source=='CLEU' and type(stamp)=='number' then
  local q=m.castPackets or {};m.castPackets=q
  local guid=actor or m.guid
  for i=#q,1,-1 do
   local p=q[i]
   if t-p.at>1 then table.remove(q,i)
   elseif p.stamp==stamp and p.raw==raw and p.actor==guid and p.dest==dest then return end
  end
  if #q>=32 then table.remove(q,1) end
  q[#q+1]={stamp=stamp,raw=raw,actor=guid,dest=dest,at=t}
 end
 if raw==195901 or raw==195710 or raw==208683 then A.medallionEvent(m,raw,t);return end
 -- The UNIT event may already have started the cooldown, but only CLEU
 -- identifies the actual recipient. Record the primary target before pairing.
 if raw==47788 and m.spec==257 and source=='CLEU' and actor==m.guid and type(dest)=='string' and dest~='' then
  m.guardianCast={dest=dest,at=t}
  for key,mark in pairs(m.marks) do if mark.guardian then m.marks[key]=nil end end
 end
 if seenCast(m,raw,source,actor or m.guid,t) then return end
 local id=A.canonical(m,raw); if raw==21169 then id=20608 end
 local e=A.index[id]
 if not m.localPlayer and e and (e.class==m.class or e.class=='PVPTRINKET') and m.spec and A.talentControlled(m,id) and not A.selected(m,id) then
  local key=A.scopeTalent(m,id);local row=A.talentRow(m,id)
  if row and row.row and (not row.pvp or m.pvp) then
   local conflict=false
   for other,v in pairs(m.talents) do local r=A.talentRow(m,other);if v and other~=key and r and r.pvp==row.pvp and r.row==row.row and not (m.grantedTalents and m.grantedTalents[other]) then conflict=true;break end end
   if not conflict and (not m.metaAt or t-m.metaAt>45) then m.talents[key]=row.pvp and 'PVP' or true;m.dirty=true end
  end
 end
 local custom=A.db and A.db.customSpells and A.db.customSpells[tostring(m.spec)]
 if custom then for _,v in ipairs(custom) do if type(v)=='table' and v.ability==raw and A.customScope(m,raw) and (not A.talentControlled(m,raw) or A.selected(m,raw)) and not A.replacement(m,raw) and A.db.isEnabledSpell[tostring(m.spec)] and A.db.isEnabledSpell[tostring(m.spec)][raw..'custom'] and A.num(v.cooldown,.1,7200) then
  if not e or id~=raw or not A.db.isEnabledSpell[tostring(m.spec)][raw] then local st=m.states[raw] or {max=1,charges=1,duration=v.cooldown};m.states[raw]=st;m.observed[raw]=true;A.spend(st,t,v.cooldown);st.castAt=t;m.dirty=true;if A.onCast then A.onCast(m,raw) end;reductions(m,raw,t);return end
 end end end
 if e and (e.class==m.class or e.class=='RACIAL' or e.class=='PVPTRINKET') and (e.class~=m.class or A.specMatches(e,m) or not m.spec) and (not A.talentControlled(m,id) or A.selected(m,id)) then
  local first=not m.observed[id];m.observed[id]=true; local s=A.state(m,id,t)
  if s then
   local duration=A.model(m,e); if s.authoritative and s.duration>0 then duration=s.duration end
   -- A just-received sample can already include this cast. Next local sample resolves any race.
   if not (not m.localPlayer and s.sampleAt and t-s.sampleAt<.18 and s.endAt and s.endAt-t>duration-.5) then A.spend(s,t,duration) end
   s.castAt=t
   if A.onCast then A.onCast(m,id) end
   local shared=A.spellcast_shared_cdstart[id]
   for i=1,#(shared or {}),2 do
    local sid,sec=shared[i],shared[i+1]
    if (id==115308 and sid==119582) or (id==119582 and sid==115308) then
     mirrorBrew(m,id,s)
    elseif A.index[sid] and (m.states[sid] or A.applicable(m,A.index[sid])) then A.lock(m,sid,sec,t) end
   end
  end
  if first then m.dirty=true end
 end
 reductions(m,raw,t)
 if m.localPlayer then A.sampleSoon=true end
end
local function soul(m,id,t)
 -- 204255 creates the fragment, not the consumption heal. Healing IDs
 -- below are distinct consume effects, not a cast+heal pair.
 if m.spec==577 and selected(m,201468) and (id==178963 or id==228532 or id==203794 or id==210042) then
  red(m,198013,5,t);red(m,179057,5,t)
 elseif m.spec==581 and A.plusSelected(m,218612) and (id==203794 or id==210042) then
  -- A peer/API sample can already include this heal. Never double-reduce it.
  -- The published modifier concerns charge recovery; do not spill into the next charge.
  local st=m.states[203720]
  if st and not st.authoritative then
   A.advance(st,t)
   if st.endAt then red(m,203720,math.min(1,st.endAt-t),t);m.dirty=true end
  end
 end
end
local function auraEvent(m,event,id,dest,stack,t)
 local selfAura=dest==m.guid; local apply=event=='SPELL_AURA_APPLIED' or event=='SPELL_AURA_REFRESH';local remove=event=='SPELL_AURA_REMOVED'
 if m.spec==252 and id==63560 and dest and A.pets[dest]==m and m.states[63560] then
  if apply then m.states[63560].darkEnded=nil elseif remove then m.states[63560].darkEnded=true end
 end
 -- Ranger's Finesse needs the hunter's own Vulnerable aura on the target.
 if m.spec==254 and id==187131 and dest then
  local key='vulnerable:'..dest
  if apply then m.marks[key]={id=id,dest=dest,at=t} elseif remove then m.marks[key]=nil end
 end
 -- Guardian Angel: only a fully observed natural expiry, not an early
 -- removal or the heal that consumes Guardian Spirit. Defer confirmation
 -- to the existing periodic sweep to allow heal/dispel event ordering.
 if m.spec==257 and id==47788 and dest then
  local key='guardian:'..dest;local mark=m.marks[key]
  if apply then
   local cast=m.guardianCast
   if cast and cast.dest==dest and t>=cast.at and t-cast.at<=.6 and not mark then
    m.marks[key]={id=id,dest=dest,at=t,guardian=true,cast=cast}
   end
  elseif remove and mark and not mark.removed then
   if selected(m,200209) and t-mark.at>=9.8 and t-mark.at<=10.5 then mark.removed=t
   else m.marks[key]=nil end
  end
 end
 if selfAura then
  if apply then m.auras[id]=t+60 elseif remove then m.auras[id]=nil end
  if id==195181 then
   if event=='SPELL_AURA_APPLIED' then m.bone=1 elseif event=='SPELL_AURA_APPLIED_DOSE' then m.bone=stack
   elseif event=='SPELL_AURA_REMOVED_DOSE' then if A.num(stack,0,20) and m.bone and m.bone>stack then red(m,221699,2*(m.bone-stack),t) end;m.bone=stack
   elseif remove then m.bone=nil end
  end
  if (id==87023 or id==87024) and event=='SPELL_AURA_APPLIED' and m.spec==63 then local s=A.state(m,86949,t);if s and not s.endAt then A.spend(s,t) end end
  if id==200183 and apply then m.auras[id]=t+30 end
  if id==200986 and apply then m.auras[id]=t+6 end -- DB2 duration 32: 6000 ms
 end
 if (id==48181 and m.class=='WARLOCK') or (id==115080 and m.spec==269 and selected(m,195266)) then
  local key=id..':'..tostring(dest)
  if apply then m.marks[key]={id=id,dest=dest,at=t} elseif remove and m.marks[key] then m.marks[key].removed=t end
 end
 if m.spec==259 and (id==2818) and apply and selected(m,238138) and t-(m.poisonAt or -10)>=.5 then m.poisonAt=t;red(m,192759,.5,t) end
end
function A.finalizePriority(m,t)
 for key,mark in pairs(m.marks) do
  if mark.guardian and mark.removed and t-mark.removed>=.3 then
   local st=m.states[47788]
   if mark.cast==m.guardianCast and selected(m,200209) and st and st.endAt and st.endAt>mark.removed+90 and (not st.castAt or st.castAt<=mark.at+.5) and not (st.authoritative and st.sampleAt and st.sampleAt>=mark.removed) then
    -- Do not lengthen a shorter existing cooldown (e.g. honor talent).
    red(m,47788,st.endAt-(mark.removed+90),t)
   end
   m.marks[key]=nil
  end
 end
end
function A.combat(...)
 local stamp,event,_,src,_,_,_,dest,_,_,_,id,_,_,a,b,c,d,e,f,g=...
 if event=='SWING_MISSED' or event=='SWING_DAMAGE' then
  local actor=event=='SWING_MISSED' and A.members[dest] or A.members[src]
  local t=now();A.plusBrewSwing(actor,stamp,event,src,dest,id,select(21,...),t)
  if event=='SWING_MISSED' then A.plusParry(actor,stamp,event,src,dest,nil,id,t) end;return
 end
 if event=='SPELL_MISSED' then A.plusParry(A.members[dest],stamp,event,src,dest,id,a,now());return end
 if not event or (event~='UNIT_DIED' and event~='UNIT_DESTROYED' and event~='SPELL_SUMMON' and event~='SPELL_CAST_SUCCESS' and event~='SPELL_DAMAGE' and event~='SPELL_HEAL' and event~='SPELL_INTERRUPT' and event~='SPELL_DISPEL' and event~='SPELL_STOLEN' and event~='PARTY_KILL' and not event:find('^SPELL_AURA_')) then return end
 local t=now(); local m=A.members[src] or A.pets[src]; local target=A.members[dest]
 -- 48153 is the sacrifice heal. A dispel/steal can come from an enemy,
 -- so cancel before the source-member filter. This also handles reversed
 -- ordering relative to the aura removal.
 if dest and ((event=='SPELL_HEAL' and id==48153) or ((event=='SPELL_DISPEL' or event=='SPELL_STOLEN') and a==47788)) then
  for _,owner in pairs(A.members) do owner.marks['guardian:'..dest]=nil end
 end
 if event=='SPELL_DISPEL' or event=='SPELL_STOLEN' then return end
 if event=='UNIT_DIED' or event=='UNIT_DESTROYED' then
  if dest then A.pets[dest]=nil;A.summons[dest]=nil end
  if target then target.auras={};target.bone=nil;target.souls=nil;target.solarPending=nil;target.plusBrewPackets=nil;target.plusBrewStamp=nil;target.plusParryPackets=nil;target.plusParryStamp=nil;target.dedup={};target.glows={};A.auraDirty[target.guid]=true;A.glowSoon=true end
  for _,x in pairs(A.members) do for key,mark in pairs(x.marks) do
   if t-mark.at>20 then x.marks[key]=nil elseif mark.dest==dest then
    x.marks[key]=nil;local age=t-mark.at; if not mark.removed or t-mark.removed<=.35 then
     if mark.id==48181 and age<=11 then A.reset(x,48181) elseif mark.id==115080 and age<=8.35 then local s=x.states[115080];if s then red(x,115080,A.remaining(s,t)*.1*min(rank(x,195266) or 0,8),t) end end
    end
   end
  end end
  return
 end
 if target and (id==228696 or id==197912 or id==134735) and event:find('^SPELL_AURA_') then
  A.contextSoon=true
  if target.localPlayer then A.requestLocalRefresh() end
 end
 if id==195901 and target and event=='SPELL_AURA_APPLIED' then A.medallionEvent(target,id,t);return end
 if not m then return end
 if event=='SPELL_SUMMON' and dest then A.pets[dest]=m;A.summons[dest]=t+120;return end
 if event=='SPELL_CAST_SUCCESS' then A.cast(m,id,'CLEU',src,t,stamp,dest) end
 if event=='SPELL_INTERRUPT' then
  if id==97547 and dest then solarInterrupt(m,t) end
  local sourceFlags,destFlags=select(6,...),select(10,...)
  if bit and type(sourceFlags)=='number' and type(destFlags)=='number' and bit.band(sourceFlags,COMBATLOG_OBJECT_TYPE_PLAYER or 1024)~=0 and bit.band(destFlags,COMBATLOG_OBJECT_REACTION_HOSTILE or 64)~=0 then A.plusInterrupt(m,stamp,src,dest,id,a,t) end
  return
 end
 if event=='SPELL_HEAL' and src==m.guid and dest==m.guid then soul(m,id,t) end
 if event:find('^SPELL_AURA_') and type(id)=='number' then auraEvent(m,event,id,dest,b,t) end
 if event=='SPELL_DAMAGE' then
  -- Legion SPELL_DAMAGE: amount, overkill, school, resisted, blocked, absorbed, critical.
  if m.spec==63 and g==true and (id==133 or id==11366 or id==108853) and selected(m,155148) then red(m,190319,1,t) end
  -- Icecap: main/off-hand triggered damage IDs, with client proc ICD 500ms.
  if m.spec==251 and g==true and selected(m,207126) and (id==49143 or id==222026 or id==66196 or id==49020 or id==222024 or id==66198 or id==207230) then
   local st=m.states[51271]
   if st and t-(st.icecapAt or -10)>=.5 then st.icecapAt=t;red(m,51271,1,t) end
  end
  if m.spec==254 and id==19434 and dest and selected(m,248443) then
   local mark=m.marks['vulnerable:'..dest]
   if mark and t-mark.at<=7 then for _,sid in ipairs({186257,186265,109304}) do red(m,sid,5,t) end end
  end
  if id==116 and g and m.spec==64 and selected(m,195345) then red(m,12472,.5*(rank(m,195345) or 0),t) end
  if id==215775 and m.spec==63 and selected(m,215773) and t-(m.phoenixAt or -10)>=3 then m.phoenixAt=t;red(m,194466,10,t) end
  if (id==205164 or id==205165) and m.spec==251 and selected(m,238079) then red(m,190778,1,t) end
  if id==113780 and m.spec==259 and selected(m,238138) and t-(m.poisonAt or -10)>=.5 then m.poisonAt=t;red(m,192759,.5,t) end
 end
 if event=='PARTY_KILL' and m.spec==254 then red(m,109304,30,t) end
 if event=='PARTY_KILL' and m.spec==255 then if selected(m,203754) then A.reset(m,190925) end;local r=rank(m,203749);if r then red(m,109304,5*r,t) end end
end

end
do

local function now() return GetTime() end
A.summons={}; A.inspectNext={}; A.pendingInspect=nil
local function pvpInstance() local _,kind=IsInInstance();return kind=='arena' or kind=='pvp' end
function A.context(m)
 local p=pvpInstance();local active=p
 if m.pvpInstance and not p then m.remotePvp=nil;m.remotePvpAt=nil end
 if not active then for i=1,40 do
  local name,_,_,_,_,_,_,_,_,a10,a11=A.call(UnitBuff,m.unit,i); if not name then break end
  local id=type(a11)=='number' and a11 or type(a10)=='number' and a10
  if id==228696 or id==197912 or id==134735 then active=true;break end
 end end
 if not active and not m.localPlayer and m.remotePvp and m.remotePvpAt and now()-m.remotePvpAt<45 then active=true end
 local changed=m.pvp~=active or m.pvpInstance~=p;m.pvp,m.pvpInstance=active,p;if not active then m.medallionFallback=nil;m.medallionEvent=nil;m.states[208683]=nil;m.observed[208683]=nil end;if changed then m.plusParryPackets=nil;m.plusParryStamp=nil;for _,s in pairs(m.states) do s.authoritative=false;s.sampleAt=nil end end;return changed
end
local function playerSpec()
 local n=A.call(GetSpecialization);if n then return A.call(GetSpecializationInfo,n) end
end
-- Commit one snapshot and invalidate stale evidence without resetting unrelated cooldowns.
function A.commitTalents(m,selected)
 -- A retired talent may survive an incomplete inspect or be received from an older Plus peer.
 for id in pairs(selected) do
  if A.plusRetired(m,id) or (A.plusKnownTalent(id) and not A.plusTalent(m.spec,id)) or (id==235297 and selected[id]~="PVP") then selected[id]=nil;if m.grantedTalents then m.grantedTalents[id]=nil end end
 end
 local old=m.talents or {};local changed=false;local oldKind=A.medallionKind(m)
 for id in pairs(old) do if not selected[id] then changed=true end end
 for id,v in pairs(selected) do if old[id]~=v then changed=true end end
 if changed then m.plusBrewPackets=nil;m.plusBrewStamp=nil;m.plusParryPackets=nil;m.plusParryStamp=nil end
 m.talents=selected;m.talentSpec=m.spec
 if selected[208683] or selected[214027] or selected[196029] then m.medallionFallback=nil end
 local newKind=A.medallionKind(m)
 if oldKind~=newKind or not newKind or newKind==196029 then m.medallionEvent=nil;m.states[208683]=nil;m.observed[208683]=nil end
 for id in pairs(m.observed) do
  if A.talentControlled(m,id) and not (id==208683 and A.medallionSelected(m)) and not selected[A.scopeTalent(m,id)] then m.observed[id]=nil end
 end
 for id,st in pairs(m.states) do
  if A.talentControlled(m,id) and not (id==208683 and A.medallionSelected(m)) and not selected[A.scopeTalent(m,id)] then m.states[id]=nil
  elseif changed then st.authoritative=false;st.sampleAt=nil end
 end
 m.dirty=true
end
function A.readTalents(m,remote)
 local unit=m.unit;local group=A.call(GetActiveSpecGroup,remote,unit) or 1
 local selected,choices,grantedIDs={},{},{};local rows,readRows=0,0;local covered={}
 for tier=1,7 do
  local choice,readable;local cells=0
  for col=1,3 do
   local id,_,_,chosen,_,spellID,_,_,_,_,granted=A.call(GetTalentInfo,tier,col,group,remote,unit)
   if A.num(id,1,10000000) and A.num(spellID,1,10000000) and chosen~=nil then
    choices[spellID]=true;readable=true;cells=cells+1
    local plus=A.plusRow(m,spellID);local valid=not A.plusRetired(m,spellID) and (not A.plusKnownTalent(spellID) or A.plusTalent(m.spec,spellID)) and (not plus or (not plus.pvp and plus.row==tier)) and (not A.talentMeta[spellID] or A.talentRow(m,spellID))
    if valid and A.truth(chosen) and not choice then choice=spellID end
    -- Legion class rings can genuinely grant an additional talent via aura.
    if valid and A.truth(granted) then selected[spellID]=true;grantedIDs[spellID]=true end
   end
  end
  if cells==3 or choice then covered[tier]=true;readRows=readRows+1 end
  if choice then selected[choice]=true;rows=rows+1 end
 end
 local pvp,readable,_,pvpCovered=A:LegionReadSelectedPvp(group,remote,unit,C_SpecializationInfo)
 local pcount=0;for id in pairs(pvp) do local plus=A.plusRow(m,id);if not A.plusRetired(m,id) and ((plus and plus.pvp) or (not A.plusKnownTalent(id) and (not A.talentMeta[id] or A.talentRow(m,id)))) then selected[id]='PVP';A.pvpIDs[id]=true;pcount=pcount+1 end end
 -- Keep prior selections only for rows whose API data is unavailable, not for readable deselections.
 if m.talentSpec==m.spec then
  for id,v in pairs(m.talents) do
   local r=A.talentRow(m,id)
   if r and ((v=='PVP' and r.pvp and ((r.row and not pvpCovered[r.row]) or (not r.row and not readable and pcount==0))) or (v==true and not r.pvp and not covered[r.row])) then
    selected[id]=v
    if m.grantedTalents and m.grantedTalents[id] then grantedIDs[id]=true end
   elseif not r and remote and v==true and readRows==0 and not A.LegionItemModifiers[id] and not A.LegionSetModifiers[id] then selected[id]=v end
  end
  for id in pairs(m.talentChoices or {}) do local r=A.talentRow(m,id);if not r or not covered[r.row] then choices[id]=true end end
 end
 m.grantedTalents=grantedIDs
 m.talentChoices=choices
 if not remote then
  -- Spellbook fallback is for non-talent modifiers only. Never restore an unselected talent.
  for _,id in ipairs(A.LegionModifierIDs) do
   if not A.talentControlled(m,id) and not A.LegionArtifactTraitIDs[id] and not A.LegionItemModifiers[id] and not A.LegionSetModifiers[id] and A.known(id) then selected[id]=true end
  end
  local ranks,artifactStatus=A:LegionArtifactRankSnapshot(m.spec); m.ranks=ranks or {}
  if artifactStatus~='noMatchingArtifact' then
   for id in pairs(A.LegionArtifactTraitSpecs[m.spec] or {}) do if not A.talentControlled(m,id) and not m.ranks[id] and not A.LegionRankedArtifactTraits[id] and A.known(id) then selected[id]=true end end
  end
 end
 if not m.pvpInstance then
  local equipped={};for i=1,19 do local id=A.call(GetInventoryItemID,unit,i);if id then equipped[id]=true end end
  for mod,item in pairs(A.LegionItemModifiers) do if equipped[item] then selected[mod]=true end end
  for mod,r in pairs(A.LegionSetModifiers) do if r.spec==m.spec then local count=0;for _,item in ipairs(r.items) do if equipped[item] then count=count+1 end end;if count>=r.count then selected[mod]=true end end end
 end
 if pvpCovered[1] and not selected[208683] and not selected[214027] and not selected[196029] then
  local base=(not remote and A.known(195710)) and 195710 or nil
  if A.medallionKind(m)~=base then m.states[208683]=nil;m.medallionEvent=nil end
  m.medallionFallback=base
 elseif not remote and not selected[208683] and not selected[214027] and not selected[196029] and A.known(195710) and not m.medallionFallback then
  m.medallionFallback=195710
 end
 A.commitTalents(m,selected);m.talentRows=rows;m.pvpRows=pcount
end
function A.requestLocalRefresh()
 A.refreshSoon=true
 local t=now();A.refreshRetries={t+.30,t+.75,t+1.5,t+3,t+5}
end
function A.retryLocalRefresh(t)
 local q=A.refreshRetries
 if q and q[1] and t>=q[1] then
  repeat table.remove(q,1) until not q[1] or t<q[1]
  A.refreshSoon=true
 end
end
function A.updateLocal()
 local m=A.player;if not m then return end
 local spec=playerSpec();if A.specOwner[spec]~=m.class then spec=m.spec end
 if spec~=m.spec then m.spec=spec;m.states={};m.observed={};m.ranks={};m.talents={};m.talentChoices={};m.grantedTalents={};m.talentSpec=nil;m.medallionFallback=nil;m.medallionEvent=nil;m.chargeMismatch={};m.auras={};m.marks={};m.guardianCast=nil;m.dedup={};m.castPackets=nil;m.plusInterruptPackets=nil;m.plusInterruptStamp=nil;m.plusInterruptSpec=nil;m.plusBrewPackets=nil;m.plusBrewStamp=nil;m.plusParryPackets=nil;m.plusParryStamp=nil;m.bone=nil;m.souls=nil;m.solarPending=nil;m.glows={};A.lastSent={};A.syncQueue={};A.lastMeta=nil;A.syncFailures=nil end
 A.context(m);m.haste=A.readLocalHaste(m.haste)
 A.readTalents(m,false);A.sampleSoon=true;A.sendMetaSoon=true
end
local function fullName(unit)
 local n,r=A.call(UnitFullName,unit);if not n then n,r=UnitName(unit) end
 if not n then return nil end
 if not r or r=='' then r=A.call(GetRealmName) or '' end
 return n..'-'..r:gsub('%s','')
end
function A.roster()
 local old=A.members;local new,units,order,pets={},{},{},{};local raid=A.truth(IsInRaid())
 local function add(unit,pet)
  local guid=UnitGUID(unit);local _,cl=UnitClass(unit);if not guid or not A.specs[cl] then return end
  if new[guid] then units[unit]=new[guid];local pg=pet and UnitGUID(pet);if pg then pets[pg]=new[guid] end;return end
  local m=old[guid] or A.newMember(guid,unit,cl);m.unit=unit;m.class=cl;m.localPlayer=A.truth(UnitIsUnit(unit,'player'))
  if m.localPlayer then m.unit='player';A.player=m end
  m.name=UnitName(unit);m.fullName=fullName(unit);local _,_,race=UnitRace(unit);m.race=race;m.level=UnitLevel(unit);m.petUnit=pet;m.dirty=true
  new[guid]=m;units[unit]=m;units[m.unit]=m;order[#order+1]=m
  local pg=pet and UnitGUID(pet);if pg then pets[pg]=m end
  A.context(m)
 end
 A.player=nil
 add('player','pet')
 if raid then for i=1,math.min(40,GetNumGroupMembers() or 0) do add('raid'..i,'raidpet'..i) end
 else for i=1,math.min(4,GetNumSubgroupMembers() or 0) do add('party'..i,'partypet'..i) end end
 for guid,expires in pairs(A.summons) do local owner=A.pets[guid];if owner and new[owner.guid] and expires>now() then pets[guid]=new[owner.guid] else A.summons[guid]=nil end end
 for guid in pairs(A.inspectNext) do if not new[guid] then A.inspectNext[guid]=nil end end
 local rosterChanged=false
 local petsChanged=false
 for guid,owner in pairs(A.pets) do if not pets[guid] or pets[guid].guid~=owner.guid then petsChanged=true;break end end
 if not petsChanged then for guid,owner in pairs(pets) do if not A.pets[guid] or A.pets[guid].guid~=owner.guid then petsChanged=true;break end end end
 for guid in pairs(old) do if not new[guid] then rosterChanged=true;break end end
 if not rosterChanged then for guid in pairs(new) do if not old[guid] then rosterChanged=true;break end end end
 A.members,A.units,A.order,A.pets=new,units,order,pets
 if rosterChanged then
  for _,m in pairs(new) do m.pendingMeta=nil end
  A.lastSent={};A.syncQueue={};A.lastMeta=nil;A.lastHello=nil;A.lastSamples=nil
  A.auraCache={};A.auraDirty={};A.glowSoon=true
 end
 if petsChanged then A.auraCache={};A.auraDirty={};A.glowSoon=true end
 if A.pendingInspect and not new[A.pendingInspect.guid] then A.pendingInspect=nil end
 A.updateLocal();A.layoutSoon=true;A.sendMetaSoon=true
end
-- FrameSort reads only the confirmed spec; neither addon writes the other's tables.
function ATT:GetFrameSortSpec(unit)
 local guid=type(unit)=='string' and UnitGUID(unit);local m=guid and A.members and A.members[guid]
 if m and m.frameSortSpecPending then return nil,true end
 if m and type(m.spec)=="number" and type(m.class)=="string" and A.specOwner[m.spec]==m.class then return m.spec end
end
local function frameSortChanged() A.frameSortChanged=true end
function A.registerFrameSort()
 local api=FrameSortApi
 if type(api)=="table" then
  for _,key in ipairs({"v3","v2","v1"}) do
   local version=api[key]
   local sorting=type(version)=="table" and version.Sorting
   if type(sorting)=="table" and type(sorting.RegisterPostSortCallback)=="function" then
    if sorting==A.frameSortRegistered then return end
    local callback
    callback=function()
     if A.frameSortRegistered==sorting and A.frameSortCallback==callback then frameSortChanged() end
    end
    local ok,result=pcall(sorting.RegisterPostSortCallback,sorting,callback)
    if ok and result~=false then A.frameSortRegistered=sorting;A.frameSortCallback=callback;return end
   end
  end
 end
 A.frameSortRegistered,A.frameSortCallback=nil,nil
end
function A.inspectTick(t)
 if InCombatLockdown() or InspectFrame and InspectFrame:IsShown() then A.pendingInspect=nil;return end
 if A.pendingInspect then
  if t-A.pendingInspect.at<4 then return end
  local guid=A.pendingInspect.guid; A.pendingInspect=nil;A.inspectNext[guid]=t+8
  -- Do not clear another addon or the inspect UI's pending data.
 end
 if t<(A.inspectThrottle or 0) or t<(A.externalInspectUntil or 0) then return end
 for _,m in ipairs(A.order) do
  if not m.localPlayer and (A.inspectNext[m.guid] or 0)<=t and (not m.metaAt or t-m.metaAt>45) and A.truth(A.call(CanInspect,m.unit,false)) then
   A.pendingInspect={guid=m.guid,at=t,unit=m.unit}; A.inspectThrottle=t+2;A.inspectNext[m.guid]=t+12;A.ownInspectCall=true;A.inspectSerial=(A.inspectSerial or 0)+1;A.call(_G.NotifyInspect,m.unit);A.ownInspectCall=false;return
  end
 end
end
function A.inspectReady(guid)
 local pending=A.pendingInspect;if not pending or pending.guid~=guid then return end
 A.pendingInspect=nil;local m=A.members[guid]
 if not m or UnitGUID(m.unit)~=guid then return end
 local spec=A.call(GetInspectSpecialization,m.unit)
 if A.specOwner[spec]==m.class then
  if m.spec and m.spec~=spec then m.states={};m.observed={};m.talents={};m.ranks={};m.talentChoices={};m.grantedTalents={};m.talentSpec=nil;m.medallionFallback=nil;m.medallionEvent=nil;m.auras={};m.marks={};m.guardianCast=nil;m.dedup={};m.castPackets=nil;m.plusInterruptPackets=nil;m.plusInterruptStamp=nil;m.plusInterruptSpec=nil;m.plusBrewPackets=nil;m.plusBrewStamp=nil;m.plusParryPackets=nil;m.plusParryStamp=nil;m.bone=nil;m.souls=nil;m.solarPending=nil;m.glows={} end
  m.spec=spec;m.frameSortSpecPending=nil;A.context(m);A.readTalents(m,true);A.inspectNext[guid]=now()+30
 else A.inspectNext[guid]=now()+8 end
 -- INSPECT_READY is broadcast. Clear only on the next frame, only if our request still owns the buffer.
 if A.inspectSerial and C_Timer and C_Timer.After and not (InspectFrame and InspectFrame:IsShown()) then
  local serial=A.inspectSerial
  C_Timer.After(0,function() if A.inspectSerial==serial and not A.pendingInspect and not InCombatLockdown() and not (InspectFrame and InspectFrame:IsShown()) then A.call(_G.ClearInspectPlayer) end end)
 end
end
local trackedBuffs={}
for _,e in pairs(A.index) do if type(e.buff)=='number' then trackedBuffs[e.buff]=true end end
A.auraCache={};A.auraDirty={}
function A.refreshAuras(t,all)
 if not A.db or not A.db.glow then A.auraCache={};A.auraDirty={};for _,m in ipairs(A.order) do m.glows={} end;return end
 local visited={}
 for _,m in ipairs(A.order) do
  local guid=m.guid;visited[guid]=true
  if all or A.auraDirty[guid] or not A.auraCache[guid] then
   local buffs={}
   for i=1,40 do
    local name,_,_,_,_,_,expires,caster,_,_,id=A.call(UnitBuff,m.unit,i)
    if not name then break end
    if trackedBuffs[id] and type(caster)=='string' then
     local source=A.call(UnitGUID,caster);local owner=source and (A.members[source] or A.pets[source])
     if owner and (expires==0 or A.num(expires,t, t+86400)) then
      local spells=buffs[owner.guid] or {};buffs[owner.guid]=spells
      spells[id]=math.max(spells[id] or 0,expires==0 and math.huge or expires)
     end
    end
   end
   A.auraCache[guid]=buffs
  end
 end
 A.auraDirty={}
 for guid in pairs(A.auraCache) do if not visited[guid] then A.auraCache[guid]=nil end end
 for _,m in ipairs(A.order) do m.glows={} end
 for _,buffs in pairs(A.auraCache) do for guid,spells in pairs(buffs) do
  local owner=A.members[guid];if owner then for id,expires in pairs(spells) do if expires>t then owner.glows[id]=math.max(owner.glows[id] or 0,expires) end end end
 end end
end
function A.refreshContexts()
 for _,m in ipairs(A.order) do if A.context(m) then m.dirty=true;if m.localPlayer then A.updateLocal();A.requestLocalRefresh() end end end
end
-- Local cooldown API is authoritative, but never turn the global cooldown into a spell cooldown.
function A.sampleLocal(t)
 local m=A.player;if not m then return end
 local gs,gd=A.call(GetSpellCooldown,61304);gs,gd=gs or 0,gd or 0
 -- Iterate the live catalogs in the original order without allocating a merged list on each sample.
 for group=1,3 do
 local entries
 if group==1 then entries=A.spell_db[m.class] else entries=A.spell_db[group==2 and 'RACIAL' or 'PVPTRINKET'] end
 if entries then for _,e in ipairs(entries) do local id=e.spellID
  if not e.pet and id~=86949 and id~=20608 and id~=108501 and not (id==208683 and (A.medallionKind(m)==214027 or A.medallionKind(m)==196029)) and A.applicable(m,e,false,true) then
   local raw=id; if id==208683 then raw=A.medallionKind(m) or id elseif e.class=='RACIAL' then raw=A:LegionRacialKnown(id) or id end
   if A.known(raw) or A.selected(m,id) or id==208683 and A.medallionSelected(m) then
    local s=A.state(m,id,t);local old=s and s.castAt
    if s and not (old and t-old<.28) then
     local c,n,start,d,rate=A.call(GetSpellCharges,raw)
     local blessed=m.class=='PALADIN' and m.spec==65 and (id==1022 or id==1044 or id==6940)
     local _,expected=A.model(m,e)
     local staleBlessed=blessed and ((expected>1 and n~=expected) or (expected==1 and A.num(n,2,20)))
     if blessed then
      m.chargeMismatch=m.chargeMismatch or {}
      if staleBlessed then m.chargeMismatch[id]={expected=expected,reported=n or 1,at=t};s.authoritative=false;s.sampleAt=nil;A.state(m,id,t)
      else m.chargeMismatch[id]=nil end
     end
     if staleBlessed then
      -- Preserve the estimated charge state until the client reports a compatible capacity.
      -- Do not publish these estimates as authoritative sync samples.
     elseif A.num(n,1,20) and A.num(c,0,n) then
      local r=0;local dur=A.num(d,.05,7200) and d or s.duration
      if A.num(rate,.01,100) then dur=dur/rate end
      if c<n and A.num(start,0,t+1) then r=math.max(0,start+dur-t) end
      if c==n or r>0 then A.applySample(m,id,r,dur,c,n,t) end
     else
      local start,d,enabled,rate=A.call(GetSpellCooldown,raw)
      if A.num(start,0,t+1) and A.num(d,0,7200) and (enabled==1 or enabled==true) then
       local gcd=gd>0 and math.abs(start-gs)<.05 and math.abs(d-gd)<.05
       if not gcd then
        if A.num(rate,.01,100) then d=d/rate end
        local rem=start+d-t
        if d>0 and rem>0 then A.applySample(m,id,rem,d,0,1,t)
        elseif not old or t-old>.6 then A.applySample(m,id,0,s.duration,1,1,t) end
       end
      end
     end
    end
   end
  end
 end
 end end
end

end
do

local PREFIX='ATTPLUS27v2'; A.prefix=PREFIX
local MAX_META_CHUNKS=48
local function now() return GetTime() end
local function channel()
 if LE_PARTY_CATEGORY_INSTANCE and A.truth(IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) then return 'INSTANCE_CHAT' end
 if A.truth(IsInRaid()) then return 'RAID' end
 if A.truth(IsInGroup()) then return 'PARTY' end
end
local function send(text)
 local ch=channel();if not ch or #text>245 or not A.syncReady or not A.db.sync then return end
 local fn=SendAddonMessage or C_ChatInfo and C_ChatInfo.SendAddonMessage
 if not fn then return false end
 local ok,result=pcall(fn,PREFIX,text,ch);return ok and result~=false
end
function A.initSync()
 local fn=RegisterAddonMessagePrefix or C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
 local ok=A.call(fn,PREFIX);A.syncReady=ok~=false and ok~=nil
 A.syncQueue={}; A.lastSent={}; A.syncGen=0; A.sendMetaSoon=true
end
local function queue(text) if #text<=245 and #A.syncQueue<512 then A.syncQueue[#A.syncQueue+1]=text end end
-- Frame the complete metadata snapshot before queueing anything. A missing,
-- duplicated or reordered fragment must not silently erase known talents.
local function chunk(kind,gen,tokens,packets)
 table.sort(tokens)
 local payload=''
 local function flush()
  if payload=='' then return end
  packets[#packets+1]=kind..'|'..gen..'|'..(#packets+1)..'|'..payload
  payload=''
 end
 for _,v in ipairs(tokens) do
  if #payload+#v+1>210 then flush() end
  payload=payload..v..','
 end
 flush()
end
function A.sendMeta()
 local m=A.player;if not m or not m.spec or not channel() then return end
 A.syncGen=A.syncGen+1;if A.syncGen>10000000 then A.syncGen=1 end
 local gen=A.syncGen;local ts,rs={},{}
 for id,v in pairs(m.talents) do if A.index[id] or A.LegionModifierIDSet[id] or A.talentMeta[id] or A.plusTalent(m.spec,id) then ts[#ts+1]=id..':'..(v=='PVP' and 'P' or m.grantedTalents and m.grantedTalents[id] and 'G' or '1') end end
 for id,r in pairs(m.ranks) do rs[#rs+1]=id..':'..r.base..':'..r.total end
 local packets={};chunk('T',gen,ts,packets);chunk('R',gen,rs,packets)
 if #packets>MAX_META_CHUNKS then return end
 for _,packet in ipairs(packets) do if #packet>245 then return end end
 A.syncQueue={} -- caller starts a new snapshot only after the previous one drains
 A.lastSent={} -- reissue exact samples after the new talent context
 queue('B|'..gen..'|'..m.spec..'|'..(m.pvp and 1 or 0)..'|'..(m.pvpInstance and 1 or 0)..'|'..A.hastePacket(m.haste)..'|'..#packets)
 for _,packet in ipairs(packets) do queue(packet) end
 queue('E|'..gen);A.lastMeta=now();A.metaBuildFailed=nil;return true
end
function A.syncTick(t)
 local ch=channel()
 if not A.db.sync or not A.syncReady or not ch then
  if not A.syncInactive then
   A.syncInactive=true;A.syncQueue={};A.lastSent={};A.lastMeta=nil;A.lastHello=nil;A.lastSamples=nil;A.syncChannel=nil;A.syncFailures=nil;A.sendMetaSoon=true
   for _,m in ipairs(A.order) do m.pendingMeta=nil end
  end
  return
 end
 if A.syncInactive or (A.syncChannel and A.syncChannel~=ch) then
  A.syncQueue={};A.lastSent={};A.lastMeta=nil;A.lastHello=nil;A.lastSamples=nil;A.syncFailures=nil;A.sendMetaSoon=true
  for _,m in ipairs(A.order) do m.pendingMeta=nil end
 end
 A.syncChannel=ch;A.syncInactive=false
 if t-(A.lastPendingSweep or -100)>=1 then
  A.lastPendingSweep=t
  for _,m in ipairs(A.order) do if m.pendingMeta and t-m.pendingMeta.at>20 then m.pendingMeta=nil end end
 end
 -- Do not replace a partially transmitted snapshot during rapid refreshes.
 if #A.syncQueue==0 and (A.sendMetaSoon or t-(A.lastMeta or -100)>30) then
  if t-(A.lastMeta or -100)>2 then
   A.sendMetaSoon=false
   if not A.sendMeta() then A.sendMetaSoon=true;A.metaBuildFailed=true;A.lastMeta=t;return end
  end
 end
 if t-(A.lastHello or -100)>30 then A.lastHello=t;A.lastSent={};queue('Q') end
 local drained=false
 if #A.syncQueue>0 then
  if t-(A.lastPacket or 0)>=.18 then
   A.lastPacket=t
   if send(A.syncQueue[1]) then table.remove(A.syncQueue,1);A.syncFailures=nil;drained=#A.syncQueue==0
   else
    A.syncFailures=(A.syncFailures or 0)+1
    if A.syncFailures>=3 then A.syncQueue={};A.syncFailures=nil;A.lastMeta=t;A.lastHello=nil;A.sendMetaSoon=true end
   end
  end
  if not drained then return end -- metadata must precede samples
 end
 -- A failed batch is retried from current values, not a stale queued sample.
 if A.metaBuildFailed then return end
 if not drained and A.sendMetaSoon and A.lastMeta and t-A.lastMeta<=2 then return end
 local m=A.player
 if m and t-(A.lastSamples or 0)>=.5 then
  A.lastSamples=t
  local packet='C|';local signatures={};local count=0
  local function flush()
   if packet~='C|' and send(packet) then for id,sig in pairs(signatures) do A.lastSent[id]=sig end end
   packet='C|';signatures={}
  end
  for id,s in pairs(m.states) do
   local e=A.index[id];A.advance(s,t)
   if e and not e.pet and (s.sampleAt and t-s.sampleAt<3 or id==86949 or id==20608 or id==108501 or (id==208683 and A.medallionKind(m)==214027 and m.medallionEvent)) and A.applicable(m,e,false,true) then
    local rem=math.max(0,(s.endAt or t)-t)
    local signature=string.format('%d:%d:%.1f:%.1f',s.charges,s.max,s.duration,s.endAt or 0)
    if A.lastSent[id]~=signature and count<14 then
     local v=string.format('%d:%.2f:%.2f:%d:%d',id,rem,s.duration,s.charges,s.max)
     if #packet+#v+1>235 then flush() end
     packet=packet..v..',';signatures[id]=signature;count=count+1
    end
   end
  end
  flush()
 end
end
local function senderMember(sender)
 if type(sender)~='string' then return end
 sender=sender:gsub('%s','');local exact,short
 for _,m in ipairs(A.order) do if not m.localPlayer and m.fullName==sender then exact=m;break elseif not m.localPlayer and not sender:find('-',1,true) and m.name==sender then if short then return nil end;short=m end end
 return exact or short
end
local function allowed(m,id,spec)
 local e=A.index[id];if not e then return false end
 if e.class=='RACIAL' or e.class=='PVPTRINKET' then return true end
 if e.class~=m.class then return false end
 if spec and not A.specMatches(e,{class=m.class,spec=spec}) then return false end
 return true
end
-- Validate the entire bounded packet before applying any of its tokens.
local function completeEntries(entries,pattern)
 local pos=1
 while pos<=#entries do
  local first,last=entries:find(pattern,pos)
  if first~=pos then return false end
  pos=last+1
 end
 return pos>1
end
function A.receive(prefix,message,ch,sender)
 if prefix~=PREFIX or not A.db.sync or type(message)~='string' or #message>255 or (ch~='PARTY' and ch~='RAID' and ch~='INSTANCE_CHAT') then return end
 local m=senderMember(sender);if not m then return end
 local t=now();local kind,body=message:match('^(%u)|(.+)$')
 if message=='Q' then if t-(m.lastRequest or -100)>5 then m.lastRequest=t;A.sendMetaSoon=true;A.lastSent={} end;return end
 if kind=='B' then
  local gen,spec,pvp,inst,haste,total=body:match('^(%d+)|(%d+)|([01])|([01])|(%d+)|(%d+)$');gen,spec,haste,total=tonumber(gen),tonumber(spec),tonumber(haste),tonumber(total)
  if not A.num(gen,1,10000000) or A.specOwner[spec]~=m.class or not A.num(haste,0,500) or not A.num(total,0,MAX_META_CHUNKS) then return end
  if m.pendingMeta and m.pendingMeta.gen==gen then m.pendingMeta=nil;return end
  m.pendingMeta={channel=ch,gen=gen,spec=spec,pvp=pvp=='1',instance=inst=='1',haste=haste,talents={},granted={},ranks={},at=t,total=total,received=0};return
 end
 if kind=='T' or kind=='R' or kind=='E' then
  local p=m.pendingMeta;if not p or t-p.at>20 then m.pendingMeta=nil;return end
  if p.channel~=ch then return end
  if kind=='E' then
   if not body:match('^%d+$') or tonumber(body)~=p.gen then return end
   if p.received~=p.total then m.pendingMeta=nil;return end
   local scope={class=m.class,spec=p.spec};local used,extra={},{}
   if p.talents[344359] and p.talents[450631] then m.pendingMeta=nil;return end
   for id,v in pairs(p.talents) do
    local r=A.talentRow(scope,id)
    if (A.talentMeta[id] or A.plusRow(scope,id)) and (not r or r.pvp~=(v=='PVP')) then m.pendingMeta=nil;return end
    if r and r.row then
     local key=(r.pvp and 'P' or 'N')..r.row
     if p.granted[id] then
      if r.pvp or extra[key] then m.pendingMeta=nil;return end;extra[key]=true
     else
      if used[key] then m.pendingMeta=nil;return end;used[key]=true
     end
    end
   end
   if m.spec and m.spec~=p.spec then m.states={};m.observed={};m.talentChoices={};m.talentSpec=nil;m.medallionFallback=nil;m.medallionEvent=nil;m.auras={};m.marks={};m.guardianCast=nil;m.dedup={};m.castPackets=nil;m.plusInterruptPackets=nil;m.plusInterruptStamp=nil;m.plusInterruptSpec=nil;m.plusBrewPackets=nil;m.plusBrewStamp=nil;m.plusParryPackets=nil;m.plusParryStamp=nil;m.bone=nil;m.souls=nil;m.solarPending=nil;m.glows={} end
   m.spec=p.spec;m.frameSortSpecPending=nil;m.grantedTalents=p.granted;A.commitTalents(m,p.talents);m.ranks=p.ranks;m.haste=p.haste;m.metaAt=t;m.pvp=p.pvp or m.pvpInstance
   m.remotePvp=p.pvp;m.remotePvpAt=t;m.pendingMeta=nil;m.dirty=true;return
  end
  local gen,seq,entries=body:match('^(%d+)|(%d+)|(.+)$');if tonumber(gen)~=p.gen then return end
  seq=tonumber(seq);if seq~=p.received+1 or seq>p.total then m.pendingMeta=nil;return end
  if not completeEntries(entries,kind=='T' and '%d+:[P1G],' or '%d+:%d+:%d+,') then m.pendingMeta=nil;return end
  p.received=seq
  if kind=='T' then
   for raw,flag in entries:gmatch('(%d+):([P1G]),') do
    local id=tonumber(raw)
    local newPlus=A.plusKnownTalent(id)
    if A.plusRetired({class=m.class,spec=p.spec},id) then
     -- Ignore retired talent evidence in its original specialization.
    elseif newPlus then
     local r=A.plusRow({class=m.class,spec=p.spec},id)
     if A.plusTalent(p.spec,id) and ((r and r.pvp and flag=='P') or (not (r and r.pvp) and flag=='1')) then
      local v=flag=='P' and 'PVP' or true
      if p.talents[id]~=nil and p.talents[id]~=v then m.pendingMeta=nil;return end
      p.talents[id]=v
     end
    elseif A.LegionModifierIDSet[id] or A.talentMeta[id] or allowed(m,id,p.spec) then
     local v=flag=='P' and 'PVP' or true
     if p.talents[id]~=nil and (p.talents[id]~=v or not not p.granted[id]~=(flag=='G')) then m.pendingMeta=nil;return end
     p.talents[id]=v;if flag=='G' then p.granted[id]=true end
    end
   end
  else
   for raw,b,r in entries:gmatch('(%d+):(%d+):(%d+),') do local id=tonumber(raw);b,r=tonumber(b),tonumber(r);if A.LegionModifierIDSet[id] and A:LegionValidArtifactRank(p.spec,id,b,r) then local old=p.ranks[id];if old and (old.base~=b or old.total~=r) then m.pendingMeta=nil;return end;p.ranks[id]={base=b,total=r} end end
  end
  return
 end
 if kind=='C' then
  if m.pendingMeta and t-m.pendingMeta.at<=20 then return end
  if not completeEntries(body,'%d+:%d+%.?%d*:%d+%.?%d*:%d+:%d+,') then return end
  for raw,rem,d,c,n in body:gmatch('(%d+):([%d.]+):([%d.]+):(%d+):(%d+),') do
   local id=tonumber(raw)
   if (id~=208683 or A.medallionKind(m)~=196029) and allowed(m,id,m.spec) and not A.replacement(m,id) and (not A.talentControlled(m,id) or A.selected(m,id) or id==208683 and A.medallionSelected(m)) then
    if A.applySample(m,id,tonumber(rem),tonumber(d),tonumber(c),tonumber(n),t) then m.observed[id]=true;m.dirty=true end
   end
  end
 end
end

end
local function profileSpell(spec,id)
 local t=db and db.isEnabledSpell and db.isEnabledSpell[tostring(spec)];return t and t[id]
end
local function hasMethod(o,k) return o and type(o[k])=='function' end
local function tooltipPadding() if hasMethod(GameTooltip,'SetPadding') then GameTooltip:SetPadding(16,0) end end
local function spellTexture(id) return select(3,GetSpellInfo(id)) or 134400 end
local function memberFor(unit,guid)
 return A.members[guid or UnitGUID(unit)] or A.pets[guid or UnitGUID(unit)]
end
local function setCD(icon,start,duration,enabled)
 if enabled then CooldownFrame_Set(icon.cd,start,duration,true,true) else CooldownFrame_Set(icon.cd,0,0,false) end
end
-- Cast feedback is separate from cooldown state and aura glow.
local function stopCastFlash(icon)
 if not icon.castFlash then return end
 icon.flashAnim:Stop();icon.newitemglowAnim:Stop()
 icon.flash:SetAlpha(0);icon.NewItemTexture:SetAlpha(0)
 icon.castFlashing=nil
end
local function playCastFlash(icon)
 if not icon.castFlash or not icon:IsVisible() then return end
 stopCastFlash(icon)
 icon.castFlashing=true
 icon.flashAnim:Play();icon.newitemglowAnim:Play()
end
local function updateIcon(icon,m,t)
 if icon.passiveMedallion then if icon.timerKey~='passive' then icon.active=nil;icon.starttime=0;icon.chargesText:SetText('');setCD(icon,0,0,false);icon.timerKey='passive' end;return end
 if icon.castFlashing and not db.castFlash then stopCastFlash(icon) end
 local st=m.states[icon.abilityID]
 if not st then
  local charges=icon.maxcharges or ''
  if icon.timerKey~='ready' or icon.timerCharges~=charges then
   icon.timerKey='ready';icon.timerCharges=charges;icon.active=nil;icon.starttime=0;icon.chargesText:SetText(charges);setCD(icon,0,0,false)
   if hasMethod(icon.cd,'SetDrawSwipe') then icon.cd:SetDrawSwipe(not icon.cd.__MSQ_HidSwipe) end
   if hasMethod(icon.cd,'SetHideCountdownNumbers') then icon.cd:SetHideCountdownNumbers(false) end
  end
  return
 end
 A.advance(st,t)
 local ending=math.max(st.endAt or 0,st.lockEnd or 0)
 local remaining=math.max(0,ending-t)
 local active=remaining>0 or nil
 icon.active=active;icon.starttime=st.endAt and st.endAt-st.duration or 0
 icon.maxcharges=st.max>1 and st.max or nil
 local charges=icon.maxcharges and st.charges or ''
 if icon.timerKey~='state' or icon.timerCharges~=charges then icon.chargesText:SetText(charges) end
 if icon.timerKey~='state' or icon.timerEnding~=ending or icon.timerCharges~=charges or icon.timerRawCharges~=st.charges or icon.timerDuration~=st.duration or icon.timerMax~=st.max or icon.timerLockEnd~=st.lockEnd or icon.timerLockDuration~=st.lockDuration or icon.timerActive~=active then
  icon.timerKey='state';icon.timerEnding=ending;icon.timerCharges=charges;icon.timerRawCharges=st.charges;icon.timerDuration=st.duration;icon.timerMax=st.max;icon.timerLockEnd=st.lockEnd;icon.timerLockDuration=st.lockDuration;icon.timerActive=active
  if active then local base=(st.lockEnd and st.lockEnd>(st.endAt or 0)) and (st.lockDuration or st.duration) or st.duration;local d=math.max(base,remaining);setCD(icon,ending-d,d,true) else setCD(icon,0,0,false) end
  if hasMethod(icon.cd,'SetDrawSwipe') then icon.cd:SetDrawSwipe(not icon.cd.__MSQ_HidSwipe and (st.charges==0 or (st.lockEnd or 0)>t)) end
  if hasMethod(icon.cd,'SetHideCountdownNumbers') then icon.cd:SetHideCountdownNumbers(st.max>1 and st.charges>0 and not (st.lockEnd and st.lockEnd>t)) end
 end
end

local function isRaidGr()
    local _, instanceType = IsInInstance()
   local isInRaidGr = IsInRaid()
    return isInRaidGr
end

function ATT:FindUnitByGUID(guid)
    local supportedUnits = (isRaidGr() and supportedRaidUnits) or supportedPartyUnits
    if guid then
        for i, unit in pairs(supportedUnits) do
            if UnitGUID(unit) == guid and ((isRaidGr() and ((validRaidUnits[unit] <= db.raidGroupSize) or (db.showSelf and guid == PlayerGUID))) or not isRaidGr()) then
                return unit
            end
        end
    end
end

function ATT:QueueInspect(guid)
    if guid then
        self:DequeueInspectByGUID(guid)
        inspect_queue[#inspect_queue+1] = guid
    end
end 

function ATT:DequeueInspectByGUID(guid)
    for i=1,#inspect_queue do
        if inspect_queue[i] == guid then
            table.remove(inspect_queue, i)
        end
    end
end

function ATT:InspectPlayer() A.updateLocal(); if A.player then A.player.dirty=true end end

function ATT:InspectIsReady(guid,unit) A.inspectReady(guid) end

function ATT:EnqueueInspect() A.roster();dbInspect=A.members; activeGUIDS={}; for guid,m in pairs(dbInspect) do activeGUIDS[guid]=m.states end end

function ATT:ProcessInspectQueue() A.inspectTick(GetTime()) end

function ATT:INSPECT_READY(guid) self:InspectIsReady(guid,self:FindUnitByGUID(guid)) end

function ATT:SavePositions()
    for k,anchor in ipairs(anchors) do
        local scale = anchor:GetEffectiveScale()
        local worldscale = UIParent:GetEffectiveScale()
        local x = (anchor:GetLeft() or 0) * scale
        local y = ((anchor:GetTop() or 0) * scale) - ((UIParent:GetTop() or 0) * worldscale)
        if not db.positions[k] then
            db.positions[k] = {}
        end
        db.positions[k].x = x
        db.positions[k].y = y
    end
end

local customframes = {
    [3] = { ctype = "ShadowUFRaidGR", cname = "ShadowedUnitFrames" , cframe = "SUFHeaderraid1RGUnitButton%d",},
    [4] = { ctype = "ShadowedUF", cname = "ShadowedUnitFrames" , cframe = "SUFHeaderpartyUnitButton%d", },
    [5] = { ctype = "ShadowUFRaid", cname = "ShadowedUnitFrames" , cframe = "SUFHeaderraidUnitButton%d",},
    [6] = { ctype = "Grid2", cname = "Grid2" , cframe = "Grid2LayoutHeader1UnitButton%d",},
    [7] = { ctype = "Nug", cname = "Nug" , cframe = "NugRaid1RGUnitButton%d",},
    [8] = { ctype = "HealBot", cname = "HealBot" , cframe = "HealBot_Action_HealUnit%d",},
    [9] = { ctype = "InvenRaidFrames3", cname = "InvenRaidFrames3" , cframe = "InvenRaidFrame3Group0UnitButton%d", },
    [10] = { ctype = "Plexus", cname = "Plexus" , cframe = "PlexusLayoutHeader1UnitButton%d", },
    [11] = { ctype = "ZPerl", cname = "ZPerl" , cframe = "XPerl_party%d", },
    [12] = { ctype = "ZPerl_RaidGR", cname = "ZPerl" , cframe = "XPerl_Raid_Grp1RGUnitButton%d",},
    [13] = { ctype = "ElvUI", cname = "ElvUI" , cframe = "ElvUF_PartyGroup1UnitButton%d", },
    [14] = { ctype = "ElvUIRaidGR", cname = "ElvUI" , cframe = "ElvUF_RaidGroup1RGUnitButton%d",},
    [15] = { ctype = "VuhDo", cname = "VuhDo" , cframe = "Vd1H%d",},
    [16] = { ctype = "Tukui", cname = "Tukui" , cframe = "TukuiPartyUnitButton%d",},
    [17] = { ctype = "Duf", cname = "Duf" , cframe = "DUF_PartyFrame%d",},
    [18] = { ctype = "PitBull4", cname = "PitBull4" , cframe = "PitBull4_Groups_PartyUnitButton%d",},
    [19] = { ctype = "ShestakUI_DPS", cname = "ShestakUIDPS" , cframe = "oUF_PartyDPSUnitButton%d",},
    [20] = { ctype = "ShestakUI",cname = "ShestakUI" , cframe = "oUF_PartyUnitButton%d", },
    [21] = { ctype = "KkthnxUI", cname = "KkthnxUI" , cframe = "oUF_PartyUnitButton%d",},
    [22] = { ctype = "NDui", cname = "NDui" , cframe = "oUF_PartyUnitButton%d",},
    [23] = { ctype = "RUF", cname = "RUF" , cframe = "oUF_RUF_PartyUnitButton%d",},
    [24] = { ctype = "GwRaid", cname = "Gw" , cframe = "GwRaidGridDisplay%d",},
    [25] = { ctype = "Gw", cname = "Gw" , cframe = "GwCompactparty%d", },
    [26] = { ctype = "Lime_Party", cname = "Lime" , cframe = "LimeGroup0UnitButton%d",},
    [27] = { ctype = "Cell", cname = "Cell" , cframe = "CellPartyFrameMember%d",},
    [28] = { ctype = "CellRaid", cname = "Cell" , cframe = "CellRaidFrameMember%d",},
    [29] = { ctype = "Grid2_Group", cname = "Grid2" , cframe = "Grid2LayoutHeader1RGUnitButton%d",},
    [30] = { ctype = "AshToAsh", cname = "AshToAsh" , cframe = "AshToAshUnit1RGUnit%d",},
    [31] = { ctype = "NDui-RaidGR", cname = "NDui" , cframe = "oUF_Raid1GRUnitButton%d",},
    [32] = { ctype = "AltzUI", cname = "AltzUI" , cframe = "Altz_PartyUnitButton%d",},
    [33] = { ctype = "AltzUI-Healer", cname = "AltzUI" , cframe = "Altz_HealerRaidUnitButton%d",},
    [34] = { ctype = "AltzUI-DPS", cname = "AltzUI" , cframe = "Altz_DpsRaidUnitButton%d",},
    [35] = { ctype = "ShestakUI_Heal", cname = "ShestakUI" , cframe = "oUF_RaidHeal1RGUnitButton%d",},
    [36] = { ctype = "GW2", cname = "GW2_UI" , cframe = "GwCompactPartyFrame%d",},
    [37] = { ctype = "Gw2_Raid", cname = "GW2_UI" , cframe = "GwCompactRaidFrame%d", },
    [38] = { ctype = "Gw2_Party", cname = "GW2_UI" , cframe = "GwPartyFrame%d", },
}  

-- Resolve only actual group-member frames; never change a secure unit button.
local function frameVisible(frame)
    return frame and (not frame.IsForbidden or not frame:IsForbidden()) and
        ((frame.IsVisible and frame:IsVisible()) or (not frame.IsVisible and frame.IsShown and frame:IsShown()))
end
local function groupUnit(unit)
    return type(unit)=="string" and (unit=="player" or unit:match("^party[1-4]$") or unit:match("^raid%d+$"))
end
local function frameGUID(frame,name)
    if not frameVisible(frame) or (name:match("^CompactRaidFrame%d+$") and frame.inUse==false) then return end
    local unit=frame.unit
    if name:find("^Vd") and groupUnit(frame.raidid) then unit=frame.raidid
    elseif name:find("^XPerl") and groupUnit(frame.partyid) then unit=frame.partyid
    elseif name:find("^Cell") and groupUnit(frame.unitid) then unit=frame.unitid end
    if not groupUnit(unit) and frame.GetAttribute then unit=frame:GetAttribute("unit") end
    if name=="PlayerFrame" and not groupUnit(unit) then unit="player" end
    if groupUnit(unit) then return UnitGUID(unit) end
end
local function addFrame(name)
    local frame=_G[name];local guid=frameGUID(frame,name)
    if guid and not hookedframes[guid] then hookedframes[guid]=frame;return true end
end
local function scanPattern(pattern,limit)
    if pattern:find("1RG",1,true) then
        for g=1,8 do local prefix=pattern:gsub("1RG",tostring(g));for i=1,5 do addFrame(format(prefix,i)) end end
    else
        for i=1,limit or 40 do addFrame(format(pattern,i)) end
    end
end
function ATT:CheckBlizzFrames()
    local compact = GetCVarBool and GetCVarBool("useCompactPartyFrames") or GetCVar and GetCVar("useCompactPartyFrames")=="1"
    local keepgr = CompactRaidFrameManager_GetSetting and CompactRaidFrameManager_GetSetting("KeepGroupsTogether")
    if compact or isRaidGr() then
        return keepgr and "CompactRaidGroup1RGMember%d" or "CompactRaidFrame%d"
    end
    return "PartyMemberFrame%d"
end
local function scanBlizzardPool()
    local container=CompactRaidFrameContainer
    local reservations=container and container.frameReservations
    local normal=reservations and reservations.raid and reservations.raid.reservations
    if type(normal)=="table" then
        for _,frame in pairs(normal) do
            if frame and frame.GetName then
                local guid=frameGUID(frame,frame:GetName() or "")
                if guid and not hookedframes[guid] then hookedframes[guid]=frame end
            end
        end
    else scanPattern("CompactRaidFrame%d",160) end
end
local function scanBlizzard(self)
    local pattern=self:CheckBlizzFrames()
    if pattern=="PartyMemberFrame%d" then
        scanPattern(pattern,4);addFrame("PlayerFrame")
    else
        -- Legion pools also contain main-tank/assist frames and pets; unit tokens are filtered above.
        if pattern=="CompactRaidGroup1RGMember%d" then
            if not isRaidGr() then scanPattern("CompactPartyFrameMember%d",5) end
            scanPattern(pattern);scanBlizzardPool()
        else
            scanBlizzardPool()
            if not isRaidGr() then scanPattern("CompactPartyFrameMember%d",5) end
            scanPattern("CompactRaidGroup1RGMember%d")
        end
        if not isRaidGr() then scanPattern("PartyMemberFrame%d",4);addFrame("PlayerFrame") end
    end
end
local function scanCustom(entry)
    scanPattern(entry.cframe)
    -- Recognize legacy flat and grouped ElvUI raid header names.
    if entry.ctype=="ElvUIRaidGR" then
        scanPattern("ElvUF_RaidGroup1RGUnitButton%d");scanPattern("ElvUF_RaidGroup1UnitButton%d")
    elseif entry.ctype=="ElvUI" then addFrame("ElvUF_Player") end
end
function ATT:FindFrames()
    hookedframes={}
    local mode=tonumber(db.attach) or 0
    if mode==0 then return end
    if mode==1 then
        -- Prefer visible third-party frames, not merely the first installed addon.
        for i=3,38 do local entry=customframes[i];if entry then
            local first=format(entry.cframe:gsub("1RG","1"),1)
            if _G[first] or (IsAddOnLoaded and IsAddOnLoaded(entry.cname)) then scanCustom(entry) end
        end end
        scanBlizzard(self)
    elseif mode==2 then scanBlizzard(self)
    elseif customframes[mode] then
        scanCustom(customframes[mode])
        if not isRaidGr() then addFrame("PlayerFrame") end
    end
end
local function anchorUnitFor(k)
    if isRaidGr() then return "raid"..k end
    if k==5 then return "player" elseif k<5 then return "party"..k end
end
local function anchorAllowed(k,guid)
    if not guid then return false end
    if guid==PlayerGUID then return not not db.showSelf end
    return not isRaidGr() or k<=(tonumber(db.raidGroupSize) or 5)
end
function ATT:UpdatePositions()
    db.positions = db.positions or {}
    self:FindFrames()
    local changed=false
    local attached=(tonumber(db.attach) or 0)~=0
    for k,anchor in ipairs(anchors) do
        local unit=anchorUnitFor(k);local guid=unit and UnitGUID(unit)
        local target=attached and guid and hookedframes[guid] or nil
        local usable=not attached or target~=nil or (not not self.testMode and guid~=nil and guid==PlayerGUID)
        local point,relative,relativePoint,x,y
        if target then
            point=db.growLeft and "BOTTOMLEFT" or "BOTTOMRIGHT";relative=target
            relativePoint=db.horizontal and (db.growLeft and "BOTTOMRIGHT" or "BOTTOMLEFT") or (db.growLeft and "TOPLEFT" or "TOPRIGHT")
            x,y=db.offsetX or 0,db.offsetY or 0
        else
            relative=UIParent
            local pos=db.positions[k]
            if pos and type(pos.x)=="number" and type(pos.y)=="number" then
                local scale=anchor:GetEffectiveScale();point,relativePoint="TOPLEFT","TOPLEFT";x,y=pos.x/scale,pos.y/scale
            else point,relativePoint="CENTER","CENTER";x,y=-240,160-(k-1)*44 end
        end
        local key=table.concat({point,relativePoint,tostring(x),tostring(y)},":")
        if anchor.frameTarget~=target or anchor.positionKey~=key or anchor.frameGUID~=guid or anchor.frameAvailable~=usable then
            local ok=pcall(function() anchor:ClearAllPoints();anchor:SetPoint(point,relative,relativePoint,x,y) end)
            anchor.positionKey=ok and key or nil;anchor.frameTarget=ok and target or nil;anchor.frameGUID=guid;anchor.frameAvailable=ok and usable or false
            changed=true
        end
        if not anchor.frameAvailable then
            anchor:Hide();for _,icon in ipairs(anchor.icons) do if icon:IsShown() then stopCastFlash(icon);icon:Hide() end end
        end
    end
    return changed
end

function ATT:CreateAnchors()
    local backdrop = {bgFile="Interface\\Tooltips\\UI-Tooltip-Background", edgeFile="", tile=false,}
    for i=1, 40 do
        local anchor = CreateFrame("Frame","ATTAnchor"..i ,ATTAnchor, BackdropTemplateMixin and "BackdropTemplate")
        local index = anchor:CreateFontString(nil,"ARTWORK","GameFontNormal")
        anchor:SetBackdrop(backdrop)
        anchor:SetHeight(15)
        anchor:SetWidth(15)
        anchor:SetBackdropColor(1,0,0,1)
        anchor:EnableMouse(true)
        anchor:SetMovable(true)
        anchor:Show()
        anchor.icons = {}
        anchor.HideIcons = function() for k,icon in ipairs(anchor.icons) do if icon.Stop then icon.Stop() else stopCastFlash(icon) end; icon:ClearAllPoints(); icon:Hide();icon.ability = nil; icon.abilityID = nil; icon.active = nil; icon.inUse = nil; icon.showing = nil; icon.seen = nil; end end
        anchor.StopAllIcons = function(flag) for k,icon in ipairs(anchor.icons) do if flag ~= "raidstop" or (flag == "raidstop" and icon.cooldown and icon.cooldown >= 120) then icon.Stop(); icon.seen = nil end  end end
        anchor.StopAllGlow = function(flag) for k,icon in ipairs(anchor.icons) do LGlows.HideOverlayGlow2(icon) end end
        anchor:SetScript("OnMouseDown",function(self,button) if button == "LeftButton" and db.attach == 0 then self:StartMoving(); end end)
        anchor:SetScript("OnMouseUp",function(self,button) if button == "LeftButton" and db.attach == 0 then self:StopMovingOrSizing(); ATT:SavePositions(); self.positionKey=nil end end)
        anchor:Hide()
        anchors[i] = anchor
        index:SetPoint("CENTER")
        index:SetText(i)
    end
end

local function getMasque()
    for _, stub in ipairs({"UwowCompatLibStub", "LibStub"}) do
        local registry = _G[stub]
        if type(registry) == "table" and type(registry.GetLibrary) == "function" then
            local ok, api = pcall(registry.GetLibrary, registry, "Masque", true)
            if ok and type(api) == "table" and type(api.Group) == "function" then return api end
        end
    end
end
local function masqueEnabled(icon)
    local group = icon.MasqueGroup
    return type(group)=="table" and not group.Deleted and not (type(group.db)=="table" and group.db.Disabled)
end
local function attachMasque(icon)
    local api = getMasque()
    if not api then return false end
    local ok, group = pcall(api.Group, api, "Ability Team Tracker")
    if not ok or type(group)~="table" or group.Deleted or type(group.AddButton)~="function" then return false end
    if icon.MasqueGroup ~= group or (type(group.Buttons)=="table" and not group.Buttons[icon]) then
        if type(icon.MasqueGroup)=="table" and icon.MasqueGroup ~= group and type(icon.MasqueGroup.RemoveButton)=='function' then icon.MasqueGroup:RemoveButton(icon) end
        group:AddButton(icon, {FloatingBG=false, Icon=icon.texture, Cooldown=icon.cd,
            Flash=false, Pushed=false, Disabled=false, Checked=false, Border=false,
            AutoCastable=false, Highlight=false, Name=false, Count=false, HotKey=false,
            Duration=false, Shine=false, PreserveCooldownColor=true, RestoreHost=true, HostIconLayer="ARTWORK"})
        icon.MasqueGroup=group
    end
    icon.castFlash:SetFrameLevel(icon.cd:GetFrameLevel()+1)
    return true
end
function ATT:RefreshMasque()
    local api=getMasque()
    if not api then return end
    if self.masqueAPI~=api and type(api.Register)=='function' then
        api:Register("Ability Team Tracker", function()
            if self.masqueAPI ~= api or getMasque() ~= api then return end
            for _,anchor in ipairs(anchors) do for _,icon in ipairs(anchor.icons) do
                ATT:ApplyIconTextureBorder(icon)
                icon.castFlash:SetFrameLevel(icon.cd:GetFrameLevel()+1)
                icon.timerKey=nil
            end end
        end)
        self.masqueAPI=api
    end
    for _,anchor in ipairs(anchors) do for _,icon in ipairs(anchor.icons) do
        attachMasque(icon); self:ApplyIconTextureBorder(icon)
    end end
end

local function CreateIcon(anchor)
    local icon = CreateFrame("Button",anchor:GetName().."Icon".. (#anchor.icons+1),ATTIcons,"ATTButtonTemplate")
    icon:SetSize(40,40)
    local cd = CreateFrame("Cooldown",icon:GetName().."Cooldown",icon,"CooldownFrameTemplate")
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
    icon.cd = cd
    -- Dedicated layer above cooldown swipe; no secure ActionButton inheritance.
    local effects=icon.castFlash
    effects:SetFrameLevel(cd:GetFrameLevel()+1)
    effects:EnableMouse(false)
    icon.flash=effects.flash;icon.NewItemTexture=effects.NewItemTexture
    icon.flashAnim=effects.flashAnim;icon.newitemglowAnim=effects.newitemglowAnim
    icon:SetScript('OnHide',function(self) stopCastFlash(self);if self.glowDuration then LGlows.HideOverlayGlow2(self);self.glowDuration=nil end;if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    icon.newitemglowAnim:SetScript('OnFinished',function() icon.castFlashing=nil;icon.NewItemTexture:SetAlpha(0) end)
    icon.flashAnim:SetScript('OnFinished',function() icon.flash:SetAlpha(0) end)
    cd:SetAllPoints(icon)
    if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
    icon.Start = function() local m=dbInspect[icon.GUID]; if m then updateIcon(icon,m,GetTime()) end end
    icon.Stop = function() stopCastFlash(icon);icon.active=nil;icon.starttime=0;icon.timerKey=nil;setCD(icon,0,0,false);if icon.glowDuration then LGlows.HideOverlayGlow2(icon);icon.glowDuration=nil end end
    icon.SetTimer = function() icon.Start() end
    icon.SetOldTimer=icon.SetTimer
    local texture = icon:CreateTexture(nil,"ARTWORK")
    texture:SetAllPoints(true)
    icon.texture = texture

    ATT:ApplyIconTextureBorder(icon)

    icon.chargesText = icon:CreateFontString(nil, nil, "DialogButtonHighlightText")
    icon.chargesText:SetTextColor(1, 1, 1)
    icon.chargesText:SetText("")
    icon.chargesText:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT")

    -- tooltip:
    if not db.showTooltip then icon:EnableMouse(false) end
    icon:SetScript('OnEnter', function()
        if db.showTooltip and icon.abilityID then
            GameTooltip:ClearLines()
            GameTooltip:SetOwner(icon, "ANCHOR_CURSOR")
            GameTooltip:SetSpellByID(icon.displayID or icon.abilityID)
            GameTooltip:AddLine("ID: "..(icon.displayID or icon.abilityID) , 1, 1, 1)
            tooltipPadding()
            icon:EnableMouse(true)
        end
    end)

    icon:SetScript('OnLeave', function()
        if db.showTooltip and icon.abilityID then
            GameTooltip:ClearLines()
            GameTooltip:Hide()
            icon:EnableMouse(true)
        end
    end)

    attachMasque(icon)
    ATT:ApplyIconTextureBorder(icon)

    return icon
end

-- adds a new icon
function ATT:AddIcon(icons,anchor)
	local newicon = CreateIcon(anchor)
	icons[#icons+1] = newicon
	return newicon
end

function ATT:ApplyIconTextureBorder(icon)
    icon.texture:SetVertexColor(1,1,1)
    if masqueEnabled(icon) then return end
    -- A disabled Masque group must not leave a shrunken Blizzard skin behind.
    if db.showIconBorders then
		icon.texture:SetTexCoord(0,1,0,1)
	else
	    icon.texture:SetTexCoord(0.07,0.9,0.07,0.90)
	end
end

function ATT:UpdateAnchorGUID(unit,guid,specInspect)
 local anchor=self:CheckValidAnchor(unit); if not anchor then return end
 if type(anchor.frameGUID)=="string" and anchor.frameGUID~=guid then return end
 local m=memberFor(unit,guid); if not m then anchor:HideIcons();return end
 anchor.GUID=guid;anchor.class=m.class;anchor.spec=tostring(m.spec)
 local icons=anchor.icons;local num=1; local used={};local t=GetTime()
 local function add(id,cd,n,entry)
  local displayID=id==208683 and A.medallionKind(m) or id
  local passive=displayID==196029
  if used[id] or not A.call(GetSpellInfo,displayID) or (cd<=0 and not passive) then return end
  used[id]=true
  local icon=icons[num] or self:AddIcon(icons,anchor)
  if icon.GUID~=guid or icon.abilityID~=id or icon.displayID~=displayID then icon.Stop();icon.timerKey=nil end
  icon.GUID=guid;icon.abilityID=id;icon.displayID=displayID;icon.passiveMedallion=passive;icon.ability=GetSpellInfo(displayID);icon.texture:SetTexture(spellTexture(displayID))
  icon.cooldown=cd;icon.maxcharges=n>1 and n or nil;icon.inUse=true;icon.showing=nil
  icon.race=entry and entry.class=='RACIAL' and m.race or nil
  icon.excluded=entry and (entry.class=='RACIAL' or entry.class=='PVPTRINKET') or nil
  if entry and not passive and (n>1 or m.states[id]) then A.state(m,id,t) end
  self:ApplyIconTextureBorder(icon);updateIcon(icon,m,t);num=num+1
 end
 for _,e in ipairs(A.spell_db.PVPTRINKET) do if A.medallionEnabled(m,db) and A.applicable(m,e,false,true) then local cd,n=A.model(m,e);add(e.spellID,cd,n,e) end end
 for _,e in ipairs(A.spell_db.RACIAL) do if db.isEnabledRacial[e.spellID] and A.applicable(m,e,false,true) then local cd,n=A.model(m,e);add(e.spellID,cd,n,e) end end
 if m.spec and dbImport[m.class] and dbImport[m.class][tostring(m.spec)] then
  local spec=tostring(m.spec)
  for _,v in ipairs(self:MergeTable(m.class,spec)) do
   local id=v.ability;local e=A.index[id]
   if v.custom then
    if db.isEnabledSpell[spec][id..'custom'] and A.customApplicable(m,id) then add(id,v.cooldown,1,nil) end
   elseif e and profileSpell(spec,id) and A.applicable(m,e,false,true) then local cd,n=A.model(m,e);add(id,cd,n,e) end
  end
 end
 for i=num,#icons do local icon=icons[i];icon.Stop();icon.inUse=nil;icon.abilityID=nil;icon.ability=nil;icon:Hide() end
 m.dirty=false;self:ToggleDisplay(anchor,guid)
end

function ATT:ToggleDisplay(anchor, unitGuid)
    local icons = anchor.icons
    local unavailable = (tonumber(db.attach) or 0)~=0 and anchor.frameAvailable==false and not self.testMode
    local lastActiveIndex = 0
    local oldActiveIndex = 0
    local count = 0

    -- hiding icons before anchoring
    for k, icon in ipairs(icons) do
        ATT:ApplyIconTextureBorder(icon)
        if db.showTooltip then icon:EnableMouse(true) else icon:EnableMouse(false) end     -- click-through
        if not unavailable and icon and icon.abilityID and icon.inUse and unitGuid and unitGuid == anchor.GUID and icon.GUID == unitGuid then
            icon.showing = icon.active or icon.passiveMedallion or (icon.abilityID==208683 and db.showMedallionReady) or not db.hidden
        else
            icon.showing=nil
        end
        icon:ClearAllPoints()
        -- Do not hide an unchanged visible icon: OnHide would cancel its flash.
        if not icon.showing then stopCastFlash(icon);icon:Hide() end
    end

    --show icons
    for k, icon in ipairs(icons) do
        if icon and icon.abilityID and icon.showing and icon.inUse and unitGuid and unitGuid == anchor.GUID and icon.GUID == unitGuid then
        if db.reverseIcons then
           if db.IconRows > 1 then
                if lastActiveIndex == 0 then
                    icon:SetPoint(db.growLeft and "TOPLEFT" or "TOPRIGHT", anchor, db.growLeft and "BOTTOMRIGHT" or "BOTTOMLEFT")
                elseif (count >= db.IconRows and count % db.IconRows == 0)  then
                    icon:SetPoint(db.growLeft and "LEFT" or "RIGHT", icons[oldActiveIndex], db.growLeft and "RIGHT" or "LEFT" , db.growLeft and 1 * db.iconOffsetY or -1 * db.iconOffsetY, 0)
                else
                    icon:SetPoint(db.growLeft and "TOP" or "TOP", icons[lastActiveIndex], db.growLeft and "BOTTOM" or "BOTTOM" ,0 , -1 * db.iconOffsetX)
                end
            else
                if lastActiveIndex == 0 then
                    icon:SetPoint(db.growLeft and "TOPLEFT" or "TOPRIGHT", anchor, db.growLeft and "BOTTOMRIGHT" or "BOTTOMLEFT", db.growLeft and 1 * db.iconOffsetY or -1 * db.iconOffsetY, 0)
                else
                    icon:SetPoint(db.growLeft and "LEFT" or "RIGHT", icons[lastActiveIndex], db.growLeft and "RIGHT" or "LEFT", db.growLeft and 1 * db.iconOffsetY or -1 * db.iconOffsetY, 0)
                end
            end
        else
            if db.IconRows > 1 then
                if lastActiveIndex == 0 then
                    icon:SetPoint(db.growLeft and "TOPRIGHT" or "TOPLEFT", anchor, db.growLeft and "BOTTOMLEFT" or "BOTTOMRIGHT")
                elseif (count >= db.IconRows and count % db.IconRows == 0)  then
                    icon:SetPoint(db.growLeft and "RIGHT" or "LEFT", icons[oldActiveIndex], db.growLeft and "LEFT" or "RIGHT" , db.growLeft and -1 * db.iconOffsetY or db.iconOffsetY, 0)
                else
                    icon:SetPoint(db.growLeft and "TOP" or "TOP", icons[lastActiveIndex], db.growLeft and "BOTTOM" or "BOTTOM" ,0 , -1 *db.iconOffsetX)
                end
            else
                if lastActiveIndex == 0 then
                    icon:SetPoint(db.growLeft and "TOPRIGHT" or "TOPLEFT", anchor, db.growLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", db.growLeft and -1 * db.iconOffsetY or db.iconOffsetY, 0)
                else
                    icon:SetPoint(db.growLeft and "RIGHT" or "LEFT", icons[lastActiveIndex], db.growLeft and "LEFT" or "RIGHT", db.growLeft and -1 *  db.iconOffsetY or  db.iconOffsetY, 0)
                end
            end
         end   
            
            lastActiveIndex = k
            if (count == 0 or (count >= db.IconRows and count % db.IconRows == 0)) then oldActiveIndex = count == 0 and k or lastActiveIndex end
            count = count +1
            icon:Show()
        end
    end
end

function ATT:UpdateIcons()
    if self.testMode then self:TestMode(true);return end
    for k,anchor in ipairs(anchors) do
        local unit=anchorUnitFor(k);local guid=unit and UnitGUID(unit)
        if anchorAllowed(k,guid) then
            if db.lock or anchor.frameAvailable==false then anchor:Hide() else anchor:Show() end
            self:UpdateAnchorGUID(unit,guid)
        else
            anchor:Hide();anchor:HideIcons();anchor.GUID=nil
        end
    end
end

function ATT:ApplyAnchorSettings()
    local _, instanceType = IsInInstance()
    ATTAnchor.isPVP = (A.player and A.player.pvp) or instanceType == "arena" or instanceType == "pvp"
    ATTIcons:SetScale(db.scale or 1)

    if  (db.isEnabledVisibility.arena and instanceType == "arena") or
        (db.isEnabledVisibility.dungeons and instanceType == "party") or
        (db.isEnabledVisibility.scenarios and instanceType == "scenario") or
        (db.isEnabledVisibility.inraid and instanceType == "raid") or
        (db.isEnabledVisibility.inbg and instanceType == "pvp" ) or
        (db.isEnabledVisibility.outside and instanceType == "none")
    then
        ATTIcons:Show(); self:Show();
    else
        ATTIcons:Hide();
    end
    if not db.lock and ATTIcons:IsShown() then ATTAnchor:Show() else ATTAnchor:Hide() end

    self:UpdatePositions();
    if self.testMode then self:TestMode(true) else self:UpdateIcons() end;
end

function ATT:UNIT_AURA(unit) local m=A.members[UnitGUID(unit)];if m then A.contextSoon=true;A.glowSoon=true;A.auraDirty[m.guid]=true end end

function ATT:Dampening()
 local _,kind=IsInInstance();local percentage
 if db.dampening and kind=='arena' then
  -- Legion UnitDebuff: spellID is return 11, timeMod is return 16,
  -- and the first aura effect value is return 17.
  for i=1,40 do
   local name,_,_,_,_,_,_,_,_,_,id,_,_,_,_,_,value=UnitDebuff('player',i)
   if not name then break end
   if id==110310 then percentage=value;break end
  end
 end
 if type(percentage)=='number' then
  if not ATTDampframe.text then ATTDampframe:SetPoint('TOP',UIParent,'TOP',0,-100);ATTDampframe:SetSize(150,15);ATTDampframe.text=ATTDampframe:CreateFontString(nil,'BACKGROUND','GameFontNormal');ATTDampframe.text:SetAllPoints() end
  ATTDampframe.text:SetText((DampeningName or 'Dampening')..': '..percentage..'%');ATTDampframe:Show()
 else ATTDampframe:Hide() end
end

function ATT:PLAYER_ENTERING_WORLD()
 PlayerGUID=UnitGUID('player');local _,kind=IsInInstance();local old=A.instanceKind;A.instanceKind=kind
 if old and old~='arena' and kind=='arena' then for _,m in pairs(A.members) do m.states={};m.dedup={};m.castPackets=nil;m.plusInterruptPackets=nil;m.plusInterruptStamp=nil;m.plusInterruptSpec=nil;m.plusParryPackets=nil;m.plusParryStamp=nil;m.plusBrewPackets=nil;m.plusBrewStamp=nil;m.auras={};m.marks={};m.guardianCast=nil;m.glows={};m.medallionEvent=nil;m.medallionFallback=nil;m.bone=nil;m.souls=nil;m.solarPending=nil;m.dirty=true end;A.lastSent={};A.auraCache={};A.auraDirty={};A.glowSoon=true end
 self:UpdateGroup();self:Dampening()
end

function ATT:GROUP_ROSTER_UPDATE() self:UpdateGroup() end

function ATT:UpdateGroup() self:EnqueueInspect(true); self:ApplyAnchorSettings() end

function ATT:FindAbilityByName(abilities, name)
    if abilities then
        for i, v in pairs(abilities) do
            if v and v.ability and v.ability == name then return v, i end
        end
    end
end

function ATT:FindAbilityByID(abilities, id)
    if abilities then
        for i, v in pairs(abilities) do
            if v and v.id and v.id == id then return v, i end
        end
    end
end

function ATT:GetUnitByGUID(guid)
    local validUnits = (isRaidGr() and validRaidUnits) or validPartyUnits
    for k,v in pairs(validUnits) do
        if guid and UnitGUID(k) == guid and ((isRaidGr() and ((validRaidUnits[k] <= db.raidGroupSize) or (db.showSelf and guid == PlayerGUID))) or not isRaidGr()) then
            return k
        end
    end
end

function ATT:CheckValidUnit(unit)
    local validUnits = (isRaidGr() and validRaidUnits) or validPartyUnits
    for k,v in pairs(validUnits) do
        if unit and k == unit and ((isRaidGr() and ((validRaidUnits[k] <= db.raidGroupSize) or (db.showSelf and UnitGUID(unit) == PlayerGUID))) or not isRaidGr()) then
            return k
        end
    end
end

function ATT:CheckValidAnchor(unit)
    -- The engine stores our own member as "player" even in a raid.
    if isRaidGr() and (unit=="player" or unit=="pet") then
        local guid=UnitGUID("player")
        if guid then for i=1,40 do if UnitGUID("raid"..i)==guid then return anchors[i] end end end
        return
    end
    local validUnits = (isRaidGr() and validRaidUnits) or validPartyUnits
    return anchors[validUnits[unit]]
end

function A.onCast(m,id)
 if ATT.testMode then return end
 local anchor=ATT:CheckValidAnchor(m.unit);if not anchor or anchor.GUID~=m.guid then return end
 for _,icon in ipairs(anchor.icons) do if icon.inUse and icon.abilityID==id and icon.GUID==m.guid and (id~=208683 or icon.displayID==A.medallionKind(m)) then
  -- A cast in Hidden Mode must reveal the icon before starting the effect.
  if db.castFlash and icon.castFlash then
   updateIcon(icon,m,GetTime())
   if db.hidden and icon.active and not icon:IsShown() then ATT:ToggleDisplay(anchor,m.guid) end
   playCastFlash(icon)
  end
  local spec=tostring(m.spec);local sound=db.alertCD[spec];local text=db.alertCDtext[spec]
  if sound and sound[id] and PlaySound then PlaySound(8959,'Master') end
  if text and text[id] and UIErrorsFrame then UIErrorsFrame:AddMessage((icon.ability or tostring(id))..' - '..(m.name or '?')) end
  break
 end end
end
function ATT:StartCooldown(spellName,unit,id,source)
 local guid=UnitGUID(unit);local m=memberFor(unit,guid);if m then A.cast(m,id,source or 'UNIT',guid,GetTime()) end
end
function ATT:COMBAT_LOG_EVENT_UNFILTERED(...)
 if select('#',...)>0 then A.combat(...) elseif type(CombatLogGetCurrentEventInfo)=='function' then A.combat(CombatLogGetCurrentEventInfo()) end
end
function ATT:UNIT_SPELLCAST_SUCCEEDED(unit,a,b,c,d)
 local id=type(d)=='number' and d or (type(a)=='string' and type(b)=='number' and c==nil and d==nil and b or nil)
 if id then self:StartCooldown(nil,unit,id,'UNIT') end
end

function ATT:StopAllIcons(flag) for _,m in pairs(A.members) do for id,st in pairs(m.states) do if flag~='raidstop' or st.duration>=120 then A.reset(m,id) end end;m.dirty=true end end

function ATT:StopAllGlow()
    for k,anchor in ipairs(anchors) do
        anchor:StopAllGlow()
    end
end

function ATT:SendUpdate() A.sendMetaSoon=true end

function ATT:CHAT_MSG_ADDON(prefix,message,dist,sender) A.receive(prefix,message,dist,sender) end

function ATT:PLAYER_EQUIPMENT_CHANGED() A.refreshSoon=true end

function ATT:PLAYER_SPECIALIZATION_CHANGED(unit) if unit=='player' then A.requestLocalRefresh();if selectedDB and selectedDB.autoselectprofile then self:CheckProfile();self:UpdateScrollBar();self:ApplyAnchorSettings();if self.panel and self.panel.UpdateToggle then self.panel:UpdateToggle() end end else local m=A.units[unit];if m then A.inspectNext[m.guid]=0;m.metaAt=nil;m.frameSortSpecPending=true;m.pendingMeta=nil;if A.pendingInspect and A.pendingInspect.guid==m.guid then A.pendingInspect=nil end end end end

function ATT:CVAR_UPDATE(cvar)
  if type(cvar)=="string" and (cvar:lower()=="use_raid_style_party_frames" or cvar:lower()=="usecompactpartyframes") then
    C_Timer.After(0.1, function() self:ApplyAnchorSettings(); end)
  end  
end

function ATT:CheckProfile()
    local function validProfile(key)
        return key == "DEFAULT" or key == "HEALER" or key == "TANK"
            or key == "Extra1" or key == "Extra2" or key == "DAMAGER"
    end
    if not validProfile(selectedDB.ProfileSelected) then selectedDB.ProfileSelected = "DEFAULT" end

    if selectedDB.autoselectprofile == true then
        local _,_,classid = UnitClass("player")
        local specNum =  GetSpecialization()
        local spec = specNum and select(5,GetSpecializationInfo(specNum))
        if validProfile(spec) then selectedDB.ProfileSelected = spec end
    end

    db = selectedDB[selectedDB.ProfileSelected]
    if type(db) ~= "table" then selectedDB.ProfileSelected = "DEFAULT"; db = selectedDB.DEFAULT end
    A.db=db
    if not A.specs[db.classSelected] then db.classSelected="WARRIOR" end
    if A.specOwner[tonumber(db.specSelected)]~=db.classSelected then db.specSelected=tostring(A.specs[db.classSelected][1])
    else db.specSelected=tostring(db.specSelected) end
end

function ATT:LoadProfiles()
 local function copy(t) local r={};for k,v in pairs(t) do r[k]=type(v)=='table' and copy(v) or v end;return r end
 for _,saved in ipairs({ATTDBPlus2027,ATTCharDBPlus2027}) do
  if saved.legionSchema~=1 then
   for _,key in ipairs({'DEFAULT','HEALER','TANK','Extra1','Extra2','DAMAGER'}) do
    local p=type(saved[key])=='table' and saved[key] or {};local d=copy(A.Defaults)
    for k,v in pairs(p) do if type(v)==type(d[k]) then d[k]=v end end
    saved[key]=d
   end
   saved.legionSchema=1
  end
  for _,key in ipairs({'DEFAULT','HEALER','TANK','Extra1','Extra2','DAMAGER'}) do
   if type(saved[key])~='table' then saved[key]=copy(A.Defaults) end
   for k,v in pairs(A.Defaults) do if type(saved[key][k])~=type(v) then saved[key][k]=type(v)=='table' and copy(v) or v end end
   local p=saved[key]
   for _,id in ipairs(A.medallionIDs) do if type(p.medallionVariants[id])~='boolean' then p.medallionVariants[id]=true end end
   for _,field in ipairs({'isEnabledSpell','customSpells','iconOrder','alertCD','alertCDtext'}) do
    for spec in pairs(A.specOwner) do local k=tostring(spec);if type(p[field][k])~='table' then local v=A.Defaults[field][k];p[field][k]=type(v)=='table' and copy(v) or {} end end
   end
   for _,list in pairs(p.customSpells) do if type(list)=='table' then for i=#list,1,-1 do local v=list[i];if type(v)~='table' or not A.num(v.ability,1,10000000) or not A.num(v.cooldown,.1,7200) then table.remove(list,i) end end end end
   local function bounded(k,lo,hi,integer) local v=tonumber(p[k]);if not A.num(v,lo,hi) then v=A.Defaults[k] end;p[k]=integer and math.floor(v) or v end
   bounded('scale',.05,2);bounded('IconRows',1,5,true);bounded('raidGroupSize',1,40,true);bounded('attach',0,38,true)
   for _,k in ipairs({'offsetX','offsetY','iconOffsetX','iconOffsetY'}) do bounded(k,-1000,1000) end
   for k,v in pairs(p.positions) do if type(v)~='table' or not A.num(v.x,-100000,100000) or not A.num(v.y,-100000,100000) then p.positions[k]=nil end end
  end
 end
 selectedDB=ATTDBPlus2027.profilebychar == true and ATTCharDBPlus2027 or ATTDBPlus2027
end

local function ATT_OnLoad(self,event,name)
 if name~=addon then return end
 self:UnregisterEvent('ADDON_LOADED')
 ATTDBPlus2027=type(ATTDBPlus2027)=='table' and ATTDBPlus2027 or {};ATTCharDBPlus2027=type(ATTCharDBPlus2027)=='table' and ATTCharDBPlus2027 or {}
 A:LegionBindScanDB(ATTDBPlus2027)
 self:LoadProfiles();self:CheckProfile();self:CreateAnchors();self:CreateOptions();self:UpdateScrollBar();self:FindFrameType()
 A.initSync();ATTInspectFrame:Hide();ATTDampframe:Hide()
 if type(hooksecurefunc)=='function' and type(NotifyInspect)=='function' then
  hooksecurefunc('NotifyInspect',function(unit) if not A.ownInspectCall then A.inspectSerial=(A.inspectSerial or 0)+1;A.pendingInspect=nil;A.externalInspectUntil=GetTime()+4 end end)
  if type(ClearInspectPlayer)=='function' then hooksecurefunc('ClearInspectPlayer',function() A.inspectSerial=(A.inspectSerial or 0)+1;A.pendingInspect=nil;A.externalInspectUntil=GetTime()+1 end) end
 end
 A.registerFrameSort()
 local events={'PLAYER_ENTERING_WORLD','PLAYER_SPECIALIZATION_CHANGED','PLAYER_EQUIPMENT_CHANGED','GROUP_ROSTER_UPDATE','UNIT_AURA','COMBAT_LOG_EVENT_UNFILTERED','UNIT_SPELLCAST_SUCCEEDED','INSPECT_READY','CHAT_MSG_ADDON','CVAR_UPDATE','UNIT_PET','PLAYER_TALENT_UPDATE','PLAYER_PVP_TALENT_UPDATE','ACTIVE_TALENT_GROUP_CHANGED','SPELLS_CHANGED','ARTIFACT_UPDATE','ARTIFACT_XP_UPDATE','ARTIFACT_POWER_CHANGED','SPELL_UPDATE_COOLDOWN','SPELL_UPDATE_CHARGES','PLAYER_REGEN_ENABLED','UNIT_SPELL_HASTE','ADDON_LOADED','PLAYER_LOGIN'}
 for _,ev in ipairs(events) do pcall(self.RegisterEvent,self,ev) end
 self:SetScript('OnEvent',function(f,e,...) if f[e] then f[e](f,...) end end)
 local elapsed,slow,frameElapsed=0,0,0
 self:SetScript('OnUpdate',function(f,dt)
  elapsed=elapsed+dt;slow=slow+dt;frameElapsed=frameElapsed+dt;if elapsed<.15 then return end;elapsed=0;local t=GetTime()
  if frameElapsed>=.5 or A.frameSortChanged then
   frameElapsed=0;A.frameSortChanged=false;A.registerFrameSort()
   if (tonumber(db.attach) or 0)~=0 and (f.testMode or ATTIcons:IsShown()) and f:UpdatePositions() then
    if f.testMode then f:TestMode(true) else f:UpdateIcons() end
   end
  end
  A.retryLocalRefresh(t)
  if A.refreshSoon then A.refreshSoon=false;A.updateLocal();A.contextSoon=true;if f.testMode then f:TestMode(true) end end
  if A.contextSoon or A.refreshSoon then A.contextSoon=false;A.refreshContexts() end
  if A.sampleSoon or t-(A.lastSample or 0)>=.5 then A.sampleSoon=false;A.lastSample=t;A.sampleLocal(t) end
  if slow>=2 then slow=0;f:ProcessInspectQueue();A.refreshContexts();A.refreshAuras(t,true);A.glowSoon=false;f:Dampening();for guid,exp in pairs(A.summons) do if exp<=t then A.summons[guid]=nil;A.pets[guid]=nil end end;for _,m in ipairs(A.order) do A.finalizePriority(m,t);for key,mark in pairs(m.marks) do if t-mark.at>20 then m.marks[key]=nil end end end end
  if A.glowSoon and t-(A.lastGlowScan or 0)>=.25 then A.lastGlowScan=t;A.glowSoon=false;A.refreshAuras(t,false) end
  A.syncTick(t)
  if A.layoutSoon then A.layoutSoon=false;if not f.testMode then f:UpdateIcons() end end
  for _,anchor in ipairs(anchors) do
   local m=A.members[anchor.GUID]
   if m and m.dirty and not f.testMode and UnitGUID(m.unit)==anchor.GUID then f:UpdateAnchorGUID(m.unit,m.guid) end
   if m and not f.testMode then local relayout=false
    for _,icon in ipairs(anchor.icons) do if icon.inUse then local was=icon.active;updateIcon(icon,m,t);if was~=icon.active then relayout=true end
     do local e=A.index[icon.abilityID];local active=db.glow and icon:IsVisible() and e and e.buff and m.glows and (m.glows[e.buff] or 0)>t
      if active and not icon.glowDuration then LGlows.ShowOverlayGlow2(icon);icon.glowDuration=true elseif not active and icon.glowDuration then LGlows.HideOverlayGlow2(icon);icon.glowDuration=nil end
     end
    end end
    if relayout and db.hidden then f:ToggleDisplay(anchor,m.guid) end
   end
  end
 end)
 SLASH_ATTLEGION1='/att';SlashCmdList.ATTLEGION=function(msg)
  msg=(msg or ''):lower():match('^%s*(.-)%s*$')
  if msg=='status' then print(A.version..' | '..#A.order..A.L(' участников | ',' members | ')..tostring(A.player and A.player.spec));for _,m in ipairs(A.order) do local id=A.medallionKind(m);print((m.name or m.unit)..': '..(id and (GetSpellInfo(id) or tostring(id)) or A.L('PvP-талант неизвестен','PvP talent unknown'))) end
  elseif msg=='pvpclean' or msg=='pvptactical' or msg=='pvprestore' then
   if InCombatLockdown() then print(A.L('Изменение набора вне боя.','Change the selection out of combat.'));return end
   if msg~='pvprestore' then
    local n,added=A.ApplyPvPSelection(db,msg=='pvptactical')
    print(A.L('PvP: отключено второстепенных: ','PvP: optional disabled: ')..n..A.L('; важных включено: ','; tactical enabled: ')..added)
   else
    if not A.RestorePvPSelection(db) then print(A.L('Нет сохранённого набора.','No saved selection.'));return end
    print(A.L('Предыдущий набор восстановлен.','Previous selection restored.'))
   end
   if self.testMode then self:TestMode(true) else self:UpdateIcons() end
   self:UpdateScrollBar()
  elseif msg=='audit' then local n,missing=0,0;for id in pairs(A.index) do n=n+1;if not GetSpellInfo(id) then missing=missing+1 end end;print('Spell IDs: '..n..'; missing: '..missing)
  elseif msg=='scan' or msg=='pvpaudit' then A.updateLocal();A.sampleLocal(GetTime());local m=A.player;if m then local names,spellNames,talentNames={},{},{};for id in pairs(m.talents) do names[id]=GetSpellInfo(id) or tostring(id) end;for id in pairs(A.index) do spellNames[id]=GetSpellInfo(id) or tostring(id) end;for _,id in ipairs(A.medallionIDs) do spellNames[id]=GetSpellInfo(id) or tostring(id) end;for id in pairs(A.talentMeta) do talentNames[id]=GetSpellInfo(id) or tostring(id) end;for _,id in ipairs(A.LegionModifierIDs) do talentNames[id]=GetSpellInfo(id) or tostring(id) end;ATTDBPlus2027.legionScan.lastScan={spec=m.spec,talents=m.talents,selectedTalentNames=names,spellNames=spellNames,talentNames=talentNames,ranks=m.ranks,pvp=m.pvp,chargeMismatch=m.chargeMismatch};print(A.L('Сканирование сохранено в ATT.lua (SavedVariables): способности и таланты с названиями клиента.','Scan saved to ATT.lua SavedVariables with localized spell and talent names.'))
   if msg=='pvpaudit' and m.class=='PALADIN' and m.spec==65 then
    print('PvP: '..tostring(m.pvp)..' | 199454: '..tostring(not not A.selected(m,199454)))
    for _,id in ipairs({1022,1044,6940}) do local x=m.chargeMismatch and m.chargeMismatch[id];if x then print(tostring(GetSpellInfo(id) or id)..': model '..x.expected..' / API '..x.reported..' (estimated)') end end
   end
  end
  elseif msg=='artifact' then local r,why=A:LegionReadArtifact(true,A.player and A.player.spec);if r then ATTDBPlus2027.legionScan.lastArtifact=r;if A.player and A.player.spec then A:LegionArtifactRankSnapshot(A.player.spec,r);A.requestLocalRefresh() end;print('Artifact saved') else print(why or 'No artifact data') end
  elseif msg=='frames' then
   self:UpdatePositions();if not self.testMode then self:UpdateIcons() end
   print('Attach mode: '..tostring(db.attach))
   for k,anchor in ipairs(anchors) do if anchor.frameGUID then print(tostring(anchorUnitFor(k))..' -> '..(anchor.frameTarget and (anchor.frameTarget:GetName() or '(unnamed)') or 'no visible frame')) end end
  elseif msg=='resetui' then db.positions={};self:ApplyAnchorSettings()
  elseif msg=='test' then self:TestMode()
  else InterfaceOptionsFrame_OpenToCategory(self.panel);InterfaceOptionsFrame_OpenToCategory(self.panel) end
 end
 C_Timer.After(0.5,function() self:PLAYER_ENTERING_WORLD() end)
 
end
function ATT:UNIT_PET(unit) if not unit or A.units[unit] then self:UpdateGroup() end end
function ATT:PLAYER_TALENT_UPDATE() A.requestLocalRefresh() end
ATT.PLAYER_PVP_TALENT_UPDATE=ATT.PLAYER_TALENT_UPDATE
ATT.ACTIVE_TALENT_GROUP_CHANGED=ATT.PLAYER_TALENT_UPDATE
ATT.SPELLS_CHANGED=ATT.PLAYER_TALENT_UPDATE
ATT.ARTIFACT_UPDATE=ATT.PLAYER_TALENT_UPDATE
ATT.ARTIFACT_XP_UPDATE=ATT.PLAYER_TALENT_UPDATE
ATT.ARTIFACT_POWER_CHANGED=ATT.PLAYER_TALENT_UPDATE
function ATT:SPELL_UPDATE_COOLDOWN() A.sampleSoon=true end
ATT.SPELL_UPDATE_CHARGES=ATT.SPELL_UPDATE_COOLDOWN
function ATT:PLAYER_REGEN_ENABLED()
 if InCombatLockdown() then return end
 A.refreshSoon=true;self:ApplyAnchorSettings();self:RefreshMasque()
end
function ATT:PLAYER_LOGIN() self:RefreshMasque() end
function ATT:ADDON_LOADED(name) if name=="Masque" or name=="Masque_Caith" then C_Timer.After(0,function() self:RefreshMasque() end) elseif name=="FrameSort" then A.registerFrameSort();A.frameSortChanged=true end end
function ATT:UNIT_SPELL_HASTE(unit)
 local m=A.player;if unit~='player' or not m then return end
 local old=m.haste;local value=A.readLocalHaste(old)
 if old==value then return end
 m.haste=value;m.dirty=true;A.sampleSoon=true
 -- Coalesce integer changes through the existing rate-limited metadata queue.
 if A.hastePacket(old)~=A.hastePacket(value) then A.sendMetaSoon=true end
end
function ATT:TestMode(refresh)
 if self.testMode and not refresh then self.testMode=false;self.testAnchor=nil;self:UpdateGroup();return end
 self.testMode=true;local m=A.player;if not m then self.testMode=false;return end
 local anchor=self:CheckValidAnchor(m.unit or 'player');if not anchor then self.testMode=false;return end
 if self.testAnchor~=anchor then
  for _,other in ipairs(anchors) do if other~=anchor then other:HideIcons();other:Hide();other.GUID=nil end end
  self.testAnchor=anchor
 end
 self:UpdatePositions();anchor.GUID=m.guid;anchor.spec=tostring(m.spec);local count=0;local used={}
 local function add(id,cd,n,displayID)
  displayID=displayID or id;local passive=displayID==196029
  if used[displayID] or not GetSpellInfo(displayID) or (cd<=0 and not passive) then return end
  used[displayID]=true;count=count+1;local icon=anchor.icons[count] or self:AddIcon(anchor.icons,anchor)
  icon.Stop();icon.GUID=m.guid;icon.abilityID=id;icon.displayID=displayID;icon.passiveMedallion=passive;icon.ability=GetSpellInfo(displayID);icon.texture:SetTexture(spellTexture(displayID));icon.cooldown=cd;icon.maxcharges=n>1 and n or nil;icon.chargesText:SetText(n>1 and n-1 or '');icon.inUse=true;icon.active=not passive;icon.starttime=GetTime();setCD(icon,GetTime(),cd,not passive)
 end
 if db.isEnabledTrinkets[208683] then for _,id in ipairs(A.medallionIDs) do if db.medallionVariants[id]~=false then add(208683,({[208683]=120,[214027]=60,[196029]=0,[195710]=180})[id],1,id) end end end
 for _,e in ipairs(A.spell_db.RACIAL) do if db.isEnabledRacial[e.spellID] and A.applicable(m,e,false,true) then local cd,n=A.model(m,e);add(e.spellID,cd,n) end end
 for _,v in ipairs(self:MergeTable(m.class,tostring(m.spec))) do
  local id=v.ability;local e=A.index[id];local enabled=v.custom and db.isEnabledSpell[tostring(m.spec)][id.."custom"] or not v.custom and profileSpell(m.spec,id);local eligible=v.custom and A.customApplicable(m,id) or not v.custom and e and A.applicable(m,e,false,true)
  if enabled and eligible then if v.custom then add(id,v.cooldown,1) else local cd,n=A.model(m,e);add(id,cd,n) end end
 end
 for i=count+1,#anchor.icons do local icon=anchor.icons[i];icon.Stop();icon.inUse=nil;icon.abilityID=nil;icon.ability=nil;icon:Hide() end
 ATTIcons:Show();anchor:Show();self:ToggleDisplay(anchor,m.guid)
end
function ATT:MergeTable(class ,specID)
    local newdbSpells = {}
    
    if specID ~= "PVP" then
        if type(db.isEnabledSpell[specID]) ~= "table" then db.isEnabledSpell[specID] = {} end
        if type(db.customSpells[specID]) ~= "table" then db.customSpells[specID] = {} end
        if type(db.iconOrder[specID]) ~= "table" then db.iconOrder[specID] = {} end
        if type(db.alertCD[specID]) ~= "table" then db.alertCD[specID] = {} end
        if type(db.alertCDtext[specID]) ~= "table" then db.alertCDtext[specID] = {} end
    end

    local dbSpells = dbImport[class] and dbImport[class][specID]
    local dbiconOrder = db.iconOrder[specID]
    local dbcustomSpells = db.customSpells[specID]
    local customSeen = {}


    if dbSpells then
        for _,v in ipairs(dbSpells) do
            local entry={};for k,x in pairs(v) do entry[k]=x end;table.insert(newdbSpells, entry)
        end
    end
    if specID ~= "PVP" then
        if dbcustomSpells then
            for _,v in pairs(dbcustomSpells) do
                if type(v)=="table" and A.num(v.ability,1,10000000) and A.num(v.cooldown,.1,7200) and not customSeen[v.ability] and A.customScope({class=class,spec=tonumber(specID)},v.ability) then
                    customSeen[v.ability]=true;local entry={};for k,x in pairs(v) do entry[k]=x end;table.insert(newdbSpells,entry)
                end
            end
        end

        for _,v in pairs(newdbSpells) do
            v.order = tonumber(dbiconOrder[v.ability]) or 10
        end
    end
    table.sort(newdbSpells, function(a, b)
        if a.ability==b.ability then return not a.custom and not not b.custom end
        if (a.order) == (b.order) then  return (a.ability) < (b.ability) else
            return (a.order) < (b.order) end end)

    return newdbSpells
end

function ATT:FindAbilityIcon(ability, id)
    if id then return GetSpellTexture(id) end
end



-- Panel
-------------------------------------------------------------

local SO = ATTPrivateLibStub("LibATTSimpleOptions")

-- The list uses a fixed-width canvas, but individual localized spell names
-- may wrap to more than two lines. Keep the order column outside the label.
local function LayoutAbilityRow(button, width, orderbtn)
    local label = button.Text
    local labelWidth = math.max(1, width - 32 - (orderbtn and 66 or 0))
    label:SetWidth(labelWidth)
    label:SetHeight(0)
    local textHeight = math.max(16, math.ceil(label:GetStringHeight() or 0))
    local height = math.max(32, textHeight + 6)
    label:SetHeight(textHeight)
    button:SetHeight(height)
    button:SetHitRectInsets(0, -labelWidth-2, 0, 0)
    if orderbtn then
        orderbtn:ClearAllPoints()
        orderbtn:SetPoint("LEFT", button, "RIGHT", labelWidth + 6, 0)
    end
    return height
end

local function CreateListButton(parent,index)
    local button = CreateFrame("CheckButton",parent:GetName().."Row"..index,parent,"InterfaceOptionsCheckButtonTemplate")
    button:SetSize(24,32)
    button.Text:SetFont(GameFontNormal:GetFont(),11)
    button.Text:ClearAllPoints();button.Text:SetPoint("LEFT",button,"RIGHT",2,0)
    button.Text:SetWidth(parent:GetWidth()-32);button.Text:SetHeight(30)
    button.Text:SetJustifyH("LEFT");button.Text:SetJustifyV("MIDDLE")
    button.Text:SetWordWrap(true);button.Text:SetNonSpaceWrap(true)
    return button
end

local function CreateListOrderbtn(parent,index)
    local orderbtn = CreateFrame("button",parent:GetName().."Order"..index,parent, "UIPanelButtonTemplate")
    orderbtn:SetSize(62,24)
    return orderbtn
end

local function CreateEditBox(name,parent,width,height)
    local editbox = CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    editbox:SetHeight(height)
    editbox:SetWidth(width)
    editbox:SetAutoFocus(false)
    editbox:SetNumeric(true)
    editbox:SetMaxLetters(8)
    local label = editbox:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
    label:SetText(name)
    label:SetPoint("BOTTOMLEFT", editbox, "TOPLEFT",-3,0)
    return editbox
end

function ATT:FindFrameType()
    self.attachDropdown.values = {
            0, A.L("Без привязки","Do Not Attach"),
            1, A.L("Автопривязка","Auto attach UI"),
            2, A.L("Рамки Blizzard","Blizzard UI"),
     }
    for x=3,38 do local v=customframes[x]
        local checkframe = format(string.gsub(v.cframe, "1RG", 1), 1)
        if (_G[checkframe] or IsAddOnLoaded(v.cname)) then
         tinsert(self.attachDropdown.values, x);
         tinsert(self.attachDropdown.values, v.ctype);
        end
    end
    self.attachDropdown.doRefresh()
end

-- Measure the font regions in canvas units before placing adjacent rows.
local function MeasureOptionLabel(label, width)
    label:SetWidth(math.max(1, width))
    label:SetHeight(0)
    label:SetWordWrap(true)
    label:SetNonSpaceWrap(true)
    local height = math.max(14, math.ceil(label:GetStringHeight() or 0))
    label:SetHeight(height)
    return height
end

local function LayoutMainOptions(canvas, toggleRows, sliderRows)
    local y = 114
    local columns = {15, 200, 385}
    for _, row in ipairs(toggleRows) do
        local height = 0
        for col, toggle in pairs(row) do
            local label = _G[toggle:GetName().."Text"]
            local labelHeight = MeasureOptionLabel(label, 150)
            local buttonHeight = math.max(24, toggle:GetHeight() or 0)
            toggle:ClearAllPoints()
            toggle:SetPoint("TOPLEFT", canvas, "TOPLEFT", columns[col], -y)
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", toggle, "TOPRIGHT", 2, -4)
            label:SetJustifyH("LEFT")
            label:SetJustifyV("TOP")
            toggle:SetHitRectInsets(0, -152, 0, -math.max(0, labelHeight+4-buttonHeight))
            height = math.max(height, buttonHeight, labelHeight+4)
        end
        y = y + height + 8
    end
    y = y + 12
    for _, row in ipairs(sliderRows) do
        local titleHeight, bodyHeight, limitHeight, valueHeight = 0, 0, 0, 0
        for _, slider in ipairs(row) do
            local name = slider:GetName()
            slider:SetWidth(155)
            titleHeight = math.max(titleHeight, MeasureOptionLabel(_G[name.."Text"], 165))
            bodyHeight = math.max(bodyHeight, slider:GetHeight() or 0)
            limitHeight = math.max(limitHeight, MeasureOptionLabel(_G[name.."Low"], 73), MeasureOptionLabel(_G[name.."High"], 73))
            if slider.currentText then
                valueHeight = math.max(valueHeight, MeasureOptionLabel(slider.currentText, 155))
            end
        end
        for col, slider in ipairs(row) do
            local name = slider:GetName()
            local title, low, high = _G[name.."Text"], _G[name.."Low"], _G[name.."High"]
            slider:ClearAllPoints()
            slider:SetPoint("TOPLEFT", canvas, "TOPLEFT", columns[col]+5, -y-titleHeight-4)
            title:ClearAllPoints()
            title:SetPoint("BOTTOM", slider, "TOP", 0, 4)
            title:SetJustifyH("CENTER")
            low:ClearAllPoints()
            low:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -2)
            low:SetJustifyH("LEFT")
            high:ClearAllPoints()
            high:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -2)
            high:SetJustifyH("RIGHT")
            if slider.currentText then
                slider.currentText:ClearAllPoints()
                slider.currentText:SetPoint("TOP", slider, "BOTTOM", 0, -limitHeight-4)
                slider.currentText:SetJustifyH("CENTER")
            end
        end
        y = y + titleHeight + 4 + bodyHeight + 4 + limitHeight + valueHeight + 10
    end
    -- Keep the ability editor below the controls, including its dropdown captions.
    return math.max(0, y + 24 - 433)
end

function ATT:CreateOptions()
    local panel = SO.AddOptionsPanel("Ability Team Tracker", function() end)
    self.panel = panel
    local viewport=CreateFrame("ScrollFrame", "ATTOptionsViewport", panel, "UIPanelScrollFrameTemplate")
    viewport:SetPoint("TOPLEFT",panel,"TOPLEFT",5,-5)
    viewport:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-28,5)
    local canvas=CreateFrame("Frame",nil,viewport);canvas:SetSize(580,862)
    viewport:SetScrollChild(canvas);panel.contentParent=canvas
    local function fit() local w=viewport:GetWidth();if w and w>0 then canvas:SetScale(math.min(1,w/580));viewport:UpdateScrollChildRect() end end
    viewport:SetScript("OnSizeChanged",fit);panel:HookScript("OnShow",fit)
    panel:HookScript("OnHide",function() if iFrame then iFrame:Hide() end end)

    local title, subText = panel:MakeTitleTextAndSubText("Ability Team Tracker",A.L("Общие настройки","General settings"))

    local attach = panel:MakeDropDown(
        'name', A.L('Привязка к рамкам',' Attach to raid frames'),
        'description', A.L('Выбрать способ привязки','Select hook mode behaviour'),
        'values',  {
            0, A.L("Без привязки","Do Not Attach"),
            1, A.L("Автопривязка","Auto attach UI"),
            2, A.L("Рамки Blizzard","Blizzard UI"),
        },
        'default', 0,
        'getFunc', function() return tonumber(db.attach) or 0 end,
        'getCurrent', function() return db.attach or 0 end,
        'setFunc', function(value) db.attach = tonumber(value); self:ApplyAnchorSettings(); end)
    self.attachDropdown=attach;ATT_MSA_DropDownMenu_SetWidth(attach,220)
    attach:ClearAllPoints(); attach:SetPoint("TOPLEFT",canvas,"TOPLEFT",0,-74)

    local reverseIcons = panel:MakeToggle(
        'name', A.L('Обратный порядок','Reverse Icons'),
        'description', A.L('Обратное направление иконок','Reverse icons growing direction'),
        'default', false,
        'getFunc', function() return db.reverseIcons end,
        'getCurrent', function() return db.reverseIcons end,
        'setFunc', function(value) db.reverseIcons = value; self:ApplyAnchorSettings() end)

    local growLeft = panel:MakeToggle(
        'name', A.L('Крепление слева','Anchor Left'),
        'description', A.L('Разместить иконки слева','Hook anchors left of the frames'),
        'default', false,
        'getFunc', function() return db.growLeft end,
        'getCurrent', function() return db.growLeft end,
        'setFunc', function(value) db.growLeft = value; self:ApplyAnchorSettings(); end)

    local growDown = panel:MakeToggle(
        'name', A.L('Крепление снизу','Anchor Down'),
        'description', A.L('Разместить иконки снизу','Hook anchors under the frames'),
        'default', false,
        'getFunc', function() return db.horizontal end,
        'getCurrent', function() return db.horizontal end,
        'setFunc', function(value) db.horizontal = value; self:ApplyAnchorSettings();  end)

    local scale = panel:MakeSlider(
        'name', A.L('Масштаб','Scale'),
        'description', A.L('Размер иконок','Adjust the scale of icons'),
        'minText', A.L('Мин','Min'),
        'maxText', A.L('Макс','Max'),
        'minValue', 0.05,
        'maxValue', 2,
        'step', 0.05,
        'default', 1,
        'current', tonumber(db.scale) or 1,
        'getCurrent', function() return tonumber(db.scale) or 1 end,
        'setFunc', function(value) if value ~= db.scale then db.scale = tonumber(string.format("%.2f",value)); ATTIcons:SetScale(db.scale or 1) end end,
        'currentTextFunc', function(value) return tonumber(string.format("%.2f",value)) end)

    local iconRows = panel:MakeSlider(
        'name', A.L('Иконок в ряду','Icon Rows'),
        'description', A.L('Количество иконок в ряду','Adjust number of icons per row'),
        'minText', '1',
        'maxText', '5',
        'minValue', 1,
        'maxValue', 5,
        'step', 1,
        'default', 2,
        'current', tonumber(db.IconRows) or 1,
        'getCurrent', function() return tonumber(db.IconRows) or 1 end,
        'setFunc', function(value) if value ~= db.IconRows then db.IconRows = tonumber(string.format("%.1d",value)); self:UpdateIcons(); end end,
        'currentTextFunc', function(value) return tonumber(string.format("%.1d",value)); end)

    local raidGroupSize = panel:MakeSlider(
        'name', A.L('Размер группы','Raid Group Size'),
        'description', A.L('Количество участников','Adjust raid group size'),
        'minText', A.L('Скрыть','Hide'),
        'maxText', '40',
        'minValue', 0,
        'maxValue', 40,
        'step', 1,
        'default', 0,
        'current', tonumber(db.raidGroupSize) or 5,
        'getCurrent', function() return tonumber(db.raidGroupSize) or 5 end,
        'setFunc', function(value) if value ~= db.raidGroupSize then db.raidGroupSize = tonumber(string.format("%.1d",value)); self:EnqueueInspect(true) self:UpdateIcons(); end  end,
        'currentTextFunc', function(value) return tonumber(string.format("%.1d",value)); end)

    local offsetX = panel:MakeSlider(
        'name', A.L('Смещение X','Anchor Offset X'),
        'description', A.L('Горизонтальное смещение','Adjust anchor position X'),
        'minText', A.L('Влево','Left'),
        'maxText', A.L('Вправо','Right'),
        'minValue', -140,
        'maxValue', 140,
        'step', 1,
        'default', 0,
        'current', tonumber(db.offsetX) or 0,
        'getCurrent', function() return tonumber(db.offsetX) or 0 end,
        'setFunc', function(value) if value ~= db.offsetX then db.offsetX = tonumber(value); self:UpdatePositions() end end,
        'currentTextFunc', function(value) return tonumber(value); end)

    local offsetY = panel:MakeSlider(
        'name', A.L('Смещение Y','Anchor Offset Y'),
        'description', A.L('Вертикальное смещение','Adjust anchor position Y'),
        'minText', A.L('Вниз','Down'),
        'maxText', A.L('Вверх','Up'),
        'minValue', -140,
        'maxValue', 140,
        'step', 1,
        'default', 0,
        'current', tonumber(db.offsetY) or 0,
        'getCurrent', function() return tonumber(db.offsetY) or 0 end,
        'setFunc', function(value) if value ~= db.offsetY then db.offsetY = tonumber(value); self:UpdatePositions() end end,
        'currentTextFunc', function(value) return tonumber(value); end)

    local iconOffsetX = panel:MakeSlider(
        'name', A.L('Между рядами','Rows spacing'),
        'description', A.L('Расстояние между рядами','Adjust space between rows'),
        'minText', '0',
        'maxText', '100',
        'minValue', 0,
        'maxValue', 100,
        'step', 1,
        'default', 5,
        'current', tonumber(db.iconOffsetX) or 5,
        'getCurrent', function() return tonumber(db.iconOffsetX) or 5 end,
        'setFunc', function(value) if value ~= db.iconOffsetX then db.iconOffsetX = tonumber(string.format("%.1d",value)); self:UpdateIcons(); end end,
        'currentTextFunc', function(value) return tonumber(string.format("%.1d",value)); end)

    local iconOffsetY = panel:MakeSlider(
        'name', A.L('Между иконками','Icons spacing'),
        'description', A.L('Расстояние между иконками','Adjust space between icons'),
        'minText', '0',
        'maxText', '100',
        'minValue', 0,
        'maxValue', 100,
        'step', 1,
        'default', 2,
        'current', tonumber(db.iconOffsetY) or 2,
        'getCurrent', function() return tonumber(db.iconOffsetY) or 2 end,
        'setFunc', function(value) if value ~= db.iconOffsetY then db.iconOffsetY = tonumber(string.format("%.1d",value)); self:UpdateIcons(); end end,
        'currentTextFunc', function(value) return tonumber(string.format("%.1d",value)); end)

    local lock = panel:MakeToggle(
        'name', A.L('Скрыть якоря','Hide Anchors'),
        'description', A.L('Скрыть и заблокировать якоря','Hide/Lock anchors'),
        'default', false,
        'getFunc', function() return db.lock end,
        'getCurrent', function() return db.lock end,
        'setFunc', function(value) db.lock = value; self:ApplyAnchorSettings() end)

    local glow = panel:MakeToggle(
        'name', A.L('Свечение','Glow Icons'),
        'description', A.L('Свечение активных важных эффектов','Show Glow animation when\nimportant abilites are active'),
        'default', true,
        'getFunc', function() return db.glow end,
        'getCurrent', function() return db.glow end,
        'setFunc', function(value) db.glow = value;  self:UpdateIcons(); end)

    local showIconBorders = panel:MakeToggle(
        'name', A.L('Рамки иконок','Draw Borders'),
        'description', A.L('Показать рамки иконок','Draw borders around icons'),
        'default', true,
        'getFunc', function() return db.showIconBorders end,
        'getCurrent', function() return db.showIconBorders end,
        'setFunc', function(value) db.showIconBorders = value;  self:UpdateIcons(); end)

    local castFlash = panel:MakeToggle(
        'name', GetLocale()=='ruRU' and 'Вспышка при касте' or 'Cast Flash',
        'description', GetLocale()=='ruRU' and 'Короткая вспышка при использовании способности. Не влияет на свечение активных эффектов.' or 'Brief flash on successful cast, independent of active-effect glow.',
        'default', true,
        'getFunc', function() return db.castFlash end,
        'getCurrent', function() return db.castFlash end,
        'setFunc', function(value)
            db.castFlash = value
            if not value then for _,anchor in ipairs(anchors) do for _,icon in ipairs(anchor.icons) do stopCastFlash(icon) end end end
        end)

    local showSelf = panel:MakeToggle(
        'name', A.L('Свои иконки','Show Self'),
        'description', A.L('Показать собственные способности','Show your own icons'),
        'default', false,
        'getFunc', function() return db.showSelf end,
        'getCurrent', function() return db.showSelf end,
        'setFunc', function(value) db.showSelf = value; self:InspectPlayer() self:UpdateIcons() end)

    local showTooltip = panel:MakeToggle(
        'name', A.L('Подсказки','Show Tooltip'),
        'description', A.L('Показывать описание способности','Show tooltips over icons'),
        'default', false,
        'getFunc', function() return db.showTooltip end,
        'getCurrent', function() return db.showTooltip end,
        'setFunc', function(value) db.showTooltip = value; self:UpdateIcons(); end)

    local hidden = panel:MakeToggle(
        'name', A.L('Только кулдауны','Hidden Mode'),
        'description', A.L('Показывать только использованные способности','Show icons only after\nthey are on cooldown'),
        'default', false,
        'getFunc', function() return db.hidden end,
        'getCurrent', function() return db.hidden end,
        'setFunc', function(value) db.hidden = value;  self:UpdateIcons(); end)

    local dampening = panel:MakeToggle(
        'name', A.L('Ослабление','Show Dampening'),
        'description', A.L('Показать ослабление на арене','Show dampening percent ( % )\nunder remaining time in arena'),
        'default', false,
        'getFunc', function() return db.dampening end,
        'getCurrent', function() return db.dampening end,
        'setFunc', function(value) db.dampening = value; ATT:UNIT_AURA("player"); self:Dampening(); end)

    panel.editorOffset = LayoutMainOptions(canvas, {
        {reverseIcons, lock, showSelf},
        {growLeft, glow, showTooltip},
        {growDown, showIconBorders, hidden},
        {[2]=castFlash,[3]=dampening},
    }, {
        {scale, iconRows, raidGroupSize},
        {offsetX, offsetY, iconOffsetX},
        {iconOffsetY},
    })
    canvas:SetHeight(862 + panel.editorOffset)
    local version=canvas:CreateFontString(nil,"ARTWORK","GameFontDisableSmall")
    version:SetPoint("BOTTOMLEFT",canvas,"BOTTOMLEFT",12,8);version:SetText("ATT "..A.version.." · Legion 7.3.5")
    self:CreateAbilityEditor();fit()
end

local function DialogScale(width, height, availableWidth, availableHeight)
    if not availableWidth or not availableHeight or availableWidth <= 24 or availableHeight <= 24 then return 1 end
    return math.min(1, (availableWidth-24)/width, (availableHeight-24)/height)
end

local function openDialog(panel,w,h)
 if iFrame then iFrame:Hide() end
 local shield=CreateFrame("Frame",nil,panel);shield:SetAllPoints(panel);shield:SetFrameStrata("DIALOG");shield:EnableMouse(true)
 local shade=shield:CreateTexture(nil,"BACKGROUND");shade:SetAllPoints();shade:SetColorTexture(0,0,0,.75)
 local dialog=CreateFrame("Frame",nil,shield,"TooltipBorderedFrameTemplate")
 dialog:SetSize(w,h);dialog:SetPoint("CENTER",shield,"CENTER");dialog:SetFrameLevel(shield:GetFrameLevel()+5);dialog:EnableMouse(true)
 local function fitDialog() dialog:SetScale(DialogScale(dialog:GetWidth(),dialog:GetHeight(),shield:GetWidth(),shield:GetHeight())) end
 dialog.attFit=fitDialog
 shield:SetScript("OnSizeChanged",fitDialog)
 fitDialog()
 dialog:SetScript("OnHide",function(frame)
  GameTooltip:Hide()
  for control in pairs(panel.controls) do
   local parent=control:GetParent();while parent and parent~=panel and parent~=frame do parent=parent:GetParent() end
   if parent==frame then panel.controls[control]=nil;control.getCurrent=nil;control.getFunc=nil end
  end
  shield:Hide();if iFrame==frame then iFrame=nil end
 end)
 iFrame=dialog;return dialog
end

local function DialogScopeMatches(dialog, profile, spec)
    return not dialog.attProfile or (dialog.attProfile == profile and dialog.attSpec == tostring(spec))
end

local function LayoutDialogToggle(toggle, dialog, y)
    local label = _G[toggle:GetName().."Text"]
    local width = dialog:GetWidth()-64
    local height = MeasureOptionLabel(label,width)
    toggle:ClearAllPoints()
    toggle:SetPoint("TOPLEFT",dialog,"TOPLEFT",18,-y)
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT",toggle,"TOPRIGHT",2,-3)
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    local buttonHeight = math.max(24,toggle:GetHeight() or 0)
    toggle:SetHitRectInsets(0,-width-2,0,-math.max(0,height+3-buttonHeight))
    return y + math.max(buttonHeight,height+3) + 8
end

local function LayoutPriorityDialog(dialog,title,order,sound,text)
    title:ClearAllPoints()
    title:SetPoint("TOP",dialog,"TOP",0,-12)
    title:SetJustifyH("CENTER")
    local y = 12 + MeasureOptionLabel(title,dialog:GetWidth()-24) + 12
    local name = order:GetName()
    local caption,low,high = _G[name.."Text"],_G[name.."Low"],_G[name.."High"]
    local width = math.min(200,dialog:GetWidth()-48)
    order:SetWidth(width)
    local captionHeight = MeasureOptionLabel(caption,width)
    local limitsHeight = math.max(MeasureOptionLabel(low,width/2-4),MeasureOptionLabel(high,width/2-4))
    order:ClearAllPoints()
    order:SetPoint("TOP",dialog,"TOP",0,-y-captionHeight-4)
    caption:ClearAllPoints()
    caption:SetPoint("BOTTOM",order,"TOP",0,4)
    low:ClearAllPoints()
    low:SetPoint("TOPLEFT",order,"BOTTOMLEFT",0,-2)
    high:ClearAllPoints()
    high:SetPoint("TOPRIGHT",order,"BOTTOMRIGHT",0,-2)
    y = y + captionHeight + 4 + order:GetHeight() + limitsHeight + 4
    if order.currentText then
        order.currentText:ClearAllPoints()
        order.currentText:SetPoint("TOP",order,"BOTTOM",0,-limitsHeight-4)
        y = y + MeasureOptionLabel(order.currentText,width)
    end
    y = LayoutDialogToggle(sound,dialog,y+12)
    y = LayoutDialogToggle(text,dialog,y)
    dialog:SetHeight(math.max(250,y+42))
    dialog.attFit()
end

function ATT:UpdateScrollBar()
    if iFrame and not DialogScopeMatches(iFrame,db,db.specSelected) then iFrame:Hide() end
    if self.classDropdown and self.specDropdown then
        local values={}
        for _,id in ipairs(A.specs[db.classSelected] or {}) do
            local _,name=GetSpecializationInfoByID(id);values[#values+1]=tostring(id);values[#values+1]=name or tostring(id)
        end
        self.specDropdown.values=values;self.specDropdown.value=db.specSelected
        if self.listSpec~=db.specSelected then self.listSpec=db.specSelected;self.scrollframe:GetParent():SetVerticalScroll(0);self.scrollframe2:GetParent():SetVerticalScroll(0) end
        ATT_MSA_DropDownMenu_SetSelectedValue(self.specDropdown,db.specSelected)
        self.classDropdown.value=db.classSelected;ATT_MSA_DropDownMenu_SetSelectedValue(self.classDropdown,db.classSelected)
    end
    local btns , btns2 = self.btns, self.btns2
    local scrollframe = self.scrollframe
    local line, contentHeight = 1, 0

    for abilityIndex, abilityTable in ipairs(self:MergeTable(db.classSelected ,db.specSelected)) do
        if (not abilityTable.pvp or abilityTable.custom) and GetSpellInfo(abilityTable.ability) then
        local id, cooldown, maxcharges, custom = abilityTable.ability, abilityTable.cooldown, abilityTable.charges, abilityTable.custom
        local ability = GetSpellInfo(id) or tostring(id)
        local button = btns[line]
        if not button then button=CreateListButton(scrollframe,tostring(line));button:SetPoint("TOPLEFT",btns[line-1],"BOTTOMLEFT");btns[line]=button;btns2[line]=CreateListOrderbtn(scrollframe,tostring(line)) end
        local spectexture = select(4,GetSpecializationInfoByID(tonumber(db.specSelected))) or 134400
        local abilitytexture = self:FindAbilityIcon(ability, id) or 134400

        if line == 1 then button:SetPoint("TOPLEFT",scrollframe,"TOPLEFT",2,0) end
        if custom then
            button.Text:SetText("|cff808080|T"..abilitytexture..":16|t "..ability.."|r")
            button:SetChecked(db.isEnabledSpell[db.specSelected][id.."custom"])
            button:SetScript("OnClick",function(self) db.isEnabledSpell[db.specSelected][id.."custom"] = (A.truth(button:GetChecked())) or nil; ATT:UpdateIcons(); end)
        else
            button.Text:SetText("|T"..abilitytexture..":16|t "..ability)
            button:SetChecked(db.isEnabledSpell[db.specSelected][id])
            button:SetScript("OnClick",function(self) db.isEnabledSpell[db.specSelected][id] = (A.truth(button:GetChecked())) or nil; ATT:UpdateIcons(); end)  end

        button:SetScript('OnEnter', function() GameTooltip:ClearLines(); GameTooltip:SetOwner(scrollframe, "ANCHOR_CURSOR")
            GameTooltip:SetSpellByID(id)
             if A.talentMeta[id] then GameTooltip:AddLine(A.L("Талант","Talent"),.8,.8,.8) end
             if not custom and A.pvpOptionalRotation[id] then GameTooltip:AddLine(A.L("Ротация / по желанию: механика сохранена","Rotation / optional: engine retained"),.8,.8,.8,true) end
             if custom then GameTooltip:AddLine("ID: "..id.. A.L(" · КД: "," · CD: ") ..cooldown, 1, 1, 1) 
             else
                GameTooltip:AddLine("ID: "..id, 1, 1, 1) end  tooltipPadding() end)
        button:SetScript('OnLeave', function()
            GameTooltip:ClearLines()
            GameTooltip:Hide()
        end)
        local orderbtn = btns2[line]
        contentHeight = contentHeight + LayoutAbilityRow(button, scrollframe:GetWidth(), orderbtn)
        orderbtn:SetText(A.L("Порядок","Order"))
        local panel = self.panel
        orderbtn:SetScript("OnClick", function(self)
            local dialog = openDialog(panel,340,250)
            local profile, spec = db, tostring(db.specSelected)
            dialog.attProfile, dialog.attSpec = profile, spec
            local function active() return iFrame == dialog and DialogScopeMatches(dialog,db,db.specSelected) end
            local titleclass = dialog:CreateFontString(nil,"ARTWORK","GameFontNormal")
            titleclass:SetText(("|T"..spectexture..":18|t - |T"..abilitytexture..":17|t " .. ability ))

            local order = panel:MakeSlider(
                'name', A.L('Порядок','Icon Order'),
                'extra' , iFrame,
                'description', A.L('Приоритет расположения иконки','Adjust icon order priority'),
                'minText', '1',
                'maxText', '10',
                'minValue', 1,
                'maxValue', 10,
                'step', 1,
                'default', 1,
                'current', tonumber(profile.iconOrder[spec][id]) or 10,
                'setFunc', function(value) if active() then profile.iconOrder[spec][id] = value end end,
                'currentTextFunc', function(value) return tonumber(string.format("%.1d",value)) end)

            local alertCD = panel:MakeToggle(
                'name', A.L('Звук','Sound alert'),
                'extra' , iFrame,
                'description', A.L('Звук при использовании способности','Play sound alert when activated'),
                'default', false,
                'getFunc', function() return profile.alertCD[spec][id] end,
                'setFunc', function(value) if active() then profile.alertCD[spec][id] = value end end)
            
           local alertCDtext = panel:MakeToggle(
                'name', A.L('Текст','Text alert'),
                'extra' , iFrame,
                'description', A.L('Сообщение при использовании способности','Show text alert when activated'),
                'default', false,
                'getFunc', function() return profile.alertCDtext[spec][id] end,
                'setFunc', function(value) if active() then profile.alertCDtext[spec][id] = value end end)
            LayoutPriorityDialog(dialog,titleclass,order,alertCD,alertCDtext)

            local updatebtn = CreateFrame("button",nil, iFrame, "UIPanelButtonTemplate")
            updatebtn:SetHeight(24)
            updatebtn:SetWidth(100)
            updatebtn:SetPoint("BOTTOM", iFrame, "BOTTOM", -64, 10)
            updatebtn:SetText(A.L("Применить","Update Order"))
            updatebtn:SetScript("OnClick", function(self)
            self:GetParent():Hide() ATT:UpdateScrollBar() ;ATT:UpdateIcons() end)
            local closebtn = CreateFrame("button",nil, iFrame, "UIPanelButtonTemplate")
            closebtn:SetHeight(24)
            closebtn:SetWidth(84)
            closebtn:SetPoint("BOTTOM", iFrame, "BOTTOM", 64, 10)
            closebtn:SetText(A.L("Закрыть","Close"))
            closebtn:SetScript("OnClick", function(self) self:GetParent():Hide() end)
        end)
        button:Show()
        orderbtn:Show()
        line = line + 1
        end
    end

    for i=line,#btns do btns[i]:Hide(); btns2[i]:Hide(); end
    
    scrollframe:SetHeight(math.max(1,contentHeight))
    scrollframe:GetParent():UpdateScrollChildRect()
    self:UpdatePvpScrollBar()
end

function ATT:UpdatePvpScrollBar()
    local convbtns = self.convbtns
    local scrollframe2 = self.scrollframe2
    local line, contentHeight = 1, 0

    for abilityIndex, abilityTable in ipairs(self:MergeTable(db.classSelected, db.specSelected)) do
        if abilityTable.pvp and GetSpellInfo(abilityTable.ability) then
        local id = abilityTable.ability
        local ability = GetSpellInfo(id)
        local button = convbtns[line]
        if not button then button=CreateListButton(scrollframe2,tostring(line));button:SetPoint("TOPLEFT",convbtns[line-1],"BOTTOMLEFT");convbtns[line]=button end

        if line == 1 then button:SetPoint("TOPLEFT",scrollframe2,"TOPLEFT",2,0) end
        local abilitytexture = spellTexture(id)
        button.Text:SetText(" |T"..abilitytexture..":18|t " ..ability)
        button:SetChecked(db.isEnabledSpell[db.specSelected][id])
        button:SetScript("OnClick",function(self) db.isEnabledSpell[db.specSelected][id] = (A.truth(button:GetChecked())) or nil; ATT:UpdateIcons(); end)
        button:SetScript('OnEnter', function() GameTooltip:ClearLines(); GameTooltip:SetOwner(scrollframe2, "ANCHOR_CURSOR")
            GameTooltip:SetSpellByID(id); GameTooltip:AddLine(A.L("PvP-талант","PvP talent"),.8,.8,.8);GameTooltip:AddLine("ID: "..id , 1, 1, 1); tooltipPadding()
        end)
        button:SetScript('OnLeave', function()
            GameTooltip:ClearLines()
            GameTooltip:Hide()
        end)
        contentHeight = contentHeight + LayoutAbilityRow(button, scrollframe2:GetWidth())

        button:Show()
        line = line + 1
        end
    end

    scrollframe2:SetHeight(math.max(1,contentHeight))
    scrollframe2:GetParent():UpdateScrollChildRect()
    for i=line,#convbtns do convbtns[i]:Hide();end
end

local function CreateListFrame(title, panel, subtitle)
    local dialog = openDialog(panel,370,350)
    local titleclass = dialog:CreateFontString(nil,"ARTWORK","GameFontNormalLarge")
    titleclass:SetText(title)
    titleclass:SetJustifyH("CENTER")
    titleclass:SetPoint("TOP", dialog, "TOP", 0, -12)
    local top = 12 + MeasureOptionLabel(titleclass, dialog:GetWidth()-24)
    if subtitle and subtitle ~= "" then
        local desc = dialog:CreateFontString(nil,"ARTWORK","GameFontNormal")
        desc:SetText(subtitle)
        desc:SetFont(GameFontNormal:GetFont(),12)
        desc:SetJustifyH("CENTER")
        desc:SetPoint("TOP", dialog, "TOP", 0, -top-6)
        top = top + 6 + MeasureOptionLabel(desc, dialog:GetWidth()-24)
    end
    dialog.attBodyTop = top + 12
    local closebtn = CreateFrame("Button",nil,dialog,"UIPanelButtonTemplate")
    closebtn:SetSize(84,24)
    closebtn:SetPoint("BOTTOM",dialog,"BOTTOM",0,8)
    closebtn:SetText(A.L("Закрыть","Close"))
    closebtn:SetScript("OnClick",function(button) button:GetParent():Hide() end)
    return dialog
end

local function CreateDialogBody(dialog, scroll)
    local body
    if scroll then
        body = CreateFrame("ScrollFrame",nil,dialog,"UIPanelScrollFrameTemplate")
    else
        body = CreateFrame("Frame",nil,dialog)
    end
    body:SetPoint("TOPLEFT",dialog,"TOPLEFT",12,-dialog.attBodyTop)
    body:SetPoint("BOTTOMRIGHT",dialog,"BOTTOMRIGHT",scroll and -38 or -12,42)
    if not scroll then return body end
    local child = CreateFrame("Frame",nil,body)
    child:SetSize(dialog:GetWidth()-50,1)
    body:SetScrollChild(child)
    return body,child
end

local function LayoutDialogOption(button, child, offset)
    button:SetSize(26,32)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT",child,"TOPLEFT",0,-offset)
    local label = button.Text
    label:ClearAllPoints()
    label:SetPoint("LEFT",button,"RIGHT",2,0)
    label:SetJustifyH("LEFT")
    label:SetJustifyV("MIDDLE")
    label:SetFont(GameFontNormal:GetFont(),12)
    label:SetWordWrap(true)
    label:SetNonSpaceWrap(true)
    return offset + LayoutAbilityRow(button,child:GetWidth())
end

local function LayoutProfileToggle(toggle, dialog, y)
    return LayoutDialogToggle(toggle,dialog,y)
end

local function FitActionButton(button,width,minHeight)
    local label = button:GetFontString()
    local height = MeasureOptionLabel(label,width-24)
    label:ClearAllPoints()
    label:SetPoint("CENTER",button,"CENTER",0,0)
    label:SetJustifyH("CENTER")
    label:SetJustifyV("MIDDLE")
    height = math.max(minHeight,height+10)
    button:SetSize(width,height)
    return height
end

local function LayoutActionRows(canvas,rows,top)
    local y=top
    for _,row in ipairs(rows) do
        local height=0
        for col,button in ipairs(row) do
            height=math.max(height,FitActionButton(button,124,30))
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT",canvas,"TOPLEFT",12+(col-1)*144,-y)
        end
        y=y+height+11
    end
    return y
end

function ATT:CreateAbilityEditor()
    local panel = self.panel
    local canvas=panel.contentParent
    local editorOffset = panel.editorOffset or 0
    panel:Hide()
    local btns, btns2, convbtns = {}, {}, {}
    self.btns, self.btns2, self.convbtns = btns , btns2, convbtns

    local scrollframe = CreateFrame("ScrollFrame", "ATTScrollFrame",canvas, (BackdropTemplateMixin and "UIPanelScrollFrameTemplate, BackdropTemplate") or "UIPanelScrollFrameTemplate")
    local scrollframe2 = CreateFrame("ScrollFrame", "ATTScrollFrame2",canvas, (BackdropTemplateMixin and "UIPanelScrollFrameTemplate, BackdropTemplate") or "UIPanelScrollFrameTemplate")

    local backdrop = { bgFile = [=[Interface\Buttons\WHITE8X8]=],insets = { left = 0, right = 0, top = -5, bottom = -5 }}

    scrollframe:SetBackdrop(backdrop)
    scrollframe:SetBackdropColor(0,0,0,0.50)
    local child = CreateFrame("Frame" ,"ATTScrollFrameChild" , scrollframe )
    child:SetSize(252, 1)
    scrollframe:SetScrollChild(child)

    scrollframe2:SetBackdrop(backdrop)
    scrollframe2:SetBackdropColor(0,0,0,0.50)
    local child2 = CreateFrame("Frame" ,"ATTScrollFrameChild2" , scrollframe2 )
    child2:SetSize(250, 1)
    scrollframe2:SetScrollChild(child2)

    for i=1,35 do
        local button = CreateListButton(child,tostring(i))
        local orderbtn = CreateListOrderbtn(child,tostring(i))
        if #btns>0 then button:SetPoint("TOPLEFT",btns[#btns],"BOTTOMLEFT") end
        btns[#btns+1] = button
        btns2[#btns2+1] = orderbtn
    end

    for i = 1, 16 do
        local convbutton = CreateListButton(child2,tostring(i))
        if #convbtns>0 then convbutton:SetPoint("TOPLEFT",convbtns[#convbtns],"BOTTOMLEFT") end
        convbtns[#convbtns+1] = convbutton
    end

    scrollframe:SetScript("OnShow",function(self) if not db.classSelected then db.classSelected = "WARRIOR"; db.specSelected = "71" end; ATT:FindFrameType(); if iFrame then iFrame:Hide();end ATT:UpdateScrollBar();end)

    self.scrollframe = child
    scrollframe:SetSize(252,226)
    scrollframe:SetPoint("TOPLEFT",canvas,"TOPLEFT",12,-485-editorOffset)

    self.scrollframe2 = child2
    scrollframe2:SetSize(250,226)
    scrollframe2:SetPoint("TOPLEFT",canvas,"TOPLEFT",305,-485-editorOffset)
    local pvpTitle=scrollframe2:CreateFontString(nil,"ARTWORK","GameFontNormal");pvpTitle:SetPoint("BOTTOMLEFT",scrollframe2,"TOPLEFT",0,3);pvpTitle:SetText(A.L("PvP-таланты","PvP Talents"))
    local regularTitle=scrollframe:CreateFontString(nil,"ARTWORK","GameFontNormal");regularTitle:SetPoint("BOTTOMLEFT",scrollframe,"TOPLEFT",0,3);regularTitle:SetText(A.L("Способности и таланты","Abilities and talents"))

    child.dropdown2 = nil

    local dropdown = panel:MakeDropDown(
        'name', A.L('Класс',' Class'),
        'description', A.L('Выбрать класс','Pick a class'),
        'values', {
            "WARRIOR", A.L("Воин","Warrior"),
            "DEATHKNIGHT", A.L("Рыцарь смерти","Deathknight"),
            "PALADIN", A.L("Паладин","Paladin"),
            "PRIEST", A.L("Жрец","Priest"),
            "SHAMAN", A.L("Шаман","Shaman"),
            "DRUID", A.L("Друид","Druid"),
            "ROGUE", A.L("Разбойник","Rogue"),
            "MAGE", A.L("Маг","Mage"),
            "WARLOCK", A.L("Чернокнижник","Warlock"),
            "HUNTER", A.L("Охотник","Hunter"),
            "MONK", A.L("Монах","Monk"),
            "DEMONHUNTER", A.L("Охотник на демонов","Demon Hunter"),
        },
        'default', 'WARRIOR',
        'getFunc', function() return db.classSelected end ,
        'getCurrent', function() return db.classSelected end,
        'setFunc', function(value)
            local specs = A.specs[value]
            if not specs or not specs[1] then return end
            if db.classSelected ~= value or A.specOwner[tonumber(db.specSelected)] ~= value then
                db.specSelected = tostring(specs[1])
            end
            db.classSelected = value
            ATT:UpdateScrollBar()
        end)
    dropdown:SetPoint("TOPLEFT",canvas,"TOPLEFT",12,-433-editorOffset)
    ATT_MSA_DropDownMenu_SetWidth(dropdown,220)
    child.dropdown = dropdown

    local dropdown2 = panel:MakeDropDown(
        'name', A.L('Специализация',' Specialization'),
        'description', A.L('Выбрать специализацию','Pick a spec'),
        'values', {
            "71", A.L("Оружие","Arms"),
            "72", A.L("Неистовство","Fury"),
            "73", A.L("Защита","Protection"),
        },
        'default', "71",
        'current', "71",
        'getCurrent', function() return db.specSelected end,
        'setFunc', function(value)
            if A.specOwner[tonumber(value)] ~= db.classSelected then return end
            db.specSelected = tostring(value)
            ATT:UpdateScrollBar()
        end)
    dropdown2:SetPoint("TOPLEFT",canvas,"TOPLEFT",305,-433-editorOffset)
    ATT_MSA_DropDownMenu_SetWidth(dropdown2,220)
    child.dropdown2 = dropdown2;self.classDropdown=dropdown;self.specDropdown=dropdown2

    local showTrinkets = panel:MakeButton(
        'name', A.L('PvP-медальоны','PvP Trinkets'),
        'description', A.L('Настроить PvP-медальоны','Open PvP Trinkets tab'),
        'newsize', true,
        'func', function()
            local title =  A.L("PvP-медальоны","PVP Trinkets")
            local dialog = CreateListFrame(title,panel,A.L("Все классы и специализации","All classes and specs"))
            local isFrame,childiF = CreateDialogBody(dialog,true)
            local contentHeight = 0
            self.isFrame = childiF
            local btn = {}
            self.btn = btn
            local function option(id,label,checked,set)
                local button=CreateFrame("CheckButton",nil,childiF,"InterfaceOptionsCheckButtonTemplate")
                button.Text:SetText(label);button:SetChecked(checked)
                contentHeight = LayoutDialogOption(button,childiF,contentHeight)
                button:SetScript("OnClick",function(b) set(not not A.truth(b:GetChecked()));ATT:UpdateIcons() end)
                if id then button:SetScript("OnEnter",function(b) GameTooltip:SetOwner(b,"ANCHOR_CURSOR");GameTooltip:SetSpellByID(id);GameTooltip:Show() end);button:SetScript("OnLeave",function() GameTooltip:Hide() end) end
                btn[#btn+1]=button
            end
            option(nil,A.L("Показывать PvP-медальоны","Show PvP medallions"),db.isEnabledTrinkets[208683],function(v) db.isEnabledTrinkets[208683]=v end)
            for _,id in ipairs(A.medallionIDs) do
                local suffix=({[208683]="120",[214027]="60",[196029]=A.L("пассивный","passive"),[195710]="180"})[id]
                option(id,"|T"..spellTexture(id)..":18|t "..(GetSpellInfo(id) or tostring(id)).." ("..suffix..")",db.medallionVariants[id]~=false,function(v) db.medallionVariants[id]=v end)
            end
            option(nil,A.L("Показывать готовый медальон","Show ready medallion"),db.showMedallionReady,function(v) db.showMedallionReady=v end)
            childiF:SetHeight(math.max(1,contentHeight))
            isFrame:UpdateScrollChildRect()
        end)


    local selectRacials = panel:MakeButton(
        'name', A.L('Расовые','Racials'),
        'description', A.L('Настроить расовые способности','Open Racials Tab'),
        'newsize', true,
        'func', function()
            local title =  A.L("Расовые способности","Racials Options")
            local dialog = CreateListFrame(title,panel,A.L("Все классы и специализации","All classes and specs"))
            local isFrame,childiF = CreateDialogBody(dialog,true)
            local contentHeight = 0
            self.isFrame = childiF
            local btn = {}
            self.btn = btn
            for abilityIndex, abilityTable in pairs(dbRacial) do
                local id, race = abilityTable.ability, abilityTable.race
                local ability = GetSpellInfo(id)
                if ability then
                local button = CreateFrame("CheckButton", nil,childiF, "InterfaceOptionsCheckButtonTemplate")
                local abilitytexture = spellTexture(id)
                button.Text:SetText(" |T"..abilitytexture..":18|t " ..ability)
                button:SetChecked(db.isEnabledRacial[id])
                contentHeight = LayoutDialogOption(button,childiF,contentHeight)
                button:SetScript("OnClick",function(self) db.isEnabledRacial[id] = (A.truth(button:GetChecked())) or nil;  ATT:UpdateIcons(); end)
                button:SetScript('OnEnter', function() GameTooltip:ClearLines(); GameTooltip:SetOwner(iFrame, "ANCHOR_TOP")
                    GameTooltip:SetSpellByID(id)
                end)
                button:SetScript('OnLeave', function()
                    GameTooltip:ClearLines()
                    GameTooltip:Hide()
                end)
                btn[#btn+1] = button
                end
            end
            childiF:SetHeight(math.max(1,contentHeight))
            isFrame:UpdateScrollChildRect()
        end)


    local testButton=panel:MakeButton('name',A.L('Тест','Test'),'newsize',true,'description',A.L('Тестовое отображение иконок','Preview ATT icons'),'func',function() ATT:TestMode() end)


    local abilityeditor = panel:MakeButton(
        'name', A.L('Свои заклинания','Ability Editor'),
        'newsize', true,
        'description', A.L('Добавить или удалить способность выбранной специализации','Add, remove, update abilities for selected class / spec'),
        'func', function()

            local spectexture = "Interface\\Icons\\ClassIcon_"..db.classSelected
            local _, name, _, icon,_,class = GetSpecializationInfoByID(tonumber(db.specSelected))
            name=name or db.specSelected;icon=icon or 134400;class=(LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[db.classSelected]) or class or db.classSelected
            local title =  A.L("Свои заклинания","Ability Editor")
            local dialog = CreateListFrame(title,panel,"|T"..spectexture..":16|t "..class.." - |T"..icon..":16|t "..name)
            dialog.attProfile, dialog.attSpec = db, tostring(db.specSelected)
            local isFrame = CreateDialogBody(dialog,false)


            local ideditbox = CreateEditBox(A.L("ID способности","Ability ID"),isFrame,100,30)
            ideditbox:SetPoint("TOPLEFT",isFrame,"TOPLEFT",40,-45)

            local cdeditbox = CreateEditBox(A.L("КД (сек.)","CD (s)"),isFrame,50,30)
            cdeditbox:SetPoint("LEFT",ideditbox,"RIGHT",15,0)

            local addbutton = panel:MakeButton(
                'name', A.L('Добавить','Add/Update'),
                'description', A.L("Добавить или обновить способность","Add / Update ability"),
                'extra', isFrame,
                'func', function()
                    if iFrame ~= dialog or not DialogScopeMatches(dialog,db,db.specSelected) then return end
                    local id = tonumber(ideditbox:GetText():match("^[0-9]+$"))
                    local spec = db.specSelected
                    local ability = id and GetSpellInfo(id)
                    local iconfound = ATT:FindAbilityIcon(ability, id)
                    local cdtext = tonumber(cdeditbox:GetText():match("^[0-9]+$"))

                    if iconfound and ability and A.num(cdtext,1,7200) and id and spec and db.customSpells[spec] and A.customScope({class=db.classSelected,spec=tonumber(spec)},tonumber(id)) then
                        local abilities = db.customSpells[spec]
                        local _ability, _index = ATT:FindAbilityByName(db.customSpells[spec], tonumber(ideditbox:GetText()))
                        if _ability and _index then
                            -- editing:
                            abilities[_index] = {ability = tonumber(id), cooldown = tonumber(cdtext), order = _ability.order , custom = true}
                            ideditbox:SetText("");
                            cdeditbox:SetText("");
                            print("Updated: |cffFF4500"..ability.."|r cd: |cffFF4500" ..tonumber(cdtext).."|r")
                        else
                            -- adding new:
                            table.insert(abilities, {ability = tonumber(id),cooldown = tonumber(cdtext), order = 1 , custom = true})
                            ideditbox:SetText("");
                            cdeditbox:SetText("");
                            print("Added: |cffFF4500"..ability.."|r cd: |cffFF4500" ..tonumber(cdtext).."|r")
                        end
                        db.isEnabledSpell[spec][id.."custom"]=true
                        ATT:UpdateScrollBar();
                        ATT:UpdateIcons()
                    else
                        print("Invalid/blank:|cffFF4500 Ability ID or Cooldown|r")
                    end
                end)
            addbutton:SetPoint("TOPLEFT",isFrame,"TOPLEFT",28,-115)

            local removebutton = panel:MakeButton(
                'name', A.L('Удалить','Remove'),
                'description', A.L('Удалить способность','Remove ability'),
                'extra', isFrame,
                'func', function()
                    if iFrame ~= dialog or not DialogScopeMatches(dialog,db,db.specSelected) then return end
                    local spec = db.specSelected
                    local _ability, _index = ATT:FindAbilityByName(db.customSpells[spec], tonumber(ideditbox:GetText()))
                    if _ability and _index then db.isEnabledSpell[spec][_ability.ability.."custom"]=nil;table.remove(db.customSpells[spec], _index)
                        local ability = GetSpellInfo(tonumber(ideditbox:GetText())) or ideditbox:GetText()
                        print("Removed ability |cffFF4500" ..ability.. "|r id: |cffFF4500" ..ideditbox:GetText().."|r")
                        ideditbox:SetText("");
                        cdeditbox:SetText("");
                        ATT:UpdateScrollBar();
                        ATT:UpdateIcons()
                    else
                        print("Invalid/blank:|cffFF4500 Ability ID|r")
                    end
                end)
            FitActionButton(addbutton,116,30)
            FitActionButton(removebutton,116,30)
            removebutton:SetPoint("LEFT",addbutton,"RIGHT",12,0)
        end)


    local selectVisibility = panel:MakeButton(
        'name', A.L('Зоны','Visibility Tab'),
        'description', A.L('Настроить зоны отображения','Open Visibility Tab'),
        'newsize', true,
        'func', function()
            local title =  A.L("Зоны отображения","Visibility Options")
            local dialog = CreateListFrame(title,panel)
            local isFrame,childiF = CreateDialogBody(dialog,true)
            local contentHeight = 0
            self.isFrame = childiF
            local btn = {}
            self.btn = btn
            for abilityIndex, abilityTable in pairs(dbVisibility) do
                local ability, sname = abilityTable.ability, abilityTable.sname
                local button = CreateFrame("CheckButton", nil,childiF, "InterfaceOptionsCheckButtonTemplate")
                button.Text:SetText(sname)
                button.Text:SetTextColor(1,1,1)
                button:SetChecked(db.isEnabledVisibility[ability])
                contentHeight = LayoutDialogOption(button,childiF,contentHeight)

                button:SetScript("OnClick",function(self) db.isEnabledVisibility[ability] = (A.truth(button:GetChecked())) or nil;  ATT:ApplyAnchorSettings(); end)
                button:SetScript('OnEnter', function() GameTooltip:ClearLines(); GameTooltip:SetOwner(iFrame, "ANCHOR_TOP")
                    GameTooltip:SetText(sname)
                    GameTooltip:Show()
                end)
                button:SetScript('OnLeave', function()
                    GameTooltip:ClearLines()
                    GameTooltip:Hide()
                end)
                btn[#btn+1] = button
            end
            childiF:SetHeight(math.max(1,contentHeight))
            isFrame:UpdateScrollChildRect()
        end)


    local showProfiles = panel:MakeButton(
        'name', A.L('Профили','Profiles Tab'),
        'description', A.L('Настроить профили','Open Profiles tab'),
        'newsize', true,
        'func', function()
            local title =  A.L("Профили","Profile Options")
            local dialog = CreateListFrame(title,panel)
            local selectProfile = panel:MakeDropDown(
                'name', A.L('Выбор профиля',' Select Profile'),
                'description', A.L('Выбрать профиль','Select Profile'),
                'extra', iFrame,
                'values', {
                    "DEFAULT", A.L("Основной","Default"),
                    "TANK", A.L("Танк","Tank"),
                    "HEALER", A.L("Лекарь","Healer"),
                    "DAMAGER", A.L("Боец","DPS"),
                    "Extra1", A.L("Доп. профиль 1","Extra Profie 1"),
                    "Extra2", A.L("Доп. профиль 2","Extra Profie 2"),
                },
                'default', "DEFAULT",
                'getFunc', function() return selectedDB.ProfileSelected end,
                'getCurrent', function() return selectedDB.ProfileSelected end,
                'setFunc', function(value) selectedDB.ProfileSelected = value; self:CheckProfile(); self:UpdateScrollBar(); self:ApplyAnchorSettings(); panel:UpdateToggle() end) --here
            ATT_MSA_DropDownMenu_SetWidth(selectProfile,200)
            selectProfile:SetPoint("TOP",dialog,"TOP",0,-dialog.attBodyTop-20)

            local autoselectprofile = panel:MakeToggle(
                'name', A.L('Автовыбор профиля','Auto Select Profile'),
                'description', A.L('Выбирать профиль по специализации','Auto select profile based on your current specialization'),
                'extra', iFrame,
                'default', false,
                'getFunc', function() return selectedDB.autoselectprofile end,
                'setFunc', function(value) selectedDB.autoselectprofile = value; ATT:CheckProfile(); ATT:UpdateScrollBar(); ATT:ApplyAnchorSettings(); panel:UpdateToggle() end) --here
            local nextY = LayoutProfileToggle(autoselectprofile,dialog,dialog.attBodyTop+76)

            local profilebychar = panel:MakeToggle(
                'name', A.L('Настройки персонажа','Use Characater DB'),
                'description', A.L('Отдельные настройки персонажа (перезагрузка интерфейса)','Settings will be stored for each Charcater and not per Account\n(your UI will be reloaded)'),
                'extra', iFrame,
                'default', false,
                'getFunc', function() return ATTDBPlus2027.profilebychar end,
                'setFunc', function(value) ATTDBPlus2027.profilebychar = value; ATT:CheckProfile(); ATT:UpdateScrollBar(); ATT:ApplyAnchorSettings(); panel:UpdateToggle() ReloadUI(); end)
            LayoutProfileToggle(profilebychar,dialog,nextY)

            local reset = CreateFrame("button",nil, iFrame, "UIPanelButtonTemplate")
            reset:SetHeight(25)
            reset:SetWidth(100)
            reset:SetPoint("BOTTOM",iFrame,"BOTTOM",0,48)
            reset:SetText(A.L("Сброс","Reset Addon"))
            reset:SetScript("OnClick", function(self) ATTDBPlus2027 = {}; ATTCharDBPlus2027 = {}; self:GetParent():Hide() ReloadUI();end)
            reset:SetScript('OnEnter', function() GameTooltip:ClearLines(); GameTooltip:SetOwner(reset, "ANCHOR_TOP")
                GameTooltip:SetText(A.L("Сбросить все настройки и профили","Reset all settings and profiles")) end)
            reset:SetScript('OnLeave', function() GameTooltip:ClearLines()  GameTooltip:Hide() end)
        end)


    local footerEnd = LayoutActionRows(canvas,{{showTrinkets,selectRacials,testButton,abilityeditor},{selectVisibility,showProfiles}},734+editorOffset)
    canvas:SetHeight(math.max(862+editorOffset,footerEnd+30))
end

ATT:RegisterEvent("ADDON_LOADED")
ATT:SetScript("OnEvent",ATT_OnLoad)