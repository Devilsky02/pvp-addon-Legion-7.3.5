-- Repair invalid saved settings while preserving valid user values and unknown keys.
local function Repair(target, defaults)
    for key, default in pairs(defaults) do
        local value = target[key]
        if type(default) == "table" then
            if type(value) ~= "table" then target[key] = {}; value = target[key] end
            Repair(value, default)
        elseif type(default) == "number" then
            if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge
                or ((key == "posX" or key == "posY") and math.abs(value) > 100000)
                or (key == "growthDirection" and (value < 1 or value > 4 or value % 1 ~= 0))
                or (key == "scale" and (value < 0.1 or value > 5))
                or ((key == "width" or key == "height" or key == "size" or key == "fontSize" or key == "classIconFontSize" or key == "powerBarHeight") and (value <= 0 or value > 1000))
                or ((key == "spacing" or key == "borderSize") and (value < 0 or value > 1000)) then
                target[key] = default
            end
        elseif type(value) ~= type(default) then target[key] = default end
    end
end
function sArenaMixin:ValidateProfile(profile)
    Repair(profile, self.defaultSettings.profile)
    local mode = profile.portraitAuraMode
    if mode ~= "all" and mode ~= "cc" and mode ~= "off" and mode ~= "auto" then profile.portraitAuraMode = "auto" end
    if not self.layouts[profile.currentLayout] then profile.currentLayout = self.defaultSettings.profile.currentLayout end
    local x = profile.layoutSettings.Xaryu
    if x then
        x.width = math.max(40, math.min(400, x.width))
        x.height = math.max(8, math.min(100, x.height))
        x.width = math.max(x.width, x.height + 8)
        x.powerBarHeight = math.max(1, math.min(50, x.powerBarHeight, x.height - 5))
    end
end
