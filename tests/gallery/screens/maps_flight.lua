-- Wuber on a flight master's map: a ring round each flight point an open driver summons to, and the price beside it.
local ROWS = {
	{ name = "Orgrimmar, Durotar", type = "CURRENT", x = 0.63, y = 0.56 },
	{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 60, x = 0.55, y = 0.46 },
	{ name = "Ratchet, The Barrens", type = "REACHABLE", cost = 90, x = 0.61, y = 0.43 },
	{ name = "Thunder Bluff, Mulgore", type = "REACHABLE", cost = 110, x = 0.44, y = 0.43 },
	{ name = "Splintertree Post, Ashenvale", type = "REACHABLE", cost = 80, x = 0.55, y = 0.66 },
	{ name = "Everlook, Winterspring", type = "DISTANT", x = 0.64, y = 0.80 },
	{ name = "Gadgetzan, Tanaris", type = "DISTANT", x = 0.61, y = 0.20 },
	{ name = "Camp Mojache, Feralas", type = "DISTANT", x = 0.44, y = 0.29 },
}
local function driver(g, name, dest, price)
	local key = name:lower()
	g.W.drivers[key] = { key = key, name = name, dest = dest, price = price, state = "open", team = 3, seats = 4, mapID = 1413, x = 0.5, y = 0.5, heard = g.env.GetTime() }
end
local function tag(g, key)
	for _, p in ipairs(g.W.Mod("UI.FlightPins").Pins()) do if p.driver == key and p.tag then return p.tag end end
end

return {
	id = "maps_flight",
	title = "The flight map",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/FlightPins.lua", "UI/Map/Pins.lua" },
	parent = "screen",
	views = { "folded" },
	open = function(g)
		local w = g.w
		if g.data.window then g.UI.Toggle(true) g.wait(2) end
		w:openTaxiMap(g.c, ROWS)
		g.wait(1.5)
	end,
	frame = function(g) return g.env.WuberFlightPins end,
	allow = {
		{ kind = "words", state = "window", key = "^words$", reason = "the words are those of Wuber's window beside the map" },
		{ kind = "windows", state = "window", key = "^Bird%.lua:%d+ Button", known = "the early bird's card reaches 28 points over the window beside a flight map (UI/Bird.lua places it)" },
	},
	states = {
		{ id = "one", title = "one driver", data = function(g) driver(g, "Lou Carter", "Ratchet", 15000) return {} end, shows = { "1g 50s" } },
		{ id = "prices", title = "a price at many flight points", data = function(g)
				driver(g, "Lou Carter", "Ratchet", 15000) driver(g, "Mia Runner", "Crossroads", 5000) driver(g, "Bob Stone", "Thunder Bluff", 20000)
				driver(g, "Ann Lee", "Everlook", 125000) driver(g, "Kit Marsh", "Gadgetzan", 30000) driver(g, "Tod Vale", "Splintertree Post", 10000)
				return {}
			end, shows = { "1g 50s", "50s", "2g", "1g", "%s · no flight" } },
		{ id = "quiet", title = "a very low price where nobody else goes", data = function(g)
				g.W.DriverList.Quiet = function(d) return d.price < 1000 end
				driver(g, "Lou Carter", "Ratchet", 200) driver(g, "Mia Runner", "Crossroads", 15000)
				return {}
			end, shows = { "2s", "1g 50s" } },
		{ id = "tip", title = "under the mouse", data = function(g) driver(g, "Lou Carter", "Ratchet", 15000) return {} end, shows = { "1g 50s" },
			after = function(g) g.c:hoverOn(tag(g, "lou carter")) g.wait(0.5) end },
		{ id = "tip_no_flight", title = "under the mouse, where no flight goes", data = function(g) driver(g, "Kit Marsh", "Gadgetzan", 30000) return {} end,
			shows = { { "No flight discovered here yet.", anywhere = true, part = true } },
			after = function(g) g.c:hoverOn(tag(g, "kit marsh")) g.wait(0.5) end },
		{ id = "window", title = "beside Wuber's window", data = function(g)
				driver(g, "Lou Carter", "Ratchet", 15000) driver(g, "Mia Runner", "Crossroads", 5000)
				return { window = true }
			end, shows = { "1g 50s", "50s" } },
	},
}
