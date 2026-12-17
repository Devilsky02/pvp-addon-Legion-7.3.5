---@type string, Addon
local _, addon = ...
local wow = addon.WoW.Api
local capabilities = addon.WoW.Capabilities
local fsLog = addon.Logging.Log
local mockInInstance, mockInstanceType

local expansionNames = {
    [0] = "Classic",
    [1] = "The Burning Crusade",
    [2] = "Wrath of the Lich King",
    [3] = "Cataclysm",
    [4] = "Mists of Pandaria",
    [5] = "Warlords of Draenor",
    [6] = "Legion",
    [7] = "Battle for Azeroth",
    [8] = "Shadowlands",
    [9] = "Dragonflight",
    [10] = "The War Within",
    [11] = "Midnight",
}

---@class WowEx
local M = {
    Role = {
        None = "NONE",
        Tank = "TANK",
        Healer = "HEALER",
        Dps = "DAMAGER",
    },
}
addon.WoW.WowEx = M

M.IsInInstance = function()
    local inInstance, instanceType

    if mockInInstance ~= nil and mockInstanceType ~= nil then
        inInstance = mockInInstance
        instanceType = mockInstanceType
    else
        inInstance, instanceType = wow.IsInInstance()
    end

    return inInstance, instanceType
end

---Pretend we're in an instance for testing purposes.
M.MockInstance = function(inInstance, instanceType)
    mockInInstance = inInstance
    mockInstanceType = instanceType
end

---Clears the current mocked instance.
M.ClearMockInstance = function()
    mockInInstance = nil
    mockInstanceType = nil
end

---@return boolean
M.IsInstanceArena = function()
    local inInstance, instanceType = M.IsInInstance()

    if not inInstance then
        return false
    end

    return instanceType == "arena"
end

---@return boolean
M.IsInstanceBattleground = function()
    local inInstance, instanceType = M.IsInInstance()
    local isBg = inInstance and instanceType == "pvp"

    if isBg then
        return true
    end

    if type(wow.C_PvP) == "table" and type(wow.C_PvP.IsBattleground) == "function" then
        return wow.C_PvP.IsBattleground()
    end

    return false
end

---@return boolean
M.IsInstanceBrawl = function()
    local inInstance, _ = M.IsInInstance()

    if not inInstance then
        return false
    end

    if type(wow.C_PvP) == "table" and type(wow.C_PvP.IsInBrawl) == "function" then
        return wow.C_PvP.IsInBrawl()
    end

    return false
end

local function ValidInteger(value, minimum, maximum)
    return type(value) == "number" and value == value and value >= minimum and value <= maximum
        and value == math.floor(value)
end

local function ValidSpec(value)
    return not wow.issecretvalue(value) and ValidInteger(value, 1, 2147483647)
end

---@return number
M.ArenaOpponentsCount = function()
    if not M.IsInstanceArena() then return 0 end
    -- prefer GetNumArenaOpponentSpecs as it seems reliable
    if capabilities.HasSpecializations() and capabilities.HasEnemySpecSupport() and type(wow.GetNumArenaOpponentSpecs) == "function" then
        local specCount = wow.GetNumArenaOpponentSpecs()

        -- a bot arena hands back no specs at all
        if ValidInteger(specCount, 1, 5) then
            return specCount
        end
    end

    if type(wow.GetNumArenaOpponents) == "function" then
        -- GetNumArenaOpponents sometimes lies and returns a greater number
        -- e.g. reports 4 enemies in 3v3
        -- seems to be related to pet classes where ally pets are classified as enemies for a split second
        local enemyCount = wow.GetNumArenaOpponents()
        if not ValidInteger(enemyCount, 0, 40) then return 0 end
        enemyCount = math.min(enemyCount, 5)

        -- compare our friendly group size to get a somewhat reasonable guestimate
        local allyCount = addon.WoW.WowEx.GroupMembersCount()

        -- clamping against a group size of zero would report an empty enemy team
        if allyCount == 0 then
            return enemyCount
        end

        return math.min(allyCount, enemyCount)
    end

    return 0
end

---@return number
M.GroupMembersCount = function()
    if type(wow.GetNumGroupMembers) == "function" then
        local count = wow.GetNumGroupMembers()
        return ValidInteger(count, 0, 40) and count or 0
    end

    if type(wow.GetNumRaidMembers) == "function" then
        local count = wow.GetNumRaidMembers()
        if ValidInteger(count, 1, 40) then return count end
    end

    if type(wow.GetNumPartyMembers) == "function" then
        local count = wow.GetNumPartyMembers()
        -- Legacy GetNumPartyMembers excludes the player.
        if ValidInteger(count, 1, 4) then return count + 1 end
    end
    return 0
