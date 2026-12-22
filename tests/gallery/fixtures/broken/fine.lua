return {
	id = "fine",
	files = { "UI/Rider/Trips.lua" },
	views = { "folded" },
	open = function(g) g.UI.SelectTab("Trips") end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	states = { { id = "empty" } },
}
