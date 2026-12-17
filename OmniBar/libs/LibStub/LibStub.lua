-- OmniBarCompatLibStub is a simple versioning stub meant for use in Libraries.  http://www.wowace.com/wiki/OmniBarCompatLibStub for more info
-- OmniBarCompatLibStub is hereby placed in the Public Domain Credits: Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke
local LIBSTUB_MAJOR, LIBSTUB_MINOR = "OmniBarCompatLibStub", 3  -- NEVER MAKE THIS AN SVN REVISION! IT NEEDS TO BE USABLE IN ALL REPOS!
local OmniBarCompatLibStub = _G[LIBSTUB_MAJOR]

if type(OmniBarCompatLibStub) ~= "table" or type(OmniBarCompatLibStub.minor) ~= "number" or OmniBarCompatLibStub.minor < LIBSTUB_MINOR or type(OmniBarCompatLibStub.libs) ~= "table" or type(OmniBarCompatLibStub.minors) ~= "table" then
	OmniBarCompatLibStub = type(OmniBarCompatLibStub) == "table" and OmniBarCompatLibStub or {}
    OmniBarCompatLibStub.libs = type(OmniBarCompatLibStub.libs) == "table" and OmniBarCompatLibStub.libs or {}
    OmniBarCompatLibStub.minors = type(OmniBarCompatLibStub.minors) == "table" and OmniBarCompatLibStub.minors or {}
	_G[LIBSTUB_MAJOR] = OmniBarCompatLibStub
	OmniBarCompatLibStub.minor = LIBSTUB_MINOR

	function OmniBarCompatLibStub:NewLibrary(major, minor)
		assert(type(major) == "string", "Bad argument #2 to `NewLibrary' (string expected)")
		minor = assert((type(minor) == "number" and minor or (type(minor) == "string" and tonumber(string.match(minor, "%d+")))), "Minor version must either be a number or contain a number.")

		local oldminor = self.minors[major]
		if type(oldminor)=="number" and oldminor >= minor and type(self.libs[major])=="table" then return nil end
		self.minors[major], self.libs[major] = minor, type(self.libs[major])=="table" and self.libs[major] or {}
		return self.libs[major], oldminor
	end

	function OmniBarCompatLibStub:GetLibrary(major, silent)
		if not self.libs[major] and not silent then
			error(("Cannot find a library instance of %q."):format(tostring(major)), 2)
		end
		return self.libs[major], self.minors[major]
	end

	function OmniBarCompatLibStub:IterateLibraries() return pairs(self.libs) end
	setmetatable(OmniBarCompatLibStub, { __call = OmniBarCompatLibStub.GetLibrary })
end
