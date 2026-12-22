-- A toast (UI/Toasts.lua) while Wuber's window is open, narrow and wide: beside it or over its top, never over its buttons.
local function drivers(g)
	local W, now = g.W, g.env.GetTime()
	W.db.rides = {}
	for i = 1, 3 do W.db.rides[i] = { driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, at = 1000 + i } end
	for _, d in ipairs({ { "Mia Runner", "Undercity", 5000 }, { "Bob Stone", "Ratchet", 6000 } }) do
		local key = d[1]:lower()
		W.drivers[key] = { name = d[1], key = key, dest = d[2], price = d[3], state = "open", team = 3, crew = 3, queue = 0, service = d[1] .. "'s Rides", heard = now }
	end
end

local SHOW = {
	note = function(g) return g.UI.Toast(g.W.L["You left your group"], "info") end,
	button = function(g)
		return g.UI.Toast(g.W.Lf("%s now drives to %s for %s", "Mia", g.W.PlaceLabel("Undercity"), g.W.Money(5000)), "favonline", function() end, true,
			{ label = g.W.L["Ride"], fn = function() end })
	end,
	ask = function(g)
		return g.UI.Toast(g.W.L["Stay a minute for the next portal?"], "stay", nil, true,
			{ { label = g.W.L["Stay"], fn = function() end }, { label = g.W.L["Leave"], fn = function() end } })
	end,
}
local up
local function show(g)
	up = SHOW[g.state](g)
	g.wait(0.8)
end

return {
	id = "toasts_window",
	title = "A toast beside the open window",
	side = "rider",
	files = { "UI/Toasts.lua" },
	parent = "screen",
	data = drivers,
	open = function(g)
		g.UI.Toggle(true)
		g.wait(2)
	end,
	frame = function(g)
		if not up or not up:IsVisible() then show(g) end
		return up
	end,
	states = {
		{ id = "note", title = "a note", after = show, shows = { "You left your group" } },
		{ id = "button", title = "one button", after = show, shows = { "%s now drives to %s for %s", "Ride" } },
		{ id = "ask", title = "two buttons", after = show, shows = { "Stay a minute for the next portal?", "Stay", "Leave" } },
	},
}
