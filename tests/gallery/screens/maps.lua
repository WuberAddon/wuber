-- Wuber on the game's world map: the drivers' pins in every state, the card by the cursor, the two buttons in the corner, the dimming and
-- the way of a ride. The map itself is the game's (not drawn here), so what stands on it is shown over the gallery's own ground.
local ORG, BARRENS = 1454, 1413 -- two of the game's maps: a city, a zone

local function driver(g, name, x, y, o)
	o = o or {}
	local key = name:lower()
	g.W.drivers[key] = { key = key, name = name, service = o.service, dest = o.dest or "Ratchet", price = o.price or 15000, state = o.state or "open",
		team = o.team or 3, seats = 4, mapID = o.map or BARRENS, x = x, y = y, rank = o.rank, badge = o.badge, queue = o.queue, heard = g.env.GetTime() }
	return key
end
local function map(g) return g.W.Mod("UI.Map.Map") end
local function pin(g, key)
	for _, p in ipairs(g.W.Mod("UI.Map.Base").pins) do if p.key == key and p:IsShown() then return p end end
end
local function hover(g, x, y)
	g.c.mouseOver = g.env.WorldMapFrame.ScrollContainer
	g.c.mapCursorX, g.c.mapCursorY = x, y
	g.wait(0.5)
end

