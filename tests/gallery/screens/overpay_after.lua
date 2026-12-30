-- Far too much gold in a trade (UI/Overpay.lua): the note after it, 20 seconds long, on the rider's and on the driver's screen.
local LONG = "Bartholomewx Strongarm-Stitches"
local RIDER, DRIVER = { "That was a lot of gold", "You paid %s %s, not %s.", "Not a tip? Ask for %s back." },
	{ "That was a lot of gold", "%s paid you %s, not %s.", "Not a tip? Hand back %s." }

local function play(g)
	local M, d = g.W.Mod("UI.Overpay"), g.data
	M.Show(d.driver and M.Driver({ name = d.name or "Pip Rider", key = "pip rider", price = d.due, paid = d.gold }, d.gold, d.gold - d.due)
		or M.Rider({ id = "g1", driver = d.name or "Mia Runner", price = d.due }, d.gold, d.name or "Mia Runner"))
	g.wait(1.5)
end
return {
	id = "overpay_after",
	title = "Far too much gold, after the trade",
	files = { "UI/Overpay.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 60 },
	open = function(g)
		g.wait(3)
		play(g)
	end,
	frame = function(g)
		local f = g.UI.OverpayNote()
		if not (f and f:IsVisible()) then play(g) end -- (one that has had its seconds comes again for the next look)
		return g.UI.OverpayNote()
	end,
	states = {
		{ id = "rider", title = "the rider paid 85g for 85s", data = { gold = 850000, due = 8500 }, shows = RIDER },
		{ id = "driver", title = "the driver got it", data = { driver = true, gold = 850000, due = 8500 }, shows = DRIVER },
		{ id = "rider_long", title = "the longest name and sums", data = { name = LONG, gold = 98765432, due = 1234567 }, shows = RIDER },
		{ id = "driver_long", title = "the same for the driver", data = { driver = true, name = LONG, gold = 98765432, due = 1234567 }, shows = DRIVER },
	},
}
