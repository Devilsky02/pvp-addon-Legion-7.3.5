---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local wowEx = addon.WoW.WowEx
local capabilities = addon.WoW.Capabilities
local fsEnumerable = addon.Collections.Enumerable
local fsUnit = addon.WoW.Unit
local fsInspector = addon.Modules.Inspector
local fsLog = addon.Logging.Log
---@class MacroParser
local M = {}
addon.Modules.Macro.Parser = M
local skipSelector = "x"
-- string split on non-alpha numberic
local splitOn = "([%w]+)"
---Returns the start and end index of the nth target selector, e.g. raid1, player, placeholder, target=player
---@param str string
---@param occurrence number? the nth occurrence to find
---@return number? start, number? end
local function NthSelector(str, occurrence)
    local offset, n = 1, 0
    for line in (str .. "\n"):gmatch("([^\n]*)\n") do
        if line:match("^%s*/") or line:lower():match("^%s*#showtooltip%s") or line:lower():match("^%s*#show%s") then
            local from = 1
            while true do
                local first, last = line:find("%b[]", from)
                if not first then break end
                local conditions = line:sub(first + 1, last - 1)
                local pos = 1
                while pos <= #conditions do
                    local a, b = conditions:find("[^,]+", pos)
                    if not a then break end
                    local part = conditions:sub(a, b)
                    local prefix, token = part:match("^(%s*@)([^%s,%]]+)%s*$")
                    if not prefix then prefix, token = part:match("^(%s*[Tt][Aa][Rr][Gg][Ee][Tt]%s*=%s*)([^%s,%]]+)%s*$") end
                    if token then
                        n = n + 1
                        if n == occurrence then
                            local p = offset + first + a - 1 + #prefix
                            return p, p + #token - 1
                        end
                    end
                    pos = b + 1
                end
                from = last + 1
            end
        end
        offset = offset + #line + 1
    end
end

---Replaces the nth occurrence of an unit token with the specified unit
---@param body string
---@param unit string
---@param occurrence number the nth selector to replace
---@return string? the new body text, or nil if invalid
local function ReplaceSelector(body, unit, occurrence)
    local startPos, endPos = NthSelector(body, occurrence)
    if not startPos or not endPos then
        return nil
    end
    if startPos < 1 or endPos > #body then
        return nil
    end

    return string.sub(body, 1, startPos - 1) .. unit .. string.sub(body, endPos + 1)
end

local function GetHeader(body)
    if type(body) ~= "string" then return nil end
    for line in (body .. "\n"):gmatch("([^\n]*)\n") do
        local command, args = line:match("^%s*#([%a]+)%s+(.+)%s*$")
        if not command then command = line:match("^%s*#([%a]+)%s*$"); args = "" end
        if command then
            command = command:lower()
            if command == "fs" or command == "framesort" then return args end
        end
    end
end

