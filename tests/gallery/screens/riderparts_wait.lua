-- Rider: the shared pieces (UI/Rider/Booking.lua) while you wait for the driver: the route with the rider's level beside it.
local LEVELS = { 3, 10, 25 } -- rides for Bronze, Silver, Gold

-- g.data: level (1..3, none), from, to, via (the crossing)
local function data(g)
	local W, d, now = g.W, g.data or {}, g.env.GetServerTime()
	W.SetAdvanced(true)
	W.Tier = function() return d.level or 0 end
	W.TierProgress = function()
		local rides = LEVELS[d.level or 0] or 0
		return d.level or 0, rides, 0, LEVELS[(d.level or 0) + 1]
	end
	W.DestHere = function() return d.from, { name = d.from, kind = "town" } end
	W.FlightRoute = function() return nil end
	W.FlightCost = function() return nil, nil, nil, d.via and "boat" end
	W.TravelSaved = function() return 540, d.via == "zeppelin" and "by zeppelin" or d.via and "by boat" or "same continent" end
	W.ride = { id = "r1", driver = "Mia Runner", driverKey = "mia runner", dest = d.to, price = 5000, state = "requesting", at = now, service = "Mia's Rides" }
end

return {
	id = "riderparts_wait",
	title = "The route and the rider's level",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/Booking.lua" },
	parent = "window",
	data = data,
	open = function(g)
		g.UI.SelectTab("Ride")
		g.UI.Show("finding")
		g.wait(2)
	end,
	frame = function(g) return g.UI.state.screens.finding.frame end,
	states = {
		{ id = "new", title = "no level yet", data = { from = "Orgrimmar", to = "Ratchet" }, shows = { "Orgrimmar", "Ratchet" } },
		{ id = "bronze", title = "a Bronze rider", data = { level = 1, from = "Brill", to = "Undercity" }, shows = { "Brill", "Undercity", "%s rider" } },
		{ id = "silver", title = "a Silver rider", data = { level = 2, from = "Brill", to = "Undercity" }, shows = { "Brill", "Undercity", "%s rider" } },
		{ id = "gold", title = "a Gold rider, over the sea", data = { level = 3, from = "Orgrimmar", to = "Undercity", via = "zeppelin" }, shows = { "Orgrimmar", "Undercity", "%s rider", "zeppelin" } },
		{ id = "long", title = "the longest names", data = { from = "Thunder Bluff", to = "Feathermoon Stronghold", via = "boat" }, shows = { "Thunder Bluff", "Feathermoon Stronghold", "boat" } },
	},
	allow = {
		{ kind = "boxes", state = "new,bronze,silver,gold,long", key = "Ride.lua:%d+", known = "today's page, goes with the new one: the route, the level and the header buttons lie over the radar's empty corners" },
		{ kind = "chrome", state = "new,bronze,silver,gold,long", key = "Ride.lua:%d+", known = "today's page, goes with the new one: the radar's empty corner under a header button" },
		{ kind = "boxes", state = "gold", locale = "ruRU", key = "Booking.lua:%d+", known = "today's page, goes with the new one: it keeps one height for the route, and the level stands right under that" },
	},
}
