-- Rider: asked, nobody said yes yet. Its made-up rides are shared with the tests: tests/v3_slots_riding/rides.lua.
local Rides = dofile("tests/v3_slots_riding/rides.lua")

return Rides.gallery("finding", {
	id = "slots_riding_finding",
	title = "Finding: asked, nobody said yes yet",
	side = "rider",
	files = { "UI/Rider/Ride.lua" },
	parent = "window",
	open = function(g) g.UI.Show("finding") end,
	frame = function(g) return g.UI.state.screens.finding.frame end,
})
