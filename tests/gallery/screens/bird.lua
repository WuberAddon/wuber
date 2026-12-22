-- Rider: the cards of UI/Bird.lua, which come by themselves with the window shut. Beside the flight map ("Skip the bird"),
-- at a boat or a zeppelin, and "Next stop".
local PRICE = 5000

-- g.data: view ("flight", "dock", "next"), and what is told of the driver: name, dest, price, avg (how long a summon takes them); flight: secs,
-- own (measured, not estimated), cantFly; dock: at (map, x, y), side ("A" or "H")
local function data(g)
	local W, d = g.W, g.data
	local driver = { name = d.name or "Mia Runner", key = (d.name or "Mia Runner"):lower(), dest = d.dest or "Tarren Mill", price = d.price or PRICE,
		state = "open", team = 3, service = "Mia's Rides", avgSummon = d.avg, heard = g.env.GetTime() }
	W.drivers = { [driver.key] = driver }
	W.db.birdTip, W.db.nextStop = true, true
	if d.view == "flight" then
		W.FlightCost = function() if not d.cantFly then return 2300, 1 end end
		W.FlightTime = function() return d.secs or 540, d.own and "own" or "est" end
		W.FlightUnreachable = function() return d.cantFly == true end
	elseif d.view == "dock" then
		W.MyPosition = function() return d.at[1], d.at[2], d.at[3] end
		W.Faction = function() return d.side end
	else
		W.Booking.ON = true
		W.Booking.Plan = function(place) return { place = place, drivers = { { driver = g.UI.Driver(driver.key) } } } end
		W.Heading.Best = function() return { source = "polestar", place = driver.dest, since = g.env.GetTime() } end
	end
end

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function open(g)
	local Bird = g.W.Mod("UI.Bird")
	if g.data.view == "flight" then
		g.w:openTaxiMap(g.c, NODES)
	elseif g.data.view == "dock" then
		Bird.ShowDock()
	else
		Bird.TryNextStop(true)
	end
	g.wait(3)
end

local ZEPPELIN, BOAT = { 1411, 0.5082, 0.1354 }, { 1434, 0.2567, 0.7308 }

return {
	id = "bird",
	title = "Skip the bird, the boat, the zeppelin; Next stop",
	side = "rider",
	spot = "Undercity",
	files = { "UI/Bird.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 24 },
	data = data,
	open = open,
	frame = function(g)
		local Bird = g.W.Mod("UI.Bird")
		return g.data.view == "next" and Bird.NextStopCard() or Bird.Card()
	end,
	states = {
		{ id = "faster", title = "a summon beats the flight", data = { view = "flight" }, shows = { "Book" } },
		{ id = "measured", title = "a flight this player timed", data = { view = "flight", own = true, secs = 95 }, shows = { "Book" } },
		{ id = "long", title = "a long place, a slow driver, a dear fare",
			data = { view = "flight", name = "Wolfgangbert Runner", dest = "Light's Hope Chapel", avg = 150, secs = 1500, price = 125000 }, shows = { "Book" } },
		{ id = "cantfly", title = "no flight to there yet", data = { view = "flight", cantFly = true }, shows = { "Book" } },
		{ id = "cantfly_long", title = "the same, a long place", data = { view = "flight", cantFly = true, name = "Wolfgangbert Runner", dest = "Light's Hope Chapel", price = 125000 },
			shows = { "Book" } },
		{ id = "zeppelin", title = "at a zeppelin", data = { view = "dock", at = ZEPPELIN, side = "H", dest = "Undercity", price = 10000 }, shows = { "Book" } },
		{ id = "boat", title = "at a boat", data = { view = "dock", at = BOAT, side = "A", dest = "Ratchet", name = "Wolfgangbert Runner" }, shows = { "Book" } },
		{ id = "next", title = "the next step of a guide", data = { view = "next", dest = "Gadgetzan" }, shows = { "Summon me", "Not now" } },
		{ id = "next_long", title = "the same, a long place and a slow driver",
			data = { view = "next", dest = "Light's Hope Chapel", name = "Wolfgangbert Runner", avg = 150, price = 125000 }, shows = { "Summon me", "Not now" } },
	},
}
