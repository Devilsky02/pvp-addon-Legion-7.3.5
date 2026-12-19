---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local sorting = addon.Modules.Sorting
local M = {}
sorting.Secure.Dynamic = M

-- Secure native headers are the only roster/role/name source here. The
-- Legion restricted environment has no UnitName/UnitClass/UnitGUID/Inspect.
-- Native headers publish handles, not insecure data injected during combat.
local headers = {}
local active = 0
local manager, activeRoot, activeProvider, activeContainer, activeNativeHeader

local Initial = [=[
    self:SetWidth(1)
    self:SetHeight(1)
    self:EnableMouse(false)
    self:SetAttribute("FSManager", Manager)
    self:SetAttribute("refreshUnitChange", [[
        local m = self:GetAttribute("FSManager")
        if m and m:GetAttribute("DynamicEnabled") and not m:GetAttribute("Busy") then
            m:SetAttribute("state-framesort-run", "dirty")
        end
    ]])
]=]

-- Plan the entire layout and target list before writing anything. A native
-- header may be mid-update: reject incomplete or ambiguous roster snapshots.
local Run = [=[
    local validate = ...
    self:SetAttribute("DynamicReject", nil)
    if not self:GetAttribute("DynamicEnabled") then self:SetAttribute("DynamicReject", "disabled"); return false end
    local roster, roles, classes, specs, names, player = newtable(), newtable(), newtable(), newtable(), newtable(), nil
    local nRoster = 0
    for i=1,self:GetAttribute("DynamicHeaders") or 0 do
        local h = self:GetFrameRef("DynamicHeader"..i)
        if not h or not h:IsProtected() or not h:IsVisible() then self:SetAttribute("DynamicReject", "header"); return false end
        local kind = self:GetAttribute("DynamicKind"..i)
        local value = self:GetAttribute("DynamicValue"..i)
        for j=1,40 do
            local b = h:GetFrameRef("child"..j)
            if not b then break end
            local u = b:GetAttribute("unit")
            if b:IsVisible() and type(u)=="string" then
                if kind=="all" then
                    if roster[u] then self:SetAttribute("DynamicReject", "duplicate-roster"); return false end
                    roster[u]=true; names[u]=j; nRoster=nRoster+1
                elseif kind=="role" then
                    if roles[u] then self:SetAttribute("DynamicReject", "duplicate-role"); return false end
                    roles[u]=value
                elseif kind=="class" then
                    if classes[u] then self:SetAttribute("DynamicReject", "duplicate-class"); return false end
                    classes[u]=value
                elseif kind=="spec" then
                    if specs[u] then self:SetAttribute("DynamicReject", "duplicate-spec"); return false end
                    specs[u]=value
                elseif kind=="player" then
                    if player then self:SetAttribute("DynamicReject", "duplicate-player"); return false end
                    player=u
                end
            end
        end
    end
    if nRoster<1 or nRoster>40 or not player or not roster[player] then self:SetAttribute("DynamicReject", "incomplete-roster"); return false end
    local playerMode=self:GetAttribute("DynamicPlayer")
    local mode=self:GetAttribute("DynamicMode")
    local reverse=self:GetAttribute("DynamicReverse")
    local root=self:GetFrameRef("DynamicRoot")
    if not root or not root:IsProtected() or not root:IsVisible() then self:SetAttribute("DynamicReject", "root"); return false end
    local generic=self:GetAttribute("DynamicGeneric")
    local nativeHeader=self:GetAttribute("DynamicNativeHeader")
    local nativePoint=nativeHeader and (root:GetAttribute("point") or "TOP")
    local children=newtable(); root:GetChildList(children)
    local blocks=newtable(); blocks[1]=root
    local grouped=self:GetAttribute("DynamicGrouped")
    for _,f in ipairs(children) do
        local name=f:GetName() or ""
        if not generic and f:IsVisible() and (strmatch(name,"^CompactRaidGroup%d+$") or name=="CompactPartyFrame") then
            if not grouped or not f:IsProtected() then self:SetAttribute("DynamicReject", "layout-mode"); return false end
            blocks[#blocks+1]=f
        end
    end
    local entries, seen, plans=newtable(),newtable(),newtable()
    for _,parent in ipairs(blocks) do
        local members=newtable(); parent:GetChildList(members)
        local slots, order = newtable(),newtable()
        local px,py,pw,ph=parent:GetRect()
        local scale=parent:GetEffectiveScale()
        local width,height
        for _,f in ipairs(members) do
            local name=f:GetName() or ""
            local valid
            if generic then
                -- Only direct, named, explicitly protected unit children of
                -- the exact provider container validated outside combat.
                local _,explicit=f:IsProtected()
                valid=explicit and name~="" and type(f:GetAttribute("unit"))=="string"
            else
                valid=strmatch(name,"^CompactRaidFrame%d+$") or strmatch(name,"^CompactRaidGroup%d+Member%d+$") or strmatch(name,"^CompactPartyFrameMember%d+$")
            end
            if f:IsVisible() and valid then
                if grouped and parent==root and root:GetName()~="CompactPartyFrame" then self:SetAttribute("DynamicReject", "mixed-layout"); return false end
                local protected, explicit=f:IsProtected()
                if not protected or not explicit or f:GetNumPoints()~=1 then self:SetAttribute("DynamicReject", "frame-protection"); return false end
                local u=f:GetAttribute("unit")
                if type(u)~="string" or not roster[u] or seen[u] or not UnitExists(u) or UnitHasVehicleUI(u) then self:SetAttribute("DynamicReject", "invalid-unit"); return false end
                if not (u=="player" or strmatch(u,"^party%d+$") or strmatch(u,"^raid%d+$")) then self:SetAttribute("DynamicReject", "unit-token"); return false end
                if playerMode=="Hidden" and u==player then self:SetAttribute("DynamicReject", "hidden-player"); return false end
                local x,y,w,h=f:GetRect()
                local fs=f:GetEffectiveScale()
                if type(x)~="number" or type(y)~="number" or type(w)~="number" or type(h)~="number" or type(px)~="number" or type(py)~="number" or type(scale)~="number" or type(fs)~="number"
                    or x~=x or y~=y or w~=w or h~=h or px~=px or py~=py or scale~=scale or fs~=fs
                    or math.abs(x)==math.huge or math.abs(y)==math.huge or math.abs(px)==math.huge or math.abs(py)==math.huge
                    or w<=0 or h<=0 or scale<=0 or fs<=0 or w==math.huge or h==math.huge or scale==math.huge or fs==math.huge
                    or math.abs(y+h)==math.huge or math.abs(fs-scale)>0.0001 then self:SetAttribute("DynamicReject", "geometry"); return false end
                if width and (math.abs(width-w)>0.01 or math.abs(height-h)>0.01) then self:SetAttribute("DynamicReject", "dimensions"); return false end
                width,height=w,h
                local point,relative,relativePoint,dx,dy=f:GetPoint(1)
                if (nativePoint and point~=nativePoint) or not point or not relativePoint or type(dx)~="number" or type(dy)~="number" or dx~=dx or dy~=dy or math.abs(dx)>100000 or math.abs(dy)>100000 then self:SetAttribute("DynamicReject", "anchor"); return false end
                local relativeName="$screen"
                if relative==parent then relativeName="$parent"
                elseif relative then
                    relativeName=relative:GetName()
                    if not relativeName or relative:GetParent()~=parent or (not generic and not (strmatch(relativeName,"^CompactRaidFrame%d+$") or strmatch(relativeName,"^CompactRaidGroup%d+Member%d+$") or strmatch(relativeName,"^CompactPartyFrameMember%d+$"))) then self:SetAttribute("DynamicReject", "external-anchor"); return false end
                end
                local e=newtable(); e.Point=point; e.Rel=relativeName; e.RelPoint=relativePoint; e.DX=dx; e.DY=dy; e.Frame=f; e.Unit=u; e.X=x; e.Y=y+h; e.Bottom=y; e.Width=w; e.Height=h; e.Parent=parent; e.PX=px; e.PY=py; e.SortX=math.floor(x+0.5); e.SortY=math.floor(y+h+0.5)
                local r=roles[u]; local c=classes[u]; local s=specs[u]
                if s then
                    local cachedClass=self:GetAttribute("DynamicSpecClass"..s)
                    local cachedRole=self:GetAttribute("DynamicSpecRole"..s)
                    if (cachedClass and c and cachedClass~=c) or (cachedRole and r and cachedRole~=r) then s=nil end
                end
                if not r and s then r=self:GetAttribute("DynamicSpecRole"..s) end
                e.HasRole=r and 0 or 1
                e.Class=c or 99
                local classOrder=99
                if c then
                    if r=="DAMAGER" then classOrder=self:GetAttribute("DynamicDpsClassOrder"..c) or 99
                    else classOrder=self:GetAttribute("DynamicClassOrder"..c) or 99 end
                end
                local specOrder=s and self:GetAttribute("DynamicSpecOrder"..s)
                e.Category=(r=="TANK" and self:GetAttribute("DynamicTank")) or (r=="HEALER" and self:GetAttribute("DynamicHealer")) or specOrder or classOrder or 99
                e.Priority=s and self:GetAttribute("DynamicSpecPriority"..s) or 999
                e.PlayerRole=(u==player and r and self:GetAttribute("DynamicPlayerRoleTop")) and 0 or 1
                if e.PlayerRole==0 and r=="DAMAGER" then e.Category=self:GetAttribute("DynamicFirstDps") end
                if mode=="Role" and not c then self:SetAttribute("DynamicReject", "unknown-class"); return false end
                seen[u]=true; slots[#slots+1]=e; entries[#entries+1]=e
            end
        end
        if #slots>0 then
            -- Legion RestrictedExecution forbids closures, so
            -- use bounded insertion sorts instead of comparator closures.
            for i=2,#slots do
                local a=slots[i]; local j=i-1
                while j>=1 do
                    local b=slots[j]
                    if not (a.SortY>b.SortY or (a.SortY==b.SortY and a.SortX<b.SortX)) then break end
                    slots[j+1]=b; j=j-1
                end
                slots[j+1]=a
            end
            for i=1,#slots do
                local a=slots[i]
                for j=i+1,#slots do
                    local b=slots[j]
                    if math.abs(a.X-b.X)<a.Width-0.01 and math.abs(a.Bottom-b.Bottom)<a.Height-0.01 then self:SetAttribute("DynamicReject", "overlapping-frames"); return false end
                end
                order[i]=a
            end
            for i=2,#order do
                local a=order[i]; local j=i-1
                while j>=1 do
                    local b=order[j]; local x,y=a,b
                    if reverse then x,y=b,a end
                    local u,v=x.Unit,y.Unit
                    local less
                    if mode=="Alphabetical" and names[u]~=names[v] then less=names[u]<names[v]
                    elseif mode=="Role" and x.HasRole~=y.HasRole then less=x.HasRole<y.HasRole
                    elseif mode=="Role" and x.Category~=y.Category then less=x.Category<y.Category
                    elseif mode=="Role" and x.PlayerRole~=y.PlayerRole then less=x.PlayerRole<y.PlayerRole
                    elseif mode=="Role" and x.Priority~=y.Priority then less=x.Priority<y.Priority
                    elseif mode=="Role" and x.Class~=y.Class then less=x.Class<y.Class
                    elseif mode=="" then less=u<v
                    else
                        local un=tonumber(strmatch(u,"%d+")) or 0
                        local vn=tonumber(strmatch(v,"%d+")) or 0
                        less=un<vn or (un==vn and u<v)
                    end
                    if not less then break end
                    order[j+1]=b; j=j-1
                end
                order[j+1]=a
            end
            if playerMode=="Top" or playerMode=="Middle" or playerMode=="Bottom" or playerMode=="Hidden" then
                local p
                for i,e in ipairs(order) do if e.Unit==player then p=i; break end end
                if p then
                    local e=table.remove(order,p)
                    local dest=playerMode=="Top" and 1 or playerMode=="Middle" and (math.floor(#order/2)+1) or #order+1
                    table.insert(order,dest,e)
                end
            end
            for k=1,self:GetAttribute("DynamicCycleCount") or 0 do
                local indices,selected=newtable(),newtable()
                for i,e in ipairs(order) do
                    local role=roles[e.Unit] or "NONE"
                    if self:GetAttribute("DynamicCycle"..k..role) then
                        indices[#indices+1]=i; selected[#selected+1]=e
                    end
                end
                local n=#selected
                if n>1 then
                    local offset=(self:GetAttribute("DynamicCycle"..k) or 0)%n
                    for i,pos in ipairs(indices) do order[pos]=selected[((i-offset-1)%n)+1] end
                end
            end
            local moved=false
            for i,e in ipairs(order) do if e.Frame~=slots[i].Frame then moved=true; break end end
            for i,e in ipairs(order) do
                local slot=slots[i]
                local plan=newtable(); plan.Entry=e; plan.Slot=slot; plan.Move=moved; plans[#plans+1]=plan
            end
        end
    end
    if #entries~=nRoster-(playerMode=="Hidden" and 1 or 0) then
        if not validate and self:GetAttribute("DynamicNativeHeader") and not self:GetAttribute("DynamicHeaderExpanded")
           and #entries<nRoster and root:GetAttribute("groupFilter")==nil and root:GetAttribute("sortMethod")=="NAMELIST"
           and root:GetAttribute("FrameSortHasSorted") and not root:GetAttribute("roleFilter") and not root:GetAttribute("groupBy")
           and root:GetAttribute("nameList")==self:GetAttribute("DynamicNativeNames") then
            self:SetAttribute("DynamicHeaderExpanded",true)
            -- Native SecureGroupHeader_Update uses groupFilter in preference
            -- to nameList, and can create the new protected unit child itself.
            root:SetAttribute("groupFilter","1,2,3,4,5,6,7,8")
            return self:RunAttribute("SortDynamic",false)
        end
        self:SetAttribute("DynamicReject", "frame-count"); return false
    end
    for u in pairs(roster) do if not seen[u] and not (u==player and playerMode=="Hidden") then self:SetAttribute("DynamicReject", "missing-unit"); return false end end
    if #entries==0 then self:SetAttribute("DynamicReject", "empty-layout"); return false end
    -- Global visual order for all target bindings, including grouped raid.
    for i=2,#plans do
        local a=plans[i]; local j=i-1
        while j>=1 do
            local b=plans[j]
            local x,y=a.Slot,b.Slot
            if not (x.SortY>y.SortY or (x.SortY==y.SortY and x.SortX<y.SortX)) then break end
            plans[j+1]=b; j=j-1
        end
        plans[j+1]=a
    end
    for i=2,#plans do
        local a,b=plans[i-1].Slot,plans[i].Slot
        if a.SortX==b.SortX and a.SortY==b.SortY then self:SetAttribute("DynamicReject", "duplicate-slot"); return false end
    end
    local targetOrder,dps=newtable(),newtable()
    for i,p in ipairs(plans) do
        local u=p.Entry.Unit
        targetOrder[i]=u
        if roles[u]=="DAMAGER" then dps[#dps+1]=u end
    end
    if validate then
        if #targetOrder~=self:GetAttribute("DynamicExpectedCount") then self:SetAttribute("DynamicReject", "preflight-count"); return false end
        for i,u in ipairs(targetOrder) do if u~=self:GetAttribute("DynamicExpected"..i) then self:SetAttribute("DynamicReject", "preflight-order"); return false end end
        return true
    end
    local buttons=newtable()
    for i=1,21 do
        local b=self:GetFrameRef("DynamicButton"..i)
        if not b then self:SetAttribute("DynamicReject", "target-button"); return false end
        local protected, explicit=b:IsProtected()
        if not protected or not explicit then self:SetAttribute("DynamicReject", "target-button"); return false end
        buttons[i]=b
    end
    local changed=false
    self:RunAttribute("JournalBegin","Friendly")
    for _,p in ipairs(plans) do
        if p.Move then
            local s=p.Slot
            p.NewPoint=nativePoint or "TOPLEFT"
            p.NewX=s.X-s.PX; p.NewY=s.Y-s.PY
            if nativePoint then
                if strfind(nativePoint,"RIGHT",1,true) then p.NewX=p.NewX+s.Width
                elseif not strfind(nativePoint,"LEFT",1,true) then p.NewX=p.NewX+s.Width/2 end
                if strfind(nativePoint,"BOTTOM",1,true) then p.NewY=p.NewY-s.Height
                elseif not strfind(nativePoint,"TOP",1,true) then p.NewY=p.NewY-s.Height/2 end
            end
            FSJournalInput=newtable()
            FSJournalInput.F=p.Entry.Frame; FSJournalInput.NP=p.NewPoint; FSJournalInput.NR="$parent"
            FSJournalInput.NRP="BOTTOMLEFT"; FSJournalInput.NX=p.NewX; FSJournalInput.NY=p.NewY
            if not self:RunAttribute("JournalAdd") then
                self:RunAttribute("JournalCommit"); self:SetAttribute("DynamicReject","journal"); return false
            end
        end
    end
    self:RunAttribute("JournalArm")
    -- Every moved frame uses a parent-relative slot; the original parent,
    -- frame unit, size and visibility remain intact. No sibling cycles.
    -- Keep the first pre-move anchor, unless Blizzard has independently
    -- replaced it since our previous pass. The non-combat owner adopts these
    -- records after lockdown, instead of mistaking our writes for external UI.
    for _,p in ipairs(plans) do
        if p.Move then
            local e=p.Entry; local f=e.Frame
            local ax,ay=f:GetAttribute("FSCombatAppliedX"),f:GetAttribute("FSCombatAppliedY")
            local ap=f:GetAttribute("FSCombatAppliedPoint") or "TOPLEFT"
            local owned=f:GetAttribute("FSCombatMoved") and e.Point==ap and e.Rel=="$parent" and e.RelPoint=="BOTTOMLEFT"
                and type(ax)=="number" and type(ay)=="number" and math.abs(e.DX-ax)<=0.01 and math.abs(e.DY-ay)<=0.01
                and f:GetAttribute("FSCombatParent")==e.Parent:GetName()
            if not owned then
                f:SetAttribute("FSCombatOldPoint",e.Point)
                f:SetAttribute("FSCombatOldRel",e.Rel)
                f:SetAttribute("FSCombatOldRelPoint",e.RelPoint)
                f:SetAttribute("FSCombatOldX",e.DX); f:SetAttribute("FSCombatOldY",e.DY)
            end
            f:SetAttribute("FSCombatParent",e.Parent:GetName())
            f:SetAttribute("FSCombatMoved",true)
            f:SetAttribute("FSCombatAppliedPoint",p.NewPoint)
            f:SetAttribute("FSCombatAppliedX",p.NewX)
            f:SetAttribute("FSCombatAppliedY",p.NewY)
            self:SetAttribute("DynamicMoved",true)
        end
    end
    for _,p in ipairs(plans) do
        if p.Move then p.Entry.Frame:ClearAllPoints(); changed=true end
    end
    for _,p in ipairs(plans) do
        if p.Move then
            local s=p.Slot
            p.Entry.Frame:SetPoint(p.NewPoint,"$parent","BOTTOMLEFT",p.NewX,p.NewY)
        end
    end
    if not self:RunAttribute("JournalVerify") then return false end
    self:RunAttribute("JournalCommit")
    for i=1,15 do
        local u
        if i<=5 then u=targetOrder[i] or "none"
        elseif i<=10 then
            local owner=targetOrder[i-5] or "none"
            if owner==player then u="pet"
            else
                local n=strmatch(owner,"^party(%d+)$")
                if n then u="partypet"..n
                else n=strmatch(owner,"^raid(%d+)$"); u=n and "raidpet"..n or "none" end
            end
        elseif i<=14 then u=targetOrder[#targetOrder-(i-10)] or "none"
        else u=targetOrder[#targetOrder] or "none" end
        local b=buttons[i]
        if b:GetAttribute("unit")~=u then b:SetAttribute("unit",u); changed=true end
    end
    local cycleChanged=false
    for i=16,21 do
        local b=buttons[i]; local list=i>=20 and dps or targetOrder
        local old=b:GetAttribute("FSUnitsCount") or 0
        local differs=old~=#list
        for j,u in ipairs(list) do
            local key="FSUnit"..j
            if b:GetAttribute(key)~=u then b:SetAttribute(key,u); differs=true end
        end
        for j=#list+1,math.min(old,40) do b:SetAttribute("FSUnit"..j,nil) end
        if differs then b:SetAttribute("FSUnitsCount",#list); cycleChanged=true end
    end
    if cycleChanged then
        for i=16,21 do buttons[i]:SetAttribute("FSIndex",0); buttons[i]:SetAttribute("unit","none") end
        changed=true
    end
    return changed
]=]

local function NameFor(unit)
    local n = unit:match("^raid(%d+)$")
    if n then return wow.GetRaidRosterInfo(tonumber(n)) end
    local name, realm = wow.UnitName(unit)
    if name and realm and realm ~= "" then return name.."-"..realm end
    return name
end

local function Header(index, kind, value, filter, nameList, alphabetical)
    local h=headers[index]
    if not h then
        h=wow.CreateFrame("Frame",nil,wow.UIParent,"SecureGroupHeaderTemplate")
        h:Hide(); h:SetAlpha(0); h:EnableMouse(false)
        h:SetPoint("TOPLEFT",wow.UIParent,"BOTTOMLEFT",-100,-100)
        h:SetAttribute("showRaid",true); h:SetAttribute("showParty",true)
        h:SetAttribute("showPlayer",true); h:SetAttribute("showSolo",true)
        h:SetAttribute("template","SecureHandlerAttributeTemplate")
        h:SetAttribute("initialConfigFunction",Initial)
        wow.SecureHandlerSetFrameRef(h,"FSManager",manager)
        wow.SecureHandlerExecute(h,[[Manager=self:GetFrameRef("FSManager")]])
        headers[index]=h
    end
    h:Hide()
    h:SetAttribute("groupFilter",kind=="all" and "1,2,3,4,5,6,7,8" or kind=="class" and filter or nil)
    h:SetAttribute("roleFilter",kind=="role" and filter or nil)
    h:SetAttribute("nameList",nameList)
    h:SetAttribute("sortMethod",alphabetical and "NAME" or "INDEX")
    h:Show()
    wow.SecureHandlerSetFrameRef(manager,"DynamicHeader"..index,h)
    manager:SetAttribute("DynamicKind"..index,kind)
    manager:SetAttribute("DynamicValue"..index,value)
end

function M:Disarm()
    if wow.InCombatLockdown() then return false end
    if not manager then return true end
    manager:SetAttribute("DynamicEnabled",false)
    if activeRoot then
        local moved=manager:GetAttribute("DynamicMoved")
        local expanded=manager:GetAttribute("DynamicHeaderExpanded")
        if (moved or expanded) and addon.WoW.Frame:IsForbidden(activeRoot) then return false end
        if activeNativeHeader and (moved or expanded) then
            for _,f in ipairs({activeRoot:GetChildren()}) do
                if addon.WoW.Frame:IsForbidden(f) then return false end
            end
            -- Return layout ownership to the original header. Its own native
            -- script recomputes child anchors; do not overwrite foreign settings.
            if activeRoot:GetAttribute("FrameSortHasSorted") and activeRoot:GetAttribute("sortMethod")=="NAMELIST"
                and activeRoot:GetAttribute("nameList")==manager:GetAttribute("DynamicNativeNames") then
                if manager:GetAttribute("DynamicHeaderExpanded") and activeRoot:GetAttribute("groupFilter")=="1,2,3,4,5,6,7,8" then
                    activeRoot:SetAttribute("groupFilter",nil)
                    if activeRoot:GetAttribute("groupFilter")~=nil then return false end
                elseif activeRoot:GetAttribute("groupFilter")==nil then
                    local refresh=(activeRoot:GetAttribute("FSCombatRefresh") or 0)+1
                    activeRoot:SetAttribute("FSCombatRefresh",refresh)
                    if activeRoot:GetAttribute("FSCombatRefresh")~=refresh then return false end
                end
            end
            -- These belong to our anchor journal, not the provider's native layout.
            for _,f in ipairs({activeRoot:GetChildren()}) do
                if addon.WoW.Frame:IsForbidden(f) then return false end
                if f.GetAttribute and f:GetAttribute("FSCombatMoved") then
                    for _,k in ipairs({"FSCombatMoved","FSCombatParent","FSCombatOldPoint","FSCombatOldRel","FSCombatOldRelPoint","FSCombatOldX","FSCombatOldY","FSCombatAppliedPoint","FSCombatAppliedX","FSCombatAppliedY"}) do f:SetAttribute(k,nil) end
                end
            end
        elseif moved then
            local owner=sorting.Secure.NoCombat
            if not owner or type(owner.AdoptDynamicAnchors)~="function" then return false end
            local ok,result=pcall(owner.AdoptDynamicAnchors,owner,activeRoot,activeProvider,activeContainer)
            if not ok then addon.Logging.Log:Error("SecureDynamic ownership: %s",tostring(result)) end
            if not ok or result~=true then return false end
        end
    end
    manager:SetAttribute("DynamicMoved",false)
    manager:SetAttribute("DynamicHeaderExpanded",false)
    activeRoot,activeProvider,activeContainer,activeNativeHeader=nil,nil,nil,nil
    active=0
    for _,h in ipairs(headers) do h:Hide() end
    return true
end

-- Choose only a built-in provider's own single flat friendly container.
-- Custom callbacks, filtered layouts and external providers are intentionally
-- excluded: they may report a subset, foreign anchors, or custom ownership.
local function GenericContainer(frames,playerMode)
    local providers=addon.Providers
    local ft=addon.WoW.Frame
    if not providers or not providers.EnabledNotSelfManaged or not ft.ContainerType or not ft.LayoutType then return nil end
    local parent=frames[1] and frames[1]:GetParent()
    if not parent or not parent:GetName() then return nil end
    local protected,explicit=parent:IsProtected(); if not protected then return nil end
    for _,f in ipairs(frames) do if f:GetParent()~=parent then return nil end end
    for _,provider in ipairs(providers:EnabledNotSelfManaged()) do
        if provider~=providers.Blizzard and not provider.IsExternal and not provider.IsSelfManaged and type(provider.Containers)=="function" then
            for _,c in ipairs(provider:Containers() or {}) do
                if c.Frame==parent and (c.Type==ft.ContainerType.Party or c.Type==ft.ContainerType.Raid)
                   and not c.Frames and not c.ShowUnit and not c.RestoreSort and not c.PostSort and (not c.IsGrouped or not c:IsGrouped()) then
                    if c.LayoutType==ft.LayoutType.Hard or c.LayoutType==ft.LayoutType.Soft then return provider,c,false end
                    if c.LayoutType==ft.LayoutType.NameList and explicit and playerMode~="Hidden" and parent:GetAttribute("FrameSortHasSorted")
                        and parent:GetAttribute("sortMethod")=="NAMELIST" and type(parent:GetAttribute("nameList"))=="string"
                        and not parent:GetAttribute("groupFilter") and not parent:GetAttribute("roleFilter") and not parent:GetAttribute("groupBy")
                        and (parent:GetAttribute("startingIndex") or 1)==1 and not parent:GetAttribute("strictFiltering")
                        and type(SecureGroupHeader_OnAttributeChanged)=="function" and parent:GetScript("OnAttributeChanged")==SecureGroupHeader_OnAttributeChanged then
                        return provider,c,true
                    end
                end
            end
        end
    end
end

function M:Prepare(m,frames,expected)
    if wow.InCombatLockdown() then return false end
    manager=m
    if M:Disarm()==false then return false end
    local enabled,playerMode,mode,reverse=sorting.Comparer:FriendlySortMode()
    -- The UI intentionally permits all group-mode boxes to be unchecked.
    -- Match Comparer: its empty mode is a lexical token order, not disabled sorting.
    if not enabled or not (mode=="" or mode=="Group" or mode=="Alphabetical" or mode=="Role") then return false end
    if not addon.Modules.Macro:AllowsDynamicCombat("Friendly") then return false end
    local units=sorting.SortedUnits
    if units.PublishCombatCycles then
        if not units:PublishCombatCycles(m,"Dynamic",true) then return false end
    elseif units:HasCombatCycles() then return false
    else m:SetAttribute("DynamicCycleCount",0) end
    if #frames<1 or #frames>40 or #frames~=#expected then return false end
    local root,grouped,playerName
    local genericProvider,genericContainer,nativeHeader=GenericContainer(frames,playerMode)
    local names,bySpec={}, {}
    local config=addon.DB.Options.Sorting
    local all=addon.WoW.Unit:FriendlyUnits()
    local actual={}
    for _,u in ipairs(all) do
        if not addon.WoW.Unit:IsPet(u) then
            if not (u=="player" or u:match("^party%d+$") or u:match("^raid%d+$")) then return false end
            local name=NameFor(u)
            if not name or name:find(",",1,true) or names[name] then return false end
            names[name]=true; actual[u]=true
            if wow.UnitIsUnit(u,"player") then playerName=name end
            if mode=="Role" then
                local spec=addon.Modules.Inspector:FriendlyUnitSpec(u)
                if spec and addon.Configuration.Specs:GetSpecInfo(spec) then
                    bySpec[spec]=bySpec[spec] or {}; table.insert(bySpec[spec],name)
                end
            end
        end
    end
    if not playerName then return false end
    local seen={}
    for i,f in ipairs(frames) do
        local name=f:GetName() or ""; local p=f:GetParent()
        local protected,explicit=f:IsProtected()
        if not protected or not explicit or addon.WoW.Frame:IsForbidden(f) or not p or not f:IsVisible() then return false end
        if genericProvider then
            if name=="" or _G[name]~=f then return false end
        elseif not (name:match("^CompactRaidFrame%d+$") or name:match("^CompactRaidGroup%d+Member%d+$") or name:match("^CompactPartyFrameMember%d+$")) then return false end
        local u=f:GetAttribute("unit")
        if type(u)~="string" or u~=expected[i] or not actual[u] or seen[u] or f:GetNumPoints()~=1 then return false end
        seen[u]=true
        local pn=p:GetName() or ""; local g=not genericProvider and (pn:match("^CompactRaidGroup%d+$") or pn=="CompactPartyFrame")
        local r=g and p:GetParent() or p
        if pn=="CompactPartyFrame" and (not r or r:GetName()~="CompactRaidFrameContainer") then r=p end
        if not r or not r:IsProtected() or addon.WoW.Frame:IsForbidden(r) then return false end
        local rn=r:GetName()
        if not genericProvider and rn~="CompactRaidFrameContainer" and rn~="CompactPartyFrame" then return false end
        if root and (root~=r or grouped~=not not g) then return false end
        root=r; grouped=not not g
    end
    for u in pairs(actual) do if not seen[u] and not (playerMode=="Hidden" and wow.UnitIsUnit(u,"player")) then return false end end
    local buttons=addon.Modules.Targeting:CombatButtons()
    if #buttons~=21 then return false end
    for i,b in ipairs(buttons) do
        local p,e=b:IsProtected(); if not p or not e then return false end
        wow.SecureHandlerSetFrameRef(m,"DynamicButton"..i,b)
    end
    wow.SecureHandlerSetFrameRef(m,"DynamicRoot",root)
    local index=0
    local function add(kind,value,filter,list,alpha)
        index=index+1; Header(index,kind,value,filter,list,alpha)
    end
    add("all",nil,nil,nil,mode=="Alphabetical")
    add("player",nil,nil,playerName)
    for _,role in ipairs({"TANK","HEALER","DAMAGER"}) do add("role",role,role) end
    if mode=="Role" then
        local _,priority,classOrder,dpsClassOrder=sorting.Comparer:CombatOrdering()
        local specs=addon.Configuration.Specs
        local classTokens={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","DEATHKNIGHT","SHAMAN","MAGE","WARLOCK","MONK","DRUID","DEMONHUNTER"}
        for id,token in ipairs(classTokens) do
            add("class",id,token); m:SetAttribute("DynamicClassOrder"..id,classOrder[id] or 99)
            m:SetAttribute("DynamicDpsClassOrder"..id,dpsClassOrder[id] or 99)
        end
        for id,list in pairs(bySpec) do
            local info=specs:GetSpecInfo(id)
            add("spec",id,nil,table.concat(list,","))
            m:SetAttribute("DynamicSpecClass"..id,info.ClassId)
            m:SetAttribute("DynamicSpecRole"..id,info.Type==1 and "TANK" or info.Type==2 and "HEALER" or "DAMAGER")
            m:SetAttribute("DynamicSpecOrder"..id,config.Ordering[specs:SpecTypeKey(info.Type)] or 99)
            m:SetAttribute("DynamicSpecPriority"..id,priority[id] or 999)
        end
        m:SetAttribute("DynamicTank",config.Ordering.Tanks)
        m:SetAttribute("DynamicHealer",config.Ordering.Healers)
        m:SetAttribute("DynamicFirstDps",math.min(config.Ordering.Casters,config.Ordering.Hunters,config.Ordering.Melee))
        m:SetAttribute("DynamicPlayerRoleTop",config.Miscellaneous.PlayerRoleSort=="Top")
    end
    m:SetAttribute("DynamicHeaders",index)
    m:SetAttribute("DynamicGeneric",not not genericProvider)
    m:SetAttribute("DynamicNativeHeader",not not nativeHeader)
    m:SetAttribute("DynamicNativeNames",nativeHeader and root:GetAttribute("nameList") or nil)
    m:SetAttribute("DynamicMode",mode); m:SetAttribute("DynamicPlayer",playerMode)
    m:SetAttribute("DynamicReverse",not not reverse); m:SetAttribute("DynamicGrouped",grouped)
    m:SetAttribute("SortDynamic",Run)
    m:SetAttribute("DynamicExpectedCount",#expected)
    for i,u in ipairs(expected) do m:SetAttribute("DynamicExpected"..i,u) end
    m:SetAttribute("DynamicEnabled",true)
    m:SetAttribute("DynamicValidated",false)
    wow.SecureHandlerExecute(m,[[ self:SetAttribute("DynamicValidated", self:RunAttribute("SortDynamic", true) and true or false) ]])
    if not m:GetAttribute("DynamicValidated") then M:Disarm(); return false end
    activeRoot,activeProvider,activeContainer,activeNativeHeader=root,genericProvider,genericContainer,nativeHeader
    active=#frames
    return true
end

function M:Status()
    return active, manager and manager:GetAttribute("DynamicReject")
end
