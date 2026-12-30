-- Rider: the ride from the driver's yes to the summon. Its made-up rides are shared with the tests: tests/v3_slots_riding/rides.lua.
local Rides = dofile("tests/v3_slots_riding/rides.lua")

return Rides.gallery("riding", {
	id = "slots_riding",
	title = "Riding: from the driver's yes to the summon",
	side = "rider",
	files = { "UI/Rider/Ride.lua" },
	parent = "window",
	open = function(g) g.UI.Show("found") end,
	frame = function(g) return g.UI.state.screens.found.frame end,
})
