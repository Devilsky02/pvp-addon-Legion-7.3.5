-- UwowCompatLibStub is a simple versioning stub meant for use in Libraries.  http://www.wowace.com/wiki/UwowCompatLibStub for more info
-- UwowCompatLibStub is hereby placed in the Public Domain Credits: Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke
local LIBSTUB_MAJOR, LIBSTUB_MINOR = "UwowCompatLibStub", 3  -- NEVER MAKE THIS AN SVN REVISION! IT NEEDS TO BE USABLE IN ALL REPOS!
local UwowCompatLibStub = _G[LIBSTUB_MAJOR]

if type(UwowCompatLibStub) ~= "table" or type(UwowCompatLibStub.minor) ~= "number" or UwowCompatLibStub.minor < LIBSTUB_MINOR or type(UwowCompatLibStub.libs) ~= "table" or type(UwowCompatLibStub.minors) ~= "table" then
	UwowCompatLibStub = type(UwowCompatLibStub) == "table" and UwowCompatLibStub or {}
    UwowCompatLibStub.libs = type(UwowCompatLibStub.libs) == "table" and UwowCompatLibStub.libs or {}
    UwowCompatLibStub.minors = type(UwowCompatLibStub.minors) == "table" and UwowCompatLibStub.minors or {}
	_G[LIBSTUB_MAJOR] = UwowCompatLibStub
	UwowCompatLibStub.minor = LIBSTUB_MINOR

	function UwowCompatLibStub:NewLibrary(major, minor)
		assert(type(major) == "string", "Bad argument #2 to `NewLibrary' (string expected)")
		minor = assert((type(minor) == "number" and minor or (type(minor) == "string" and tonumber(string.match(minor, "%d+")))), "Minor version must either be a number or contain a number.")

		local oldminor = self.minors[major]
		if type(oldminor)=="number" and oldminor >= minor and type(self.libs[major])=="table" then return nil end
		self.minors[major], self.libs[major] = minor, type(self.libs[major])=="table" and self.libs[major] or {}
		return self.libs[major], oldminor
	end

	function UwowCompatLibStub:GetLibrary(major, silent)
		if not self.libs[major] and not silent then
			error(("Cannot find a library instance of %q."):format(tostring(major)), 2)
		end
		return self.libs[major], self.minors[major]
	end

	function UwowCompatLibStub:IterateLibraries() return pairs(self.libs) end
	setmetatable(UwowCompatLibStub, { __call = UwowCompatLibStub.GetLibrary })
end