-- the drivers of a busy evening, one for each thing a pin can say
local function crowd(g)
	g.W.db.fxNoNative = true -- (the crown turned by Wuber itself: the gallery cannot draw the game's own turning of a sheet)
	driver(g, "Lou Carter", 0.30, 0.30)
	driver(g, "Mia Runner", 0.38, 0.30, { price = 9000, badge = "star" })
	driver(g, "Bob Stone", 0.46, 0.30, { state = "busy" })
	driver(g, "Ann Lee", 0.54, 0.30, { state = "paused" })
	driver(g, "Kit Marsh", 0.62, 0.30, { rank = 60000, price = 30000 })
	driver(g, "Tod Vale", 0.30, 0.42, { badge = "flame", price = 20000 })
	driver(g, "Una Field", 0.38, 0.42, { price = 200 })
	driver(g, "Sol Wren", 0.46, 0.42, { price = 25000 })
	driver(g, "Ivy Dale", 0.54, 0.42, { price = 40000 })
	driver(g, "Rex Hill", 0.62, 0.42, { state = "busy", badge = "moon" })
	g.W.IsFav = function(key) return key == "tod vale" end
	g.W.VigGold = function(key) return key == "ivy dale" end
	local real = g.W.Prominence
	g.W.Prominence = function(d) if d.key == "sol wren" then return 1, true end return real(d) end
	g.W.DriverList.Quiet = function(d) return d.key == "una field" end
end
local function alone(state, more)
	return function(g)
		more = more or {}
		more.state = state
		driver(g, "Lou Carter", 0.45, 0.45, more)
		return { pin = "lou carter" }
	end
end

return {
	id = "maps",
	title = "The world map",
	side = "rider",
	spot = "Orgrimmar",
	files = { "UI/Map/Base.lua", "UI/Map/Pins.lua", "UI/Map/Route.lua", "UI/Map/Map.lua" },
	views = { "folded" },
	parent = function(g) return g.env.WorldMapFrame end,
	open = function(g)
		if not g.data.window then g.UI.Toggle(false) end
		g.wait(0.5)
		g.W.Map.Open(g.data.map or BARRENS)
		g.wait(1)
	end,
	frame = function(g)
		local parts, d = map(g).hover, g.data
		if d.pin then return pin(g, d.pin) end
		if d.veil then return g.W.Map.Veil() end
		return d.tag and parts.tag or d.ride and parts.button or g.W.Map.OnlyPill()
	end,
	allow = {
		{ kind = "outside", state = "drivers,open,chosen,tip,only,route", key = "^Base%.lua:%d+ auraRing%.frame outside", reason = "the ring stands round the pin, which stays as small as a flight point" },
		{ kind = "outside", state = "drivers,chosen,route,only", key = "^Base%.lua:%d+ tag outside", reason = "the price hangs under the pin, clear of its ring" },
		{ kind = "outside", state = "chosen,route", words = { "1g 50s" }, reason = "the price hangs under the pin, clear of its ring" },
		{ kind = "outside", state = "drivers,only", key = "^Pins%.lua:%d+%(Effects%.lua%) Frame outside", reason = "the crown stands on top of the pin" },
		{ kind = "boxes", state = "drivers,only", key = "^Base%.lua:%d+ heart over ", reason = "the favourite's heart sits on the pin's edge" },
		{ kind = "boxes", state = "drivers,only", key = "^Pins%.lua:%d+%(Effects%.lua%) Frame over ", reason = "crown, medal and badge sit on the pin's edge" },
	},
	states = {
		{ id = "drivers", title = "a busy evening", data = function(g) crowd(g) return { pin = "lou carter" } end, shows = { { "Wuber only", anywhere = true } } },
		{ id = "open", title = "one open driver", data = alone("open") },
		{ id = "busy", title = "one busy driver", data = alone("busy") },
		{ id = "paused", title = "one paused driver", data = alone("paused") },
		{ id = "chosen", title = "the driver just shown, with the price", data = alone("open"), shows = { "1g 50s" },
			after = function(g) g.W.Map.ShowDriver("lou carter") g.wait(0.5) end },
		{ id = "tip", title = "under the mouse", data = alone("open", { service = "Lou's Portals", queue = 2, team = 2 }), shows = { { "Lou's Portals", anywhere = true }, { "Click to request", anywhere = true } },
			after = function(g) g.c:hoverOn(pin(g, "lou carter")) g.wait(0.5) end },
		{ id = "tip_busy", title = "a busy driver under the mouse", data = alone("busy"), shows = { { "Busy right now", anywhere = true }, { "Click to see this driver.", anywhere = true } },
			after = function(g) g.c:hoverOn(pin(g, "lou carter")) g.wait(0.5) end },
		{ id = "town", title = "a driver who stands in a town, under the mouse: one card, not two", data = function(g)
				driver(g, "Lou Carter", 0.6380, 0.3875, { service = "Lou's Portals", dest = "Orgrimmar" })
				return { pin = "lou carter" }
			end, shows = { { "Lou's Portals", anywhere = true }, { "Ride here: %s", anywhere = true } },
			after = function(g)
				g.c:hoverOn(pin(g, "lou carter"))
				g.c.mapCursorX, g.c.mapCursorY = 0.6380, 0.3875
				g.wait(0.6)
			end },
		{ id = "place", title = "a place under the cursor", data = function(g)
				driver(g, "Lou Carter", 0.9, 0.9, { dest = "Orgrimmar" }) driver(g, "Mia Runner", 0.9, 0.8, { dest = "Orgrimmar", price = 9000 })
				-- (five: the number that takes the plain plural in every language, Russian too)
				for i, name in ipairs({ "Bob Stone", "Ann Lee", "Kit Marsh" }) do driver(g, name, 0.8, 0.6 + i / 10, { dest = "Orgrimmar", price = 20000 }) end
				return { map = ORG, tag = true }
			end, shows = { "Orgrimmar", { "%d drivers", part = true }, { "Ride here: %s", anywhere = true }, { "Wuber only", anywhere = true } },
			after = function(g) hover(g, 0.5, 0.5) end },
		{ id = "place_nobody", title = "a place nobody drives to", data = { map = ORG, tag = true }, shows = { "Orgrimmar", "no drivers yet", { "Ride here: %s", anywhere = true } },
			after = function(g) hover(g, 0.5, 0.5) end },
		{ id = "place_edge", title = "a place at the map's upper left corner", data = { map = ORG, tag = true }, shows = { "Orgrimmar" },
			after = function(g) hover(g, 0.01, 0.01) end },
		{ id = "ride_here", title = "the button in the corner", data = { map = ORG, ride = true }, shows = { "Ride here: %s", { "Wuber only", anywhere = true } },
			after = function(g) hover(g, 0.5, 0.5) end },
		{ id = "only", title = "Wuber only: the rest is dimmed", data = function(g) crowd(g) g.W.db.mapOnly = true return { veil = true } end,
			shows = { { "Wuber only", anywhere = true } } },
		{ id = "only_off", title = "nobody on this map", data = {}, shows = { "Wuber only" } },
		{ id = "route", title = "the way of your ride", data = function(g)
				driver(g, "Lou Carter", 0.62, 0.38)
				g.W.MyPosition = function() return BARRENS, 0.36, 0.60 end
				g.W.ride = { id = "maps1", driver = "Lou Carter", driverKey = "lou carter", dest = "Ratchet", price = 15000, state = "accepted", at = g.env.GetTime() }
				return { pin = "lou carter" }
			end, shows = { "1g 50s" } },
	},
}
