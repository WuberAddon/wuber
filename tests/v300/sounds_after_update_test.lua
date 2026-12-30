-- The game knows only the sound files that were there when it started. Until the restart after an update every sound of Wuber's own files
-- has one of the game's to play instead.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 sounds after an update: every own sound has one of the game's while the game does not know the file", function()
	local w = T.newWorld()
	local c = T.rider(w)
	w:advance(31)
	local W = c.W
	W.db.sound = true
	c.env.PlaySoundFile = function() return false end
	local tried = 0
	for name, what in pairs(W.SOUND) do
		if type(what) == "string" then
			tried = tried + 1
			local n = #c.sounds
			W.Sound(name)
			eq(#c.sounds, n + 1, name .. ": one sound")
			eq(type(c.sounds[n + 1]), "number", name .. ": of the game's")
		end
	end
	ok(tried >= 14, "control: " .. tried .. " sounds are files")
	T.clean(w)
end)
