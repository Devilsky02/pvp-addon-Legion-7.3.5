---@type string, Addon
local _, addon = ...
local fsProviders = addon.Providers
local fsCompare = addon.Modules.Sorting.Comparer
local fsFrame = addon.WoW.Frame
local fsUnit = addon.WoW.Unit
local fsSortedUnits = addon.Modules.Sorting.SortedUnits
local fsEnumerable = addon.Collections.Enumerable
local fsMath = addon.Numerics.Math
local fsLog = addon.Logging.Log
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
---@class SecureNoCombatSorter
local M = {}
addon.Modules.Sorting.Secure.NoCombat = M

-- Record only anchors actually changed by this sorter. A provider may rebuild its
-- layout at any time; do not restore anchors after another owner has changed them.
local owned = setmetatable({}, { __mode = "k" })
local activeContainer, activeProvider
local ownedHeaders = setmetatable({}, { __mode = "k" })
local ownedDecorations = setmetatable({}, { __mode = "k" })

-- A protected call may fail after moving frames or changing a secure
-- header's units. Discard the pass's old observations before another
-- container, targeting, or a macro can consume them.
local function InvalidateFailedLayout()
    if type(fsFrame.InvalidatePass) == "function" then fsFrame:InvalidatePass() end
    if type(fsCompare.InvalidateUnitMetadata) == "function" then fsCompare:InvalidateUnitMetadata() end
    if fsSortedUnits and type(fsSortedUnits.InvalidateCache) == "function" then fsSortedUnits:InvalidateCache() end
end

local function ProviderDisabled(provider)
    if not provider or type(provider.RestoreWhenDisabled) ~= "function" then return false end
    local ok, disabled = pcall(provider.RestoreWhenDisabled, provider)
    return ok and disabled == true
end

local function CanSortProvider(provider)
    if type(provider) ~= "table" or provider.IsSelfManaged or ProviderDisabled(provider) then return false end
    if type(fsProviders.IsEnabled) == "function" then return fsProviders:IsEnabled(provider) end
    return true
end

local function ProviderName(provider)
    if type(fsProviders.SafeName) == "function" then return fsProviders:SafeName(provider) end
    local ok, name = pcall(function() return provider:Name() end)
    return ok and type(name) == "string" and name or "<unnamed provider>"
end

local function ShouldRestore(saved, provider, friendlyEnabled, enemyEnabled)
    if provider and saved.provider ~= provider then return false end
    local enemy = saved.type == fsFrame.ContainerType.EnemyArena
    if not enemy and addon.WoW.SortGroupActive() then return false end
    return ProviderDisabled(saved.provider) or (enemy and not enemyEnabled) or (not enemy and not friendlyEnabled)
end
local function Points(frame)
    local result = {}
    for i = 1, frame:GetNumPoints() do result[i] = {frame:GetPoint(i)} end
    return result
