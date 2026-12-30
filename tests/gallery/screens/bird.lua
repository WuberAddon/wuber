-- Rider: the card beside the open flight map (UI/Bird.lua, "Skip the bird").
local PRICE = 5000

-- g.data: what is told of the driver: name, dest, price, avg (how long a summon takes them), and of the flight: secs, own (measured, not
-- estimated), cantFly
local function data(g)
	local W, d = g.W, g.data
	local driver = { name = d.name or "Mia Runner", key = (d.name or "Mia Runner"):lower(), dest = d.dest or "Tarren Mill", price = d.price or PRICE,
		state = "open", team = 3, service = "Mia's Rides", avgSummon = d.avg, heard = g.env.GetTime() }
	W.drivers = { [driver.key] = driver }
	W.db.birdTip = true
	W.FlightCost = function() if not d.cantFly then return 2300, 1 end end
	W.FlightTime = function() return d.secs or 540, d.own and "own" or "est" end
	W.FlightUnreachable = function() return d.cantFly == true end
end

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function open(g)
	g.w:openTaxiMap(g.c, NODES)
	g.wait(3)
end

return {
	id = "bird",
	title = "Skip the bird",
	side = "rider",
	spot = "Undercity",
	files = { "UI/Bird.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 24 },
	data = data,
	open = open,
	frame = function(g) return g.W.Mod("UI.Bird").Card() end,
	states = {
		{ id = "faster", title = "a summon beats the flight", data = {}, shows = { "Book" } },
		{ id = "measured", title = "a flight this player timed", data = { own = true, secs = 95 }, shows = { "Book" } },
		{ id = "long", title = "a long place, a slow driver, a dear fare",
			data = { name = "Wolfgangbert Runner", dest = "Light's Hope Chapel", avg = 150, secs = 1500, price = 125000 }, shows = { "Book" } },
		{ id = "cantfly", title = "no flight to there yet", data = { cantFly = true }, shows = { "Book" } },
		{ id = "cantfly_long", title = "the same, a long place", data = { cantFly = true, name = "Wolfgangbert Runner", dest = "Light's Hope Chapel", price = 125000 },
			shows = { "Book" } },
	},
}
