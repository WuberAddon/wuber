-- Driver: the Drive tab of a Warlock who has not set up driving yet (UI/Driver/Build.lua).
return {
	id = "driveparts_welcome",
	title = "Drive tab: welcome, a Warlock",
	side = "driver",
	class = "WARLOCK",
	views = { "folded" }, -- (the page has no wide form)
	spot = "Undercity",
	files = { "UI/Driver/Build.lua" },
	words = { folded = 130, unfolded = 130 },
	data = function(g)
		local d, W = g.data or {}, g.W
		W.SetAdvanced(d.advanced == true)
		local ch = W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.crew = false, false, false, {}
		ch.ownServiceNudged = false
		W.ClickTotal = function() return d.clicks or 0 end
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.wait(2)
	end,
	frame = function(g) return g.W.Driver.ui.welcome end,
	states = {
		{ id = "simple", title = "Simple", shows = { "Sell summons with Wuber", "Set up driving", "What you need", "A price" } },
		{ id = "advanced", title = "Advanced: with the link under the button", data = { advanced = true }, shows = { "Sell summons with Wuber", "Set up driving", "Just open the console", "What you need" } },
		{ id = "nudge", title = "a Warlock who has clicked 25 portals", data = { clicks = 25 }, shows = { "You know the job. Start your own service?", "Show me", "Set up driving", "Sell summons with Wuber" } },
	},
}
