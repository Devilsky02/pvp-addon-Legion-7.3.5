-- $Id: ATTPrivateLibStub.lua 103 2014-10-16 03:02:50Z mikk $
-- ATTPrivateLibStub is a simple versioning stub meant for use in Libraries.  http://www.wowace.com/addons/libstub/ for more info
-- ATTPrivateLibStub is hereby placed in the Public Domain
-- Credits: Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke
local LIBSTUB_MAJOR, LIBSTUB_MINOR = "ATTPrivateLibStub", 4
local stub = _G[LIBSTUB_MAJOR]
local function Finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

if type(stub) ~= "table" or not Finite(stub.minor) or stub.minor < LIBSTUB_MINOR
    or type(stub.libs) ~= "table" or type(stub.minors) ~= "table"
    or type(stub.NewLibrary) ~= "function" or type(stub.GetLibrary) ~= "function"
    or type(stub.IterateLibraries) ~= "function" then
    stub = type(stub) == "table" and stub or {}
    stub.libs = type(stub.libs) == "table" and stub.libs or {}
    stub.minors = type(stub.minors) == "table" and stub.minors or {}
    _G[LIBSTUB_MAJOR] = stub
    stub.minor = LIBSTUB_MINOR

    function stub:NewLibrary(major, minor)
        assert(type(major) == "string", "Bad argument #2 to NewLibrary (string expected)")
        if type(minor) == "string" then minor = tonumber(string.match(minor, "%d+")) end
        assert(Finite(minor), "Minor version must be a finite number or contain a number.")
        local oldminor = self.minors[major]
        local lib = self.libs[major]
        if not Finite(oldminor) then oldminor = nil end
        if type(lib) ~= "table" then lib, oldminor = {}, nil end
        if oldminor and oldminor >= minor then return nil end
        self.minors[major], self.libs[major] = minor, lib
        return lib, oldminor
    end

    function stub:GetLibrary(major, silent)
        local lib = self.libs[major]
        if type(lib) ~= "table" then
            if not silent then error(("Cannot find a library instance of %q."):format(tostring(major)), 2) end
            return nil
        end
        local minor = self.minors[major]
        return lib, Finite(minor) and minor or nil
    end

    function stub:IterateLibraries() return pairs(self.libs) end
    setmetatable(stub, { __call = stub.GetLibrary })
end
