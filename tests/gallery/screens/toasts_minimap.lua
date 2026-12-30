-- The minimap button (UI/Minimap.lua): at rest, its lights and number, the two pulses, and its tip.
local function driver(g, name, dest, price)
	local key = name:lower()
	g.W.drivers[key] = { name = name, key = key, dest = dest, price = price, state = "open", team = 3, crew = 3, queue = 0, heard = g.env.GetTime() }
end
local function shut(g)
	g.UI.Toggle(false)
	g.UI.RefreshMinimap()
	g.wait(1)
end

return {
	id = "toasts_minimap",
	title = "The minimap button",
	side = "rider",
	class = "WARLOCK",
	files = { "UI/Minimap.lua" },
	parent = function(g) return g.env.Minimap end,
	views = { "folded" },
	open = shut,
	frame = function(g)
		if g.state == "tip" then -- (the mouse comes again for the next look: a tip is written in the colours of its moment)
			g.c:moveMouse(5, 5)
			g.wait(0.3)
			g.c:moveMouse(g.env.WuberMinimapButton:GetCenter())
			g.wait(0.3)
		end
		return g.env.WuberMinimapButton
	end,
	states = {
		{ id = "rest", title = "at rest" },
		{ id = "open", title = "a driver is open", after = function(g)
			driver(g, "Bob Stone", "Ratchet", 6000)
			shut(g)
		end },
		{ id = "usual", title = "two drivers to her usual place", shows = { "2" }, after = function(g)
			for i = 1, 3 do g.W.db.rides[i] = { driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, at = 1000 + i } end
			driver(g, "Mia Runner", "Undercity", 5000)
			driver(g, "Bob Stone", "Undercity", 6000)
			shut(g)
		end },
		{ id = "wanted", title = "riders look and nobody drives", after = function(g)
			g.W.BusyZones.Heard("Bob", "Orgrimmar")
			g.W.BusyZones.Heard("Sue", "Orgrimmar")
			shut(g)
			g.wait(15) -- (the note that says so has gone)
		end },
		{ id = "summon", title = "the summon is up", after = function(g)
			g.W.ride = { id = "mm", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "portal", at = g.env.GetTime() }
			shut(g)
		end },
		{ id = "click", title = "the driver's click is due", after = function(g)
			g.UI.DriveWantsClick = function() return true end -- (made up: his big button has a click for him)
			shut(g)
		end },
		{ id = "tip", title = "the mouse is on it", shows = { { "%d driver open now", anywhere = true } }, after = function(g)
			driver(g, "Bob Stone", "Ratchet", 6000)
			shut(g)
			local x, y = g.env.WuberMinimapButton:GetCenter()
			g.c:moveMouse(x, y)
			g.wait(0.5)
		end },
	},
}