local function GetSelectors(body)
    local selectors = {}
    local header = GetHeader(body)
    if header then
        for match in header:gmatch(splitOn) do selectors[#selectors + 1] = match end
    end
    return selectors
end

function M:UnitForSelector(selector, friendlyUnits, enemyUnits)
    if type(selector) ~= "string" then return "none" end
    friendlyUnits, enemyUnits = friendlyUnits or {}, enemyUnits or {}
    local lowercase = string.lower(selector)

    -- tanktarget, healertarget, etc
    local withoutTarget = lowercase:match("^(.+)target$") or lowercase:match("^(.+)tg$")
    if withoutTarget then

        local unit = M:UnitForSelector(withoutTarget, friendlyUnits, enemyUnits)

        if unit and unit ~= "none" then
            unit = unit .. "target"
        end

        return unit
    end

    -- extract the frame number
    local number = tonumber(string.match(selector, "%d+")) or 1
    -- drop the number and make it case insensitive
    local type = string.gsub(lowercase, "%d+", "")

    -- bottom frame minus X
    if type == "bfm" then
        return friendlyUnits[#friendlyUnits - number] or "none"
    end

    -- bottom frame
    if type == "bottomframe" or type == "bf" then
        return friendlyUnits[#friendlyUnits] or "none"
    end

    -- enemy pet frame
    if type == "enemyframepet" or type == "efp" then
        local player = enemyUnits[number] or "none"
        return fsUnit:PetFor(player, true)
    end

    -- enemy frame
    if type == "enemyframe" or type == "ef" then
        return enemyUnits[number] or "none"
    end

    -- pet frame
    if type == "framepet" or type == "fp" then
        local player = friendlyUnits[number] or "none"
        return fsUnit:PetFor(player)
    end

    -- frame
    if type == "frame" or type == "f" then
        return friendlyUnits[number] or "none"
    end

    -- other dps
    if type == "otherdps" or type == "od" then
        if not capabilities.HasRoleAssignments() then
            return "none"
        end

        return fsEnumerable:From(friendlyUnits):Nth(number or 1, function(x)
            return wowEx.UnitGroupRolesAssignedSafe(x) == wowEx.Role.Dps and not wow.UnitIsUnit(x, "player")
        end) or "none"
    end

    local enemyTank = type == "enemytank" or type == "et"
    local enemyHealer = type == "enemyhealer" or type == "eh"
    local enemyDps = type == "enemydps" or type == "ed"

    -- enemy arena
    if enemyTank or enemyHealer or enemyDps then
        if not capabilities.HasSpecializations() then
            return "none"
        end

        if not enemyUnits then
            fsLog:Bug("EnemyUnits must not be nil.")
            return "none"
        end

        if #enemyUnits == 0 then
            return "none"
        end

        return fsEnumerable:From(enemyUnits):Nth(number or 1, function(x)
            local specId = fsInspector:EnemyUnitSpec(x)

            if not specId then
                return false
            end

            local _, _, _, _, role, _, _ = wow.GetSpecializationInfoByID(specId)
            return (enemyTank and role == wowEx.Role.Tank) or (enemyHealer and role == wowEx.Role.Healer) or (enemyDps and role == wowEx.Role.Dps)
        end) or "none"
    end

    -- role
    local tank = type == "tank" or type == "t"
    local healer = type == "healer" or type == "h"
    local dps = type == "dps" or type == "d"

    if tank or healer or dps then
        if not capabilities.HasRoleAssignments() then
            return "none"
        end

        return fsEnumerable:From(friendlyUnits):Nth(number or 1, function(x)
            local role = wowEx.UnitGroupRolesAssignedSafe(x)
            return (tank and role == wowEx.Role.Tank) or (healer and role == wowEx.Role.Healer) or (dps and role == wowEx.Role.Dps)
        end) or "none"
    end

    return selector
end

-- Classify positional selectors independently for each side. The macro text
-- cannot be edited during lockdown. Unknown selectors remain conservative.
local friendlySelectors = {bfm=true,bottomframe=true,bf=true,framepet=true,fp=true,frame=true,f=true,otherdps=true,od=true,tank=true,t=true,healer=true,h=true,dps=true,d=true}
local enemySelectors = {enemyframepet=true,efp=true,enemyframe=true,ef=true,enemytank=true,et=true,enemyhealer=true,eh=true,enemydps=true,ed=true}
function M:CombatDependencies(body)
    local friendly, enemy = false, false
    for _,selector in ipairs(GetSelectors(body)) do
        local kind = selector:lower()
        if kind ~= skipSelector then
            while true do
                local base = kind:match("^(.+)target$") or kind:match("^(.+)tg$")
                if not base then break end
                kind = base
            end
            kind = kind:gsub("%d+", "")
            if friendlySelectors[kind] then friendly = true
            elseif enemySelectors[kind] then enemy = true
            else friendly, enemy = true, true end
        end
    end
    return friendly, enemy
end

function M:IsFrameSortMacro(body)
    return GetHeader(body) ~= nil
end

---Returns a copy of the macro body with the new unit inserted.
---@param body string the current macro body.
---@param friendlyUnits string[] sorted friendly unit ids.
---@param enemyUnits string[] sorted enemy unit ids.
---@return string? the new macro body, or nil if invalid
function M:GetNewBody(body, friendlyUnits, enemyUnits)
    if not body then
        fsLog:Error("Parser:GetNewBody() - body must not be nil.")
        return nil
    end

    if not friendlyUnits then
        fsLog:Error("Parser:GetNewBody() - friendlyUnits must not be nil.")
        return body
    end

    if not enemyUnits then
        fsLog:Error("Parser:GetNewBody() - enemyUnits must not be nil.")
        return body
    end

    local newBody = body
    local selectors = GetSelectors(body)

    for i, selector in ipairs(selectors) do
        -- Validate skipped positions too: the header describes actual
        -- selector occurrences, not optional replacements.
        if not NthSelector(newBody, i) then return nil end
        if string.lower(selector) ~= skipSelector then
            local unit = M:UnitForSelector(selector, friendlyUnits, enemyUnits)
            if type(unit) ~= "string" or unit == "" then return nil end
            local tmp = ReplaceSelector(newBody, unit, i)
            if not tmp then return nil end
            newBody = tmp
        end
    end

    return newBody
end
