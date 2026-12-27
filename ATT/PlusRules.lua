-- Legion Plus 2027 development integration: curated, spec-scoped rules only.
local _,A=...
local rows={
 [255]={[206505]={60,1,40,1},[186257]={180,1,90,1},},
 [252]={[220143]={90,1,45,1},[152280]={30,1,20,1},[207349]={120,1,90,1},},
 [251]={[57330]={45,1,20,1},[152279]={120,1,60,1},},
 [65]={[190784]={45,1,45,2}},
 [66]={[184092]={15,1,10,1},[204150]={180,1,60,1},[190784]={45,1,45,2}},
 [70]={[190784]={45,1,45,2}},
 [73]={[871]={240,1,120,1},[1160]={90,1,50,1},[2565]={13,2,10,2},[6343]={6,1,5,1},[202168]={30,1,15,1}},
 [104]={[22842]={24,2,15,2}},
 [253]={[19386]={45,1,30,1},[109248]={45,1,40,1}},
 [254]={[198670]={30,1,20,1},[19386]={45,1,30,1},[109248]={45,1,40,1}},
 [256]={[10060]={120,1,90,1},[34433]={180,1,60,1},[121536]={20,3,15,3}},
 [257]={[121536]={20,3,15,3},[208065]={45,2,45,3}},
 [258]={[10060]={120,1,90,1},[34433]={180,1,60,1},[205065]={60,1,30,1}},
 [262]={[51490]={45,1,30,1},[204437]={30,1,20,1},[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [263]={[114051]={180,1,120,1},[197214]={40,1,30,1},[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [264]={[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [267]={[80240]={45,1,30,1},[152108]={30,1,15,1},[196447]={25,1,15,1}},
 [268]={[115203]={420,1,180,1},[115078]={15,1,45,1},[115315]={10,1,30,1},[115399]={90,1,120,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [269]={[115078]={15,1,45,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [270]={[115078]={15,1,45,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [577]={[198013]={45,1,30,1}},
 [581]={[187827]={180,1,120,1},[203720]={15,2,12,2},[212084]={60,1,40,1}},
}
local owner=A.specOwner
local retired={[104]={[158477]=true},[73]={[152278]=true},[581]={[236189]=true,[209795]=true,[247254]=true,[227225]=true},[65]={[230332]=true},[66]={[230332]=true},[70]={[230332]=true},[64]={[108839]=true},[268]={[115173]=true,[196738]=true,[196737]=true,[115098]=true,[196719]=true,[196730]=true},[269]={[115173]=true},[270]={[115173]=true}}
local talents={[268]={[344359]=true,[450631]=true},[269]={[344359]=true,[450631]=true},[270]={[344359]=true},[256]={[373035]=true}}
function A.plusTalent(spec,id) return talents[spec] and talents[spec][id] or false end
-- Former Protection talent slots are now baseline passive abilities, not selected talents.
local formerTalent={[155835]={[104]=true},[102558]={[104]=true},[202138]={[581]=true},[212084]={[581]=true},[247454]={[581]=true},[236279]={[73]=true},[205484]={[73]=true},[115399]={[268]=true},[115315]={[268]=true},[122281]={[268]=true,[269]=true,[270]=true},[119381]={[268]=true,[269]=true,[270]=true}}
function A.plusRetired(m,id) return m and owner[m.spec]==m.class and ((retired[m.spec] and retired[m.spec][id]) or (formerTalent[id] and formerTalent[id][m.spec])) or false end
local function removed(m,id) return m and owner[m.spec]==m.class and retired[m.spec] and retired[m.spec][id] or false end
local oldSelected=A.selected
-- Gear modifiers only when a current, spec-scoped equipment snapshot exists.
-- In instanced PvP and unknown contexts, native samples remain authoritative.
local equipmentSpec={[208228]=104,[212017]=267,[251774]=581}
local function gearEligible(m,id)
 return m and owner[m.spec]==m.class and m.spec==equipmentSpec[id] and m.pvpInstance==false and m.talentSpec==m.spec and m.talents and m.talents[id]==true
end
A.selected=function(m,id) if equipmentSpec[id] and not gearEligible(m,id) then return nil end; if (id==235297 and (m.spec~=64 or m.class~="MAGE" or not m.talents or m.talents[id]~="PVP")) or A.plusRetired(m,id) or ((id==386071 or id==384318) and (m.spec~=73 or m.class~="WARRIOR")) or (id==414660 and (m.spec~=64 or m.class~="MAGE")) then return nil end return oldSelected(m,id) end
local avail={ [46968]={70,73},[155835]={14,104},[102558]={75,104},[102793]={63,102,103,104,105},[232893]={102,577,581},[202138]={107,581},[212084]={105,581},[119381]={60,268,269,270},[122281]={20,268,269,270},[115399]={44,268},[115315]={55,268},[781]={1,255},[33206]={1,256,257,258},[196098]={60,265,266,267},[48020]={44,265,266,267},[114051]={110,263},[157997]={60,64},[247454]={107,581},[17]={1,256,257,258} }
local function allowed(m,id)
 local r=avail[id]; if not r or not m or owner[m.spec]~=m.class then return end
 -- Disengage remains unchanged in its two original specs.
 if id==781 and m.spec~=255 or id==46968 and m.spec~=73 then return end
 for i=2,#r do if r[i]==m.spec then return true,r[1] end end
 return false,r[1]
end
local oldSpec,oldTalent,oldApplicable=A.specMatches,A.talentControlled,A.applicable
A.specMatches=function(e,m) if removed(m,e.spellID) then return false end local yes=allowed(m,e.spellID);if yes~=nil and e.class==m.class then return yes and not A.trackingExcluded(m,e.spellID) end return oldSpec(e,m) end
A.talentControlled=function(m,id) if allowed(m,id)==true then return false end if id==386071 or id==384318 or id==414660 then return true end return oldTalent(m,id) end
A.applicable=function(m,e,preview,ignoreEnabled)
 local yes,lvl=allowed(m,e.spellID);if yes==nil or e.class~=m.class or e.custom then return oldApplicable(m,e,preview,ignoreEnabled) end
 if not yes or (not ignoreEnabled and not A.enabled(e)) or A.trackingExcluded(m,e.spellID) or A.replacement(m,e.spellID) then return false end
 if preview then return true end
 if not A.call(GetSpellInfo,e.spellID) then return false end
 if m.localPlayer then return not not (A.known(e.spellID,e.pet) or m.observed[e.spellID]) end
 return not (type(m.level)=='number' and m.level<lvl and not m.observed[e.spellID])
end
local oldRow=A.talentRow
local lonelyWinter={class='MAGE',spec=64,pvp=false,base=31687,row=6}
local plusRows={
 [73]={[280001]={class="WARRIOR",spec=73,pvp=false,row=5},[384036]={class="WARRIOR",spec=73,pvp=false,row=5},[383103]={class="WARRIOR",spec=73,pvp=false,row=3},[382260]={class="WARRIOR",spec=73,pvp=false,row=4},[386071]={class="WARRIOR",spec=73,pvp=false,row=1},[384318]={class="WARRIOR",spec=73,pvp=false,row=6},[202561]={class="WARRIOR",spec=73,pvp=false,row=2},[203177]={class="WARRIOR",spec=73,pvp=false,row=3},[223657]={class="WARRIOR",spec=73,pvp=false,row=4}},
 [104]={[203965]={class="DRUID",spec=104,pvp=false,row=7},[372945]={class="DRUID",spec=104,pvp=false,row=5},[400278]={class="DRUID",spec=104,pvp=false,row=1},[371999]={class="DRUID",spec=104,pvp=false,row=5}},
 [251]={[194920]={class="DEATHKNIGHT",spec=251,pvp=false,row=5}},
 [252]={[194920]={class="DEATHKNIGHT",spec=252,pvp=false,row=5}},
 [64]={[235297]={class="MAGE",spec=64,pvp=true},[205024]=lonelyWinter,[414658]={class='MAGE',spec=64,pvp=false,row=2},[414660]={class='MAGE',spec=64,pvp=false,row=2},[385167]={class='MAGE',spec=64,pvp=false,row=1},[417489]={class='MAGE',spec=64,pvp=false,row=7}},
 [581]={[388111]={class="DEMONHUNTER",spec=581,pvp=false,row=5},[326853]={class="DEMONHUNTER",spec=581,pvp=false,row=6},[389711]={class="DEMONHUNTER",spec=581,pvp=false,row=6},[395446]={class="DEMONHUNTER",spec=581,pvp=false,row=6},[218612]={class="DEMONHUNTER",spec=581,pvp=false,row=7},[207739]={class="DEMONHUNTER",spec=581,pvp=false,row=7},[217996]={class='DEMONHUNTER',spec=581,pvp=false,row=2},[227174]={class='DEMONHUNTER',spec=581,pvp=false,row=4},[1265818]={class='DEMONHUNTER',spec=581,pvp=false,row=4}},
 [268]={[450553]={class='MONK',spec=268,pvp=false,row=2},[400629]={class='MONK',spec=268,pvp=false,row=1},[280515]={class='MONK',spec=268,pvp=false,row=3},[235300]={class='MONK',spec=268,pvp=false,row=3},[389575]={class='MONK',spec=268,pvp=false,row=5},[383785]={class='MONK',spec=268,pvp=false,row=6},[418359]={class='MONK',spec=268,pvp=false,row=7},[1262659]={class='MONK',spec=268,pvp=false,row=7},[344359]={class='MONK',spec=268,pvp=false,row=4},[450631]={class='MONK',spec=268,pvp=false,row=4}},
 [269]={[414131]={class="MONK",spec=269,pvp=false,row=5},[450553]={class='MONK',spec=269,pvp=false,row=2},[344359]={class='MONK',spec=269,pvp=false,row=4},[450631]={class='MONK',spec=269,pvp=false,row=4}},
 [270]={[414131]={class="MONK",spec=270,pvp=false,row=5},[450553]={class='MONK',spec=270,pvp=false,row=2},[344359]={class='MONK',spec=270,pvp=false,row=4}},
}
-- Published PvP transfer: native grid reports its row; static source does not.
A.pvpIDs[235297]=true
function A.plusRow(m,id) return m and owner[m.spec]==m.class and plusRows[m.spec] and plusRows[m.spec][id] or nil end
function A.talentRow(m,id) return A.plusRow(m,id) or oldRow(m,id) end
local newTalentIDs={[235297]=true,[372945]=true,[400278]=true,[371999]=true,[388111]=true,[326853]=true,[389711]=true,[395446]=true,[218612]=true,[207739]=true,[280001]=true,[384036]=true,[383103]=true,[382260]=true,[414131]=true,[450553]=true,[400629]=true,[280515]=true,[235300]=true,[389575]=true,[383785]=true,[418359]=true,[1262659]=true,[1265818]=true,[386071]=true,[384318]=true,[194920]=true,[344359]=true,[450631]=true,[373035]=true,[414658]=true,[414660]=true,[385167]=true,[417489]=true}
function A.plusKnownTalent(id) return newTalentIDs[id] or false end
local oldPlusTalent=A.plusTalent
function A.plusTalent(spec,id) return oldPlusTalent(spec,id) or (newTalentIDs[id] and plusRows[spec] and plusRows[spec][id]~=nil) or false end
local function selected(m,id) return owner[m.spec]==m.class and m.talentSpec==m.spec and A.plusTalent(m.spec,id) and m.talents and m.talents[id]==true end
function A.plusSelected(m,id)
 if not selected(m,id) then return false end
 if (id==344359 or id==450631) and selected(m,id==344359 and 450631 or 344359) then return false end
 if id==235300 and selected(m,280515) then return false end
 if id==418359 and (selected(m,1262659) or (m.talents and m.talents[196736])) then return false end
 return true
end
-- Called by native model before legacy modifier/haste arithmetic.
function A.plusBase(m,e,d,n)
 if owner[m.spec]~=m.class or e.class~=m.class or e.custom then return d,n end
 local id=e.spellID;local r=rows[m.spec] and rows[m.spec][id]
 if r and math.abs(d-r[1])<.000001 and n==r[2] then
  d,n=r[3],r[4]
  if A.plusSelected(m,344359) then if id==115078 then d=d-15 elseif id==119381 then d=d-10 end end
 elseif id==48792 and d==180 and n==1 and A.plusSelected(m,194920) then d=120
 elseif id==33206 and m.spec==256 and d==240 and n==1 and A.plusSelected(m,373035) then n=2 end
 return d,n
end
-- Only current charge, no spill; authoritative API/peer samples take precedence.
function A.plusInterrupt(m,stamp,src,dest,id,extra,t)
 if not m or src~=m.guid or not A.plusSelected(m,450631) or not A.num(stamp,0,1e15) or not A.num(id,1,1e7) or not A.num(extra,1,1e7) or type(dest)~='string' or dest=='' or dest==src then return end
 local q=m.plusInterruptPackets or {};m.plusInterruptPackets=q
 if m.plusInterruptSpec~=m.spec then m.plusInterruptSpec=m.spec;m.plusInterruptStamp=nil;for i=#q,1,-1 do q[i]=nil end end
 if m.plusInterruptStamp and stamp<m.plusInterruptStamp then return end;m.plusInterruptStamp=stamp
 for i=#q,1,-1 do local p=q[i];if t-p.at>1 then table.remove(q,i) elseif p.stamp==stamp and p.id==id and p.dest==dest then return end end
 if #q>=32 then table.remove(q,1) end;q[#q+1]={stamp=stamp,id=id,dest=dest,at=t}
 for _,target in ipairs({115078,109132}) do
  local s=m.states[target]
  if s and not s.authoritative and A.canonical(m,target)==target and (target~=109132 or s.max>1) then A.advance(s,t);if s.endAt then A.reduce(m,target,math.min(5,s.endAt-t),t) end end
 end
end

-- Conservative CLEU evidence: only the shared Ironskin/Purifying Brew pool.
-- Other brew IDs and spell-miss/absorb triggers are left for server verification.
function A.plusBrewSwing(m,stamp,event,src,dest,payload,offhand,t)
 if not m or m.class~='MONK' or m.spec~=268 or not A.num(stamp,0,1e15) or not A.num(t,0,1e15) or type(src)~='string' or type(dest)~='string' or src=='' or dest=='' or src==dest then return end
 local eligible=(event=='SWING_MISSED' and dest==m.guid and (payload=='DODGE' or payload=='MISS') and A.plusSelected(m,235300)) or (event=='SWING_DAMAGE' and src==m.guid and offhand==false and A.num(payload,1,1e15) and A.plusSelected(m,418359))
 if not eligible then return end
 local q=m.plusBrewPackets or {};m.plusBrewPackets=q
 if m.plusBrewStamp and stamp<m.plusBrewStamp then return end;m.plusBrewStamp=stamp
 for i=#q,1,-1 do local v=q[i];if t-v.at>1 or t<v.at then table.remove(q,i) elseif v.stamp==stamp and v.event==event and v.src==src and v.dest==dest and v.payload==payload then return end end
 if #q>=32 then table.remove(q,1) end;q[#q+1]={stamp=stamp,event=event,src=src,dest=dest,payload=payload,at=t}
 local a,b=m.states[115308],m.states[119582]
 if (a and a.authoritative) or (b and b.authoritative) then return end
 -- Stop at completion of the current charge, do not spill into the next.
 local function current(st,id)
  A.advance(st,t);if st.endAt then A.reduce(m,id,math.min(1,st.endAt-t),t) end
 end
 if a then current(a,115308) end
 if b and b~=a then current(b,119582) end
 if a or b then m.dirty=true end
end

-- T21 Vengeance: 3 seconds per confirmed incoming parry. No inferred enemy gear.
function A.plusParry(m,stamp,event,src,dest,spell,outcome,t)
 if not gearEligible(m,251774) or not A.num(stamp,0,1e15) or not A.num(t,0,1e15) or type(src)~='string' or src=='' or dest~=m.guid or src==dest or outcome~='PARRY' then return end
 if event~='SWING_MISSED' and (event~='SPELL_MISSED' or not A.num(spell,1,1e7)) then return end
 local st=m.states[187827];if not st or st.authoritative or not st.endAt then return end
 if m.plusParryStamp and stamp<m.plusParryStamp then return end;m.plusParryStamp=stamp
 local q=m.plusParryPackets or {};m.plusParryPackets=q
 for i=#q,1,-1 do local v=q[i];if t-v.at>1 or t<v.at then table.remove(q,i) elseif v.stamp==stamp and v.src==src and v.event==event and v.spell==spell then return end end
 if #q>=32 then table.remove(q,1) end;q[#q+1]={stamp=stamp,src=src,event=event,spell=spell,at=t}
 A.advance(st,t);if st.endAt then A.reduce(m,187827,math.min(3,st.endAt-t),t);m.dirty=true end
end

-- Published active spells excluded by the old DB2 filter (no historical cooldown / new ID).
-- Keep absent client IDs in the catalog, but normal applicability and menu creation require GetSpellInfo.
local function addPlus(id,class,spec,duration,charges,kind,lvl,optional)
 assert(not A.index[id],"Plus catalog collision: "..id)
 local e={spellID=id,class=class,spec=spec,duration=duration,charges=charges,type=kind,rlvl=lvl,source='Plus published'}
 A.index[id]=e;A.spell_db[class][#A.spell_db[class]+1]=e
 if optional then A.pvpOptionalRotation[id]=true end
end
addPlus(414660,'MAGE',{64},120,nil,'defensive',30,true)
addPlus(80313,'DRUID',{104},30,nil,'defensive',1,false)
addPlus(247454,'DEMONHUNTER',{581},20,nil,'offensive',107,true)
addPlus(1454,'WARLOCK',{265,266,267},30,3,'other',1,true)
addPlus(386071,'WARRIOR',{73},90,nil,'interrupt',15,false)
addPlus(384318,'WARRIOR',{73},30,nil,'offensive',90,true)
A.pvpImportant[80313]=true
-- Misdirection is also available to Survival (Plus current summary).
A.index[34477].spec={253,254,255}
-- Pathfinder now adds cleave to Kill Command, not Cheetah CDR.
A.spell_cdmod_talents[186257]=nil
-- Old import is built before PlusRules loads. Rebuild only the class lists/defaults
-- once, after model and spec overrides, before ATT.lua takes its local reference.
-- Existing SavedVariables are never touched; disabled entries remain disabled.
for class,specs in pairs(A.specs) do
 for _,spec in ipairs(specs) do
  local key=tostring(spec);local list,defaults={},{}
  local m={class=class,spec=spec,talents={},ranks={},pvp=true}
  for _,e in ipairs(A.spell_db[class]) do
   if A.specMatches(e,m) then
    local d,n=A.model(m,e)
    if d>0 then
     list[#list+1]={ability=e.spellID,cooldown=d,charges=n>1 and n or nil,pvp=A.isPvp(e.spellID)}
     if A.PvPVisibility(e) then defaults[e.spellID]=true end
    end
   end
  end
  table.sort(list,function(a,b)return a.ability<b.ability end)
  A.dbImport[class][key]=list;A.Defaults.isEnabledSpell[key]=defaults
 end
end
