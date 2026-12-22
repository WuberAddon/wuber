-- The window itself: glass, frame, status line, island and tab strip, with the pages of today in it.
local function ride(state, more)
	return function(g)
		local r = { id = "shell-ride", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = state, at = g.env.GetTime() }
		for k, v in pairs(more or {}) do r[k] = v end
		g.W.ride = r
		g.UI.SelectTab("Trips") -- (from another tab the island says how the ride goes, and brings it back)
		g.UI.Refresh(true)
	end
end

-- (what the island says is no part of a state: a look may have no island. tests/v3_shell/ asks for its words)
local TABS = { { "Ride", anywhere = true }, { "Trips", anywhere = true }, { "Drive", anywhere = true } }

return {
	id = "shell",
	title = "The window",
	side = "rider",
	files = { "UI/Window.lua", "UI/Phone.lua", "UI/Fold.lua" },
	parent = "window",
	open = function(g) g.UI.SelectTab(g.data or "Ride") end,
	frame = function(g) return g.UI.state.phone end,
	states = {
		{ id = "home", title = "at rest, the Ride tab", shows = TABS },
		{ id = "asking", title = "a driver is being looked for", data = "Trips", after = ride("requesting"), shows = TABS },
		{ id = "opening", title = "the portal is opening", data = "Trips", after = ride("portal", { ritual = { phase = "h", tapped = 1, need = 2 } }),
			shows = TABS },
		{ id = "arrived", title = "arrived, a price to pay", data = "Trips", after = ride("arrived"), shows = TABS },
		{ id = "tall", title = "the tall window", views = { "folded" }, data = "Trips", after = function(g)
			g.W.db.winHeight = "tall"
			g.W.Fire("SETTINGS", "winHeight")
		end, shows = TABS },
		{ id = "settings", title = "Settings on the glass", views = { "folded" }, after = function(g) g.UI.OpenSettings() end, shows = { { "Settings", anywhere = true } } },
	},
}
