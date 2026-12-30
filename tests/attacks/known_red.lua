-- tests/attacks/known_red.lua: the attacks that still work, each with one line of why. Such a test passes only while its bug is there
-- and goes red the moment it is fixed: then take its id out of here, so that it guards the fix (tests/lib/attacks.lua).
-- Nothing is added here to get a red test through: a new entry is a bug that is already in the released addon.
--   ids      the attacks (tests/attacks/*_test.lua)
--   why      what goes wrong today
--   broken   the words of the promise that breaks; another one breaking is a red test
--   step     the step of version 3 that turns it green; no step closes with one of its own here
--   waits    the screen does not exist yet; the same contract runs green on today's nearest screen as this attack
local ENTRIES = {
	-- none left: every attack of version 3 is guarded
}

local byId = {}
for _, entry in ipairs(ENTRIES) do
	for id in entry.ids:gmatch("%S+") do
		if byId[id] then error("tests/attacks/known_red.lua names " .. id .. " twice", 0) end
		byId[id] = entry
	end
end
return byId
