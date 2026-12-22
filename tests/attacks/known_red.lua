-- tests/attacks/known_red.lua: the attacks that still work, each with one line of why. Such a test passes only while its bug is there
-- and goes red the moment it is fixed: then take its id out of here, so that it guards the fix (tests/lib/attacks.lua).
-- Nothing is added here to get a red test through: a new entry is a bug that is already in the released addon.
--   ids      the attacks (tests/attacks/*_test.lua)
--   why      what goes wrong today
--   broken   the words of the promise that breaks; another one breaking is a red test
--   step     the step of version 3 that turns it green; no step closes with one of its own here
--   waits    the screen does not exist yet; the same contract runs green on today's nearest screen as this attack
local ENTRIES = {
	{ ids = "shown-page-price-before shown-page-place-before shown-place-price-before shown-place-driver-before shown-home-price-before shown-home-driver-before",
		why = "the whisper is made from the driver's live offer, not from the one on the screen", step = 2,
		broken = "no whisper for another price or place than the screen shows" },
	{ ids = "shown-page-price-after shown-page-price-stuck shown-page-price-drawn", step = 2,
		why = "the request reads the driver's live price: a rise in the last quarter second is booked unseen",
		broken = "no request above the price on the screen" },
	{ ids = "shown-page-place-after shown-page-place-stuck shown-page-place-drawn", step = 2,
		why = "the request reads the driver's live place: the rider can be booked to another town than the page says",
		broken = "no request for another place than the screen shows" },
	{ ids = "shown-place-price-after shown-place-price-stuck shown-place-price-drawn shown-place-driver-after shown-place-driver-stuck shown-place-driver-drawn "
			.. "shown-home-price-after shown-home-price-stuck shown-home-price-drawn shown-home-driver-after shown-home-driver-stuck shown-home-driver-drawn",
		why = "\"up to 51s\" books at anything under the limit in Settings (10g)", step = 2,
		broken = "no request above the price on the screen" },
	{ ids = "later-place later-home", why = "a later driver of a booking is held to the limit in Settings (10g), not to the price shown", step = 2,
		broken = "a later driver of the booking costs no more than the click agreed to" },
	{ ids = "sheet-page sheet-place sheet-cancel", why = "in a fight a stuck invisible button takes the clicks of a sheet over it", step = 2,
		broken = "a click on a sheet asks for nothing and cancels nothing" },
	{ ids = "words-home-de-stuck words-home-de-drawn", why = "Summon me hangs under the place tiles: a long name wraps and pushes it 13 down (English too)", step = 6,
		broken = "the button keeps its place when words change in a fight" },
	{ ids = "rings-moved", why = "ring discovery reads the page inside a silent pcall", step = 1, broken = "ring discovery never stops without a word" },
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
