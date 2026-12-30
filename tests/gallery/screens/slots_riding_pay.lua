-- Rider: landed, the fare is due. Its made-up rides are shared with the tests: tests/v3_slots_riding/rides.lua.
local Rides = dofile("tests/v3_slots_riding/rides.lua")

return Rides.gallery("pay", {
	id = "slots_riding_pay",
	title = "Pay: landed, the fare is due",
	side = "rider",
	files = { "UI/Rider/Ride.lua", "UI/Rider/Pay.lua" },
	parent = "window",
	open = function(g) g.UI.Show("found") end,
	allow = {
		{ kind = "missing", state = "flight", locale = "deDE", key = "Der Flug hierher kostet", reason = "German with the check's wider letters fills the page: the line about flying makes way for the tips and the buttons (Ride.lua, s.Lay)" },
	},
	frame = function(g) return g.UI.state.screens.found.frame end,
})
