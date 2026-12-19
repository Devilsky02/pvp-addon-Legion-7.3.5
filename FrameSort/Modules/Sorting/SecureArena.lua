---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local sorting = addon.Modules.Sorting
local M = {}
sorting.Secure.Arena = M

-- sArena has three fixed, protected arena tokens. Publish the rank before
-- lockdown; during combat visibility can change, but spec/Inspect cannot be
-- read in Legion's restricted environment. Never modify frame.unit or spells.
local Run = [=[
    if not self:GetAttribute("ArenaDynamicEnabled") then return false end
    local frames, order, buttons = newtable(), newtable(), newtable()
    local width,height,scale
    local parent=self:GetFrameRef("ArenaDynamicParent")
    if not parent then return false end
    local ranks=newtable()
    for i=1,3 do
        local f=self:GetFrameRef("ArenaDynamicFrame"..i)
        if not f then return false end
        local p,e=f:IsProtected()
        if not p or not e or f:GetParent()~=parent or f:GetAttribute("unit")~="arena"..i or f:GetNumPoints()~=1 then return false end
        local rank=self:GetAttribute("ArenaDynamicRank"..i)
        if type(rank)~="number" or rank~=rank or rank<1 or rank>3 or rank~=math.floor(rank) or ranks[rank] then return false end
        ranks[rank]=true
        local w,h,s=f:GetWidth(),f:GetHeight(),f:GetEffectiveScale()
        if type(w)~="number" or type(h)~="number" or type(s)~="number" or w~=w or h~=h or s~=s or w<=0 or h<=0 or s<=0 or w==math.huge or h==math.huge or s==math.huge then return false end
        if width and (math.abs(w-width)>0.01 or math.abs(h-height)>0.01 or math.abs(s-scale)>0.0001) then return false end
        width,height,scale=w,h,s; frames[i]=f
        if f:IsVisible() then order[#order+1]=i end
    end
    for i=1,9 do
        local b=self:GetFrameRef("ArenaDynamicButton"..i)
        if not b then return false end
        local p,e=b:IsProtected(); if not p or not e then return false end
        buttons[i]=b
    end
    for i=2,#order do
        local a=order[i]; local j=i-1
        while j>=1 and self:GetAttribute("ArenaDynamicRank"..a)<self:GetAttribute("ArenaDynamicRank"..order[j]) do
            order[j+1]=order[j]; j=j-1
        end
        order[j+1]=a
    end
    for k=1,self:GetAttribute("ArenaDynamicCycleCount") or 0 do
        local indices,selected=newtable(),newtable()
        for i,n in ipairs(order) do
            local role=self:GetAttribute("ArenaDynamicRole"..n)
            if role and self:GetAttribute("ArenaDynamicCycle"..k..role) then
                indices[#indices+1]=i; selected[#selected+1]=n
            end
        end
        local n=#selected
        if n>1 then
            local offset=(self:GetAttribute("ArenaDynamicCycle"..k) or 0)%n
            for i,pos in ipairs(indices) do order[pos]=selected[((i-offset-1)%n)+1] end
        end
    end
    local dir=self:GetAttribute("ArenaDynamicDirection")
    local gap=self:GetAttribute("ArenaDynamicGap")
    if dir~=1 and dir~=2 and dir~=3 and dir~=4 then return false end
    if type(gap)~="number" or gap~=gap or math.abs(gap)>10000 then return false end
    local horizontal=dir==3 or dir==4
    local step=(horizontal and width or height)+gap
    if step<=0 or step>50000 then return false end
    -- Plan hidden slots too, so a late opponent cannot retain a sibling
    -- anchor to an already moved player. Hidden frames follow visible slots.
    local full=newtable(); local seen=newtable()
    for i,n in ipairs(order) do full[i]=n; seen[n]=true end
    for i=1,3 do if not seen[i] then full[#full+1]=i end end
    local plans=newtable(); local changed=false
    for i,n in ipairs(full) do
        local slot=i-1
        if i<=#order and (dir==2 or dir==4) then slot=#order-i end
        local delta=slot*step*((dir==1 or dir==4) and -1 or 1)
        local plan=newtable(); plan.Frame=frames[n]
        plan.X=horizontal and delta or 0; plan.Y=horizontal and 0 or delta
        local point,relative,rp,x,y=plan.Frame:GetPoint(1)
        -- A nil relative handle can mean inaccessible parent, not screen.
        -- Always use the literal parent anchor for the actual write.
        local parent=plan.Frame:GetParent()
        plan.Move=point~="CENTER" or rp~="CENTER" or relative~=parent or x~=plan.X or y~=plan.Y
        if plan.Move then changed=true end
        plans[i]=plan
    end
    self:RunAttribute("JournalBegin","Enemy")
    for _,p in ipairs(plans) do
        if p.Move then
            FSJournalInput=newtable()
            FSJournalInput.F=p.Frame; FSJournalInput.NP="CENTER"; FSJournalInput.NR="$parent"
            FSJournalInput.NRP="CENTER"; FSJournalInput.NX=p.X; FSJournalInput.NY=p.Y
            if not self:RunAttribute("JournalAdd") then self:RunAttribute("JournalCommit"); return false end
        end
    end
    self:RunAttribute("JournalArm")
    for _,p in ipairs(plans) do if p.Move then p.Frame:ClearAllPoints() end end
    for _,p in ipairs(plans) do if p.Move then p.Frame:SetPoint("CENTER","$parent","CENTER",p.X,p.Y) end end
    if not self:RunAttribute("JournalVerify") then return false end
    self:RunAttribute("JournalCommit")
    for i=1,3 do
        local n=order[i]; local u=n and "arena"..n or "none"
        local pet=n and "arenapet"..n or "none"
        if buttons[i]:GetAttribute("unit")~=u then buttons[i]:SetAttribute("unit",u); changed=true end
        if buttons[i+3]:GetAttribute("unit")~=pet then buttons[i+3]:SetAttribute("unit",pet); changed=true end
        if buttons[i+6]:GetAttribute("unit")~=u then buttons[i+6]:SetAttribute("unit",u); changed=true end
    end
    return changed
]=]

function M:Prepare(manager, watch)
    local enabled=sorting.Comparer:EnemySortMode()
    if not enabled or not addon.Modules.Macro:AllowsDynamicCombat("Enemy") then return false end
    local provider=addon.Providers and addon.Providers.sArena
    if not provider or not provider:Enabled() or not sArena or sArena.testing then return false end
    local containers=provider:Containers(); local c=containers[1]
    if not c or c.Frame~=sArena then return false end
    -- Do not take over when a different provider owns the visual arena list.
    for _,f in ipairs(sorting.SortedFrames:ArenaFrames()) do if f:GetParent()~=sArena then return false end end
    local frames={sArena.arena1,sArena.arena2,sArena.arena3}
    local w,h,s
    for i=1,3 do
        local f=frames[i]
        if not f or addon.WoW.Frame:IsForbidden(f) or f:GetParent()~=sArena or f:GetName()~="sArenaEnemyFrame"..i or f:GetAttribute("unit")~="arena"..i or f:GetNumPoints()~=1 then return false end
        local p,e=f:IsProtected(); if not p or not e then return false end
        local fw,fh,fs=f:GetWidth(),f:GetHeight(),f:GetEffectiveScale()
        if type(fw)~="number" or type(fh)~="number" or type(fs)~="number" or fw~=fw or fh~=fh or fs~=fs or fw<=0 or fh<=0 or fs<=0 or fw==math.huge or fh==math.huge or fs==math.huge then return false end
        if w and (math.abs(fw-w)>0.01 or math.abs(fh-h)>0.01 or math.abs(fs-s)>0.0001) then return false end
        w,h,s=fw,fh,fs
    end
    local order={"arena1","arena2","arena3"}
    local units=sorting.SortedUnits
    local current=sorting.SortedFrames:ArenaFrames()
    local visible={}
    for i,f in ipairs(frames) do if f:IsVisible() then visible[#visible+1]="arena"..i end end
    units:Sort(visible,false)
    if #current~=#visible then return false end
    for i,f in ipairs(current) do if f:GetAttribute("unit")~=visible[i] then return false end end
    if units.PublishCombatCycles then
        if not units:PublishCombatCycles(manager,"ArenaDynamic",false) then return false end
        local comparator=sorting.Comparer:EnemySortFunction(order)
        if not comparator then return false end
        table.sort(order,comparator)
        for i=1,3 do
            local spec=addon.Modules.Inspector:EnemyUnitSpec("arena"..i)
            local role=spec and wow.GetSpecializationInfoByID and select(5,wow.GetSpecializationInfoByID(spec))
            manager:SetAttribute("ArenaDynamicRole"..i,role)
        end
    else
        -- Only used by older integrations without the instruction publisher.
        units:Sort(order,false)
    end
    local buttons=addon.Modules.Targeting:CombatEnemyButtons()
    if #buttons~=9 then return false end
    local dir=c.GrowthDirection(); local spacing=c.Spacing()
    if dir~=1 and dir~=2 and dir~=3 and dir~=4 then return false end
    local gap=dir==3 or dir==4
    gap=gap and spacing.Horizontal or spacing.Vertical
    if type(gap)~="number" or gap~=gap or math.abs(gap)>10000 or ((dir==3 or dir==4) and w or h)+gap<=0 then return false end
    wow.SecureHandlerSetFrameRef(manager,"ArenaDynamicParent",sArena)
    for i,f in ipairs(frames) do
        if not watch(f) then return false end
        wow.SecureHandlerSetFrameRef(manager,"ArenaDynamicFrame"..i,f)
    end
    for i,b in ipairs(buttons) do
        local p,e=b:IsProtected(); if not p or not e then return false end
        wow.SecureHandlerSetFrameRef(manager,"ArenaDynamicButton"..i,b)
    end
    for i,u in ipairs(order) do manager:SetAttribute("ArenaDynamicRank"..u:match("%d+"),i) end
    manager:SetAttribute("ArenaDynamicDirection",dir); manager:SetAttribute("ArenaDynamicGap",gap)
    manager:SetAttribute("SortArenaDynamic",Run)
    manager:SetAttribute("ArenaDynamicEnabled",true)
    -- Provider owns its layout; ensure disable/reset invokes native restoration.
    if c.PostSort then c.PostSort() end
    return true
end
