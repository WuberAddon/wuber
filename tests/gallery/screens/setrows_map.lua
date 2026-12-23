-- Settings: Map (UI.Settings.Rows, Mod.Data "map" and a Pioneer's own "mapAdv").
return {
	id = "setrows_map", title = "Settings: Map", side = "settings",
	views = { "folded" },
	files = { "UI/Settings/Rows.lua" },
	open = function(g) g.UI.OpenSettings("map") end,
	frame = function(g) return g.W.Mod("UI.Settings.Rows").Shown(g.data == "pioneer" and "mapAdv" or "map").frame end,
	data = function(g)
		g.env.OpenMapAPI = g.data == "openmap" and {} or nil
		g.W.SetAdvanced(g.data == "pioneer")
		if g.data == "pioneer" then g.W.PIONEERS = { riders = { [g.W.Ruleset() or "here"] = { g.W.Me() } }, drivers = {} } end
	end,
	states = {
		{ id = "plain", title = "without OpenMap", shows = { "Drivers on the world map", "Best with OpenMap: not installed", "Minimap button" } },
		{ id = "openmap", title = "with OpenMap", data = "openmap", shows = { "Best with OpenMap: installed" } },
		{ id = "pioneer", title = "a Pioneer's emblem", data = "pioneer", shows = { "Show my Pioneer emblem" } },
	},
}
