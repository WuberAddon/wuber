-- tests/attacks/known_red.lua: the attacks that still work, each with one line of why. Such a test passes only while its bug is there
-- and goes red the moment it is fixed: then take its id out of here, so that it guards the fix (tests/lib/attacks.lua).
-- Nothing is added here to get a red test through: a new entry is a bug that is already in the released addon.
--   ids      the attacks (tests/attacks/*_test.lua)
--   why      what goes wrong today
--   broken   the words of the promise that breaks; another one breaking is a red test
--   step     the step of version 3 that turns it green; no step closes with one of its own here
--   waits    the screen does not exist yet; the same contract runs green on today's nearest screen as this attack
local ENTRIES = {
	{ ids = "words-home-de-stuck words-home-de-drawn words-home-ru-stuck words-home-ru-drawn", step = 6,
		why = "Summon me hangs under the place tiles: a long name wraps and pushes it down (English too)",
		broken = "the button keeps its place when words change in a fight" },
	{ ids = "ask-zone", why = "a zone typed is no place to ask for, and no town is offered", step = 6, broken = "a zone offers its towns" },
	{ ids = "ask-hands-over", why = "a driver who opens there is only said in a message that goes away", step = 6, waits = "ask-hands-over-tried",
		broken = "a minute and a half after a driver opened, the page still names them" },
	{ ids = "row-ride", why = "the small Ride button of a row does not exist yet", step = 6, waits = "row-opens", broken = "the row has the button" },
	{ ids = "status-look", why = "the look with a live island and no status bar does not exist yet", step = 2, waits = "status-tried",
		broken = "a look with a live island and no status bar can be tested" },
}

local byId = {}
for _, entry in ipairs(ENTRIES) do
	for id in entry.ids:gmatch("%S+") do
		if byId[id] then error("tests/attacks/known_red.lua names " .. id .. " twice", 0) end
		byId[id] = entry
	end
end
return byId
