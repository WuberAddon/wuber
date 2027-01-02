-- The end of a shift: the sum, the next title, the fair split
local D = dofile("tests/gallery/screens/sheets.lua")
local set = D.data
D.id, D.allow = "web_shift", nil
D.data = function(g)
	set(g)
	local W, DR = g.W, g.W.Drive
	g.data.sum.cut = { rule = "clicks", pct = 40, rows = { { me = true, key = W.myKey, name = W.Me(), casts = 9, clicks = 3, share = 67500 },
		{ name = "Nia Walker", key = "nia walker", casts = 3, clicks = 9, share = 58500 }, { name = "Bob Stone", key = "bob stone", casts = 0, clicks = 12, share = 54000 } } }
	DR.RankInfo = function() local a, b = W.RANKS[2], W.RANKS[3] return { rung = 2, title = a.title, n = 41, nextAt = b.at, toNext = b.at - 41 } end
	W.Driver.Today = function() return 12, 180000 end
	DR.RidersHelped = function() return 0 end
	DR.IsOpen = function() return false end
end
D.states = { { id = "crew", views = { "folded" }, data = { sheet = "shift", group = true, price = 15000, sum = { rides = 12, copper = 180000, tips = 14000, open = 7200, bestHour = 20, bestCopper = 105000, at = 2 } },
	shows = { "Shift complete", "Nice" } } }
return D
