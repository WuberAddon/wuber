-- The ride: the portal opens (tracker), landed (pay), a stranger's trade (stranger)
local Rides = dofile("tests/v3_slots_riding/rides.lua")
local function get(id, more)
	local s = Rides.get(id)
	s.ride.price = 15000
	s.driver = { badge = false, rank = 640 }
	for k, v in pairs(more or {}) do s[k] = v end
	return s
end
local all = { tracker = get("one_tap"), pay = get("arrived", { tip = 10 }), stranger = get("stranger", { tip = 10 }) }
local D = { id = "web_ride", title = "The ride", side = "rider", files = { "UI/Rider/Ride.lua" }, parent = "window", views = { "folded" },
	data = function(g) Rides.before(g.w, g.c, g.data) end,
	open = function(g) g.UI.Show("found") end,
	frame = function(g) return g.UI.state.screens.found.frame end, states = {} }
for id, s in pairs(all) do
	D.states[#D.states + 1] = { id = id, data = s, shows = { "Mia Runner" }, after = function(g) Rides.later(g.w, g.c, s) g.wait(3) end }
end
table.sort(D.states, function(a, b) return a.id < b.id end)
D.states[3].shows = { "Clickers" } -- (tracker)
D.states[2].shows = { { "isn't your driver", part = true } }
return D
