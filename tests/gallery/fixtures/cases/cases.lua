-- For tests/gallery/gallery_test.lua: one good state and one state for each mistake the gallery must catch (the Trips tab again).
return {
	id = "cases",
	files = { "UI/Rider/Trips.lua" },
	views = { "folded" },
	open = function(g)
		if g.state == "makes" then g.env.CreateFrame("Frame", nil, g.env.UIParent) end
		if g.state == "shows" then g.UI.GetTab("Trips"):Show() end
		if g.state == "moves" then g.UI.GetTab("Trips"):SetPoint("TOPLEFT", 0, 0) end
		if g.state == "tailmakes" then return g.env.CreateFrame("Frame", nil, g.env.UIParent) end
		if g.state == "tail" then return g.UI.GetTab("Trips"):Show() end
		g.UI.SelectTab(g.state == "hidden" and "Drive" or "Trips")
	end,
	frame = function(g)
		if g.state == "elsewhere" then return g.env.WuberMinimapButton end
		if g.state == "nothing" then return nil end
		return g.UI.GetTab("Trips")
	end,
	states = {
		{ id = "good", shows = { "New rider" } },
		{ id = "hidden" },
		{ id = "elsewhere" },
		{ id = "nothing" },
		{ id = "missing", shows = { "Gold Rider" } },
		{ id = "under", after = function(g) g.UI.Show("settings") end, shows = { "New rider" } },
		{ id = "covered", after = function(g) g.UI.Celebrate("tier3", {}) end },
		{ id = "makes" },
		{ id = "shows" },
		{ id = "moves" },
		{ id = "tail" },
		{ id = "tailmakes" },
		{ id = "narrow", views = { "unfolded" }, data = function(g) g.W.db.fold.pages.trips = "closed" end },
	},
}
