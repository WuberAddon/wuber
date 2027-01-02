local D = dofile("tests/gallery/screens/recap_week.lua")
local w
for _, s in ipairs(D.states) do if s.id == "both" then w = s end end
w.data.week.gold = 347500
local open = D.open
D.open = function(g)
	local t = g.env.time
	g.data.week.from, g.data.week.to = t({ year = 2026, month = 12, day = 21, hour = 0 }), t({ year = 2026, month = 12, day = 28, hour = 0 })
	open(g)
end
D.id, D.states = "web_week", { w }
return D
