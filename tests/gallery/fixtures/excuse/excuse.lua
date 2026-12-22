-- For tests/gallery/gallery_test.lua: the Trips tab with the words over the big number squeezed until they are cut short, and an exception for other words.
return {
	id = "excuse",
	files = { "UI/Rider/Trips.lua" },
	views = { "folded" },
	open = function(g) g.UI.SelectTab("Trips") end,
	frame = function(g) return g.UI.GetTab("Trips") end,
	data = function(g)
		g.W.db.rides = {}
		for i = 1, 40 do g.W.db.rides[i] = { dest = "Ratchet", driver = "Mia Runner", at = g.env.GetServerTime() - i * 3600, saved = 600, price = 5000 } end
		g.W.RebuildTotals()
	end,
	states = { { id = "many", after = function(g)
		local words = g.UI.trips.hero.label
		words:SetWordWrap(false)
		words:SetWidth(20)
	end } },
	allow = { { kind = "cut", state = "many", locale = "deDE", words = { "Your trips" }, known = "the heading is cut short, which it is not" } },
}