end
local function SamePoints(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
        for j = 1, 5 do
            local x, y = a[i][j], b[i][j]
            if j >= 4 and type(x) == "number" and type(y) == "number" then
                if x ~= x or y ~= y or math.abs(x) == math.huge or math.abs(y) == math.huge
                    or math.abs(x - y) > 0.01 then return false end
            elseif x ~= y then return false end
        end
    end
    return true
end
local function DecorationState(frame, kind)
    if kind == "shown" then return not not frame:IsShown() end
    return Points(frame)
end

local function SameDecoration(kind, a, b)
    if kind == "shown" then return a == b end
    return SamePoints(a, b)
end

local function WriteDecoration(frame, kind, state)
    if kind == "shown" then
        if state then frame:Show() else frame:Hide() end
        return
    end
    frame:ClearAllPoints()
    for _, point in ipairs(state) do frame:SetPoint(unpack(point, 1, 5)) end
end

local function DecorationParent(frame)
    return frame.GetParent and frame:GetParent()
end

local function ApplyDecoration(frame, kind, state)
    if not activeContainer or not activeProvider or wow.InCombatLockdown() or not frame
        or fsFrame:IsForbidden(frame) then return false end
    local ok, current = pcall(DecorationState, frame, kind)
    if not ok then return false end
    local parent = DecorationParent(frame)
    local previous = ownedDecorations[frame]
    if previous and (previous.kind ~= kind or previous.parent ~= parent
        or not SameDecoration(kind, previous.applied, current)) then
        previous = nil
        ownedDecorations[frame] = nil
    end
    if previous and (previous.provider ~= activeProvider or previous.owner ~= activeContainer.Frame) then
        return false
    end
    if SameDecoration(kind, current, state) then return false end
    local entry = previous or { original = current, parent = parent, kind = kind,
        provider = activeProvider, owner = activeContainer.Frame, type = activeContainer.Type }
    local wrote, err = pcall(WriteDecoration, frame, kind, state)
    if not wrote then
        local rolled = pcall(WriteDecoration, frame, kind, current)
        if not rolled then ownedDecorations[frame] = nil end
        fsLog:Error("Unable to apply provider decoration: %s", tostring(err))
        return false
    end
    entry.applied = DecorationState(frame, kind)
    entry.type = activeContainer.Type
    ownedDecorations[frame] = entry
    return true
end

-- Replace only the requested anchor points; retain all other native anchors.
function M:ApplyDecorationAnchors(frame, replacements)
    if not frame or wow.InCombatLockdown() or fsFrame:IsForbidden(frame) then return false end
    local ok, current = pcall(Points, frame)
    if not ok then return false end
    local points, used = {}, {}
    for _, point in ipairs(current) do
        local replacement = replacements[point[1]]
        points[#points + 1] = replacement or point
        used[point[1]] = true
    end
    -- Explicit order keeps multi-point writes reproducible.
    for _, key in ipairs({"TOPLEFT", "BOTTOMRIGHT"}) do
        if replacements[key] and not used[key] then points[#points + 1] = replacements[key] end
    end
    return ApplyDecoration(frame, "anchors", points)
end

function M:HideDecoration(frame)
    return ApplyDecoration(frame, "shown", false)
end

local function RestoreDecorations(provider, friendlyEnabled, enemyEnabled)
    local changed = false
    for frame, entry in pairs(ownedDecorations) do
        if ShouldRestore(entry, provider, friendlyEnabled, enemyEnabled)
            and not fsFrame:IsForbidden(frame) then
            local readable, current = pcall(DecorationState, frame, entry.kind)
            if readable then
                if DecorationParent(frame) ~= entry.parent or not SameDecoration(entry.kind, current, entry.applied) then
                    ownedDecorations[frame] = nil
                else
                    local ok, err = pcall(WriteDecoration, frame, entry.kind, entry.original)
                    if ok then
                        ownedDecorations[frame] = nil
                        changed = true
                    else
                        local rolled = pcall(WriteDecoration, frame, entry.kind, current)
                        if not rolled then ownedDecorations[frame] = nil end
                        fsLog:Error("Unable to restore provider decoration: %s", tostring(err))
                    end
                end
            end
        end
    end
    return changed
end

-- Providers can share UIParent as their layout root. Keep independent
-- journals for each provider and container side, not just the root frame.
local function AnchorJournal(owner, provider, kind)
    local byProvider = owned[owner]
    if not byProvider then byProvider = {}; owned[owner] = byProvider end
    local bySide = byProvider[provider]
    if not bySide then bySide = {}; byProvider[provider] = bySide end
    local side = kind == fsFrame.ContainerType.EnemyArena and "enemy" or "friendly"
    local saved = bySide[side]
    if not saved then saved = { type = kind, provider = provider, frames = {} }; bySide[side] = saved end
    saved.type = kind
    return saved
end

local function Remember(frame, original)
    if not activeContainer or not activeProvider or activeContainer.RestoreSort then return end
    local owner = activeContainer.Frame
    local saved = AnchorJournal(owner, activeProvider, activeContainer.Type)
    local entry = saved.frames[frame]
    local parent = frame.GetParent and frame:GetParent()
    if not entry or entry.parent ~= parent or not SamePoints(entry.applied, original) then
        entry = { original = original, parent = parent }
        saved.frames[frame] = entry
    end
    entry.applied = Points(frame)
end
-- Transfer only anchor records still matching the secure sorter's own last
-- write. Preserve R6's original baseline when the secure pass started from
-- an anchor already owned by R6. Do not adopt external layout changes.
function M:AdoptDynamicAnchors(root, provider, container)
    if wow.InCombatLockdown() or not root or fsFrame:IsForbidden(root) then return false end
    provider=provider or fsProviders.Blizzard
    if not provider then return false end
    local kind=container and container.Type or (wow.IsInRaid() and fsFrame.ContainerType.Raid or fsFrame.ContainerType.Party)
    -- Discover accessible owners before transferring any records. A retry
    -- must not discard the only copy of a temporarily inaccessible anchor.
    local entries,visited = {},{}
    local function Collect(parent)
        if visited[parent] or fsFrame:IsForbidden(parent) then return false end
        visited[parent]=true
        for _,f in ipairs({parent:GetChildren()}) do
            if fsFrame:IsForbidden(f) then return false end
            local name=f:GetName() or ""
            if not container and (name:match("^CompactRaidGroup%d+$") or name=="CompactPartyFrame") then
                if not Collect(f) then return false end
            elseif f.GetAttribute and f:GetAttribute("FSCombatMoved") then
                entries[#entries+1]={Frame=f,Parent=parent}
            end
        end
        return true
    end
    if not Collect(root) then return false end
    for _,entry in ipairs(entries) do
        local f,parent=entry.Frame,entry.Parent
        do
                    local rel=f:GetAttribute("FSCombatOldRel")
                    local oldRelative=rel=="$parent" and parent or rel~="$screen" and _G[rel or ""] or nil
                    local oldPoint=f:GetAttribute("FSCombatOldPoint")
                    local oldRP=f:GetAttribute("FSCombatOldRelPoint")
                    local oldX,oldY=f:GetAttribute("FSCombatOldX"),f:GetAttribute("FSCombatOldY")
                    local applied=Points(f)
                    local want={{f:GetAttribute("FSCombatAppliedPoint") or "TOPLEFT",parent,"BOTTOMLEFT",f:GetAttribute("FSCombatAppliedX"),f:GetAttribute("FSCombatAppliedY")}}
                    if f:GetParent()==parent and f:GetAttribute("FSCombatParent")==parent:GetName() and SamePoints(applied,want)
                       and oldPoint and oldRP and type(oldX)=="number" and type(oldY)=="number"
                       and (rel=="$screen" or oldRelative and not fsFrame:IsForbidden(oldRelative) and (oldRelative==parent or oldRelative:GetParent()==parent)) then
                        local owner=container and root or (parent:GetName()=="CompactPartyFrame" and parent or root)
                        local saved=AnchorJournal(owner,provider,kind)
                        local original={{oldPoint,oldRelative,oldRP,oldX,oldY}}
                        local previous=saved.frames[f]
                        if previous and previous.parent==parent and (SamePoints(previous.applied,original) or SamePoints(previous.applied,applied)) then original=previous.original end
                        saved.frames[f]={original=original,parent=parent,applied=applied}
                    end
                    -- Once adopted (or proved foreign), release the ownership
                    -- marker first. Residual metadata is inert without it.
                    for _,key in ipairs({"FSCombatMoved","FSCombatParent","FSCombatOldPoint","FSCombatOldRel","FSCombatOldRelPoint","FSCombatOldX","FSCombatOldY","FSCombatAppliedPoint","FSCombatAppliedX","FSCombatAppliedY"}) do f:SetAttribute(key,nil) end
        end
    end
    return true
end

local function RestoreAnchors(provider, friendlyEnabled, enemyEnabled)
    local changed = false
    for owner, byProvider in pairs(owned) do
        for journalProvider, bySide in pairs(byProvider) do
            for side, saved in pairs(bySide) do
                if ShouldRestore(saved, provider, friendlyEnabled, enemyEnabled) then
                    -- If even one frame has been reparented/repositioned by its owner, the
                    -- old chain may no longer be safe. Leave that new layout alone.
                    local inaccessible = fsFrame:IsForbidden(owner)
                    local foreign = false
                    local entries = {}
                    for frame, entry in pairs(saved.frames) do
                        if fsFrame:IsForbidden(frame) then inaccessible = true; break end
                        local ok, current = pcall(Points, frame)
                        if not ok then inaccessible = true; break end
                        if (frame.GetParent and frame:GetParent()) ~= entry.parent
                            or not SamePoints(current, entry.applied) then foreign = true; break end
                        entries[#entries + 1] = {frame = frame, entry = entry}
                    end
                    if foreign then
                        bySide[side] = nil
                    elseif not inaccessible and #entries > 0 then
                        local function Apply(key)
                            for _, item in ipairs(entries) do item.frame:ClearAllPoints() end
                            for _, item in ipairs(entries) do
                                for _, point in ipairs(item.entry[key]) do item.frame:SetPoint(unpack(point, 1, 5)) end
                            end
                        end
                        local ok, err = pcall(Apply, "original")
                        if ok then
                            changed = true
                            bySide[side] = nil
                        else
                            local rolled = pcall(Apply, "applied")
                            if not rolled then bySide[side] = nil end
                            fsLog:Error("Unable to restore frame anchors: %s", tostring(err))
                        end
                    end
                end
            end
            if not next(bySide) then byProvider[journalProvider] = nil end
        end
        if not next(byProvider) then owned[owner] = nil end
    end
    return changed
end

local function SafeAdjustPointsOffset(frame, xDelta, yDelta)
    xDelta = xDelta or 0
    yDelta = yDelta or 0

    if not frame or (xDelta == 0 and yDelta == 0) then
        return false
    end

    if fsFrame:IsForbidden(frame) then
        return false
    end

    if wow.InCombatLockdown() then return false end
    if type(frame.AdjustPointsOffset) == "function" then
        local original = Points(frame)
        frame:AdjustPointsOffset(xDelta, yDelta)
        Remember(frame, original)
        return true
    end
    -- Legion has no AdjustPointsOffset. Preserve each existing anchor and
    -- shift its offsets only; never rewrite protected anchors during combat.
    if not (frame.GetNumPoints and frame.GetPoint and frame.ClearAllPoints and frame.SetPoint) then return false end
    local points = {}
    for i = 1, frame:GetNumPoints() do
        local point, relativeTo, relativePoint, x, y = frame:GetPoint(i)
        if not point or not relativePoint then return false end
        points[i] = {point, relativeTo, relativePoint, (x or 0) + xDelta, (y or 0) + yDelta}
    end
    if #points == 0 then return false end
    local original = {}
    for i=1,frame:GetNumPoints() do original[i] = {frame:GetPoint(i)} end
    local ok, err = pcall(function()
        frame:ClearAllPoints()
        for _, point in ipairs(points) do frame:SetPoint(unpack(point, 1, 5)) end
    end)
    if not ok then
        pcall(function() frame:ClearAllPoints(); for _, point in ipairs(original) do frame:SetPoint(unpack(point, 1, 5)) end end)
        fsLog:Error("Unable to adjust frame anchors: %s", tostring(err))
        return false
    end
    Remember(frame, original)
    return true
end

local function FrameSortKey(frame, unitsToIndex)
    -- not sure why sometimes we get null arguments here, but it does happen on very rare occasions
    -- https://github.com/Verubato/framesort/issues/33
    if not frame then
        return 1e9, nil
    end

    if fsFrame:IsForbidden(frame) then
        return 1e9 - 1, nil
    end

    local unit = fsFrame:GetFrameUnit(frame)

    if not unit then
        return 1e9 - 2, nil
    end

    local idx = unitsToIndex[unit]

    if idx == nil then
        return 1e9 - 3, unit
    end

    return idx, unit
end

--- Sorts frames in-place by matching their units to the sorted units list.
--- @param frames table[] Array of frames to sort (modified in-place)
--- @param sortedUnits string[] Ordered list of unit tokens
--- @return nil
local function SortFramesByUnits(frames, sortedUnits)
    local unitsToIndex = {}
    for index, unit in ipairs(sortedUnits) do
        local normalised = fsUnit:NormaliseUnit(unit) or unit
        unitsToIndex[normalised] = index
    end

    table.sort(frames, function(leftFrame, rightFrame)
        local leftKey, leftUnit = FrameSortKey(leftFrame, unitsToIndex)
        local rightKey, rightUnit = FrameSortKey(rightFrame, unitsToIndex)

        if leftKey ~= rightKey then
            return leftKey < rightKey
        end

        -- if one of the unit exists, prefer it
        if leftUnit ~= nil and rightUnit == nil then
            return true
        elseif leftUnit == nil and rightUnit ~= nil then
            return false
        end

        -- if both exist, sort by alphabetical
        if leftUnit and rightUnit and leftUnit ~= rightUnit then
            return leftUnit < rightUnit
        end

        -- if both frames exist and are safe, use visibility + name as further tie-breakers
        if leftFrame and rightFrame and not fsFrame:IsForbidden(leftFrame) and not fsFrame:IsForbidden(rightFrame) then
            if leftFrame.IsVisible and rightFrame.IsVisible then
                local lv, rv = leftFrame:IsVisible(), rightFrame:IsVisible()
                if lv ~= rv then
                    return lv and not rv
                end
            end

            if leftFrame.GetName and rightFrame.GetName then
                local ln, rn = leftFrame:GetName(), rightFrame:GetName()
                if ln and rn and ln ~= rn then
                    return ln < rn
                end
            end
        end

        -- final deterministic fallback
        return tostring(leftFrame) < tostring(rightFrame)
    end)
end

---@return boolean sorted
---@return number countMoved
---@param frames table[]
---@param points table<table, Point>
local function Move(frames, points)
    local framesToMove = {}

    local function round(v)
        return fsMath:Round(v or 0, fsCompare.DecimalSanity)
    end

    for _, frame in ipairs(frames) do
        local to = frame and points[frame]

        if to and not fsFrame:IsForbidden(frame) and frame.GetPoint and frame.GetNumPoints and frame.ClearAllPoints and frame.SetPoint then
            local different = frame:GetNumPoints() ~= 1

            if not different then
                local point, relativeTo, relativePoint, xOffset, yOffset = frame:GetPoint(1)
                different = point ~= to.Point
                    or relativeTo ~= to.RelativeTo
                    or relativePoint ~= to.RelativePoint
                    -- don't move frames if they are have minuscule position differences
                    -- it's just a rounding error and makes no visual impact
                    -- this helps preventing spam on our callbacks
                    or round(xOffset) ~= round(to.XOffset)
                    or round(yOffset) ~= round(to.YOffset)
            end

            if different then
                framesToMove[#framesToMove + 1] = frame
            end
        end
    end

    local moved = #framesToMove

    if moved == 0 then
        return false, 0
    end

    if wow.InCombatLockdown() then return false, 0 end

    -- Treat a hard layout as a single operation. A failure on a later frame
    -- must not leave the earlier frames in their new slots (possibly overlapping).
    local originals = {}
    for _, frame in ipairs(framesToMove) do
        originals[frame] = Points(frame)
    end

    local ok, err = pcall(function()
        -- Break old anchor chains before installing the new ones.
        for _, frame in ipairs(framesToMove) do frame:ClearAllPoints() end
        for _, frame in ipairs(framesToMove) do
            local to = points[frame]
            frame:SetPoint(to.Point, to.RelativeTo, to.RelativePoint, to.XOffset or 0, to.YOffset or 0)
        end
    end)
    if not ok then
        local restored, restoreError = pcall(function()
            for _, frame in ipairs(framesToMove) do frame:ClearAllPoints() end
            for _, frame in ipairs(framesToMove) do
                for _, point in ipairs(originals[frame]) do frame:SetPoint(unpack(point, 1, 5)) end
            end
        end)
        fsLog:Error("Unable to move layout: %s", tostring(err))
        if not restored then fsLog:Error("Unable to restore layout: %s", tostring(restoreError)) end
        return false, 0
    end

    for _, frame in ipairs(framesToMove) do Remember(frame, originals[frame]) end
    return true, moved
end

---Applies spacing on a set of points (slots) in-place.
---@param points table[]
---@param spacing Spacing
local function ApplySpacing(points, spacing)
    if not points or #points <= 1 or not spacing then
        return
    end

    local horizontalSpacing = spacing.Horizontal or 0
    local verticalSpacing = spacing.Vertical or 0
    local sanity = fsCompare.DecimalSanity or 0

    -- Snapshot coords for stable row/column grouping + stable sorting
    for i = 1, #points do
        local p = points[i]
        p.OriginalLeft = p.Left
        p.OriginalTop = p.Top
    end

    local function Round(n)
        return fsMath:Round(n or 0, sanity)
    end

    -- Pass 1: horizontal spacing within a row (sort by OriginalTop desc, OriginalLeft asc)
    table.sort(points, function(a, b)
        local aTop, bTop = Round(a.OriginalTop), Round(b.OriginalTop)

        if aTop ~= bTop then
            return aTop > bTop
        end

        return Round(a.OriginalLeft) < Round(b.OriginalLeft)
    end)

    for i = 2, #points do
        local p = points[i]
        local prev = points[i - 1]

        local sameRow = Round(p.OriginalTop) == Round(prev.OriginalTop)
        if sameRow then
            local prevRight = prev.Left + (prev.Width or 0)
            local existingSpace = p.Left - prevRight
            local xDelta = horizontalSpacing - existingSpace

            if xDelta ~= 0 then
                p.Left = p.Left + xDelta
            end
        end
    end

    -- Pass 2: vertical spacing within a column (sort by OriginalLeft asc, OriginalTop desc)
    table.sort(points, function(a, b)
        local aLeft, bLeft = Round(a.OriginalLeft), Round(b.OriginalLeft)

        if aLeft ~= bLeft then
            return aLeft < bLeft
        end

        return Round(a.OriginalTop) > Round(b.OriginalTop)
    end)

    for i = 2, #points do
        local p = points[i]
        local prev = points[i - 1]

        local sameColumn = Round(p.OriginalLeft) == Round(prev.OriginalLeft)
        if sameColumn then
            local prevBottom = prev.Top - (prev.Height or 0)
            local existingSpace = prevBottom - p.Top
            local yDelta = verticalSpacing - existingSpace

            if yDelta ~= 0 then
                p.Top = p.Top - yDelta
            end
        end
    end

    -- Cleanup snapshot fields
    for i = 1, #points do
        local p = points[i]
        p.OriginalLeft = nil
        p.OriginalTop = nil
    end
end

---Applies spacing to a set of groups that contain frames.
---@param groups table[]  -- group frames
---@param spacing Spacing
---@return boolean movedAny
local function SpaceGroups(groups, spacing)
    if not groups or #groups <= 1 or not spacing then
        return false
    end

    -- Build slots from groups with valid geometry
    local points = {}
    local validGroups = {}

    for _, group in ipairs(groups) do
        if group and not fsFrame:IsForbidden(group) and group.GetRect then
            local left, bottom, width, height = group:GetRect()

            if left and bottom and width and height then
                points[#points + 1] = {
                    Left = left,
                    Top = bottom + height,
                    Width = width,
                    Height = height,
                    Group = group,
                }

                validGroups[#validGroups + 1] = group
            end
        end
    end

    if #points <= 1 then
        return false
    end

    -- Mutate slot coords in-place
    ApplySpacing(points, spacing)

    local destByGroup = {}
    for i = 1, #points do
        local point = points[i]
        -- ApplySpacing sorts the point array twice; keep its original owner.
        destByGroup[point.Group] = point
    end

    local movedAny = false

    for _, group in ipairs(validGroups) do
        local dest = group and destByGroup[group]

        if dest and group and group.GetLeft and group.GetTop then
            local left, top = group:GetLeft(), group:GetTop()

            if left ~= nil and top ~= nil then
                local xDelta = dest.Left - left
                local yDelta = dest.Top - top

                local xDeltaRounded = fsMath:Round(xDelta, fsCompare.DecimalSanity)
                local yDeltaRounded = fsMath:Round(yDelta, fsCompare.DecimalSanity)

                -- ignore noise in point differences
                if xDeltaRounded ~= 0 or yDeltaRounded ~= 0 then
                    movedAny = SafeAdjustPointsOffset(group, xDelta, yDelta) or movedAny
                end
            end
        end
    end

    return movedAny
end

---Rearranges frames by only modifying X/Y offsets (keeps anchors).
---@param frames table[]
---@param spacing Spacing? -- spacing object
---@return boolean movedAny
local function SoftArrange(frames, spacing)
    if not frames or #frames <= 1 then
        return false
    end

    local slots = {}
    local validFrames = {}

    for _, frame in ipairs(frames) do
        if frame and frame.GetRect then
            local left, bottom, width, height = frame:GetRect()

            if left and bottom and width and height then
                validFrames[#validFrames + 1] = frame
            end
        end
    end

    local orderedByTopLeft = fsEnumerable
        :From(validFrames)
        :OrderBy(function(a, b)
            return fsCompare:CompareTopLeftFuzzy(a, b)
        end)
        :ToTable()

    for _, frame in ipairs(orderedByTopLeft) do
        if frame and frame.GetRect then
            local left, bottom, width, height = frame:GetRect()

            if left and bottom and width and height then
                slots[#slots + 1] = {
                    Left = left,
                    Top = bottom + height,
                    Width = width,
                    Height = height,
                    Index = #slots + 1,
                }
            end
        end
    end

    local slotsCount = #slots
    if slotsCount <= 1 then
        return false
    end

    if spacing then
        ApplySpacing(slots, spacing)
        -- The spacing pass sorts by column. Restore the original visual order.
        table.sort(slots, function(a, b) return a.Index < b.Index end)
    end

    -- Enumerate in chain order if available (movement order)
    local enumerationOrder = frames
    local chain = fsFrame:ToFrameChain(frames)

    if chain.Valid then
        enumerationOrder = fsFrame:FramesFromChain(chain)
    end

    -- assign each frame a slot
    local destByFrame = {}

    for i = 1, slotsCount do
        local slot = slots[i]
        local frame = validFrames[i]

        destByFrame[frame] = slot
    end

    local movedAny = false

    for _, source in ipairs(enumerationOrder) do
        local dest = source and destByFrame[source]

        if dest and source and source.GetLeft and source.GetTop then
            local left, top = source:GetLeft(), source:GetTop()

            if left ~= nil and top ~= nil then
                local xDelta = dest.Left - left
                local yDelta = dest.Top - top

                local xDeltaRounded = fsMath:Round(xDelta, fsCompare.DecimalSanity)
                local yDeltaRounded = fsMath:Round(yDelta, fsCompare.DecimalSanity)

                if xDeltaRounded ~= 0 or yDeltaRounded ~= 0 then
                    movedAny = SafeAdjustPointsOffset(source, xDelta, yDelta) or movedAny
                end
            end
        end
    end

    return movedAny
end

local function FirstValidFrame(frames)
    for _, frame in ipairs(frames) do
        if frame and frame.GetHeight and frame.GetWidth then
            local height, width = frame:GetHeight(), frame:GetWidth()

            if height and height > 0 and width and width > 0 then
                return frame
            end
        end
    end

    return nil
end

---Rearranges frames by modifying their entire anchor point.
---@param container FrameContainer
---@param frames table[]
---@param spacing Spacing?
---@param offset Offset?
---@param blockHeight number?
---@return boolean sorted
local function HardArrange(container, frames, spacing, offset, blockHeight)
    if #frames == 0 then
        return false
    end

    local start = wow.GetTimePreciseSec()
    local relativeTo = container.Anchor or container.Frame

    if not relativeTo then
        fsLog:Error("HardArrange: missing anchor.")
        return false
    end

    local isHorizontalLayout = container.IsHorizontalLayout and container:IsHorizontalLayout() or false
    local blocksPerLine = type(container.FramesPerLine) == "function" and container:FramesPerLine()
    local anchorPoint = container.AnchorPoint or "TOPLEFT"

    if blocksPerLine and blocksPerLine <= 0 then
        blocksPerLine = nil
    end

    if not offset and type(container.FramesOffset) == "function" then
        offset = container:FramesOffset()
    end

    local firstValid = FirstValidFrame(frames)

    if not firstValid then
        fsLog:Error("HardArrange: no valid frames with size.")
        return false
    end

    -- the block size is the largest height and width combination
    -- this is only useful when we have frames of different sizes
    -- which is the case of pet frames, where 2 pet frames can fit into 1 player frame
    -- we could find max height/width, but this should almost certaintly be equal to the first frame in the array
    -- so save the cpu cycles and just use the first valid frame
    local blockWidth = firstValid:GetWidth()
    blockHeight = blockHeight or firstValid:GetHeight()

    offset = offset or {
        X = 0,
        Y = 0,
    }

    spacing = spacing or {
        Vertical = 0,
        Horizontal = 0,
    }

    ---@type table<table, Point>
    local pointsByFrame = {}
    if type(container.GrowthDirection) == "function" then
        local direction = container:GrowthDirection()
        if direction ~= 2 and direction ~= 3 and direction ~= 4 then direction = 1 end
        local horizontal = direction == 3 or direction == 4
        local reversed = direction == 2 or direction == 4
        local step = horizontal and (blockWidth + spacing.Horizontal) or (blockHeight + spacing.Vertical)
        for i, frame in ipairs(frames) do
            local slot = reversed and (#frames - i) or (i - 1)
            local delta = slot * step * ((direction == 1 or direction == 4) and -1 or 1)
            pointsByFrame[frame] = { Point = anchorPoint, RelativeTo = relativeTo, RelativePoint = anchorPoint,
                XOffset = offset.X + (horizontal and delta or 0), YOffset = offset.Y + (horizontal and 0 or delta) }
        end
        return Move(frames, pointsByFrame)
    end
    local row, col = 0, 0
    local xOffset = offset.X
    local yOffset = offset.Y
    local currentBlockHeight = 0

    for _, frame in ipairs(frames) do
        local height = frame and frame.GetHeight and frame:GetHeight() or 0

        if height > 0 then
            local isNewBlock = currentBlockHeight > 0
                -- add/subtract 1 for a bit of breathing room for rounding errors
                and (currentBlockHeight >= (blockHeight - 1) or (currentBlockHeight + height) >= (blockHeight + 1))

            if isNewBlock then
                currentBlockHeight = 0

                if isHorizontalLayout then
                    col = col + 1
                else
                    row = row + 1
                end

                xOffset = col * (blockWidth + spacing.Horizontal) + offset.X
                yOffset = -row * (blockHeight + spacing.Vertical) + offset.Y
            end

            -- if we've reached the end then wrap around
            if isHorizontalLayout and blocksPerLine and col >= blocksPerLine then
                col = 0
                row = row + 1

                xOffset = offset.X
                yOffset = -row * (blockHeight + spacing.Vertical) + offset.Y
                currentBlockHeight = 0
            elseif not isHorizontalLayout and blocksPerLine and row >= blocksPerLine then
                row = 0
                col = col + 1

                yOffset = offset.Y
                xOffset = col * (blockWidth + spacing.Horizontal) + offset.X
                currentBlockHeight = 0
            end

            pointsByFrame[frame] = {
                Point = anchorPoint,
                RelativeTo = relativeTo,
                RelativePoint = anchorPoint,
                XOffset = xOffset,
                YOffset = yOffset,
            }

            currentBlockHeight = currentBlockHeight + height
            yOffset = yOffset - height
        else
            fsLog:Error("Skipping frame '%s' that has no height.", frame and frame.GetName and frame:GetName() or "nil")
        end
    end

    local moved, framesMoved = Move(frames, pointsByFrame)
    local stop = wow.GetTimePreciseSec()
    local containerName = (container.Frame and container.Frame.GetName and container.Frame:GetName()) or "nil"
    fsLog:Debug("Moving %d/%d frames for container %s took %fms.", framesMoved, #frames, containerName, (stop - start) * 1000)

    return moved
end

---@param container FrameContainer
---@return boolean
local function SetNameList(container)
    local isFriendly = container.Type == fsFrame.ContainerType.Party or container.Type == fsFrame.ContainerType.Raid
    local units = isFriendly and fsSortedUnits:Sort(fsUnit:FriendlyUnits(), true) or fsSortedUnits:Sort(fsUnit:ArenaUnits(), false)

    if isFriendly and #units == 0 then
        -- ensure player always exists for friendly units
        -- as they might be showing party frames even when not in a party in order to shown their own frame
        units = { "player" }
    end

    -- namelists don't like target units
    units = fsEnumerable
        :From(units)
        :Where(function(unit)
            return not fsUnit:IsRaidTarget(unit) and not fsUnit:IsPet(unit) and wow.UnitExists(unit)
        end)
        :ToTable()

    if container.ShowUnit then
        units = fsEnumerable
            :From(units)
            :Where(function(unit)
                return container:ShowUnit(unit)
            end)
            :ToTable()
    end

    -- Save nil as nil; the Lua record distinguishes an absent value from an
    -- absent snapshot. Retain the baseline across repeated sorts, but adopt
    -- attributes changed independently by the provider before the next sort.
    local frame = container.Frame
    local saved = ownedHeaders[frame]
    local keys = {"sortMethod", "groupFilter", "nameList"}
    if not saved or saved.provider ~= activeProvider or not frame:GetAttribute("FrameSortHasSorted") then
        saved = { type = container.Type, provider = activeProvider, original = {}, applied = {} }
        ownedHeaders[frame] = saved
        for _, key in ipairs(keys) do
            local current = frame:GetAttribute(key)
            saved.original[key], saved.applied[key] = current, current
        end
    else
        for _, key in ipairs(keys) do
            local current = frame:GetAttribute(key)
            if current ~= saved.applied[key] then saved.original[key] = current end
            saved.applied[key] = current
        end
    end
    saved.type = container.Type
    local function SetIfChanged(key, value)
        if frame:GetAttribute(key) ~= value then frame:SetAttribute(key, value) end
    end
    SetIfChanged("FrameSortPreviousSortMethod", saved.original.sortMethod)
    SetIfChanged("FrameSortPreviousGroupFilter", saved.original.groupFilter)
    SetIfChanged("FrameSortPreviousNameList", saved.original.nameList)
    SetIfChanged("FrameSortHasSorted", true)

    -- groupFilter must be set to nil for nameList to be used
    local changed = false
    if container.Frame:GetAttribute("groupFilter") ~= nil then
        frame:SetAttribute("groupFilter", nil)
        saved.applied.groupFilter = frame:GetAttribute("groupFilter")
        changed = true
    end
    if container.Frame:GetAttribute("sortMethod") ~= "NAMELIST" then
        frame:SetAttribute("sortMethod", "NAMELIST")
        saved.applied.sortMethod = frame:GetAttribute("sortMethod")
        changed = true
    end

    local unitNames = fsEnumerable
        :From(units)
        :Map(function(unit)
            return wow.GetUnitName(unit, true)
        end)
        :Where(function(name)
            if wow.issecretvalue(name) then return false end
            return name and name ~= ""
        end)
        :Distinct()
        :ToTable()

    local names = table.concat(unitNames, ",")
    local existingNameList = container.Frame:GetAttribute("nameList")

    if existingNameList ~= names then
        frame:SetAttribute("nameList", names)
        changed = true
    end
    for _, key in ipairs(keys) do saved.applied[key] = frame:GetAttribute(key) end
    return changed
end

---Determines the offset to use for the ungrouped portion of the raid frames.
---@param container FrameContainer
---@return Offset
local function UngroupedOffset(container, spacing)
    local offset = {
        X = 0,
        Y = 0,
    }

    local groups = fsFrame:ExtractGroups(container.Frame) or {}
    local horizontal = container.IsHorizontalLayout and container:IsHorizontalLayout()

    spacing = spacing or {
        Horizontal = 0,
        Vertical = 0,
    }

    local lastGroup = fsEnumerable:From(groups):Reverse():First(function(x)
        return x:IsVisible()
    end)

    if not lastGroup then
        return offset
    end

    local frames = fsFrame:ExtractUnitFrames(lastGroup, true, container.VisibleOnly, container.ExistsOnly) or {}

    if #frames == 0 then
        return offset
    end

    if horizontal then
        local bottomLeftFrame = fsEnumerable
            :From(frames)
            :OrderBy(function(x, y)
                return fsCompare:CompareBottomLeftFuzzy(x, y)
            end)
            :First()

        if bottomLeftFrame then
            local containerTop = container.Frame:GetTop()
            local containerLeft = container.Frame:GetLeft()
            local bottom = bottomLeftFrame:GetBottom()
            local left = bottomLeftFrame:GetLeft()

            if containerTop and containerLeft and bottom and left then
                offset.Y = -(containerTop - bottom + spacing.Vertical)
                offset.X = -(containerLeft - left)
            end
        end
    else
        local topRightFrame = fsEnumerable
            :From(frames)
            :OrderBy(function(x, y)
                return fsCompare:CompareTopRightFuzzy(x, y)
            end)
            :First()

        if topRightFrame then
            local containerLeft = container.Frame:GetLeft()
            local containerTop = container.Frame:GetTop()
            local right = topRightFrame:GetRight()
            local top = topRightFrame:GetTop()

            if containerLeft and containerTop and right and top then
                offset.X = -(containerLeft - right - spacing.Horizontal)
                offset.Y = -(containerTop - top)
            end
        end
    end

    return offset
end

---@param container FrameContainer
---@return boolean sorted, table[] frames the sorted frames
local function TrySortContainer(container)
    if container.LayoutType == fsFrame.LayoutType.NameList then
        return SetNameList(container), {}
    end

    local frames = container.Frames and container:Frames()

    if not frames and container.Frame then
        frames = fsFrame:ExtractUnitFrames(container.Frame, true, container.VisibleOnly, container.ExistsOnly)
    end

    frames = fsEnumerable:From(frames or {}):Where(function(frame)
        return not fsFrame:IsForbidden(frame)
    end):ToTable()

    if #frames == 0 then
        local containerName = (container.Frame and container.Frame.GetName and container.Frame:GetName()) or "nil"
        fsLog:Debug("Container %s has no frames to sort.", containerName)
        return false, frames
    end

    if #frames <= 1 then
        return false, frames
    end

    -- important: don't use fsSortedUnits:FriendlyUnits() here as it contains a cached view
    -- and frames may have changed, so get the units from the actual frames we're sorting
    local units = {}
    for _, frame in ipairs(frames) do
        local unit = fsFrame:GetFrameUnit(frame)

        if unit then
            units[#units + 1] = unit
        end
    end

    local isFriendly
    if container.Type == fsFrame.ContainerType.Party or container.Type == fsFrame.ContainerType.Raid then
        isFriendly = true
    elseif container.Type == fsFrame.ContainerType.EnemyArena then
        isFriendly = false
    else
        fsLog:Bug("Unknown container type: %s.", container.Type or "nil")
        return false, frames
    end

    fsSortedUnits:Sort(units, isFriendly)

    SortFramesByUnits(frames, units)

    local spacing = nil

    if container.Spacing then
        spacing = container:Spacing()
    elseif container.SupportsSpacing then
        local config = addon.DB.Options.Spacing
        if container.Type == fsFrame.ContainerType.Party then
            spacing = config.Party
        elseif container.Type == fsFrame.ContainerType.Raid then
            spacing = config.Raid
        elseif container.Type == fsFrame.ContainerType.EnemyArena then
            spacing = config.EnemyArena
        end
    end

    local sorted

    if container.LayoutType == fsFrame.LayoutType.Soft then
        sorted = SoftArrange(frames, spacing)
    elseif container.LayoutType == fsFrame.LayoutType.Hard then
        sorted = HardArrange(container, frames, spacing)
    else
        fsLog:Bug("Unknown layout type: %s.", container.LayoutType or "nil")
        return false, frames
    end

    if sorted and container.PostSort then
        container:PostSort(M)
    end

    return sorted, frames
end

---@param container FrameContainer
---@return boolean
local function TrySortContainerGroups(container)
    local sorted = false
    local groups = fsFrame:ExtractGroups(container.Frame, container.VisibleOnly) or {}

    if #groups == 0 then
        return false
    end

    local isHorizontalLayout = container.IsHorizontalLayout and container:IsHorizontalLayout() or false
    local blockHeight = nil

    for _, group in ipairs(groups) do
        ---@type FrameContainer
        local groupContainer = {
            Frame = group,
            Type = container.Type,
            IsHorizontalLayout = function()
                return isHorizontalLayout
            end,
            VisibleOnly = container.VisibleOnly,
            LayoutType = container.LayoutType,
            SupportsSpacing = container.SupportsSpacing,
            FramesPerLine = container.FramesPerLine,
            -- we want to use the group frames offset here
            FramesOffset = container.GroupFramesOffset,
            IsGrouped = function()
                return false
            end,
        }

        local containerSorted, frames = TrySortContainer(groupContainer)

        -- calculate the block height of the player frames to use later for ungrouped frames
        if not blockHeight and frames and #frames > 0 then
            local firstValid = FirstValidFrame(frames)

            if firstValid then
                blockHeight = firstValid:GetHeight()
            end
        end

        sorted = sorted or containerSorted
    end

    if not container.SupportsSpacing then
        -- to avoid issues with main tank and assist frames don't move ungrouped frames if we don't need to
        return sorted
    end

    local spacing = nil
    local config = addon.DB.Options.Spacing

    if container.Type == fsFrame.ContainerType.Party then
        spacing = config.Party
    elseif container.Type == fsFrame.ContainerType.Raid then
        spacing = config.Raid
    elseif container.Type == fsFrame.ContainerType.EnemyArena then
        spacing = config.EnemyArena
    end

    if not spacing or (spacing.Horizontal == 0 and spacing.Vertical == 0) then
        return sorted
    end

    sorted = SpaceGroups(groups, spacing) or sorted

    -- ungrouped frames include pets, vehicles, and main tank/assist frames
    local ungroupedFrames = fsFrame:ExtractUnitFrames(container.Frame, true, container.VisibleOnly, container.ExistsOnly) or {}

    if #ungroupedFrames == 0 then
        return sorted
    end

    local ungroupedOffset = UngroupedOffset(container, spacing)

    sorted = HardArrange(container, ungroupedFrames, spacing, ungroupedOffset, blockHeight) or sorted

    return sorted
end

local function ClearSorting(providers, friendlyEnabled, enemyEnabled)
    local restored = false
    if not enemyEnabled then
        for _, provider in ipairs(providers) do
            if CanSortProvider(provider) then
                local ok, err = pcall(function()
                    for _, container in ipairs((type(provider.Containers) == "function" and provider:Containers()) or {}) do
                        if type(container) == "table" and container.Type == fsFrame.ContainerType.EnemyArena
                            and type(container.RestoreSort) == "function" then
                            local success, result = pcall(container.RestoreSort, container)
                            if success then restored = result or restored
                            else
                                InvalidateFailedLayout()
                                fsLog:Error("Provider restore failed: %s", tostring(result))
                            end
                        end
                    end
                end)
                if not ok then
                    InvalidateFailedLayout()
                    fsLog:Error("Provider restore enumeration failed: %s", tostring(err))
                end
            end
        end
    end
    return restored
end

local function RestoreNameLists(provider, friendlyEnabled, enemyEnabled)
    local changed = false
    for frame, saved in pairs(ownedHeaders) do
        if ShouldRestore(saved, provider, friendlyEnabled, enemyEnabled) and not fsFrame:IsForbidden(frame) then
            local ok, result = pcall(function()
                local touched = frame:GetAttribute("FrameSortHasSorted")
                local keys = {"nameList", "sortMethod", "groupFilter"}
                -- If the provider changed any of the layout attributes since
                -- our last write, do not overwrite that new layout.
                local matches = touched
                for _, key in ipairs(keys) do
                    if frame:GetAttribute(key) ~= saved.applied[key] then matches = false end
                end
                if matches then
                    for _, key in ipairs(keys) do
                        frame:SetAttribute(key, saved.original[key])
                        -- Preserve retryability if a later write fails.
                        saved.applied[key] = frame:GetAttribute(key)
                    end
                end
                frame:SetAttribute("FrameSortHasSorted", nil)
                frame:SetAttribute("FrameSortPreviousSortMethod", nil)
                frame:SetAttribute("FrameSortPreviousGroupFilter", nil)
                frame:SetAttribute("FrameSortPreviousNameList", nil)
                return not not matches
            end)
            if ok then
                ownedHeaders[frame] = nil
                changed = result or changed
            else
                InvalidateFailedLayout()
                fsLog:Error("Unable to restore name list: %s", tostring(result))
            end
        end
    end
    return changed
end

---@param provider FrameProvider?
---@return boolean
function M:TrySort(provider)
    if wow.InCombatLockdown() then
        fsLog:Error("Cannot run non-combat sorting module during combat.")
        return false
    end

    local sorted = false
    local friendlyEnabled, _, _, _ = fsCompare:FriendlySortMode()
    local enemyEnabled, _, _ = fsCompare:EnemySortMode()
    local providers = (provider and { provider }) or fsProviders:EnabledNotSelfManaged() or {}

    -- A disabled integration may disappear from EnabledNotSelfManaged(),
    -- including after a combat-deferred full pass. Restore tracked ownership
    -- independently of the currently enumerated containers.
    local friendlyOwnedElsewhere = friendlyEnabled or addon.WoW.SortGroupActive()
    sorted = RestoreAnchors(provider, friendlyOwnedElsewhere, enemyEnabled)
    sorted = RestoreDecorations(provider, friendlyOwnedElsewhere, enemyEnabled) or sorted
    sorted = RestoreNameLists(provider, friendlyOwnedElsewhere, enemyEnabled) or sorted
    if not enemyEnabled then
        sorted = ClearSorting(providers, friendlyOwnedElsewhere, enemyEnabled) or sorted
    end
    if provider and not CanSortProvider(provider) then return sorted end

    if not friendlyEnabled and not enemyEnabled then
        return sorted
    end

    local function SortProvider(p)
        if not CanSortProvider(p) then return end
        local start = wow.GetTimePreciseSec()

        local providerContainers = p.Containers and p:Containers() or nil
        providerContainers = providerContainers or {}

        local containers = fsEnumerable
            :From(providerContainers)
            :Where(function(container)
                if type(container) ~= "table" or not container.Frame or fsFrame:IsForbidden(container.Frame) then
                    return false
                end

                if (container.Type == fsFrame.ContainerType.Party or container.Type == fsFrame.ContainerType.Raid) and not friendlyEnabled then
                    return false
                end

                if container.Type == fsFrame.ContainerType.EnemyArena and not enemyEnabled then
                    return false
                end

                if container.EnableInBattlegrounds ~= nil and not container.EnableInBattlegrounds and wowEx.IsInstanceBattleground() then
                    return false
                end

                if type(container.Frame.IsVisible) ~= "function" then
                    fsLog:WarnOnce("Invalid container frame for provider %s.", ProviderName(p))
                    return false
                end

                if not container.Frame:IsVisible() then
                    fsLog:Debug("Container %s is not visible so not sorting it.", container.Frame:GetName() or "nil")
                    return false
                end

                return true
            end)
            :ToTable()

        local providerSorted = false
        for _, container in ipairs(containers) do
            local containerSorted

            activeContainer, activeProvider = container, p
            local ok, result = pcall(function()
                if container.IsGrouped and container:IsGrouped() then
                    return TrySortContainerGroups(container)
                end
                return TrySortContainer(container)
            end)
            activeContainer, activeProvider = nil, nil
            if not ok then
                InvalidateFailedLayout()
                fsLog:Error("Container sorting failed: %s", tostring(result))
                containerSorted = false
            else containerSorted = result end

            providerSorted = providerSorted or containerSorted
            sorted = sorted or containerSorted

            fsLog:Debug("Container %s for provider %s was %s.", container.Frame:GetName() or "nil", ProviderName(p), containerSorted and "sorted" or "not sorted")
        end

        sorted = sorted or providerSorted

        local stop = wow.GetTimePreciseSec()
        if #containers > 0 then
            fsLog:Debug("Sort for %s took %fms, result: %s.", ProviderName(p), (stop - start) * 1000, providerSorted and "sorted" or "not sorted")
        end
    end

    for _, p in ipairs(providers) do
        local ok, err = pcall(SortProvider, p)
        activeContainer, activeProvider = nil, nil
        if not ok then
            InvalidateFailedLayout()
            fsLog:Error("Provider %s sorting failed: %s", ProviderName(p), tostring(err))
        end
    end
    return sorted
end
