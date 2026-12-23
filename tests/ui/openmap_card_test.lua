-- 2.9.5: OpenMap's public API: the nearest open driver on a dungeon's card, and a right-click on Wuber's button on its map
-- opens Wuber. Nothing is hooked on the world map for either.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local function world()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR, { openMap = { stitched = true } })
	T.settle(w)
	return w, c, c.openMap.sections.Wuber
end

local function driver(c, name, dest, price, state)
	local W = c.W
	local p, key = W.ExactPlace(dest), W.Key(name)
	W.drivers[key] = { key = key, name = name, dest = dest, price = price, state = state or "open", mapID = p.mapID, x = p.x, y = p.y, at = W.Now(), seen = W.Now() }
	return W.drivers[key]
end

local function card(...)
	local list = {}
	for i, n in ipairs({ ... }) do list[i] = { name = n, raid = false, bosses = {} } end
	return { instances = list }
end

test("openmap card: the nearest open driver, where they are and their price", function()
	local w, c, section = world()
	eq(type(section), "function", "a section is registered")
	eq(section(card("Wailing Caverns")), nil, "nobody online: no section")
	driver(c, "Far Lock", "Gadgetzan", 1000)
	driver(c, "Near Lock", "Crossroads", 9000)
	driver(c, "Sea Lock", "Undercity", 100)
	driver(c, "Busy Lock", "Ratchet", 100, "busy")
	local title, lines = section(card("Wailing Caverns"))
	eq(title, "Wuber", "the title")
	eq(#lines, 1, "one line")
	ok(lines[1]:find("Near Lock", 1, true), "the nearest, not the cheapest: " .. lines[1])
	ok(lines[1]:find("Crossroads", 1, true), "where they take you")
	ok(lines[1]:find(c.W.Money(9000), 1, true), "their price")
	-- the only driver is over the sea
	for k in pairs(c.W.drivers) do c.W.drivers[k] = nil end
	driver(c, "Sea Lock", "Undercity", 100)
	eq(section(card("Wailing Caverns")), nil, "another continent is not near")
	T.clean(w)
end)

test("openmap card: hidden drivers, drivers switched off on the map, unknown dungeons and odd input show nothing", function()
	local w, c, section = world()
	local W = c.W
	local d = driver(c, "Near Lock", "Crossroads", 9000)
	eq(section(card("The Deadmines")), nil, "a dungeon Wuber has no place for")
	eq(section(card("Orgrimmar")), nil, "a city is no dungeon")
	eq(section(nil), nil, "no info")
	eq(section({}), nil, "no instances")
	eq(section({ instances = { 5, { name = 7 }, {} } }), nil, "instances of another shape")
	d.price = nil
	eq(section(card("Wailing Caverns")), nil, "no price known")
	d.price = 9000
	W.db.mapPins = false
	eq(section(card("Wailing Caverns")), nil, "Wuber drivers switched off on the map")
	W.db.mapPins = true
	W.db.hidden = { [d.key] = true }
	eq(section(card("Wailing Caverns")), nil, "a hidden driver")
	W.db.hidden = {}
	ok(section(card("Wailing Caverns")), "and back")
	T.clean(w)
end)

test("openmap card: wings and another language's names, through the game's own instance names", function()
	local w, c, section = world()
	driver(c, "Glade Lock", "Undercity", 500)
	local names = { [189] = "Das Scharlachrote Kloster", [229] = "Blackrock Spire" }
	c.env.GetRealZoneText = function(id) return id and (names[id] or "") or "Durotar" end
	ok(section(card("Das Scharlachrote Kloster (Scarlet Monastery - Library)")), "a wing, German client")
	ok(section(card("Lower Blackrock Spire")), "a wing named another way")
	eq(section(card("Hyjal Summit")), nil, "an empty name from the game matches nothing")
	ok(section(card("Ruins of Lordaeron")), "(2.9.8) a new dungeon is a place of its own")
	T.clean(w)
end)

test("openmap button: a right-click opens Wuber, a left-click is still the drivers' switch", function()
	local w, c = world()
	local W, t = c.W, c.openMap.toggles["Wuber.drivers"]
	eq(type(t.onRightClick), "function", "a right-click of its own")
	eq(t.rightClickTip, W.L["open Wuber"], "and its words")
	ok(not W.UI.IsShown(), "shut")
	t.onRightClick()
	w:advance(1)
	ok(W.UI.IsShown(), "open")
	t.onRightClick()
	w:advance(1)
	ok(W.UI.IsShown(), "again: it stays open")
	t.set(false)
	eq(W.db.mapPins, false, "the switch still works")
	T.clean(w)
end)

test("openmap card: an OpenMap without dungeon sections, or one that raises, changes nothing", function()
	for _, f in ipairs({ "gone", "raises" }) do
		local w = T.newWorld()
		local c = T.rider(w, TESTCHAR, { openMap = { stitched = true }, prepare = function(env)
			env.OpenMapAPI.RegisterDungeonSection = f == "raises" and function() error("changed") end or nil
		end })
		T.settle(w)
		ok(c.openMap.toggles["Wuber.drivers"], f .. ": the button is still there")
		ok(#c.openMap.callbacks >= 2, f .. ": and the map is still followed")
		if f == "gone" then T.clean(w) end
	end
end)
