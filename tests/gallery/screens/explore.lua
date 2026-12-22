-- Rider: Explore, the page with today's Stowaways over the flight map.
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

local function data(g)
	local W, d = g.W, g.data or {}
	W.db.stowOff = d.off
	W.Char().fly = nil
	if d.known then M.flights(W, d.known, d.seen) end
	M.spots(W, d.spots or M.day())
	M.album(W, d.album or M.albumCopy())
	M.drivers(W, d.drivers or M.PRICES)
end
local function column(g) return g.UI.state.screens.flightmap.column end
local function to(part)
	return function(g)
		local c = column(g)
		c.scroll:ScrollTo(part and c.body:GetTop() - g.UI.state.screens.flightmap[part]:GetTop() - 16 or c.scroll.max, true)
		g.wait(2)
	end
end
local GOT = { got = true }

return {
	id = "explore",
	title = "Explore",
	side = "rider",
	files = { "UI/Rider/FlightMap.lua", "UI/Stow/Card.lua" },
	open = function(g) g.UI.Show("flightmap") g.wait(2) end,
	frame = function(g) return g.UI.state.screens.flightmap.frame end,
	data = data,
	views = { "folded" },
	words = { folded = 150 },
	states = {
		{ id = "out", title = "a usual day: the rare one is out, drivers to three of them", data = { known = 3 },
			shows = { "Explore", "%d Stowaways out today", "Rare: %s, %s to %s", "Jetlag" } },
		{ id = "here", title = "a Stowaway where you stand", data = { known = 3, spots = M.day({ [2] = { here = M.HERE } }) },
			shows = { "Explore", "A Stowaway is here!", "Pick it up" } },
		{ id = "done", title = "all of today's picked up", data = { known = 3, spots = M.day({ GOT, GOT, GOT, GOT }) },
			shows = { "All of today's Stowaways picked up.", "Next spot at %s." } },
		{ id = "map", title = "down at the flight map: how far, and drivers open now", data = { known = 3 }, after = to("headRow"),
			shows = { "Flight map", "Driver open now" } },
		{ id = "end", title = "the end of the page: nobody drives there now", data = { known = 3 }, after = to(),
			shows = { "Wuber counts your flight paths when you open a flight map. Nothing is sent. Got one of these already? Open the flight map there and it's ticked off." } },
		{ id = "one", title = "one continent counted, nobody driving, no Stowaways", data = { known = 4, seen = { [1] = 1 }, off = true, drivers = {} },
			shows = { "Explore", "%s: not counted yet", "No driver right now" } },
		{ id = "alone", title = "no Stowaways: the flight map alone", data = { known = 2, off = true }, shows = { "Explore", "Driver open now" } },
		{ id = "nothing", title = "no flight map opened yet, no Stowaways", data = { off = true }, shows = { "Explore", "Open any flight map once." } },
		{ id = "nothing_stow", title = "no flight map opened yet, down at that part", data = {}, after = to(), shows = { "Open any flight map once." } },
		{ id = "complete", title = "every flight path learned, no Stowaways", data = { known = "all", off = true }, shows = { "All %d flight paths. Nice one!" } },
		{ id = "many", title = "a new character: every path still to learn", data = { known = 1000 }, after = to("openRow"), shows = { "Driver open now" } },
	},
}
