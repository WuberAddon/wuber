-- Driver: the Drive tab of a character who is not a Warlock (UI/Driver/Wizard.lua).
return {
	id = "driveparts_service",
	title = "Drive tab: any other class, Advanced mode",
	side = "driver",
	class = "MAGE",
	views = { "folded" }, -- (the page has no wide form)
	spot = "Undercity",
	files = { "UI/Driver/Wizard.lua" },
	words = { folded = 130, unfolded = 130 },
	data = function(g)
		local W = g.W
		W.SetAdvanced(true) -- (Simple shows the Drive tab to a Warlock only)
		local ch = W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.crew = false, false, false, {}
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.wait(2)
	end,
	frame = function(g) return g.W.Mod("UI.Driver.Wizard").view.frame end,
	states = {
		{ id = "service", title = "a Warlock friend casts", shows = { "You need a Warlock", "Invite a friend" } },
	},
}
