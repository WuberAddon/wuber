-- Wuber Helper's web address to copy (UI/InFlight.lua). The row with the realm's type on Ride home is in home_realm.lua.
return {
	id = "inflight",
	title = "Wuber Helper: the address to copy",
	side = "rider",
	spot = "Undercity",
	files = { "UI/InFlight.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 45 },
	open = function(g)
		g.UI.ShowHelperCopy()
		g.wait(3)
	end,
	frame = function(g) return g.UI.HelperCopyBox() end,
	states = {
		{ id = "copy", title = "the web address to copy", shows = { "Get Wuber Helper" } },
	},
}
