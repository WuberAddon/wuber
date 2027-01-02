local D = dofile("tests/gallery/screens/earnings.lua")
local w
for _, s in ipairs(D.states) do if s.id == "week" then w = s end end
w.data.rating = nil
w.data.rides, w.data.records.rides = 52, 412
local set = D.data
D.data = function(g) -- (no hour that was open too short: its bar is an empty outline)
	set(g)
	local hours = g.W.Drive.Hours
	g.W.Drive.Hours = function(...)
		local out = hours(...)
		out[9] = { copper = 0, rides = 0, open = 0, asks = 0 }
		out[23].open, out[23].copper = 60, 52000
		return out
	end
end
D.id, D.allow, D.states = "web_earnings", nil, { w }
return D
