---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local sorting = addon.Modules.Sorting
local compare = sorting.Comparer
local units = sorting.SortedUnits
local sortedFrames = sorting.SortedFrames
local frameUtil = addon.WoW.Frame
local unitUtil = addon.WoW.Unit
local log = addon.Logging.Log
local M = {}
addon.Modules.Sorting.Secure.InCombat = M

-- Legion port: stage the *actual* R6 visual order and anchors after the
-- non-combat pass (including Targeting and Macro). A restricted driver can
-- restore that order after a native frame reassignment without ever changing
-- #FS macro bodies, target indices, parent frames, or settings in lockdown.
-- New/absent/duplicate units, pets, vehicles, and unsupported layouts are
-- intentionally deferred. The full upstream dynamic fallback is NOT enabled.
local manager
local pendingNotification = false
local recoveryButtons = {}
local watched = setmetatable({}, { __mode = "k" })
local prepared = { Friendly = 0, Enemy = 0 }
local validPoints = { TOP=true, BOTTOM=true, LEFT=true, RIGHT=true, CENTER=true,
    TOPLEFT=true, TOPRIGHT=true, BOTTOMLEFT=true, BOTTOMRIGHT=true }

-- R10: best-effort recovery on the next native secure state pass. This is
-- deliberately NOT an atomic transaction: Legion does not expose pcall/xpcall
-- inside restricted snippets. Never replay anchors over a third-party change.
local JournalAdd = [=[
    -- Legion scrubs non-scalar RunAttribute arguments. Keep restricted
    -- handles in the manager's shared restricted environment instead.
    local input=FSJournalInput
    FSJournalInput=nil
    if not input or not FSJournal then return false end
    local f,np,nr,nrp,nx,ny=input.F,input.NP,input.NR,input.NRP,input.NX,input.NY
    if not f then return false end
    local protected,explicit=f:IsProtected()
    if not protected or not explicit then return false end
    local op,or_,orp,ox,oy=f:GetPoint(1)
    local parent=f:GetParent()
    if f:GetNumPoints()~=1 or not op or not orp or not parent or type(ox)~="number" or type(oy)~="number" or ox~=ox or oy~=oy or math.abs(ox)==math.huge or math.abs(oy)==math.huge then return false end
    if type(nx)~="number" or type(ny)~="number" or nx~=nx or ny~=ny or math.abs(nx)>100000 or math.abs(ny)>100000 then return false end
    local points=newtable("TOP","BOTTOM","LEFT","RIGHT","CENTER","TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT")
    local goodPoint,goodRelative=false,false
    for _,v in ipairs(points) do if np==v then goodPoint=true end; if nrp==v then goodRelative=true end end
    if not goodPoint or not goodRelative then return false end
    if or_ and or_~=parent then local _,explicit=or_:IsProtected(); if not explicit then return false end end
    if nr=="$parent" then nr=parent elseif nr=="$screen" then nr=nil
    elseif nr then local _,explicit=nr:IsProtected(); if not explicit then return false end end
    local e=newtable()
    e.F=f; e.Parent=parent; e.OP=op; e.OR=or_; e.ORP=orp; e.OX=ox; e.OY=oy
    e.NP=np; e.NR=nr; e.NRP=nrp; e.NX=nx; e.NY=ny
    -- Keep the dynamic ownership markers consistent with the rollback.
    e.Markers=newtable()
    local keys=newtable("FSCombatMoved","FSCombatParent","FSCombatOldPoint","FSCombatOldRel","FSCombatOldRelPoint","FSCombatOldX","FSCombatOldY","FSCombatAppliedPoint","FSCombatAppliedX","FSCombatAppliedY")
    for _,k in ipairs(keys) do e.Markers[k]=f:GetAttribute(k) end
    FSJournal[#FSJournal+1]=e
    return true
]=]
local JournalRecover = [=[
    if not self:GetAttribute("JournalPending") then return true end
    if not FSJournal or #FSJournal==0 then return false end
    for _,e in ipairs(FSJournal) do
        local f=e.F
        local protected,explicit=f:IsProtected()
        if not protected or not explicit or f:GetParent()~=e.Parent then return false end
        local n=f:GetNumPoints()
        if n>1 then return false end
        if n==1 then
            local p,r,rp,x,y=f:GetPoint(1)
            -- Match the coordinate tolerance used by JournalVerify. Native
            -- anchor rounding is not a foreign layout change.
            if type(x)~="number" or type(y)~="number" or x~=x or y~=y then return false end
            local old=p==e.OP and r==e.OR and rp==e.ORP and math.abs(x-e.OX)<=0.01 and math.abs(y-e.OY)<=0.01
            local new=p==e.NP and r==e.NR and rp==e.NRP and math.abs(x-e.NX)<=0.01 and math.abs(y-e.NY)<=0.01
            if not old and not new then return false end
        end
    end
    for _,e in ipairs(FSJournal) do e.F:ClearAllPoints() end
    for _,e in ipairs(FSJournal) do
        e.F:SetPoint(e.OP,e.OR==e.Parent and "$parent" or e.OR or "$screen",e.ORP,e.OX,e.OY)
        local keys=newtable("FSCombatMoved","FSCombatParent","FSCombatOldPoint","FSCombatOldRel","FSCombatOldRelPoint","FSCombatOldX","FSCombatOldY","FSCombatAppliedPoint","FSCombatAppliedX","FSCombatAppliedY")
        for _,k in ipairs(keys) do e.F:SetAttribute(k,e.Markers[k]) end
    end
    for _,e in ipairs(FSJournal) do
        local p,r,rp,x,y=e.F:GetPoint(1)
        if e.F:GetNumPoints()~=1 or p~=e.OP or r~=e.OR or rp~=e.ORP or type(x)~="number" or type(y)~="number" or x~=x or y~=y or math.abs(x-e.OX)>0.01 or math.abs(y-e.OY)>0.01 then return false end
    end
    self:SetAttribute("JournalPending",false)
    self:SetAttribute("JournalSide",nil)
    FSJournal=nil
    FSJournalInput=nil
    return true
]=]
local JournalBegin = [[ FSJournalInput=nil; FSJournal=newtable(); self:SetAttribute("JournalSide",...) ]]
local JournalVerify = [=[
    for _,e in ipairs(FSJournal) do
        local f=e.F
        local p,r,rp,x,y=f:GetPoint(1)
        if f:GetNumPoints()~=1 or p~=e.NP or r~=e.NR or rp~=e.NRP or type(x)~="number" or type(y)~="number" or x~=x or y~=y or math.abs(x-e.NX)>0.01 or math.abs(y-e.NY)>0.01 then
            self:SetAttribute("RecoveryBlocked",true)
            -- Disable positional actions immediately; the next state tick may
            -- not yet have run recovery, and the visual order is uncertain.
            self:RunAttribute("JournalDisableTargets")
            return false
        end
    end
    return true
]=]
-- A failed native move may have changed the actual visual order independently
-- of the desired order. Fail closed on our own positional buttons (not macros).
local JournalDisableTargets = [=[
    local side=self:GetAttribute("JournalSide")
    if not side then return end
    for i=1,self:GetAttribute(side.."RecoveryButtonCount") or 0 do
        local b=self:GetFrameRef(side.."RecoveryButton"..i)
        if b then
            b:SetAttribute("FSRecoveryDisabled",true)
            b:SetAttribute("type",nil)
            b:SetAttribute("unit","none")
            if b:GetAttribute("FSUnitsCount") then b:SetAttribute("FSUnitsCount",0); b:SetAttribute("FSIndex",0) end
        end
    end
]=]
local JournalArm = [[
    if #FSJournal>0 then
        self:SetAttribute("JournalPending",true)
        -- The native driver sees the differing value on its next tick.
        self:SetAttribute("state-framesort-run","dirty")
    end
]]
local JournalCommit = [[ self:SetAttribute("JournalPending",false); self:SetAttribute("JournalSide",nil); FSJournal=nil; FSJournalInput=nil ]]

local SortSnapshot = [=[
    local prefix = ...
    local count = self:GetAttribute(prefix .. "Count") or 0
    if count < 2 or count > (prefix=="Enemy" and 3 or 5) then return false end
    local parent = self:GetFrameRef(prefix .. "Parent")
    if not parent then return false end
    local width,height,scale = self:GetAttribute(prefix.."Width"),self:GetAttribute(prefix.."Height"),self:GetAttribute(prefix.."Scale")
    if type(width)~="number" or type(height)~="number" or type(scale)~="number" or width~=width or height~=height or scale~=scale
        or width<=0 or height<=0 or scale<=0 or width==math.huge or height==math.huge or scale==math.huge then return false end

    local frames = newtable()
    local byUnit = newtable()
    local seen = newtable()
    local points = newtable()
    local round = math.floor
    for i = 1, count do
        local f = self:GetFrameRef(prefix .. "Frame" .. i)
        if not f then return false end
        local protected,explicit = f:IsProtected()
        if not protected or not explicit or f:GetParent()~=parent or not f:IsVisible() or f:GetNumPoints() ~= 1 then
            return false
        end
        local token = f:GetAttribute("unit")
        if not token then token = self:GetAttribute(prefix .. "FixedUnit" .. i) end
        if type(token) ~= "string" then return false end
        token = strlower(token)
        if token == "pet" or strfind(token, "pet", 1, true) or UnitHasVehicleUI(token) then return false end
        if byUnit[token] then return false end
        local x, y, w, h = f:GetRect()
        local fs = f:GetEffectiveScale()
        if type(x)~="number" or type(y)~="number" or type(w)~="number" or type(h)~="number" or type(fs)~="number"
            or x~=x or y~=y or w~=w or h~=h or fs~=fs or math.abs(x)==math.huge or math.abs(y)==math.huge
            or w<=0 or h<=0 or fs<=0 or w==math.huge or h==math.huge or fs==math.huge or math.abs(y+h)==math.huge then return false end
        if math.abs(w-width)>0.01 or math.abs(h-height)>0.01 or math.abs(fs-scale)>0.0001 then return false end
        local p = newtable()
        p.X = round(x + 0.5)
        p.Y = round(y + h + 0.5)
        points[f] = p
        byUnit[token] = f
        frames[i] = f
    end

    local order = newtable()
    local plan = newtable()
    for i = 1, count do
        local token = self:GetAttribute(prefix .. "Unit" .. i)
        local frame = token and byUnit[token]
        if not frame or seen[frame] then return false end
        local button = self:GetFrameRef(prefix .. "Target" .. i)
        if not button then return false end
        local protected,explicit = button:IsProtected()
        if not protected or not explicit or button:GetAttribute("unit") ~= token then return false end
        if prefix == "Friendly" and not UnitExists(token) then return false end
        seen[frame] = true
        order[i] = frame
    end

    -- Preserve the exact R6 visual order (top to bottom, then left to right).
    -- If the native layout is already in that order, no write is required.
    local ordered = true
    for i = 2, count do
        local a, b = points[order[i - 1]], points[order[i]]
        if a.Y < b.Y or (a.Y == b.Y and a.X >= b.X) then ordered = false end
    end
    if ordered then return false end

    -- Build every destination before moving a single frame. Slot anchors to
    -- siblings are translated to the corresponding destination frame handle.
    -- External handles are explicitly protected; an implicit parent is used
    -- only if the original anchor was the actual common parent.
    for i = 1, count do
        local p = newtable()
        p.Point = self:GetAttribute(prefix .. "Point" .. i)
        p.RelativePoint = self:GetAttribute(prefix .. "RelativePoint" .. i)
        p.X = self:GetAttribute(prefix .. "X" .. i)
        p.Y = self:GetAttribute(prefix .. "Y" .. i)
        local relative = self:GetAttribute(prefix .. "Relative" .. i)
        if relative == "parent" then
            p.Relative = "$parent"
        elseif relative == "screen" then
            p.Relative = "$screen"
        elseif relative == "external" then
            p.Relative = self:GetFrameRef(prefix .. "Anchor" .. i)
            if not p.Relative then return false end
            local protected,explicit=p.Relative:IsProtected()
            if not protected or not explicit then return false end
            -- External anchors may have changed since staging. Walk their
            -- current dependency graph without closures in restricted Lua.
            local stack,visits=newtable(),newtable()
            local first=newtable(); first.Frame=p.Relative; first.Next=1; stack[1]=first
            local edges=0
            while #stack>0 do
                local node=stack[#stack]; local anchor=node.Frame
                if seen[anchor] then return false end
                visits[anchor]=1
                local n=anchor:GetNumPoints()
                if n<0 or n>64 or #stack>64 then return false end
                if node.Next>n then
                    visits[anchor]=2; stack[#stack]=nil
                else
                    local point,nextAnchor=anchor:GetPoint(node.Next)
                    -- Legion returns no values when the relative frame cannot
                    -- be mapped to a restricted handle. This is not $screen.
                    if not point then return false end
                    node.Next=node.Next+1; edges=edges+1
                    if edges>256 then return false end
                    if nextAnchor then
                        if seen[nextAnchor] or visits[nextAnchor]==1 then return false end
                        if visits[nextAnchor]~=2 then
                            local child=newtable(); child.Frame=nextAnchor; child.Next=1
                            stack[#stack+1]=child
                        end
                    end
                end
            end
        elseif type(relative) == "number" then
            p.Relative = order[relative]
            if not p.Relative or p.Relative == order[i] then return false end
        else
            return false
        end
        if not p.Point or not p.RelativePoint or type(p.X) ~= "number" or type(p.Y) ~= "number" then return false end
        plan[i] = p
    end
    -- Recheck the translated sibling graph before starting the journal.
    for i=1,count do
        local path=newtable(); local j=i
        while type(j)=="number" do
            if path[j] or not plan[j] then return false end
            path[j]=true; j=self:GetAttribute(prefix.."Relative"..j)
        end
    end

    -- Do not change frame.unit, visibility, secure actions or macro text.
    -- Clear first to avoid a transient circular anchor when swapping siblings.
    self:RunAttribute("JournalBegin",prefix)
    for i=1,count do
        local p=plan[i]
        FSJournalInput=newtable()
        FSJournalInput.F=order[i]; FSJournalInput.NP=p.Point; FSJournalInput.NR=p.Relative
        FSJournalInput.NRP=p.RelativePoint; FSJournalInput.NX=p.X; FSJournalInput.NY=p.Y
        if not self:RunAttribute("JournalAdd") then self:RunAttribute("JournalCommit"); return false end
    end
    self:RunAttribute("JournalArm")
    for i = 1, count do order[i]:ClearAllPoints() end
    for i = 1, count do
        local p = plan[i]
        order[i]:SetPoint(p.Point, p.Relative, p.RelativePoint, p.X, p.Y)
    end
    if not self:RunAttribute("JournalVerify") then return false end
    self:RunAttribute("JournalCommit")
    return true
]=]

local OnState = [=[
    if newstate ~= "combat" and newstate ~= "peace" then return end
    if self:GetAttribute("JournalPending") then
        self:SetAttribute("RecoveryBlocked",true)
        if newstate=="combat" then self:RunAttribute("JournalDisableTargets") end
        local attempts=self:GetAttribute("RecoveryAttempts") or 0
        if attempts<2 or newstate=="peace" then
            self:SetAttribute("RecoveryAttempts",attempts+1)
            if newstate=="combat" then self:SetAttribute("state-framesort-run","dirty") end
            if self:RunAttribute("JournalRecover") then self:SetAttribute("Busy",false); self:CallMethod("OnSecureSorted") end
        end
        return
    end
    if newstate == "peace" then self:SetAttribute("Busy", false); return end
    if self:GetAttribute("Busy") or self:GetAttribute("RecoveryBlocked") then return end
    self:SetAttribute("Busy", true)
    local friendly
    if self:GetAttribute("DynamicEnabled") then
        friendly = self:RunAttribute("SortDynamic")
    else
        friendly = self:RunAttribute("SortSnapshot", "Friendly")
    end
    if self:GetAttribute("JournalPending") then return end
    local enemy
    if self:GetAttribute("ArenaDynamicEnabled") then
        enemy = self:RunAttribute("SortArenaDynamic")
    else
        enemy = self:RunAttribute("SortSnapshot", "Enemy")
    end
    self:SetAttribute("Busy", false)
    if self:GetAttribute("JournalPending") then return end
    if friendly or enemy then self:CallMethod("OnSecureSorted") end
]=]

local DirtyUnit = [=[
    if name ~= "unit" or control:GetAttribute("Busy") then return end
    local member=false
    for i=1,(control:GetAttribute("FriendlyCount") or 0) do
        if control:GetFrameRef("FriendlyFrame"..i)==self then member=true end
    end
    for i=1,(control:GetAttribute("EnemyCount") or 0) do
        if control:GetFrameRef("EnemyFrame"..i)==self then member=true end
    end
    if control:GetAttribute("DynamicEnabled") then
        for i=1,(control:GetAttribute("DynamicWatchCount") or 0) do
            if control:GetFrameRef("DynamicWatch"..i)==self then member=true end
        end
    end
    local arenaMember=false
    if control:GetAttribute("ArenaDynamicEnabled") then
        for i=1,3 do
            if control:GetFrameRef("ArenaDynamicFrame"..i)==self then arenaMember=true end
        end
    end
    if not member and not arenaMember then return end
    control:SetAttribute("state-framesort-run", "dirty")
]=]
local DirtyVisibility = [=[
    local member=false
    for i=1,(control:GetAttribute("FriendlyCount") or 0) do
        if control:GetFrameRef("FriendlyFrame"..i)==self then member=true end
    end
    for i=1,(control:GetAttribute("EnemyCount") or 0) do
        if control:GetFrameRef("EnemyFrame"..i)==self then member=true end
    end
    if control:GetAttribute("DynamicEnabled") then
        for i=1,(control:GetAttribute("DynamicWatchCount") or 0) do
            if control:GetFrameRef("DynamicWatch"..i)==self then member=true end
        end
    end
    local arenaMember=false
    if control:GetAttribute("ArenaDynamicEnabled") then
        for i=1,3 do
            if control:GetFrameRef("ArenaDynamicFrame"..i)==self then arenaMember=true end
        end
    end
    if not member and not arenaMember then return end
    -- A visibility change must never start a second journal over a failed move.
    if control:GetAttribute("JournalPending") then
        control:SetAttribute("state-framesort-run", "dirty")
        return
    end
    if not control:GetAttribute("Busy") and not control:GetAttribute("RecoveryBlocked") then
        if arenaMember and SecureCmdOptionParse("[combat] combat; peace")=="combat" then
            -- Native OnShow/OnHide runs after visibility changes. Keep secure
            -- enemy target buttons aligned immediately, not one tick later.
            control:SetAttribute("Busy", true)
            local changed=control:RunAttribute("SortArenaDynamic")
            if control:GetAttribute("JournalPending") then
                control:SetAttribute("state-framesort-run", "dirty")
                return
            end
            control:SetAttribute("Busy", false)
            if changed then control:CallMethod("OnSecureSorted") end
        end
        control:SetAttribute("state-framesort-run", "dirty")
    end
]=]

local function Protected(frame)
    if not frame or frameUtil:IsForbidden(frame) or type(frame.IsProtected) ~= "function" then return false end
    local protected, explicit = frame:IsProtected()
    return protected and explicit
end

local function FixedUnit(frame, expected)
    -- Only use stable names which have a confirmed mapping in R6 Frame.lua
    -- and the supplied Legion FrameXML. sArena exposes the unit attribute.
    local name = frame:GetName() or ""
    local n = name:match("^PartyMemberFrame(%d+)$")
    if n and expected == "party" .. n then return expected end
    n = name:match("^ArenaEnemyFrame(%d+)$")
    if n and expected == "arena" .. n then return expected end
end

local function AllowedFrame(frame, side, providerFrames)
    local name = frame:GetName() or ""
    if providerFrames and providerFrames[frame] and name~="" and type(frame:GetAttribute("unit"))=="string" then return true end
    if side == "Friendly" then
        return name:match("^CompactRaidFrame%d+$") or name:match("^CompactPartyFrameMember%d+$") or name:match("^PartyMemberFrame%d+$")
    end
    return name:match("^sArenaEnemyFrame%d+$") or name:match("^ArenaEnemyFrame%d+$")
end

local function ProviderFrames(frames,side)
    local providers=addon.Providers
    if not providers or not providers.EnabledNotSelfManaged then return nil end
    for _,provider in ipairs(providers:EnabledNotSelfManaged()) do
        if not provider.IsExternal and provider~=providers.Blizzard then
            local list
            if side=="Friendly" then
                list=frameUtil:RaidFrames(provider,true)
                if #list==0 then list=frameUtil:PartyFrames(provider,true) end
            else list=frameUtil:ArenaFrames(provider,true) end
            if #list==#frames then
                local set={}; for _,f in ipairs(list) do set[f]=true end
                local all=true; for _,f in ipairs(frames) do if not set[f] then all=false; break end end
                if all then return set end
            end
        end
    end
end

local function Finite(value)
    return type(value)=="number" and value==value and math.abs(value)<math.huge
end

local function BuildSnapshot(frames, expected, side)
    if #frames < 2 or #frames > (side == "Friendly" and 5 or 3) then return nil end
    local clean = {}
    for _, unit in ipairs(expected) do
        -- ArenaUnits always includes arenapet tokens, even with sArena's
        -- player-only visible frames. Those tokens are filtered by Targeting.
        -- Still reject actual visible pet frames below.
        if unitUtil:IsPet(unit) then
            if side ~= "Enemy" then return nil end
        else
            clean[#clean + 1] = unit
        end
    end
    if #clean ~= #frames then return nil end
    local providerFrames
    for _,f in ipairs(frames) do
        if not AllowedFrame(f,side) then local ok,result=pcall(ProviderFrames,frames,side); if ok then providerFrames=result end; break end
    end
    local byFrame, seen, slots = {}, {}, {}
    local parent, width, height, scale
    for i, f in ipairs(frames) do
        if not Protected(f) or not f:IsVisible() or not AllowedFrame(f, side, providerFrames) then return nil end
        if f:GetNumPoints() ~= 1 or type(f.GetEffectiveScale) ~= "function" then return nil end
        local u = frameUtil:GetFrameUnit(f)
        if not u or u ~= clean[i] or seen[u] or unitUtil:IsPet(u) then return nil end
        if side == "Friendly" and not (u == "player" or u:match("^party%d+$") or u:match("^raid%d+$")) then return nil end
        if side == "Enemy" and not u:match("^arena%d+$") then return nil end
        local raw = f:GetAttribute("unit")
        local fixed
        if raw == nil then fixed = FixedUnit(f, u); if not fixed then return nil end
        elseif type(raw) ~= "string" or raw:lower() ~= u then return nil end
        local fp, w, h, s = f:GetParent(), f:GetWidth(), f:GetHeight(), f:GetEffectiveScale()
        if not fp or not Finite(w) or not Finite(h) or not Finite(s) or w <= 0 or h <= 0 or s <= 0 then return nil end
        if i == 1 then parent, width, height, scale = fp, w, h, s end
        if fp ~= parent or math.abs(w-width) > 0.01 or math.abs(h-height) > 0.01 or math.abs(s-scale) > 0.0001 then return nil end
        local p, r, rp, x, y = f:GetPoint(1)
        if not validPoints[p] or not validPoints[rp] or not Finite(x) or not Finite(y) or math.abs(x)>100000 or math.abs(y)>100000 then return nil end
        slots[i] = { Frame=f, Unit=u, Fixed=fixed, Point=p, RelativeFrame=r, RelativePoint=rp, X=x, Y=y }
        byFrame[f], seen[u] = i, true
    end
    -- External anchors must not depend on any of the moving frames. A
    -- previously valid graph could otherwise become cyclic after a swap.
    local function independent(anchor, visited, depth)
        if not anchor then return true end
        if byFrame[anchor] or depth > 64 or frameUtil:IsForbidden(anchor) then return false end
        if visited[anchor] == 1 then return false end
        if visited[anchor] == 2 then return true end
        visited[anchor] = 1
        if type(anchor.GetNumPoints) ~= "function" or type(anchor.GetPoint) ~= "function" then return false end
        for i = 1, anchor:GetNumPoints() do
            local _, relative = anchor:GetPoint(i)
            if relative and not independent(relative, visited, depth+1) then return false end
        end
        visited[anchor] = 2
        return true
    end
    for _, slot in ipairs(slots) do
        local r = slot.RelativeFrame
        if r == parent then slot.Relative = "parent"
        elseif not r then slot.Relative = "screen"
        elseif byFrame[r] then slot.Relative = byFrame[r]
        elseif Protected(r) and independent(r, {}, 0) then slot.Relative = "external"
        else return nil end
    end
    -- Reject cycles, even if a malformed provider reported them as valid.
    for i = 1, #slots do
        local seenSlots, j = {}, i
        while type(j) == "number" do
            if seenSlots[j] or not slots[j] then return nil end
            seenSlots[j] = true
            j = slots[j].Relative
        end
    end
    local targets = addon.Modules.Targeting:CheckPreparedOrder(side, clean)
    if not targets then return nil end
    for i = 1, #slots do if not Protected(targets[i]) then return nil end end
    return { Slots=slots, Targets=targets, Parent=parent, Width=width, Height=height, Scale=scale }
end

local function Set(name, value)
    manager:SetAttribute(name, value)
end

local function Watch(frame)
    if watched[frame] == true then return true end
    if watched[frame] == false then return false end
    -- Never wrap a new frame in combat. If a wrap fails, do not publish a
    -- snapshot containing that frame or retry partially installed wrappers.
    watched[frame] = false
    wow.SecureHandlerWrapScript(frame, "OnAttributeChanged", manager, DirtyUnit)
    wow.SecureHandlerWrapScript(frame, "OnShow", manager, DirtyVisibility)
    wow.SecureHandlerWrapScript(frame, "OnHide", manager, DirtyVisibility)
    watched[frame] = true
    return true
end

local function Publish(side, snapshot)
    Set(side .. "Count", 0)
    prepared[side] = 0
    if not snapshot then return end
    local slots = snapshot.Slots
    for _, slot in ipairs(slots) do if not Watch(slot.Frame) then return end end
    wow.SecureHandlerSetFrameRef(manager, side .. "Parent", snapshot.Parent)
    Set(side .. "Width", snapshot.Width)
    Set(side .. "Height", snapshot.Height)
    Set(side .. "Scale", snapshot.Scale)
    for i, slot in ipairs(slots) do
        wow.SecureHandlerSetFrameRef(manager, side .. "Frame" .. i, slot.Frame)
        wow.SecureHandlerSetFrameRef(manager, side .. "Target" .. i, snapshot.Targets[i])
        Set(side .. "Unit" .. i, slot.Unit)
        Set(side .. "FixedUnit" .. i, slot.Fixed)
        Set(side .. "Point" .. i, slot.Point)
        Set(side .. "RelativePoint" .. i, slot.RelativePoint)
        Set(side .. "X" .. i, slot.X)
        Set(side .. "Y" .. i, slot.Y)
        Set(side .. "Relative" .. i, slot.Relative)
        if slot.Relative == "external" then
            wow.SecureHandlerSetFrameRef(manager, side .. "Anchor" .. i, slot.RelativeFrame)
        end
    end
    Set(side .. "Count", #slots) -- commit last
    prepared[side] = #slots
end

function M:Disarm()
    if wow.InCombatLockdown() then return false end
    if not manager then return true end
    if manager:GetAttribute("JournalPending") then
        local ok,err=pcall(wow.SecureHandlerExecute,manager,[[self:RunAttribute("JournalRecover")]])
        if not ok or manager:GetAttribute("JournalPending") then
            log:Error("Secure anchor recovery pending: %s",tostring(err or "layout changed"))
            return false
        end
        pendingNotification = true
        units:InvalidateCache()
        frameUtil:InvalidatePass()
        compare:InvalidateUnitMetadata()
    end
    local remaining = {}
    for _,entry in ipairs(recoveryButtons) do
        local b=entry.Button
        if frameUtil:IsForbidden(b) then
            remaining[#remaining+1] = entry
        else
            local ok, err = pcall(function()
                if b:GetAttribute("FSRecoveryDisabled") then
                    if b:GetAttribute("type")==nil then
                        b:SetAttribute("type",entry.Type)
                        if b:GetAttribute("type")~=entry.Type then error("recovery action type was not restored") end
                    end
                    b:SetAttribute("FSRecoveryDisabled",nil)
                    if b:GetAttribute("FSRecoveryDisabled") then error("recovery marker remains") end
                end
            end)
            if not ok then
                remaining[#remaining+1] = entry
                log:Error("Secure target recovery failed: %s", tostring(err))
            end
        end
    end
    recoveryButtons=remaining
    if #remaining > 0 then
        -- Do not arm a new snapshot while a recovery action may still be disabled.
        Set("RecoveryBlocked",true)
        log:Error("Secure target recovery pending: %d inaccessible buttons", #remaining)
        return false
    end
    if sorting.Secure.Dynamic then
        local ok,result=pcall(sorting.Secure.Dynamic.Disarm,sorting.Secure.Dynamic)
        if not ok or result==false then
            Set("RecoveryBlocked",true)
            log:Error("Secure dynamic layout recovery pending: %s",tostring(result))
            return false
        end
    end
    Set("RecoveryBlocked",false); Set("RecoveryAttempts",0)
    Set("FriendlyCount", 0)
    Set("EnemyCount", 0)
    Set("ArenaDynamicEnabled", false)
    Set("DynamicWatchCount", 0)
    Set("FriendlyRecoveryButtonCount", 0)
    Set("EnemyRecoveryButtonCount", 0)
    Set("Busy", false)
    prepared.Friendly, prepared.Enemy = 0, 0
    return true
end

function M:Prepare()
    if not manager or wow.InCombatLockdown() then return false end
    if not M:Disarm() then return false end
    if (addon.ActiveSortingMethod or addon.DB.Options.Sorting.Method) ~= addon.Configuration.SortingMethod.Secure or addon.WoW.SortGroupActive() then return false end
    if not addon.Modules.Macro:IsReadyForCombat() then return false end
    local targeting=addon.Modules.Targeting
    for _,side in ipairs({"Friendly","Enemy"}) do
        local getter
        if side=="Friendly" then getter=targeting.CombatButtons else getter=targeting.CombatEnemyButtons end
        local count=0
        if type(getter)=="function" then
            for _,b in ipairs(getter(targeting)) do
                if Protected(b) then
                    count=count+1; wow.SecureHandlerSetFrameRef(manager,side.."RecoveryButton"..count,b)
                    recoveryButtons[#recoveryButtons+1]={Button=b,Type=b:GetAttribute("type")}
                end
            end
        end
        Set(side.."RecoveryButtonCount",count)
    end
    local function PrepareSide(side, enabled, getFrames, getUnits)
        if not enabled then return end
        local ok, err = pcall(function() Publish(side, BuildSnapshot(getFrames(), getUnits(), side)) end)
        if not ok then
            Set(side .. "Count", 0)
            prepared[side] = 0
            log:Error("SecureInCombat %s staging failed: %s", side, tostring(err))
        end
    end
    local dynamic = sorting.Secure.Dynamic
    local dynamicReady = false
    if dynamic then
        local frames
        local function AbortDynamic()
            Set("DynamicWatchCount",0)
            local ok,result=pcall(dynamic.Disarm,dynamic)
            if not ok or result==false then
                Set("RecoveryBlocked",true)
                log:Error("Secure dynamic staging recovery pending: %s",tostring(result))
                return false
            end
            return true
        end
        local ok, result = pcall(function()
            frames=sortedFrames:FriendlyFrames(true)
            return dynamic:Prepare(manager,frames,units:FriendlyUnits())
        end)
        dynamicReady = ok and result
        if dynamicReady then
            local watchOK, watchError = pcall(function()
                if #frames > 40 then error("too many watched frames") end
                for i,f in ipairs(frames) do
                    if not Watch(f) then error("frame wrapper unavailable") end
                    wow.SecureHandlerSetFrameRef(manager,"DynamicWatch"..i,f)
                end
                Set("DynamicWatchCount", #frames)
            end)
            if not watchOK then
                dynamicReady = false
                log:Error("SecureDynamic frame watch failed: %s", tostring(watchError))
            end
        end
        if not ok then
            log:Error("SecureDynamic staging failed: %s", tostring(result))
        end
        if not dynamicReady then
            if not AbortDynamic() then return false end
        end
    end
    if not dynamicReady then
        PrepareSide("Friendly", compare:FriendlySortMode(), function() return sortedFrames:FriendlyFrames(true) end, function() return units:FriendlyUnits() end)
    end
    local arenaReady=false
    if sorting.Secure.Arena then
        local ok,result=pcall(sorting.Secure.Arena.Prepare,sorting.Secure.Arena,manager,Watch)
        arenaReady=ok and result
        if not ok then Set("ArenaDynamicEnabled",false); log:Error("SecureArena staging failed: %s",tostring(result)) end
    end
    if not arenaReady then
        PrepareSide("Enemy", compare:EnemySortMode(), function() return sortedFrames:ArenaFrames() end, function() return units:ArenaUnits() end)
    end
    return dynamicReady or arenaReady or prepared.Friendly > 0 or prepared.Enemy > 0
end

function M:TakePendingNotification()
    if wow.InCombatLockdown() then return false end
    local pending = pendingNotification
    pendingNotification = false
    return pending
end

function M:Status()
    return prepared.Friendly + (sorting.Secure.Dynamic and sorting.Secure.Dynamic:Status() or 0), prepared.Enemy + (manager and manager:GetAttribute("ArenaDynamicEnabled") and 3 or 0)
end

function M:Init()
    if manager or wow.InCombatLockdown() then return end
    if type(wow.RegisterAttributeDriver) ~= "function" or type(wow.SecureHandlerSetFrameRef) ~= "function" or type(wow.SecureHandlerWrapScript) ~= "function" then return end
    local candidate = wow.CreateFrame("Frame", nil, wow.UIParent, "SecureHandlerStateTemplate")
    candidate:SetAttribute("FriendlyCount", 0)
    candidate:SetAttribute("EnemyCount", 0)
    candidate:SetAttribute("JournalAdd",JournalAdd)
    candidate:SetAttribute("JournalBegin",JournalBegin)
    candidate:SetAttribute("JournalArm",JournalArm)
    candidate:SetAttribute("JournalCommit",JournalCommit)
    candidate:SetAttribute("JournalVerify",JournalVerify)
    candidate:SetAttribute("JournalDisableTargets",JournalDisableTargets)
    candidate:SetAttribute("JournalRecover",JournalRecover)
    candidate:SetAttribute("SortSnapshot", SortSnapshot)
    candidate:SetAttribute("_onstate-framesort-run", OnState)
    candidate.OnSecureSorted = function()
        -- Do not invoke external callbacks that could perform forbidden writes.
        -- R6's runner will publish its normal callbacks after combat.
        pendingNotification = true
        units:InvalidateCache()
        frameUtil:InvalidatePass()
        compare:InvalidateUnitMetadata()
    end
    wow.RegisterAttributeDriver(candidate, "state-framesort-run", "[combat] combat; peace")
    manager = candidate
    addon.Configuration:RegisterConfigurationChangedCallback(function() M:Disarm() end)
end
