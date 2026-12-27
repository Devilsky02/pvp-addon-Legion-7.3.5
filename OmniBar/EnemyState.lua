-- Independent, bounded per-GUID cooldown model. UI is a projection of the model.
-- Times are GetTime() values, not combat-log wall-clock timestamps.
local addon, R = OmniBar, OmniBar.enemyRules
local E = {}; addon.enemyEngine = E
local LIMIT, TTL = 256, 1800
local function Positive(n) return type(n)=='number' and n>0 and n<math.huge end
local function Canon(id)
    local r=addon.cooldowns[id]; return r and (r.parent or id),r
end
local function Mode(zone)
    if zone=='arena' or zone=='pvp' then return 'pvp' end
    if zone=='party' or zone=='raid' or zone=='scenario' then return 'pve' end
    return 'unknown' -- open world / duels: require observed PvP aura
end
function E:Clear(bar) bar.enemyState={}; bar.enemyDeathTargets={}; bar.enemyAuraScans={}; bar.enemyCount=0; bar.enemyPruneAt=nil; bar.guardianPending=nil end
function E:Forget(bar,guid)
    if bar.enemyState and bar.enemyState[guid] then
        bar.enemyState[guid]=nil; bar.enemyCount=math.max(0,(bar.enemyCount or 1)-1)
    end
end
function E:Prune(bar,now,force)
    if not bar.enemyState then self:Clear(bar) end
    if not force and bar.enemyPruneAt and now<bar.enemyPruneAt then return end
    bar.enemyPruneAt=now+30
    for guid,ending in pairs(bar.enemyDeathTargets) do if ending<now then bar.enemyDeathTargets[guid]=nil end end
    local oldest, oldestAt, oldestIdle, oldestIdleAt
    for guid,s in pairs(bar.enemyState) do
        local live=false
        for _,c in pairs(s.spells) do self:Advance(c,now); if c.finish then live=true end end
        if now-s.seen>TTL and not live then
            self:Forget(bar,guid)
        else
            if not oldestAt or s.seen<oldestAt then oldest,oldestAt=guid,s.seen end
            if not live and (not oldestIdleAt or s.seen<oldestIdleAt) then oldestIdle,oldestIdleAt=guid,s.seen end
        end
    end
    -- Preserve confirmed running timers whenever an idle entry is available.
    if force and bar.enemyCount>=LIMIT and oldest then self:Forget(bar,oldestIdle or oldest) end
end
function E:Get(bar,guid,now,name)
    if type(guid)~='string' or guid=='' then return end
    if not bar.enemyState then self:Clear(bar) end
    local s=bar.enemyState[guid]
    if not s then
        self:Prune(bar,now,bar.enemyCount>=LIMIT)
        s={guid=guid,seen=now,name=name,mode=Mode(bar.zone),zoneMode=Mode(bar.zone),deathIndex=bar.enemyDeathTargets,spells={},observed={},talents={},artifacts={},replacements={},auras={},pvpAuras={},corrections=0}
        bar.enemyState[guid]=s; bar.enemyCount=bar.enemyCount+1
    else
        -- Existing GUIDs also drive periodic expiry, e.g. repeated death-reset casts
        -- on new targets by the same opponent. Refresh this owner before pruning.
        s.seen=now
        self:Prune(bar,now,false)
    end
    s.seen=now; if name then s.name=name end
    return s
