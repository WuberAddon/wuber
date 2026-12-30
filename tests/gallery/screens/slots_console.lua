-- Driver: the row at the top of the Drive tab (UI/Driver/State.lua, UI/Driver/Console.lua): the state in one word, the fare, today's take,
-- the big button's place with Open or Close, Pause and Advertise under it, Skip and Gift ride, the part-time clock. Every state of the
-- inventory (drive 3.1 to 3.5). The page under it has scenes of its own (consolebody*.lua), the raid's row too (slots_raid.lua).
local S = assert(loadfile("tests/v3_slots_console/scene.lua"))()
local FOLDED = { "folded" }
-- (the big button's own words stand outside the page's frame: the button lies over its place)

local DAN = S.rider("Dan Miller", "joined")
local EVE = S.rider("Eve Moss", "waiting", { tries = 1 })
local SUMMON = { title = "Summon %s", who = { "Dan" }, sub = "", color = "go" }
local SENT = { title = "Summon sent to %s", who = { "Eve" }, sub = "", color = "wait" }
local AWAY = { title = "Paused: away", sub = "", color = "off", size = "heading" }
local CREW = { title = "Paused: crew not complete", sub = "", color = "off", size = "heading" }
local LONG = "Light's Hope Chapel"

return {
	id = "slots_console",
	title = "Drive tab: open, pause, advertise and the big button's place",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/State.lua", "UI/Driver/Console.lua" },
	parent = "window",
	words = { folded = 130, unfolded = 190 }, -- (the whole Drive tab stands under this row)
	data = S.data,
	open = S.open,
	frame = S.frame,
	states = {
		{ id = "closed", title = "closed, the crew is here", data = { closed = true }, shows = { { "Closed", anywhere = true }, "Pause", "Advertise" } },
		{ id = "closed_simple", title = "closed, Simple", views = FOLDED, data = { closed = true, simple = true }, shows = { { "Closed", anywhere = true }, "Pause", "Advertise" } },
		{ id = "closed_short", title = "closed, the crew is not in the group: Open waits", data = { closed = true, short = true }, shows = { { "Closed", anywhere = true }, "Pause", "Advertise" } },
		{ id = "open", title = "open, nobody yet, 1g to Undercity, today (0), an advert may go", data = {}, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Pause", "Advertise" } },
		{ id = "open_day", title = "open after a good day, gold in the fare", data = { price = 15000, today = { 16, 1234500 }, advert = "wait" }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Pause", "Advert %dm" } },
		{ id = "open_far", title = "the longest fare: 12g 50s to a long name", data = { price = 125000, dest = LONG, today = { 3, 90000 }, advert = "wait" }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Pause", "Advert %dm" } },
		{ id = "places", title = "two places, one price", data = { places = 2, price = 15000 }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Pause", "Advertise" } },
		{ id = "summon", title = "a rider is next: Summon Dan, with Skip", data = { next = DAN, plan = SUMMON }, shows = { "Open", { "Summon %s", anywhere = true }, "Skip", "Stop driving", "Pause" } },
		{ id = "sent", title = "the summon is out: Gift ride", data = { next = EVE, plan = SENT, advert = "wait" }, shows = { "Open", { "Summon sent to %s", anywhere = true }, "Gift ride", "Stop driving", "Pause" } },
		{ id = "crew_ride", title = "one of my own crew is next: Skip, never a gift", views = FOLDED, data = { next = S.rider("Nia Walker", "waiting", { crewRide = true, tries = 1 }),
			plan = { title = "Summon %s", who = { "Nia" }, color = "go", sub = "" } }, shows = { "Open", "Skip", "Stop driving" } },
		{ id = "paused", title = "paused by hand", data = { paused = true }, shows = { { "Paused", anywhere = true }, "Stop driving", "Resume" } },
		{ id = "away", title = "paused by itself: away", data = { auto = "away", plan = AWAY }, shows = { { "Paused: away", anywhere = true }, "Stop driving", "Pause" } },
		{ id = "crew_left", title = "open, a clicker left: no advert", data = { auto = "crew", advert = "crew", plan = CREW }, shows = { { "Paused: crew not complete", anywhere = true }, "Stop driving", "Pause", "Advertise" } },
		{ id = "last", title = "last ride, five riders to go", data = { last = 5, next = DAN, plan = SUMMON, advert = "wait" }, shows = { "Last ride: %d riders to go", { "Summon %s", anywhere = true }, "Skip", "Stop driving" } },
		{ id = "clock", title = "part-time: 30 minutes, 28 left", data = { clock = 30, left = 28 }, shows = { { "Open · waiting for riders", anywhere = true }, "%dm", "Stop driving", "Pause" } },
		{ id = "hour", title = "WUBER HOUR in the fare", data = { hour = true, price = 6700 }, shows = { { "Open · waiting for riders", anywhere = true }, { "WUBER HOUR", part = true }, "Stop driving", "Pause" } },
		{ id = "advert_due", title = "an advert is due", data = { advert = "due" }, shows = { { "Open · waiting for riders", anywhere = true }, "Advertise!", "Stop driving", "Pause" } },
		{ id = "advert_no", title = "in no channel an advert can go to", views = FOLDED, data = { advert = "channel" }, shows = { { "Open · waiting for riders", anywhere = true }, "No channel", "Stop driving", "Pause" } },
		{ id = "advert_spam", title = "the driver's own line was refused", views = FOLDED, data = { advert = "spam" }, shows = { { "Open · waiting for riders", anywhere = true }, "Advertise", "Stop driving", "Pause" } },
		{ id = "shards", title = "no Soul Shards left", views = FOLDED, data = { shards = 0, next = DAN, plan = { title = "No Soul Shards on this Warlock", sub = "", color = "alert" } }, shows = { "Open", "Stop driving", "Pause" } },
		{ id = "pioneer", title = "a Pioneer Driver's badge before the word", views = FOLDED, data = { pioneer = 12, price = 15000, today = { 7, 105000 } }, shows = { { "Open · waiting for riders", anywhere = true }, "Stop driving", "Pause", "Advertise" } },
		{ id = "helper", title = "a clicker's window: none of the captain's buttons", data = { helper = true }, shows = { "%s's crew" } },
		{ id = "fight", title = "in a fight: the button is locked, its place stays", data = { next = DAN, plan = SUMMON, advert = "combat" }, after = S.fight,
			shows = { "In combat", { "Paused during combat", anywhere = true }, "Stop driving", "Pause" } },
		{ id = "fight_closed", title = "in a fight, closed", views = FOLDED, data = { closed = true, advert = "combat" }, after = S.fight, shows = { "In combat", "Pause" } },
	},
}
