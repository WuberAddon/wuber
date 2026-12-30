-- Driver: the Drive tab of any class but a Warlock, before driving is set up (UI/Driver/Wizard.lua). A Warlock's is crew_wizard.
return {
	id = "driveparts_welcome",
	title = "Drive tab: not a Warlock",
	side = "driver",
	class = "MAGE",
	views = { "folded" }, -- (the page has no wide form)
	spot = "Undercity",
	files = { "UI/Driver/Wizard.lua" },
	words = { folded = 130, unfolded = 130 },
	data = function(g)
		local d, W = g.data or {}, g.W
		W.SetAdvanced(d.advanced == true)
		local ch = W.Char()
		ch.wizard, ch.welcomed, ch.drive, ch.crew, ch.driveTab = false, false, false, {}, true
	end,
	open = function(g)
		g.UI.SelectTab("Drive")
		g.wait(2)
	end,
	frame = function(g) return g.W.Mod("UI.Driver.Wizard").view.frame end,
	states = {
		{ id = "simple", title = "Simple, nobody there", shows = { "You need a Warlock", "Invite a friend" } },
	},
}
