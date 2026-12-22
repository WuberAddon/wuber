-- Rider: the Trophy shelf over the Trips tab.
local function open(g)
	g.UI.SelectTab("Trips")
	g.UI.OpenShelf()
	g.wait(1)
end

return {
	id = "trips_shelf",
	title = "Trophy shelf",
	side = "rider",
	files = { "UI/Rider/Shelf.lua", "UI/Rider/Trips.lua" },
	parent = "window",
	open = open,
	frame = function(g) return (g.UI.ShelfFrame()) end,
	words = { folded = 90, unfolded = 150 },
	allow = {
		{ kind = "covered", state = "none,some,titles", key = "^Trips%.lua:%d+%(Forms%.lua%) Button covered by Shelf%.lua", reason = "the trips behind the open sheet" },
		{ kind = "clipped", state = "none,some,titles", words = { "Explorer", "Weekend Warrior", "First Light" }, reason = "it crosses the edge of a page that scrolls and fades there" },
	},
	states = {
		{ id = "none", title = "nothing earned yet", shows = { "Trophy shelf", "%s of %s earned", "Rides", "First Ride" } },
		{ id = "some", title = "a rider and driver of some weeks", data = 40, shows = { "Trophy shelf", "%s of %s earned", "Rides", "First Ride" } },
		{ id = "titles", title = "scrolled down to the titles", data = 40, shows = { "Trophy shelf", "Driver titles" },
			after = function(g)
				local sheet, _, heads = g.UI.ShelfFrame()
				for _, head in ipairs(heads) do if head.group == "titles" then sheet.column:Reveal(head.list:Row("title4")) end end
				g.wait(2)
			end },
	},
	data = function(g)
		g.W.db.rides, g.W.db.milestones = {}, {}
		local now = g.env.GetServerTime()
		for i = 1, g.data or 0 do
			g.W.db.rides[i] = { dest = i % 2 == 0 and "Undercity" or "Booty Bay", driver = "Mia Runner", at = now - (g.data - i) * 43200,
				saved = 600, price = 5000, stars = 5 }
		end
		g.W.RebuildTotals()
		if g.data then g.W.Char().rank = { n = 130, seen = {} } end
	end,
}
