-- Legion Plus 2027 development integration. Unknown enemy spec/talents remain unknown.
local O=OmniBar
local rows={
 [255]={[206505]={60,1,40,1},[186257]={180,1,90,1},},
 [252]={[220143]={90,1,45,1},[152280]={30,1,20,1},[207349]={120,1,90,1},},
 [251]={[152279]={120,1,60,1},},
 [65]={[190784]={45,1,45,2}},
 [66]={[184092]={15,1,10,1},[204150]={180,1,60,1},[190784]={45,1,45,2}},
 [70]={[190784]={45,1,45,2}},
 [73]={[871]={240,1,120,1},[1160]={90,1,50,1},[2565]={13,2,10,2},[6343]={6,1,5,1},[202168]={30,1,15,1}},
 [104]={[22842]={24,2,15,2}},
 [253]={[19386]={45,1,30,1},[109248]={45,1,40,1}},
 [254]={[19386]={45,1,30,1},[109248]={45,1,40,1}},
 [256]={[10060]={120,1,90,1},[34433]={180,1,60,1},[121536]={20,3,15,3}},
 [257]={[121536]={20,3,15,3},[208065]={45,2,45,3}},
 [258]={[10060]={120,1,90,1},[34433]={180,1,60,1},[205065]={60,1,30,1}},
 [262]={[51490]={45,1,30,1},[204437]={30,1,20,1},[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [263]={[114051]={180,1,120,1},[197214]={40,1,30,1},[114049]={180,1,120,1},[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [264]={[2484]={30,1,15,1},[108271]={90,1,60,1}},
 [267]={[80240]={45,1,30,1},[152108]={30,1,15,1},[196447]={25,1,15,1}},
 [268]={[115203]={420,1,180,1},[115078]={15,1,45,1},[115315]={10,1,30,1},[115399]={90,1,120,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [269]={[115078]={15,1,45,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [270]={[115078]={15,1,45,1},[119381]={45,1,60,1},[122281]={30,2,20,2}},
 [577]={[198013]={45,1,30,1}},
 [581]={[187827]={180,1,120,1},[203720]={15,2,12,2},[212084]={60,1,40,1}},
}
function O.plusManual(id)
 local rec=O.cooldowns[id];local manual=OmniBarDBPlus2027 and OmniBarDBPlus2027.cooldowns
 return rec and (rec.custom or (manual and (manual[id]~=nil or rec.parent and manual[rec.parent]~=nil))) or false
end
local function variant(spec,id,d,n)
 local r=rows[spec] and rows[spec][id];local rec=O.cooldowns[id]
 if not r or not rec or O.plusManual(id) then return end
 if type(d)=='number' and math.abs(d-r[1])<.000001 and n==r[2] then return r[3],r[4] end
end
-- These passive talents are not inspectable on hostile units. Use only
-- positive, current same-ID aura evidence and never override manual settings.
-- If the realm never exposes these auras, the baseline prediction remains.
local R=O.enemyRules
R.plusTalentModifiers={[194920]={[48792]=true},[373035]={[33206]=true}}
R.auraEvidence[194920]=true;R.auraEvidence[373035]=true
R.priorityAuras[194920]=true;R.priorityAuras[373035]=true
R.talents[194920]=true;R.talents[373035]=true
local function observed(s,id,now)
 local a=s.auras[id];return a==true or (type(a)=="number" and a>now)
end
function O.plusVariant(s,id,d,n,now)
 local pd,pn=variant(s.spec,id,d,n)
 d,n=pd or d,pn or n
 if not O.plusManual(id) and s.auras then
  if id==48792 and (s.spec==251 or s.spec==252) and d==180 and n==1 and observed(s,194920,now) then return 120,n end
  if id==33206 and s.spec==256 and d==240 and n==1 and observed(s,373035,now) then return d,2 end
 end
 return pd,pn
end
-- Native getters remain available to the enemy engine for legacy evidence checks;
-- the public getters used by non-model UI paths also receive the published base.
O.plusRawDuration=O.GetDuration;O.plusRawCharges=O.GetMaxCharges
function O:GetDuration(id,spec)
 local d=self:plusRawDuration(id,spec);local n=self:plusRawCharges(id,spec) or 1
 local nd=variant(spec,id,d,n);return nd or d
end
function O:GetMaxCharges(id,spec)
 local d=self:plusRawDuration(id,spec);local n=self:plusRawCharges(id,spec) or 1
 local _,nn=variant(spec,id,d,n);n=nn or n
 return n>1 and n or nil
end
