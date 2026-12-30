-- Rider: the World view, both continents in the right half of the wide window (UI/Rider/WorldMap.lua, UI/Rider/SeaRoute.lua), one
-- state for each thing it can show. The game's own map art is a grey block here, and its lines (flights, the way) are not drawn.
local function driver(g, name, dest, state, price, more)
	local d = { key = name:lower(), name = name, dest = dest, state = state or "open", price = price or 10000, team = 3, queue = 0,
		service = "Rides", heard = g.env.GetTime() }
	for k, v in pairs(more or {}) do d[k] = v end
	g.W.drivers[d.key] = d
end
local function map(g) return g.W.Mod("UI.Rider.WorldMap") end
-- the page tells the map where to: a way there, or only a place
local function way(from, to)
	return function(g)
		map(g).Show("world", { route = { from = from, to = to }, focus = to })
		g.wait(2)
	end
end
local function wishes(g, list, mine)
	g.W.Bounty.Demand = function() return list end
	g.W.Bounty.Mine = function() return mine and { place = mine } or nil end
end
local function usual(g)
	g.W.db.fxNoNative = true -- (the crowns turned by Wuber itself: the gallery cannot draw the game's own turning of a sheet)
	driver(g, "Bob Stone", "Ratchet", "open", 15000)
	driver(g, "Mia Runner", "Gadgetzan", "open", 12500, { queue = 2 })
	driver(g, "Cal Cole", "Gadgetzan", "busy", 20000)
	driver(g, "Nia Walker", "Everlook", "open", 20000)
	driver(g, "Dee Dark", "Undercity", "open", 17500)
	driver(g, "Eve Ember", "Kargath", "open", 22500)
	driver(g, "Fay Fern", "Booty Bay", "busy", 15000)
	driver(g, "Gil Gray", "Light's Hope Chapel", "paused", 10000)
	g.W.IsCreator = function(key) return key == "dee dark" end
	g.W.IsVig = function(key) return key == "nia walker" end
end
local function crowded(g)
	for i, at in ipairs({ "Orgrimmar", "Ratchet", "The Crossroads", "Thunder Bluff", "Gadgetzan", "Everlook", "Splintertree Post", "Camp Taurajo",
		"Freewind Post", "Camp Mojache", "Undercity", "Tarren Mill", "Hammerfall", "Kargath", "Grom'gol", "Booty Bay", "Stonard", "Flame Crest", "Light's Hope Chapel" }) do
		driver(g, "Driver " .. ("abcdefghijklmnopqrstuvwxyz"):sub(i, i), at, i % 5 == 0 and "busy" or "open", 10000 + i * 500)
		if i % 3 == 0 then driver(g, "Second " .. ("abcdefghijklmnopqrstuvwxyz"):sub(i, i), at, "open", 30000) end
	end
	wishes(g, { { place = "Ratchet", riders = 12 }, { place = "Moonglade", riders = 99 }, { place = "Undercity", riders = 3 } })
end

local FRAME = { { "Here", anywhere = true }, { "World", anywhere = true }, "Kalimdor", "Eastern Kingdoms", "Flight", "Driver", "Wanted" }
local function with(...)
	local out = { unpack(FRAME) }
	for _, s in ipairs({ ... }) do out[#out + 1] = s end
	return out
end

return {
	id = "world",
	title = "World view",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Rider/WorldMap.lua", "UI/Rider/SeaRoute.lua" },
	views = { "unfolded" },
	words = { unfolded = 140 }, -- (with the drivers of the Ride page beside it)
	data = function(g)
		for k in pairs(g.W.drivers) do g.W.drivers[k] = nil end
		g.W.db.mapView = "world"
		wishes(g, {})
		if type(g.data) == "function" then g.data(g) end
	end,
	open = function(g)
		g.UI.SelectTab("Ride")
		map(g).Show("world", { route = false, focus = false })
	end,
	frame = function(g) return map(g).cache.last.view end,
	states = {
		{ id = "quiet", title = "nobody online", shows = with("Boat or zeppelin") },
		{ id = "drivers", title = "drivers of every kind", data = usual, shows = with("Boat or zeppelin") },
		{ id = "crowded", title = "a busy evening", data = crowded, shows = with() },
		{ id = "own", title = "I drive myself", data = function(g)
			usual(g)
			g.W.DriverBeacon = function() return { dest = "Undercity", price = 15000 } end
		end, shows = with("You") },
		{ id = "wishes", title = "what riders want", data = function(g)
			wishes(g, { { place = "Everlook", riders = 3 }, { place = "Kargath", riders = 12 }, { place = "Gadgetzan", riders = 1 } }, "Everlook")
			driver(g, "Bob Stone", "Ratchet", "open", 15000)
		end, shows = with() },
		{ id = "flight", title = "a way on this side of the sea", data = usual, after = way("Orgrimmar", "Gadgetzan"), shows = with() },
		{ id = "zeppelin", title = "a way by zeppelin", data = usual, after = way("Orgrimmar", "Tarren Mill"), shows = with("continues by zeppelin") },
		{ id = "boat", title = "a way by boat (Alliance)", data = function(g)
			g.W.Faction = function() return "A" end
			driver(g, "Bob Stone", "Booty Bay", "open", 15000)
			driver(g, "Mia Runner", "Theramore Isle", "open", 12500)
		end, after = way("Ratchet", "Booty Bay"), shows = with("Boat", "continues by boat") },
		{ id = "searched", title = "a place on the search line, with a wish on it", data = function(g)
			usual(g)
			wishes(g, { { place = "Winterspring", riders = 1 }, { place = "Hammerfall", riders = 4 } })
		end, after = function(g)
			map(g).Show("world", { route = false, focus = "Hammerfall" })
			g.wait(2)
		end, shows = with() },
		{ id = "unknown", title = "in a dungeon: no place of my own", data = function(g)
			usual(g)
			g.env.C_Map.GetBestMapForUnit = function() return nil end
		end, shows = with() },
		{ id = "plain", title = "without the game's map art", data = function(g)
			usual(g)
			g.env.C_Map.GetMapArtLayers = function() return nil end
			map(g).WM.LEGACY = {}
			map(g).Reset()
		end, after = way("Orgrimmar", "Everlook"), shows = with() },
	},
}
