-- Rider: the card beside the flight map, once per account.
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

return {
	id = "explore_card",
	title = "The card beside the flight map",
	side = "rider",
	files = { "UI/Rider/FlightMap.lua" },
	parent = "screen",
	open = function(g)
		g.UI.Toggle(false)
		g.UI.FlightMap.TryCard(g.UI.FlightMap.StandIn())
		g.wait(1)
	end,
	frame = function(g) return g.UI.FlightMap.Card() end,
	data = function(g)
		g.W.db.coach, g.W.db.hints = true, nil
		M.flights(g.W, 3)
	end,
	views = { "folded" },
	words = { folded = 40 },
	states = { { id = "card", title = "a continent was just counted", shows = { "FLIGHT PATHS NOTED", "%d of %d in %s", "Show me" } } },
}
