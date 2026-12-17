-- Legion: show a late arena opponent via secure conditional, never hide a
-- previously shown opponent on temporary loss of unit (stealth/range).
local driver
function sArenaMixin:PrepareSecureVisibility()
    if InCombatLockdown() then return end
    local inArena=select(2,IsInInstance())=="arena"
    if not driver then
        driver=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
        driver:SetAttribute("ArenaActive",false)
        for i=1,3 do
            SecureHandlerSetFrameRef(driver,"Arena"..i,self["arena"..i])
            driver:SetAttribute("_onstate-opponent"..i,[[
                if newstate=="show" and self:GetAttribute("ArenaActive") then
                    local f=self:GetFrameRef("Arena]]..i..[[")
                    if f and f:IsProtected() and not f:IsShown() then f:Show() end
                end
            ]])
            RegisterStateDriver(driver,"opponent"..i,"[combat,@arena"..i..",exists] show; hold")
        end
    end
    driver:SetAttribute("ArenaActive",inArena)
end
