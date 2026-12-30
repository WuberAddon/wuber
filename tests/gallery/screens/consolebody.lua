-- Driver: the Drive tab's page under the big button (UI/Driver/Draw.lua): the riders, the empty page, the crew.
local S = dofile("tests/v3_consolebody/scene.lua")
local rider = S.rider
local FOLDED, UNFOLDED = { "folded" }, { "unfolded" }

local ONE = { rider("Dan Hill", "joined", { app = true }) }
local THREE = { rider("Dan Hill", "joined", { app = true }), rider("Eve Night", "arrived"), rider("Gus Hill", "lead", { wantsPrice = true }) }
local MANY = {}
for i, n in ipairs({ "Ada Frost", "Bram Holt", "Cora Lind", "Dan Hill", "Eve Night", "Finn Oak", "Gus Hill", "Hana Moss", "Ike Stone", "Jo Reed", "Kit Vale", "Lou Marsh" }) do
	MANY[i] = rider(n, ({ "summoning", "joined", "arrived", "invited", "queued", "lead" })[(i - 1) % 6 + 1], { app = i % 2 == 0 })
end
local FORTY = {} -- (a full raid's worth, one of them with the longest name)
for i = 1, 40 do
	FORTY[i] = rider(i == 39 and "Wolfeschlegelst Greystonemantle" or ("%s%s Holt"):format(({ "Ada", "Bram", "Cora", "Dan", "Eve", "Finn", "Gus", "Hana" })[(i - 1) % 8 + 1], ({ "", "lin", "mar", "ric", "sel" })[math.floor((i - 1) / 8) + 1]),
		({ "joined", "arrived", "invited", "queued", "lead" })[(i - 1) % 5 + 1], { app = i % 2 == 0 })
end
local PLACES = { { place = "Undercity", open = true }, { place = "Orgrimmar", open = true }, { place = "Light's Hope Chapel", open = false } }
local FULL = {
	{ name = "Mia Runner", key = "mia runner", role = "lock", app = true, here = true, shards = 9 },
	{ name = "Vex Shade", key = "vex shade", role = "lock", app = true, here = true, shards = 0 },
	{ name = "Kai Ash", key = "kai ash", role = "lock", app = false, here = true },
	{ name = "Zul Rix", key = "zul rix", role = "lock", app = true, here = true },
	{ name = "Bea Jones", key = "bea jones", role = "helper", app = true, here = true, silent = true },
}
local PLACES_ASKED = {
	{ place = "Thunder Bluff", status = "busy", drivers = 2, waiting = 5, lo = 20000, hi = 30000, askedHour = 0, bountyRiders = 0 },
	{ place = "Undercity", status = "open", mine = true, drivers = 1, waiting = 0, askedHour = 4, bountyRiders = 0 },
}
local EVENING = { today = { 9, 185000 }, rank = { 4, 640 }, avg = 45, record = true, helped = { 214, 9 } }
local function with(a, b)
	local out = {}
	for k, v in pairs(a) do out[k] = v end
	for k, v in pairs(b) do out[k] = v end
	return out
end

return {
	id = "consolebody",
	title = "Drive tab: riders and crew",
	side = "driver",
	spot = "Undercity",
	files = { "UI/Driver/Draw.lua" },
	parent = "window",
	words = { folded = 170, unfolded = 240 },
	data = S.data,
	open = S.open,
	frame = S.console,
	states = {
		{ id = "waiting", title = "open, nobody waits yet", data = EVENING, shows = { "Riders" } },
		{ id = "one", title = "one rider in the group", data = with(EVENING, { riders = ONE }), shows = { "Riders", "%d in progress" } },
		{ id = "three", title = "three riders, two in progress", data = with(EVENING, { riders = THREE, turns = true }), shows = { "Riders", "%d in progress" } },
		{ id = "many", title = "twelve riders", data = with(EVENING, { riders = MANY, coach = true }), shows = { "Riders", "%d in progress" } },
		{ id = "end", title = "twelve riders, scrolled to the crew", views = FOLDED, data = { riders = MANY, crew = FULL, turns = true, see = "crewHead" }, shows = { "Crew" } },
		{ id = "forty", title = "forty riders, scrolled to the crew under them", data = { riders = FORTY, crew = FULL, see = "crewHead" }, views = FOLDED, shows = { "Crew" } },
		{ id = "asked", title = "riders asked, a busy hour comes: each said once", data = { asked = { riders = 9, asking = 5, checking = 4, zones = { { zone = "Orgrimmar", riders = 2 } } }, soon = 12 }, shows = { "Busy hour in %d min" } },
		{ id = "asking", title = "riders who only ask", views = FOLDED, data = { riders = { THREE[3] } }, shows = { "%d asking" } },
		{ id = "places", title = "three places, one closed", data = { riders = { rider("Dan Hill", "joined", { station = "Undercity" }), rider("Eve Night", "arrived", { station = "Orgrimmar" }) }, stations = PLACES }, shows = { "All" } },
		{ id = "nobody_there", title = "a place nobody waits at", views = FOLDED, data = { riders = ONE, stations = PLACES, filter = "Orgrimmar", see = "empty" }, shows = { "Nobody at %s right now", "Click All to see every rider" } },
		{ id = "closed", title = "closed", data = with(EVENING, { closed = true }), shows = { "Riders" } },
		{ id = "closed_simple", title = "closed, Simple", views = FOLDED, data = { closed = true, simple = true }, shows = { "Riders" } },
		{ id = "paused", title = "paused", views = FOLDED, data = { paused = true }, shows = { { "Paused", anywhere = true } } },
		{ id = "helper", title = "a helper", data = { helper = true }, shows = { "Waiting for riders" } },
		{ id = "crew", title = "a full crew taking turns", views = FOLDED, data = { crew = FULL, turns = true, see = function(v) return v.chips[6] end }, shows = { "Crew" } },
		{ id = "crew_wide", title = "a full crew beside the page", views = UNFOLDED, data = { crew = FULL, turns = true, riders = ONE, today = { 1, 20000 }, rank = { 9, 7400 } }, shows = { "Riders" } },
		{ id = "alone_wide", title = "nobody but me, nothing taken yet", views = UNFOLDED, data = { crew = {} }, shows = { "Riders" } },
		{ id = "full_wide", title = "a good evening, everything beside the page", views = UNFOLDED, data = with(EVENING, { riders = THREE, turns = true, hours = true, places = PLACES_ASKED }), shows = { "Riders", { "Crew", anywhere = true } } },
		{ id = "hours_wide", title = "the foot of the side pane: places and best hours", views = UNFOLDED, data = with(EVENING, { riders = THREE, turns = true, hours = true, see = function(_, g)
			local side = g.W.Mod("UI.Driver.Draw").side()
			return side and side.top -- (nil: this window is too small to be wide, and the shot is left out as the other wide ones)
		end, places = PLACES_ASKED }), shows = { "Riders", { "Best hours, last %s days", anywhere = true }, { "Places right now", anywhere = true } } },
		{ id = "helper_wide", title = "a helper beside the page", views = UNFOLDED, data = { helper = true, crew = FULL, turns = true }, shows = { "Waiting for riders", { "Crew", anywhere = true } } },
		{ id = "business", title = "the foot of the page", views = FOLDED, data = { see = function(v) return v.links.customers end, blocked = { "a", "b" } }, shows = { "Customers" } },
	},
	allow = {
		{ kind = "clipped", state = "hours_wide", locale = "zhCN,zhTW,koKR", words = { "Places right now", "See all" }, reason = "the heading at the upper edge of the side pane, which is scrolled down to the best hours here" },
	},
}
