-- The showcase of the living effects (Settings > This window > Test living effects, "/wuber theme test"): three of its moments.
local function at(seconds) return function(g) g.UI.ThemePicker.RunTest() g.wait(seconds) end end
local over = "the showcase is a floating card over the home screen, it covers what is behind it"
return {
	id = "look_showcase", title = "Test living effects", side = "settings",
	words = { folded = 75 },
	parent = "screen",
	files = { "UI/Settings/ThemePicker.lua" },
	open = function(g) if not g.UI.IsShown() then g.UI.Toggle(true) g.wait(2) end end,
	frame = function(g) return g.env.WuberThemeTestFrame end,
	states = {
		{ id = "first", title = "it begins", views = { "folded" }, after = at(1), shows = { "Liquid button fill" } },
		{ id = "count", title = "the number counts up", views = { "folded" }, after = at(10) },
		{ id = "last", title = "near its end", views = { "folded" }, after = at(16.5) },
	},
	allow = {
		{ kind = "covered", state = "first,count,last", key = "^Home%.lua:%d+", reason = over },
		{ kind = "covered", state = "first,count,last", key = "^FlightMap%.lua:%d+ Button", reason = over }, -- (the travel map's own button)
		{ kind = "covered", state = "first,count,last", key = "^Window%.lua:%d+%(Widgets%.lua%) Button", reason = over }, -- (the smallest phone is no larger than the card)
		{ kind = "windows", state = "first,count,last", key = "WuberThemeTestFrame", reason = over },
	},
}
