-- A raincheck offered while the window is open (UI/Moments.lua): a sheet over the page, down to the tab bar.
return {
	id = "moments_offer",
	title = "Moments: a raincheck offered in the open window",
	side = "rider",
	files = { "UI/Moments.lua" },
	open = function(g)
		g.UI.Toggle(true)
		g.UI.SelectTab("Ride")
		g.wait(3)
		local rc = { id = "g1", state = "offered", driver = g.data.driver, cover = g.data.cover, expires = g.data.day and g.env.time() + 6 * 86400 or nil }
		g.W.Raincheck.Mine = function() return { rc } end
		g.UI.RaincheckOffer()
		g.wait(1)
	end,
	frame = function(g) return g.UI.state.rcOffer end,
	states = {
		{ id = "offer", title = "a raincheck offered", data = { driver = "Anita Lift", cover = 5000, day = true }, shows = { "Raincheck", "Accept", "No thanks" } },
		{ id = "long", title = "a long name, neither amount nor date", data = { driver = "Wolfgangbert Runner" }, shows = { "Raincheck", "Accept", "No thanks" } },
	},
}
