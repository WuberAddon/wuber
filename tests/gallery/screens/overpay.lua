-- Far too much gold in a trade (UI/Overpay.lua): the red card beside the game's trade window while it is typed. The made-up rides and the
-- trade window are the riding page's (tests/v3_slots_riding/rides.lua).
local Rides = dofile("tests/v3_slots_riding/rides.lua")
local MIA = Rides.DRIVER
local WORDS = { "Check the gold!", "You typed", "You only owe" }

local function state(id, title, typed, price, more)
	return { id = id, title = title, shows = WORDS, data = { page = "strip", ride = { state = "paying", price = price }, trade = MIA, typed = typed, at = more } }
end
return {
	id = "overpay",
	title = "Far too much gold, before the trade",
	side = "rider",
	files = { "UI/Overpay.lua" },
	parent = "screen",
	views = { "folded" },
	words = { folded = 60 }, -- (the strip under the trade window is counted with it)
	data = function(g) Rides.before(g.w, g.c, g.data) end,
	open = function() end,
	frame = function(g)
		if not (g.UI.OverpayCard() and g.UI.OverpayCard():IsVisible()) then
			Rides.later(g.w, g.c, g.data)
			g.wait(1)
			if g.UI.IsShown() then g.UI.Toggle(false) end
			g.wait(1)
		end
		return g.UI.OverpayCard()
	end,
	states = {
		state("typed", "85g was typed for 85s", 850000, 8500),
		state("longest", "the longest sums", 98765432, 1234567),
	},
}
