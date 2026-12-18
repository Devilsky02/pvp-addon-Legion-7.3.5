-- Legion adaptation of the supplied RoundSwipe. Native cooldown remains visible for numbers.
local addonName, ns = ...
local R = {}; ns.RoundSwipe = R
local active = {}
local elapsed = 0
local driver = CreateFrame("Frame", nil, UIParent); driver:Hide()
local prefix = "Interface\\AddOns\\"..addonName.."\\Media\\RoundSwipe"
local function stop(frame)
    active[frame] = nil
    if frame.roundSwipe and frame.roundSwipe:IsShown() then frame.roundSwipe:Hide() end
    if not next(active) then
        elapsed = 0
        if driver:IsShown() then driver:Hide() end
    end
end
local function paint(frame, now)
    local expires, duration = frame.cdExpires, frame.cdDuration
    if not frame.roundPortrait or not frame.roundSwipe or not frame:IsVisible() or not frame.cooldown:IsShown() or
        type(expires) ~= "number" or type(duration) ~= "number" or expires ~= expires or duration ~= duration or expires == math.huge or expires == -math.huge or duration == math.huge or duration == -math.huge or duration <= 0 or expires <= now then stop(frame); return end
    local step = math.max(1, math.min(120, math.ceil((expires-now)/duration*120)))
    local tex = frame.roundSwipe
    if frame.bdRoundStep ~= step then
        local index = step-1
        local page, cell = math.floor(index/64)+1, index%64
        local x,y = (cell%8)*64, math.floor(cell/8)*64
        if frame.bdRoundPage ~= page then tex:SetTexture(prefix..page..".tga"); frame.bdRoundPage = page end
        tex:SetTexCoord((x+1.5)/512,(x+62.5)/512,(y+1.5)/512,(y+62.5)/512)
        frame.bdRoundStep = step
    end
    if not tex:IsShown() then tex:Show() end
    active[frame] = true
end
function R.SetMode(frame, round)
    frame.roundPortrait = not not round
    local cd = frame.cooldown
    if round then
        local state = frame.bdPortraitArtState
        local tex = state and state.swipe or (not state and frame.bdLocalRoundSwipe)
        if not tex then
            if state then
                tex = state.owner:CreateTexture(nil, state.layer, nil, state.swipeSub)
                state.swipe = tex
            else
                tex = frame:CreateTexture(nil,"OVERLAY",nil,2)
                frame.bdLocalRoundSwipe = tex
            end
            tex:SetAlpha(.6); tex:Hide()
        end
        if frame.roundSwipe ~= tex then
            if frame.roundSwipe then frame.roundSwipe:Hide() end
            frame.roundSwipe = tex
            frame.bdRoundStep, frame.bdRoundPage = nil, nil
        end
        tex:ClearAllPoints()
        tex:SetAllPoints(frame.bdPortraitArt or frame)
        if state then tex:SetDrawLayer(state.layer, state.swipeSub) end
        -- SetDrawSwipe suppresses only the spiral. Transparent fallback for older client builds.
        if cd.SetDrawSwipe then cd:SetDrawSwipe(false) end
        if cd.SetSwipeTexture then cd:SetSwipeTexture(prefix.."Empty.tga") end
        if cd.SetSwipeColor then cd:SetSwipeColor(0,0,0,0) end
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        if cd.SetDrawBling then cd:SetDrawBling(false) end
    else
        stop(frame)
        if cd.SetDrawSwipe then cd:SetDrawSwipe(true) end
        if cd.SetSwipeTexture then cd:SetSwipeTexture("Interface\\Buttons\\WHITE8X8") end
        if cd.SetSwipeColor then cd:SetSwipeColor(0,0,0,.6) end
    end
end
function R.Update(frame)
    if not frame.roundPortrait or not frame.roundSwipe then stop(frame); return end
    paint(frame,GetTime())
    if active[frame] and not driver:IsShown() then elapsed = 0; driver:Show() end
end
R.Stop = stop
driver:SetScript("OnUpdate",function(_,dt)
    elapsed = elapsed + dt; if elapsed < 1/30 then return end; elapsed=0
    local now = GetTime(); for frame in pairs(active) do paint(frame,now) end
end)
