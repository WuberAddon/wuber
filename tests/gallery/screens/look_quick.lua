-- Quick setup (UI.QuickSetup, "/wuber theme setup"): the look, the theme, a living skin, how much moves.
return {
	id = "look_quick", title = "Quick setup", side = "settings",
	words = { folded = 75 }, -- (was 70: at the largest window size more of the longer Ride home looks out behind the card)
	parent = "screen",
	files = { "UI/QuickSetup.lua" },
	open = function(g)
		if not g.UI.IsShown() then g.UI.Toggle(true) g.wait(2) end
		g.UI.QuickSetup.Open((g.data or {}).step)
		g.wait(1)
	end,
	frame = function(g) return g.env.WuberQuickSetupFrame end,
	states = {
		{ id = "looks", title = "1: the look", views = { "folded" }, shows = { "Choose your look", "Phone", "Next" } },
		{ id = "theme", title = "2: the theme", views = { "folded" }, data = { step = "theme" }, shows = { "Theme", "Daylight", "Back" } },
		{ id = "skins", title = "3: a living skin", views = { "folded" }, data = { step = "skins" }, shows = { "Moving looks", "Frost" } },
		{ id = "motion", title = "4: how much moves", views = { "folded" }, data = { step = "motion" }, shows = { "Movement", "Calm", "Looks good" } },
	},
	allow = {
		{ kind = "covered", state = "looks,theme,skins,motion", key = "^Window%.lua:%d+", reason = "the Quick setup card is a modal card over the home screen, it covers what is behind it" },
		{ kind = "covered", state = "looks,theme,skins,motion", key = "^Home%.lua:%d+", reason = "the Quick setup card is a modal card over the home screen, it covers what is behind it" },
		{ kind = "covered", state = "looks,theme,skins,motion", key = "^FlightMap%.lua:%d+", reason = "the Quick setup card is a modal card over the home screen, it covers what is behind it" },
		{ kind = "covered", state = "looks,theme,skins,motion", key = "^Phone%.lua:%d+", reason = "the Quick setup card is a modal card over the home screen, it covers what is behind it" },
		{ kind = "windows", state = "looks,theme,skins,motion", key = "WuberQuickSetupFrame", reason = "the Quick setup card is a modal card over the home screen" },
	},
}