end

---Wraps GetArenaOpponentSpec() and returns nil instead of 0 or a secret
---@param id number
---@return number|nil
M.GetArenaOpponentSpecSafe = function(id)
    if not ValidInteger(id, 1, 5) then
        fsLog:Error("WowEx:GetArenaOpponentSpecSafe() - id must be a number, instead received %s.", type(id))
        return nil
    end

    if type(wow.GetArenaOpponentSpec) ~= "function" then
        return nil
    end

    local spec = wow.GetArenaOpponentSpec(id)

    -- a secret is dropped here rather than passed on: comparing one errors, so a caller could
    -- never tell it apart from a real spec id, nor cache it without moving the error
    if not ValidSpec(spec) then
        return nil
    end

    return spec
end

---Wraps GetInspectSpecialization() and returns nil instead of 0 or a secret
---@param unit string
---@return number|nil
M.GetInspectSpecializationSafe = function(unit)
    if type(unit) ~= "string" then
        fsLog:Error("WowEx:GetInspectSpecializationSafe() - unit must be a string, instead received %s.", type(unit))
        return nil
    end

    if type(wow.GetInspectSpecialization) ~= "function" then
        return nil
    end

    local spec = wow.GetInspectSpecialization(unit)

    -- a unit the client will not let an addon identify answers with a secret spec, and a
    -- mouseover of a stranger is the everyday way to get one; see GetArenaOpponentSpecSafe
    if not ValidSpec(spec) then
        return nil
    end

    return spec
end

---Wraps UnitGroupRolesAssigned() and returns nil instead of a secret role.
---@param unit string
---@return string|nil
M.UnitGroupRolesAssignedSafe = function(unit)
    if type(unit) ~= "string" then
        fsLog:Error("WowEx:UnitGroupRolesAssignedSafe() - unit must be a string, instead received %s.", type(unit))
        return nil
    end

    if type(wow.UnitGroupRolesAssigned) ~= "function" then
        return nil
    end

    local role = wow.UnitGroupRolesAssigned(unit)

    -- once we've tainted execution the client answers with a secret role, and comparing
    -- one errors, so it's dropped here; see GetArenaOpponentSpecSafe
    if wow.issecretvalue(role) or (role ~= M.Role.None and role ~= M.Role.Tank
        and role ~= M.Role.Healer and role ~= M.Role.Dps) then
        return nil
    end

    return role
end

---Wraps UnitGUID() so a player/pet name argument returns nil instead of erroring.
---@param unit string
---@return string|nil
M.UnitGUIDSafe = function(unit)
    if type(unit) ~= "string" then
        return nil
    end

    -- since Midnight, UnitGUID() errors instead of returning nil when passed a
    -- player/pet name rather than a unit token (e.g. a hooked NotifyInspect call)
    local ok, guid = pcall(wow.UnitGUID, unit)

    if not ok or wow.issecretvalue(guid) or type(guid) ~= "string" or guid == "" then
        return nil
    end

    return guid
end

M.IsAddOnEnabled = function(addonName)
    return wow.GetAddOnEnableState(addonName, wow.UnitName("player")) == 2
end

---Returns the current expansion name and build version.
---@return string expansionName
---@return string buildVersion
M.ExpansionAndBuildInfo = function()
    local buildVersion = "Unknown"

    if wow.GetBuildInfo then
        local version, _, _, _ = wow.GetBuildInfo()
        buildVersion = version or buildVersion
    end

    if buildVersion:match("^7%.3") then return "Legion", buildVersion end
    if LE_EXPANSION_LEVEL_CURRENT == nil then
        return "Unknown", buildVersion
    end

    local expansionName = expansionNames[LE_EXPANSION_LEVEL_CURRENT] or "Unknown"
    return expansionName, buildVersion
end

---Returns true if main tank and assist frames are enabled.
---@return boolean
M.BooleanSetting = function(value)
    return value == true or value == 1 or value == "1" or value == "true"
end

M.MainTankAndAssistEnabled = function()
    return wow.GetCVarBool("raidOptionDisplayMainTankAndAssist") or false
end
