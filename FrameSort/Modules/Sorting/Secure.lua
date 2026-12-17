---@type string, Addon
local _, addon = ...
local M = addon.Modules.Sorting.Secure

---@param provider FrameProvider?
---@return boolean
function M:TrySort(provider)
    return M.NoCombat:TrySort(provider)
end

function M:Init()
    local ok, err = pcall(M.InCombat.Init, M.InCombat)
    if not ok then addon.Logging.Log:Error("SecureInCombat init failed: %s", tostring(err)) end
end
