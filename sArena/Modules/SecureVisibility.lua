-- Legion: show a late arena opponent via secure conditional, never hide a
-- previously shown opponent on temporary loss of unit (stealth/range).
local driver
local registered, bound = {}, {}
function sArenaMixin:PrepareSecureVisibility()
    if InCombatLockdown() then return false end
    local inArena=select(2,IsInInstance())=="arena"
    if type(SecureHandlerSetFrameRef)~="function" or type(RegisterStateDriver)~="function" then return false end
    if not driver then
        driver=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
        driver:SetAttribute("ArenaActive",false)
    end
    -- Keep the partial driver inactive until every opponent has a handler.
    -- A later world entry or combat end may complete a failed registration.
    local complete=true
    -- Disable the handler before changing any frame references. A registered
    -- condition belongs to its slot, but the referenced frame may be replaced.
    driver:SetAttribute("ArenaActive",false)
    for i=1,3 do
        local frame=self["arena"..i]
        if not frame then
            complete=false
        elseif not registered[i] or bound[i]~=frame then
            local ok, err=pcall(function()
                if bound[i]~=frame then
                    SecureHandlerSetFrameRef(driver,"Arena"..i,frame)
                    bound[i]=frame
                end
                if not registered[i] then
                    driver:SetAttribute("_onstate-opponent"..i,[[
                        if newstate=="show" and self:GetAttribute("ArenaActive") then
                            local f=self:GetFrameRef("Arena]]..i..[[")
                            if f and f:IsProtected() and not f:IsShown() then f:Show() end
                        end
                    ]])
                    RegisterStateDriver(driver,"opponent"..i,"[combat,@arena"..i..",exists] show; hold")
                    registered[i]=true
                end
            end)
            if not ok then
                complete=false
                local handler=type(geterrorhandler)=="function" and geterrorhandler()
                if type(handler)=="function" then pcall(handler,err) end
            end
        end
    end
    driver:SetAttribute("ArenaActive",complete and inArena)
    return complete
end
