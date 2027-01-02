-- A ride whose portal is up, for 1g (tools/site-pictures.py)
local Rides = dofile("tests/v3_slots_riding/rides.lua")
local all = {}
for _, id in ipairs({ "portal", "two_taps" }) do
	local st = Rides.get(id)
	st.ride.price = 10000
	all[id] = true
end
local decl = Rides.gallery("riding", {
	id = "home_ride", title = "Riding", side = "rider", files = { "UI/Rider/Ride.lua" }, parent = "window",
	open = function(g) g.UI.Show("found") end,
	frame = function(g) return g.UI.state.screens.found.frame end,
})
local keep = {}
for _, s in ipairs(decl.states) do if all[s.id] then keep[#keep + 1] = s end end
decl.states, decl.allow = keep, nil
return decl
