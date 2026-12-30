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

-- Home with drivers on it, one of them the rider's usual: Home's cards lie on the glass
local function drivers(g)
	local W, now = g.W, g.env.GetTime()
	W.db.rides = {}
	for i = 1, 3 do W.db.rides[i] = { driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, at = 1000 + i } end
	for _, d in ipairs({ { "Mia Runner", "Undercity", 5000 }, { "Bob Stone", "Ratchet", 6000 } }) do
		local key = d[1]:lower()
		W.drivers[key] = { name = d[1], key = key, dest = d[2], price = d[3], state = "open", team = 3, crew = 3, queue = 0, service = d[1] .. "'s Rides", heard = now }
	end
	W.Fire("DRIVERS")
	g.UI.Refresh(true)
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
		{ id = "usual", title = "the Ride tab with drivers and the rider's usual", after = drivers, shows = { { "Undercity", anywhere = true }, TABS[1], TABS[2], TABS[3] } },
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
	allow = {
		{ kind = "clipped", state = "settings", locale = "enUS,ptBR,koKR", words = { "Look and size", "Sounds" }, reason = "the row at the lower edge of the first page of Settings, which scrolls" },
	},
}
