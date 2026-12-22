-- Rider: the Passenger list, the album of the Stowaways picked up.
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

local function choose(i)
	return function(g)
		g.click(g.UI.state.screens.stowList.cells[i])
		g.wait(1)
	end
end
local function full()
	local out = {}
	for i = 1, 8 do out["s" .. i] = { n = i * 9, where = "Stranglethorn Vale", best = 30 + i, clean = i % 2 == 0 } end
	return out
end

return {
	id = "explore_list",
	title = "Passenger list",
	side = "rider",
	files = { "UI/Stow/List.lua", "UI/Stow/Card.lua" },
	open = function(g) g.W.Stow.OpenList() g.wait(2) end,
	frame = function(g) return g.UI.state.screens.stowList.frame end,
	data = function(g)
		M.spots(g.W, M.day())
		M.album(g.W, g.data or M.albumCopy())
	end,
	views = { "folded" },
	words = { folded = 90 },
	states = {
		{ id = "some", title = "three on board: the latest one", shows = { "Passenger list", "%d of %d picked up", "Best time: %s", "Clean pickup" } },
		{ id = "missing", title = "a missing one chosen: its shadow and its hint", after = choose(8), shows = { "Not picked up yet", "Only out when it should be asleep." } },
		{ id = "empty", title = "nobody on board", data = {}, shows = { "Passenger list", { "Nobody on board yet.", part = true }, { "%d are out today.", part = true }, "Not picked up yet" } },
		{ id = "full", title = "all eight", data = full(), after = choose(5), shows = { "%d of %d picked up", "Roundabout" } },
	},
}
