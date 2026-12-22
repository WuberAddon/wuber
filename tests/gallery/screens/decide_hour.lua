-- Driver: the WUBER HOUR pop-up of 4:15 (UI/Driver/Decide.lua), with the window shut and beside the open window.
return {
	id = "decide_hour",
	title = "WUBER HOUR pop-up",
	side = "driver",
	class = "WARLOCK",
	spot = "Undercity",
	files = { "UI/Driver/Decide.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 25 },
	open = function(g)
		g.UI.SelectTab(g.data or "Trips")
		g.wait(0.5)
		if not g.data then g.UI.Toggle(false) end
		g.W.Driver.ShowWuberHourPop(true)
		g.wait(1)
	end,
	frame = function(g) return g.W.Driver.WuberHourPopCard() end,
	states = {
		{ id = "alone", title = "the window is shut", shows = { "WUBER HOUR at 4:20", "67s summons for an hour, and riders see you first.", "Join today", "Not today", "Every day" } },
		{ id = "beside", title = "beside the window", data = "Trips", shows = { "Join today", "Not today", "Every day" } },
	},
}
