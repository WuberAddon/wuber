-- Rider: the words under the game's trade window that say what to type. Its made-up rides are shared with the tests:
-- tests/v3_slots_riding/rides.lua.
local Rides = dofile("tests/v3_slots_riding/rides.lua")

return Rides.gallery("strip", {
	id = "slots_riding_strip",
	title = "Pay: the words under the game's trade window",
	side = "rider",
	files = { "UI/Rider/Pay.lua" },
	parent = function(g) return g.env.TradeFrame end, -- (it hangs under the game's own window)
	open = function() end,
	frame = function(g) return Rides.strip(g.c) end,
})
