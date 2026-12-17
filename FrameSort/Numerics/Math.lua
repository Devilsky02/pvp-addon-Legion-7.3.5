---@type string, Addon
local _, addon = ...
local fsLog = addon.Logging.Log
---@class Math
local M = {}
addon.Numerics.Math = M

---Rounds a number to the specified number of decimal places
---@param number number the number to round
---@param decimalPlaces number? the number of decimal places
---@return number
function M:Round(number, decimalPlaces)
    if type(number) ~= "number" or number ~= number or math.abs(number) == math.huge then
        fsLog:Error("Math:Round() - number must be finite.")
        return 0
    end
    if decimalPlaces == nil then decimalPlaces = 0 end
    if type(decimalPlaces) ~= "number" or decimalPlaces ~= decimalPlaces
        or decimalPlaces < -308 or decimalPlaces > 308 or decimalPlaces ~= math.floor(decimalPlaces) then
        fsLog:Error("Math:Round() - invalid decimal places.")
        return number
    end

    local mult = 10 ^ decimalPlaces
    local scaled = number * mult
    if math.abs(scaled) == math.huge then return number end
    local rounded = math.floor(scaled + 0.5) / mult
    if math.abs(rounded) == math.huge then return number end
    return rounded
end
