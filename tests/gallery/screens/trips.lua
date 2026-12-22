-- Rider: the Trips tab. (Also the example tests/gallery/README.md points at, on made-up data.)
local DAY = 86400
local PLACES, CREW = { "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff" }, { "Mia Runner", "Nia Walker" }
local NARROW = { "folded" }

-- g.data: rides (how many), trip (fields each of them has), and what else is said of the player
local function data(g)
	local W, d, now = g.W, g.data or {}, g.env.GetServerTime()
	W.SetAdvanced(d.simple ~= true)
	W.db.rides, W.db.milestones, W.db.tierSeen, W.db.wrapped = {}, {}, nil, nil
	for i = 1, d.rides or 0 do
		local t = { dest = PLACES[(i - 1) % #PLACES + 1], driver = CREW[(i - 1) % #CREW + 1], at = now - (d.rides - i) * DAY / 2,
			saved = 600, price = 5000, stars = i % 3 == 0 and 5 or nil }
		for k, v in pairs(d.trip or {}) do t[k] = v end
		W.db.rides[i] = t
	end
	for i, t in ipairs(d.last or {}) do -- the newest ones
		t.at = now - (#d.last - i) * 3600
		W.db.rides[#W.db.rides + 1] = t
	end
	W.RebuildTotals() -- the rider's stats are counted from the trips
	W.db.ballerBadge = d.silver and 1 or nil
	W.PIONEERS = { riders = d.pioneer and { [W.Ruleset() or "here"] = { W.Me() } } or {}, drivers = {} }
	W.db.rainchecks = nil
	for i = 1, d.rainchecks or 0 do
		W.db.rainchecks = W.db.rainchecks or {}
		W.db.rainchecks["abcd000" .. i] = { state = "active", driver = CREW[i], driverKey = CREW[i]:lower(), cover = 5000 * i, at = now - i, expires = now + 9 * DAY }
	end
	if d.today then -- (the day of the month decides whether the month's recap is due)
		local real, asked = g.env.date, g.env.date("*t", now)
		asked.day = d.today
		g.env.date = function(fmt, at) if fmt == "*t" and at == nil then return asked end return real(fmt, at) end
		for i, t in ipairs(W.db.rides) do t.at = g.env.time({ year = asked.year, month = asked.month - 1, day = i, hour = 12 }) end
		W.RebuildTotals()
	end
end

local function reveal(part) -- scrolls the page to one of its parts
	return function(g)
		g.UI.trips.column:Reveal(part(g.UI.trips))
		g.wait(2)
	end
end
local function toEnd(g)
	for _, c in ipairs({ g.UI.trips.column, g.UI.trips.sideColumn }) do c.scroll:ScrollTo(c.scroll.max, true) end
	g.wait(2)
end

-- What lies across the page's upper or lower edge while it scrolls (it fades there, and is whole once scrolled). Which words those
-- are differs from language to language, so they are all named.
local MEDALS = { "First Ride", "5 Rides", "10 Rides", "25 Rides", "50 Rides", "100 Rides", "Explorer", "Globetrotter", "World Walker",
	"Hour Saver", "Day Saver", "Loyal", "Night Owl", "Weekend Warrior", "Three in a Row", "Week Streak", "First City", "First Town",
	"First Dungeon", "First Click", "10 Clicks", "50 Clicks", "First Fare", "First Shift", "Five in a Shift", "First Tip",
	"First Five Stars", "Ten Riders", "Night Shift", "Far Post", "Pathfinder", "Rush Hour", "First Light", "Supernova", "WUBER HOUR Rider",
	"WUBER HOUR Driver" }
local WORDS = { "Milestones", "%s of %s", "Your trips", "%d trips", "Rainchecks (%s)", "Tap to see your month", "Time saved", "%d h %d min", "6h 40m", "%s across %s",
	{ "%s more to %s", part = true }, { "the top level. Legend.", part = true }, "Go-to: %s (%s)", "%s-day streak", "Spent %s",
	"New rider", "%s Rider" }
local TRIP = { { "with %s", part = true }, "Undercity", "Booty Bay", "Ratchet", "Thunder Bluff", "50s", "On the house" }
local EVERY = "empty,first,bronze,silver,many,recap,milestones,trips,end,simple"
local function edge(words) return { kind = "clipped", state = EVERY, words = words, reason = "it crosses the edge of the page, which scrolls and fades there" } end

local GUILD = { dest = "Light's Hope Chapel", driver = "Mia Runner", saved = 2700, price = 0, guild = true, stars = 5 }
local GIFT = { dest = "Gadgetzan", driver = "Nia Walker", saved = 1500, price = 0, gift = true }
local ODD = { price = 1234567, stars = 1 } -- (a place and a driver nobody knows any more)

return {
	id = "trips",
	title = "Trips",
	side = "rider",
	files = { "UI/Rider/Trips.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab("Trips") end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	data = data,
	-- the words stand in the screen's own frame, each a whole text of its own (tests/gallery/words.lua)
	states = {
		{ id = "empty", title = "no trip yet", shows = { "Trips", "Time saved", "Your first ride starts the count", "New rider" } },
		{ id = "first", title = "one trip", data = { rides = 1 }, shows = { "Trips", "Time saved", "New rider", { "%s more to %s", part = true } } },
		{ id = "bronze", title = "a Bronze rider, with what the time is worth", data = { rides = 6, trip = { savedValue = 4000 } },
			shows = { "Trips", "Time saved", "%s Rider", { "worth %s of your time", part = true } } },
		{ id = "silver", title = "a Silver rider who knows the flight prices; both badges; two rainchecks",
			data = { rides = 17, trip = { flightCost = 8730, flightExact = 1 }, silver = true, pioneer = true, rainchecks = 2 },
			shows = { "Trips", "Time saved", "%s Rider", { "%s saved vs flying · %s", part = true } } },
		{ id = "many", title = "forty trips, a Gold rider", data = { rides = 40 }, shows = { "Trips", "Time saved", "%s Rider" } },
		{ id = "recap", title = "last month's Azeroth Wrapped is ready", data = { rides = 12, today = 3 }, shows = { "Trips", "Time saved", "%s Rider" } },
		{ id = "milestones", title = "the milestones", data = { rides = 40 }, views = NARROW, after = reveal(function(tr) return tr.cells[9] end), shows = { "Trips", "Milestones" } },
		{ id = "trips", title = "the trips: a guild ride, a gift, one without its place and driver",
			data = { rides = 12, last = { ODD, GIFT, GUILD } }, after = reveal(function(tr) return tr.rows[4] end),
			shows = { "Trips", "Your trips", "On the house", "Gift", "Somewhere" } },
		{ id = "end", title = "scrolled to the end", data = { rides = 12 }, after = toEnd, shows = { "Trips" }, words = { folded = 90, unfolded = 130 } },
		{ id = "simple", title = "the simple view", data = { rides = 6, simple = true, rainchecks = 1 }, views = NARROW,
			shows = { "Trips", "Time saved", "%s Rider", "Rainchecks (%s)" } },
		{ id = "simple_empty", title = "the simple view, no trip yet", data = { simple = true }, views = NARROW, after = toEnd,
			shows = { "Trips", "Time saved", "New rider", "Your trips", "No trips yet. Your first ride shows up here." } },
	},
	allow = {
		edge(MEDALS), edge(WORDS), edge(TRIP),
		{ kind = "boxes", state = EVERY, key = "^Wrapped%.lua:%d+%(Forms%.lua%) tag .*Effects%.lua", reason = "it stands in the free corner beside the round portal, over the portal's square frame" },
	},
}
