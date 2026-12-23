-- Rider: the shared pieces (UI/Rider/Booking.lua) on the page that asks "this driver?": fly or summon, time is gold, the route.
local MIN = 60
local KEY = "mia runner"

-- g.data: fly (seconds, or false), how (the way: "by zeppelin"), sea (a crossing on it), measured (timed by the player), coins (the flight's price), place,
-- from, driver (fields), walk (a flight path the character lacks: { near, flight, ride }), gold: that card
-- is on, unread: the continent's flight map was never opened, page: the page of a place instead of a driver
local function data(g)
	local W, d, env = g.W, g.data or {}, g.env
	W.SetAdvanced(d.simple ~= true)
	W.TIMEGOLD_ON = d.gold == true
	W.db.timeValue = d.worth or 100000
	local driver = { name = "Mia Runner", key = KEY, dest = d.place or "Ratchet", price = 5000, state = "open", team = 3, crew = 3, queue = 0,
		avgSummon = 45, service = "Mia's Rides", heard = env.GetServerTime() }
	for k, v in pairs(d.driver or {}) do driver[k] = v end
	W.drivers[KEY] = driver
	W.TravelSaved = function() if d.fly then return d.fly, d.how or "same continent", d.measured == true end end
	W.FlightTime = function() return d.fly or nil, d.measured and "own" or "est" end
	W.FlightCost = function() if d.coins or d.sea then return d.coins, true, 1, d.sea and "boat" end end
	W.FlightRoute = function() return nil end
	W.OwnWay = function()
		local w = d.walk
		return w and { state = "walk", from = w[1], flight = w[2], ride = w[3], total = w[2] + w[3] } or d.gold and { state = d.unread and "unchecked" or "known" } or nil
	end
	if d.from then W.DestHere = function() return d.from, { name = d.from, kind = "town" } end end
end

return {
	id = "riderparts",
	title = "Fly or summon, the route, time is gold",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Booking.lua" },
	parent = "window",
	words = { folded = 75 }, -- (two states with the longest "time is gold" card say their own)
	data = data,
	open = function(g)
		g.UI.SelectTab("Ride")
		if g.data and g.data.page then g.UI.Show("place", g.data.place) else g.UI.Show("confirm", KEY) end
		g.wait(3)
	end,
	frame = function(g) return g.UI.state.screens.confirm.frame end,
	states = {
		{ id = "summon", title = "the summon wins", data = { fly = 9 * MIN, measured = true, coins = 2300 }, shows = { "Fly", "Summon", { "Summon wins by %s", part = true } } },
		{ id = "about", title = "a flight time that is worked out, no price known", data = { fly = 25 * MIN }, shows = { "Fly", "Summon", "about %s", { "Summon wins by about %s", part = true } } },
		{ id = "fly", title = "flying is cheaper", data = { fly = 4 * MIN, measured = true, coins = 2300, driver = { price = 40000 } }, shows = { "Fly", "Summon", "Flying is %s cheaper, %s slower" } },
		{ id = "same", title = "about the same", data = { fly = 2 * MIN, measured = true, coins = 2300, driver = { price = 5000 } }, shows = { "Fly", "Summon", "About the same" } },
		{ id = "price", title = "only the flight's price is known", data = { coins = 7350 }, shows = { "Fly", "Summon" } },
		{ id = "zeppelin", title = "a zeppelin on the way, and long names", data = { fly = 11 * MIN, how = "by zeppelin", sea = true, place = "Grom'gol Base Camp", from = "Thunder Bluff" },
			shows = { "Zeppelin", "Summon", "Thunder Bluff", "Grom'gol Base Camp", "zeppelin" } },
		{ id = "boat", title = "a flight to the port, then a boat", data = { fly = 12 * MIN, how = "by boat", sea = true, coins = 4200, place = "Booty Bay", from = "Ratchet" }, shows = { "Fly + boat", "Summon", "boat" } },
		{ id = "queue", title = "two riders before you, a price to the copper", data = { fly = 9 * MIN, coins = 123456, driver = { price = 234567, ahead = 2 } }, shows = { "Fly", "Summon", "%d ahead of you" } },
		{ id = "house", title = "on the house", data = { fly = 9 * MIN, measured = true, coins = 2300, driver = { price = 0 } }, shows = { "Fly", "Summon" } },
		{ id = "walk", words = { folded = 85 }, title = "a flight path the character lacks; time is gold", data = { walk = { "Thunder Bluff", 7 * MIN, 11 * MIN }, place = "Gadgetzan", gold = true, driver = { price = 20000 } },
			shows = { "On your own", "In all: at least %s", { "Saves at least %s", part = true } } },
		{ id = "gold", title = "time is gold: worth it", data = { fly = 25 * MIN, measured = true, coins = 2300, gold = true }, shows = { "Fly", "Summon", "Worth it at your rate" } },
		{ id = "sell_dear", title = "time is gold: a dear summon", data = { fly = 9 * MIN, measured = true, coins = 2300, gold = true, driver = { price = 90000 } },
			shows = { "Fly", "Summon", "Flying is %s cheaper, %s slower", "Costs more than the time it saves, at your rate", "Trade %s after you arrive" } },
		{ id = "sell_long", title = "a dear summon, the longest verdict", data = { fly = 9 * MIN, coins = 2350, driver = { price = 32500 } },
			shows = { "Fly", "Summon", "Flying is %s cheaper, about %s slower", "Trade %s after you arrive" } },
		{ id = "sell_ahead", title = "time is gold: a cheap summon, two riders before you", data = { fly = 9 * MIN, measured = true, coins = 2300, gold = true, driver = { ahead = 2 } },
			shows = { "Fly", "Summon", "%d ahead of you", "Worth it at your rate", "Trade %s after you arrive" } },
		{ id = "sell_late", title = "a dear summon, two riders before you", data = { fly = 9 * MIN, measured = true, coins = 2300, driver = { price = 40000, ahead = 2 } },
			shows = { "Fly", "Summon", "%d ahead of you", "Trade %s after you arrive" } },
		{ id = "dear", title = "a place: a summon that costs more than the time it saves", data = { page = true, place = "Ratchet", fly = 9 * MIN, measured = true, coins = 2300, gold = true, driver = { price = 90000 } },
			shows = { "Costs more than the time it saves, at your rate" } },
		{ id = "place", words = { folded = 90 }, title = "a place: every line of time is gold", data = { page = true, walk = { "Thunder Bluff", 7 * MIN, 11 * MIN }, place = "Gadgetzan", gold = true, driver = { price = 20000 } },
			shows = { "Saves at least %s", "At most %s for each minute saved", "Worth it at your rate" } },
		{ id = "unread", title = "a place on a continent whose flight map was never opened", data = { page = true, place = "Gadgetzan", gold = true, unread = true },
			shows = { "Open a flight map here once and Wuber can compare flying with a summon." } },
		{ id = "plain", title = "nothing known about flying: no comparison", data = {}, shows = { "Orgrimmar", "Ratchet" } },
	},
}