end
-- Missing charges, not available charges (preserves OmniBar's original counter).
function E:Advance(c,now)
    if c.finish and c.finish<=now then
        local n=math.min(c.spent,1+math.floor((now-c.finish)/c.duration))
        c.spent=c.spent-n
        if c.spent==0 then
            c.finish,c.uncertain,c.resetTarget,c.resetUntil=nil,nil,nil,nil
        else c.finish=c.finish+n*c.duration end
    end
    return c
end
local function SetVariant(c,id,spec,state,now)
    if c.sharedOnly then c.spec=spec; return true end
    local d=addon:plusRawDuration(id,spec); if not Positive(d) then return end
    local max=addon:plusRawCharges(id,spec) or 1
    if not Positive(max) then max=1 end
    if state and addon.plusVariant then
        local pd,pn=addon.plusVariant(state,id,d,max,now)
        if pd then d,max=pd,pn end
    end
    if state then
        for aura,changes in pairs(R.durationEvidence) do
            if changes[c.key] and E:HasAura(state,aura,now) and not addon.plusManual(id) then
                d=math.max(1,d-changes[c.key])
            end
        end
    end
    if state then
        for talent,changes in pairs(R.chargeTalents) do
            if changes[c.key] and E:HasAura(state,talent,now) and not addon.plusManual(id) then max=math.max(max,changes[c.key]) end
        end
    end
    if c.finish and c.duration then c.finish=c.finish+d-c.duration end
    c.duration,c.max,c.id,c.spec=d,max,id,spec
    c.spent=math.min(c.spent or 0,max)
    return true
end
function E:SetSpec(s,spec,now)
    if not Positive(spec) or spec==s.spec then return end
    if s.spec then
        s.auras={}; s.visibleEvidence={}; s.talents={}; s.artifacts={}; s.observed={}
        -- Replacement choices are talent/spec evidence, not permanent facts.
        -- Keep each observed cooldown record's cast ID, but discard the ready-slot hint.
        s.replacements={}; s.pvpObserved=nil
        s.guardian=nil; s.vulnerable=nil; s.solarPending=nil
        s.effectPackets=nil; s.damagePackets=nil; s.healPackets=nil
        s.lastEffectStamp=nil; s.phoenixAt=nil; s.iceAt=nil; s.plusBrewStamp=nil; s.plusBrewPackets=nil
    end
    s.spec=spec
    for _,c in pairs(s.spells) do
        self:Advance(c,now)
        if SetVariant(c,c.id,spec,s,now) then self:Advance(c,now) end
    end
end
function E:Evidence(s,id,now)
    s.observed[id]=now
    if R.talents[id] or R.pvpTalents[id] or R.replacements[id] then s.talents[id]=now end
    if R.artifacts[id] or R.priorityArtifact[id] or id==R.phoenixProc then s.artifacts[id]=now end
    if R.priorityAuras[id] and not R.priorityArtifact[id] and id~=223819 and id~=209785 then s.talents[id]=now end
    if R.pvpTalents[id] then s.pvpObserved=now end -- does not prove current mode outside PvP instances
end
function E:Aura(s,id,active,now,notify)
    if R.modeAuras[id] then
        local previous=s.mode
        s.pvpAuras[id]=active and true or nil
        s.mode=next(s.pvpAuras) and 'pvp' or s.zoneMode or s.mode
        if not next(s.pvpAuras) then s.mode=s.zoneMode or 'unknown' end
        if previous=='pvp' and s.mode~='pvp' then
            for talent in pairs(R.modeScopedEvidence or {}) do
                s.auras[talent]=nil; s.talents[talent]=nil; s.observed[talent]=nil
                if s.visibleEvidence then s.visibleEvidence[talent]=nil end
            end
        end
    elseif R.auraEvidence[id] then
        local d=R.auraEvidence[id]
        s.auras[id]=active and (type(d)=='number' and now+d or true) or nil
        if active then self:Evidence(s,id,now) end
        local changes=R.chargeTalents[id] or R.durationEvidence[id] or (R.plusTalentModifiers and R.plusTalentModifiers[id])
        if changes then
            for key in pairs(changes) do
                local c=s.spells[key]
                if c then self:Advance(c,now); SetVariant(c,c.id,s.spec,s,now); self:Advance(c,now); if notify then notify(c) end end
            end
        end
    end
end
function E:HasAura(s,id,now)
    local a=s.auras[id]; return a==true or (type(a)=='number' and a>now)
end
function E:Cast(s,id,now,stamp,dest,spec)
    local key=Canon(id); if not key then return end
    if not addon.cooldowns[key] then return end
    if Positive(spec) then self:SetSpec(s,spec,now) end
    spec=s.spec
    -- Earthen Grasp is an observed Feral honor-talent cast, never a PvE baseline root.
    if id==235963 and (s.mode=='pve' or (spec and spec~=103)) then return end
    if id==108839 and spec==64 or id==414660 and spec and spec~=64 then return end
    local c=s.spells[key]
    if c then self:Advance(c,now) end
    -- Honorable Medallion can be the ambiguous cast packet for Adaptation.
    -- A matching lockout aura identifies the same use, not a second spend.
    if key==208683 and c and c.finish and not c.sharedOnly then
        local paired=c.lastAt and now>=c.lastAt and now-c.lastAt<1
        if id==195901 then
            if c.id==195710 and paired then
                if SetVariant(c,id,spec,s,now) then
                    self:Evidence(s,id,now)
                    c.uncertain=nil
                    self:Advance(c,now)
                end
                return c,true
            end
            -- Never shorten a separately confirmed longer manual medallion.
            if c.id==195901 or c.finish>now+60 then return c,true end
        elseif id==195710 and c.id==195901 and paired then
            return c,true
        end
    end
    if c and c.sharedOnly then c=nil; s.spells[key]=nil end
    -- Distinct base/alternate packets on the same timestamp or very close together.
    -- Two real uses of the same ID always remain separate.
    if c and c.lastRaw==id and type(stamp)=="number" and c.lastStamp==stamp and c.dest==dest then return c,true end
    if c and c.finish and R.aliasPairs[key] and c.lastRaw~=id and c.lastAt and
        type(stamp)=="number" and c.lastStamp==stamp and (not dest or not c.dest or dest==c.dest) and
        (c.lastRaw==key or id==key or key==119910 or R.equivalent[id]==c.lastRaw) and (not c.paired or key==119910) then
        -- Spell Lock's shared command/pet group may report more than two IDs
        -- for one activation. Matching timestamp and target still required.
        c.paired=true
        if R.replacements[id] then
            s.replacements[key]=id; self:Evidence(s,id,now)
            SetVariant(c,id,spec,s,now); self:Advance(c,now)
        end
        return c,true
    end
    self:Evidence(s,id,now)
    if R.replacements[id] then s.replacements[key]=id
    elseif id==key then s.replacements[key]=nil end
    local variant=id -- a real cast is stronger evidence than a previous replacement
    if s.replacements[key] and s.replacements[key]~=id then s.replacements[key]=nil end
    if not c then c={key=key,spent=0}; s.spells[key]=c end
    if not SetVariant(c,variant,spec,s,now) then s.spells[key]=nil; return end
    self:Advance(c,now)
    if c.spent>=c.max then
        -- The observed use proves our old prediction was wrong, but not why.
        -- Could be hidden CDR, charges, a reset, or starting mid-fight.
        s.corrections=s.corrections+1; c.uncertain=true
        -- Only the new spend is confirmed. Do not invent an extra charge or keep
        -- a stale prediction of every previous missing charge.
        c.spent=0; c.finish=nil
    end
    if c.spent==0 then c.finish=now+c.duration end
    c.spent=c.spent+1; c.lastRaw=id; c.lastAt=now; c.lastStamp=stamp; c.dest=dest; c.paired=nil
    c.resetTarget,c.resetUntil=nil,nil
    c.solarReduced=nil
    if key==R.guardian then s.guardian=nil end
    if R.deathReset[id] and type(dest)=='string' and dest~='' then
        c.resetTarget=dest; c.resetUntil=now+math.min(R.deathReset[id],c.duration)
        s.deathIndex[dest]=math.max(s.deathIndex[dest] or 0,c.resetUntil)
    end
    if id==200183 then self:Aura(s,id,true,now) end
    return c,false
end
-- A shared lockout is a minimum readiness time, never a replacement for
-- a longer observed cast. It is retained even while the icon is filtered.
function E:Lockout(s,id,now)
    local c=s.spells[id]
    if c then self:Advance(c,now); if c.finish and c.finish>=now+30 then return c end end
    c={key=id,id=id,spec=s.spec,duration=30,max=1,spent=1,finish=now+30,lastAt=now,sharedOnly=true}
    s.spells[id]=c
    return c
end
function E:ProcCooldown(s,id,now)
    local key=Canon(id)
    if key~=86949 then return end
    local c=s.spells[key]
    if c then self:Advance(c,now); if c.finish then return c,true end end
    return self:Cast(s,id,now,nil,nil,s.spec)
end
function E:Reduce(s,id,amount,now)
    local c=s.spells[id]; if not c or not Positive(amount) then return end
    self:Advance(c,now); if not c.finish then return end
    -- Only the currently recharging charge can benefit; do not spill into unseen charges.
    c.finish=math.max(now,c.finish-amount); return self:Advance(c,now)
end
function E:Reset(s,id,now)
    local c=s.spells[id]; if not c then return end
    self:Advance(c,now); if not c.finish then return end
    c.finish,c.spent,c.resetTarget,c.resetUntil,c.uncertain=nil,0,nil,nil,nil
    return c
end
local function reduce(E,s,id,amount,now,notify)
    local key=Canon(id) or id
    local c=E:Reduce(s,key,amount,now); if c then notify(c) end
end
local function reset(E,s,id,now,notify,one)
    local key=Canon(id) or id; local c=s.spells[key]
    if one and c then E:Advance(c,now); if c.finish then
        c.spent=c.spent-1
        if c.spent<=0 then
            c.spent,c.finish,c.uncertain,c.resetTarget,c.resetUntil=0,nil,nil,nil,nil
        else c.finish=now+c.duration end
        notify(c)
    end else local v=E:Reset(s,key,now); if v then notify(v) end end
end
function E:Effects(s,id,now,notify,stamp,dest)
    -- Untracked trigger spells bypass Cast's cooldown-record deduplication.
    -- Keep a small per-source history for exact CLEU duplicates, including
    -- interleaved casts. Never infer duplicates without a combat-log stamp.
    if type(stamp)=="number" then
        local recent=s.effectPackets or {}
        s.effectPackets=recent
        for i=#recent,1,-1 do
            local p=recent[i]
            if now-p.at>1 then table.remove(recent,i)
            elseif p.stamp==stamp and p.id==id and p.dest==dest then return end
        end
        if #recent>=32 then table.remove(recent,1) end
        recent[#recent+1]={stamp=stamp,id=id,dest=dest,at=now}
    end
    s.lastEffectStamp=stamp
    local spec=s.spec
    if spec==65 or spec==66 then
        if id==20271 and self:HasAura(s,198054,now) and (spec==65 or s.mode~='unknown') then
            reduce(self,s,853,(spec==66 and s.mode=='pvp') and 5 or 10,now,notify)
        end
    end
    if spec==66 and id==53600 and self:HasAura(s,204074,now) then
        reduce(self,s,31884,3,now,notify); reduce(self,s,184092,3,now,notify)
    end
    if spec==102 and id==78675 and s.solarPending then
        local q=s.solarPending; s.solarPending=nil
        local c=s.spells[78675]
        if c and c.dest==q.dest and now-q.at>=0 and now-q.at<=.6 and self:HasAura(s,202918,now) then
            c.solarReduced=true; reduce(self,s,78675,15,now,notify)
        end
    end
    if spec==63 and s.mode=='pvp' and id==133 and self:HasAura(s,203283,now) then reduce(self,s,190319,5,now,notify) end
    if spec==577 and id==191427 and self:HasAura(s,193897,now) then
        for _,target in ipairs({198013,179057,212800}) do reset(self,s,target,now,notify) end
    end
    if spec==64 and s.mode=='pvp' and id==122 and self:HasAura(s,206431,now) then reset(self,s,120,now,notify) end
    if spec==62 and (id==195676 or id==212801) then
        local c=s.spells[1953]; reset(self,s,1953,now,notify,c and c.max>1)
    end
    if spec==262 and id==51505 and self:HasAura(s,191512,now) then reduce(self,s,198067,2,now,notify) end
    if spec==257 and id==33076 and self:HasAura(s,197034,now) then
        local amount=6+(self:HasAura(s,196985,now) and 2 or 0)
        if self:HasAura(s,200183,now) then amount=amount*3 end
        reduce(self,s,34861,amount,now,notify)
    end
    local ids=R.resets[id]
    if id==236189 and s.spec==581 then ids=nil end
    if ids then for _,target in ipairs(ids) do local c=self:Reset(s,target,now); if c then notify(c) end end end
    local rules=R.reductions[id]
    if rules then
        local duplicate=false
        if id==120679 or id==217200 then
            local prior=s.dire
            if prior and prior.id~=id and s.lastEffectStamp and prior.stamp==s.lastEffectStamp then duplicate=true; s.dire=nil
            else s.dire={id=id,stamp=s.lastEffectStamp} end
        end
        if not duplicate then
            for target,amount in pairs(rules) do
                if R.holyWords[target] then
                    if self:HasAura(s,196985,now) then amount=amount+2 end
                    if self:HasAura(s,200183,now) then amount=amount*3 end
                end
                local base=addon.cooldowns[target]
                local compatible=not s.spec or not base or not base.specID
                if not compatible then for _,spec in ipairs(base.specID) do if spec==s.spec then compatible=true; break end end end
                if compatible then local c=self:Reduce(s,target,amount,now); if c then notify(c) end end
            end
        end
    end
    -- The passive must actually be observed. A free spender is not Holy Power spent.
    if spec==70 and R.holyPower[id] and self:HasAura(s,234299,now) and not self:HasAura(s,223819,now) and not self:HasAura(s,209785,now) then
        -- Both alternative talent rows must be observed. Absence of a free-cast
        -- aura alone is not evidence of resource expenditure.
        local row2,row7=false,false
        for tid in pairs(R.retRow2) do if s.observed[tid] or self:HasAura(s,tid,now) then row2=true end end
        for tid in pairs(R.retRow7) do if s.observed[tid] or self:HasAura(s,tid,now) then row7=true end end
        if row2 and row7 then reduce(self,s,853,R.holyPower[id]*2.5,now,notify) end
    end
end
-- Keep independent bounded histories for damage and heal packets. A single
-- last-packet slot cannot reject duplicates interleaved with other hits.
local function SeenProcPacket(s,field,id,now,stamp,dest)
    if type(stamp)~='number' or stamp~=stamp or math.abs(stamp)==math.huge then return false end
    local recent=s[field] or {}
    s[field]=recent
    for i=#recent,1,-1 do
        local p=recent[i]
        if now-p.at>1 or now<p.at then table.remove(recent,i)
        elseif p.stamp==stamp and p.id==id and p.dest==dest then return true end
    end
    if #recent>=32 then table.remove(recent,1) end
    recent[#recent+1]={stamp=stamp,id=id,dest=dest,at=now}
    return false
end
-- The enemy's hidden talents are unknown unless their own aura is observed.
-- Only shared brew charges are adjusted; no inference from ordinary swings.
function E:PlusBrewSwing(s,event,src,dest,payload,offhand,now,stamp,notify)
    if not s or s.spec~=268 or type(src)~='string' or src=='' or type(dest)~='string' or dest=='' or src==dest or type(stamp)~='number' or stamp~=stamp or math.abs(stamp)==math.huge or stamp<0 or type(now)~='number' or now~=now or math.abs(now)==math.huge then return end
    local eligible=(event=='SWING_MISSED' and dest==s.guid and (payload=='DODGE' or payload=='MISS') and self:HasAura(s,235300,now)) or (event=='SWING_DAMAGE' and src==s.guid and offhand==false and Positive(payload) and self:HasAura(s,418359,now))
    if not eligible or addon.plusManual(115308) or addon.plusManual(119582) then return end
    if s.plusBrewStamp and stamp<s.plusBrewStamp then return end;s.plusBrewStamp=stamp
    local key=event..':'..src..':'..dest..':'..tostring(payload)
    if SeenProcPacket(s,'plusBrewPackets',key,now,stamp,dest) then return end
    reduce(self,s,115308,1,now,notify)
end
function E:Proc(s,id,now,notify,critical,stamp,dest)
    if critical==true and s.spec==63 and R.fireCrit[id] and self:HasAura(s,155148,now) then
        if not SeenProcPacket(s,'damagePackets',id,now,stamp,dest) then
            reduce(self,s,190319,1,now,notify)
        end
    end
    if critical==true and s.spec==251 and R.iceCrit[id] and self:HasAura(s,207126,now) and (not s.iceAt or now-s.iceAt>=.5) then
        s.iceAt=now; reduce(self,s,51271,1,now,notify)
    end
    if id==R.hunterHit and s.spec==254 and s.mode=='pvp' and self:HasAura(s,248443,now) and s.vulnerable and dest and (s.vulnerable[dest] or 0)>now then
        if not SeenProcPacket(s,'damagePackets',id,now,stamp,dest) then
            for _,target in ipairs({186257,186265,109304}) do reduce(self,s,target,5,now,notify) end
        end
    end
    if id~=R.phoenixProc then return end
    self:Evidence(s,id,now)
    -- One proc can report damage to several targets; retain the existing conservative 3s window.
    if s.phoenixAt and now-s.phoenixAt<3 then return end
    s.phoenixAt=now
    local c=self:Reduce(s,194466,10,now); if c then notify(c) end
end
function E:Heal(s,id,now,notify,stamp,dest)
    if not R.soulHeal[id] then return end
    if s.spec==577 and self:HasAura(s,201468,now) then
        if SeenProcPacket(s,'healPackets',id,now,stamp,dest) then return end
        reduce(self,s,198013,5,now,notify); reduce(self,s,179057,5,now,notify)
    elseif s.spec==581 and (id==203794 or id==210042) and self:HasAura(s,218612,now) then
        if SeenProcPacket(s,'healPackets',id,now,stamp,dest) then return end
        reduce(self,s,203720,1,now,notify)
    end
end
local function OlderGuardianEvent(stamp,castStamp)
    return type(stamp)=='number' and type(castStamp)=='number' and stamp<castStamp
end
local function GuardianCastMatches(g,c)
    return c and c==g.record and c.lastAt==g.castAt and c.lastStamp==g.castStamp and c.dest==g.dest
end
function E:TargetAura(bar,s,id,dest,active,now,stamp)
    if not dest then return end
    if id==R.vulnerable and s.spec==254 then
        s.vulnerable=s.vulnerable or {}
        for k,v in pairs(s.vulnerable) do if v<=now then s.vulnerable[k]=nil end end
        s.vulnerable[dest]=active and now+7 or nil
    elseif id==R.guardian and s.spec==257 then
        if active then
            local c=s.spells[47788]
            -- Secondary auras must not overwrite the primary cast target.
            if c and c.finish and c.dest==dest and type(c.lastAt)=='number' and math.abs(now-c.lastAt)<=.6 and
                not OlderGuardianEvent(stamp,c.lastStamp) and not (s.guardian and GuardianCastMatches(s.guardian,c)) then
                s.guardian={dest=dest,at=now,record=c,castAt=c.lastAt,castStamp=c.lastStamp}
            end
        else
            local g=s.guardian
            if not g or g.dest~=dest or g.removed or OlderGuardianEvent(stamp,g.castStamp) then return end
            if not GuardianCastMatches(g,s.spells[47788]) then s.guardian=nil; return end
            if self:HasAura(s,200209,now) and now-g.at>=9.8 and now-g.at<=10.5 then
                g.removed=now; bar.guardianPending=true
            else s.guardian=nil end
        end
    end
end
function E:CancelGuardian(bar,dest,stamp)
    if not dest then return end
    for _,s in pairs(bar.enemyState or {}) do
        local g=s.guardian
        if g and g.dest==dest and not OlderGuardianEvent(stamp,g.castStamp) then s.guardian=nil end
    end
end
function E:FinalizeGuardian(bar,now,notify)
    if not bar.guardianPending then return end
    bar.guardianPending=nil
    for _,s in pairs(bar.enemyState or {}) do
        local g=s.guardian
        if g and g.removed then
            if now-g.removed<.3 then bar.guardianPending=true
            else
                local c=s.spells[47788]
                if GuardianCastMatches(g,c) and c.finish and c.finish>g.removed+90 and self:HasAura(s,200209,now) then
                    reduce(self,s,47788,c.finish-(g.removed+90),now,function(v) notify(s,v) end)
                end
                s.guardian=nil
            end
        end
    end
end
function E:Interrupt(s,id,dest,now,notify)
    if id~=R.solarInterrupt or not dest or s.spec~=102 or not self:HasAura(s,202918,now) then return end
    local c=s.spells[78675]
    if c and c.lastAt and now-c.lastAt<=.6 and c.dest==dest then
        if not c.solarReduced then c.solarReduced=true; reduce(self,s,78675,15,now,notify) end
    else s.solarPending={dest=dest,at=now} end
end
function E:Death(bar,guid,now,notify,stamp)
    self:CancelGuardian(bar,guid,stamp)
    local owner=bar.enemyState and bar.enemyState[guid]
    if owner then
        owner.auras={}; owner.visibleEvidence={}; owner.visibleMode={}
        owner.plusBrewStamp=nil; owner.plusBrewPackets=nil; owner.pvpAuras={}; owner.mode=owner.zoneMode or 'unknown'; owner.guardian=nil; owner.vulnerable=nil; owner.solarPending=nil
    end
    local targets=bar.enemyDeathTargets
    if not targets or not targets[guid] then return end
    local ending=targets[guid]; targets[guid]=nil
    if ending<now then return end
    for _,s in pairs(bar.enemyState or {}) do
        for id,c in pairs(s.spells) do
            if c.resetTarget==guid and c.resetUntil and now<=c.resetUntil then
                -- A delayed death packet must not reset a cast made after that death.
                -- Keep its watch indexed for a later, matching death event.
                if type(stamp)=='number' and type(c.lastStamp)=='number' and stamp<c.lastStamp then
                    targets[guid]=math.max(targets[guid] or 0,c.resetUntil)
                else
                    local changed=self:Reset(s,id,now); if changed then notify(s,changed) end
                end
            end
        end
    end
end
function E:Relevant(event,id)
    if event=='SPELL_CAST_SUCCESS' then
        return addon.cooldowns[id] or R.resets[id] or R.reductions[id] or R.holyPower[id] or R.talents[id] or R.artifacts[id] or R.pvpTalents[id] or R.effectCasts[id]
    elseif event=='SPELL_DAMAGE' then return id==R.phoenixProc or R.fireCrit[id] or R.iceCrit[id] or id==R.hunterHit
    elseif event=='SPELL_HEAL' then return R.soulHeal[id] or id==R.guardianHeal
    elseif event=='SPELL_INTERRUPT' then return id==R.solarInterrupt
    elseif event=='SPELL_DISPEL' or event=='SPELL_STOLEN' then return true
    elseif event=='SPELL_AURA_APPLIED' or event=='SPELL_AURA_REFRESH' or event=='SPELL_AURA_REMOVED' then
        return R.modeAuras[id] or R.auraEvidence[id] or id==87023 or id==87024 or id==195901 or id==R.vulnerable or id==R.guardian
    end
    return event=='SPELL_SUMMON' or event=='UNIT_DIED' or event=='UNIT_DESTROYED'
end

function E:Refresh(s,c,now)
    -- Editor changes can remove a spell or invalidate its canonical slot.
    -- Even a shared-only record must still belong to an existing spell.
    if Canon(c.id)~=c.key or not addon.cooldowns[c.key] then
        s.spells[c.key]=nil; s.replacements[c.key]=nil; return
    end
    self:Advance(c,now)
    if not SetVariant(c,c.id,s.spec,s,now) then
        s.spells[c.key]=nil; s.replacements[c.key]=nil; return
    end
    return self:Advance(c,now)
end
