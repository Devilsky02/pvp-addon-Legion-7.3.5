-- sArenaLegionLibStub is a simple versioning stub meant for use in Libraries.  http://www.wowace.com/wiki/sArenaLegionLibStub for more info
-- sArenaLegionLibStub is hereby placed in the Public Domain Credits: Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke
local LIBSTUB_MAJOR, LIBSTUB_MINOR = "sArenaLegionLibStub", 2  -- NEVER MAKE THIS AN SVN REVISION! IT NEEDS TO BE USABLE IN ALL REPOS!
local sArenaLegionLibStub = _G[LIBSTUB_MAJOR]

if not sArenaLegionLibStub or sArenaLegionLibStub.minor < LIBSTUB_MINOR then
	sArenaLegionLibStub = sArenaLegionLibStub or {libs = {}, minors = {} }
	_G[LIBSTUB_MAJOR] = sArenaLegionLibStub
	sArenaLegionLibStub.minor = LIBSTUB_MINOR

	function sArenaLegionLibStub:NewLibrary(major, minor)
		assert(type(major) == "string", "Bad argument #2 to `NewLibrary' (string expected)")
		minor = assert(tonumber(string.match(minor, "%d+")), "Minor version must either be a number or contain a number.")

		local oldminor = self.minors[major]
		if oldminor and oldminor >= minor then return nil end
		self.minors[major], self.libs[major] = minor, self.libs[major] or {}
		return self.libs[major], oldminor
	end

	function sArenaLegionLibStub:GetLibrary(major, silent)
		if not self.libs[major] and not silent then
			error(("Cannot find a library instance of %q."):format(tostring(major)), 2)
		end
		return self.libs[major], self.minors[major]
	end

	function sArenaLegionLibStub:IterateLibraries() return pairs(self.libs) end
	setmetatable(sArenaLegionLibStub, { __call = sArenaLegionLibStub.GetLibrary })
end
