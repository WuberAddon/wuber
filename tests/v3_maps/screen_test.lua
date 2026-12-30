-- (3.0.0) What a player sees and presses on the world map and on the flight map: the pins, the card by the cursor, the two buttons, the
-- price tags. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ORG, BARRENS = 1454, 1413
local function world(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts or { spot = "Orgrimmar" })
	T.settle(w)
	r.W.db.fx = "full"
	return w, r
end
local function driver(r, key, o)
	local d = { key = key, name = key:gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end), dest = o.dest or "Ratchet", price = o.price or 15000,
		state = o.state or "open", team = 3, mapID = o.mapID or BARRENS, x = o.x or 0.5, y = o.y or 0.5, rank = o.rank, heard = r.env.GetTime() }
	r.W.drivers[key] = d
	return d
end
local function open(w, r, map)
	ok(r.W.Map.Open(map) ~= false, "the map opens")
	w:advance(1)
end
local function pinOf(r, key)
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins) do if p.key == key and p:IsShown() then return p end end
end
local function over(w, r, x, y)
	r.mouseOver = r.env.WorldMapFrame.ScrollContainer
	r.mapCursorX, r.mapCursorY = x, y
	w:advance(0.5)
end
local function colour(t) return ("%.2f %.2f %.2f"):format(t:GetVertexColor()) end

test("v3 maps: a pin's click opens its driver, also the second one, as soon as a new price can have been read", function()
	local w, r = world()
	local d = driver(r, "bob stone", {})
	open(w, r, BARRENS)
	local picked = {}
	local real = r.W.UI.Picked
	r.W.UI.Picked = function(what, ...) picked[#picked + 1] = what if real then return real(what, ...) end end
	r:clickOn(pinOf(r, "bob stone"))
	w:advance(3)
	eq(picked[1], "request", "the first click says the player picked it")
	ok(#r:findText("^Summon me") > 0, "the driver's page is up")
	r.W.UI.Toggle(false)
	w:advance(1)
	r:moveMouse(5, 5)
	r:hoverOn(pinOf(r, "bob stone"))
	w:advance(1)
	d.price, picked = 17000, {}
	r.W.Fire("DRIVERS")
	w:advance(0.05)
	r:clickOn(pinOf(r, "bob stone"))
	eq(#picked, 0, "a dearer price that nobody can have read yet: this click counts for nothing")
	w:advance(0.6)
	r:clickOn(pinOf(r, "bob stone"))
	w:advance(3)
	eq(picked[1], "request", "read, the second click counts as the first did")
	T.clean(w)
end)

test("v3 maps: a pin's colours say open, busy, paused and gold, and follow the theme at once", function()
	local w, r = world()
	local Base = r.W.Mod("UI.Map.Base")
	driver(r, "bob stone", { x = 0.3 }) driver(r, "ann lee", { x = 0.4, state = "busy" }) driver(r, "kit marsh", { x = 0.5, state = "paused" })
	driver(r, "ivy dale", { x = 0.6, rank = 60000 })
	open(w, r, BARRENS)
	local function want(role) return ("%.2f %.2f %.2f"):format(Base.OnMap(role)) end
	local function look(what)
		eq(colour(pinOf(r, "bob stone").edge), want("accent"), "open: the theme's colour" .. what)
		eq(colour(pinOf(r, "ann lee").edge), want("amber"), "busy: amber" .. what)
		eq(colour(pinOf(r, "kit marsh").edge), want("off"), "paused: grey" .. what)
		eq(colour(pinOf(r, "ivy dale").edge), want("gold"), "a top rank: gold" .. what)
	end
	look("")
	local before = want("accent")
	r.W.Theme.ApplyTheme("frost", true)
	ok(want("accent") ~= before, "control: another colour")
	look(", in the new theme before the next redraw")
	T.clean(w)
end)

test("v3 maps: in a fight nothing on the map turns, and it all goes on after it", function()
	local w, r = world()
	driver(r, "bob stone", {})
	open(w, r, BARRENS)
	local pin = pinOf(r, "bob stone")
	ok(pin.auraRing:Turning() and pin.portal.turningAt, "control: ring and portal turn")
	w:enterCombat(r)
	w:advance(0.5)
	ok(not pin.auraRing:Turning(), "the light on the ring rests")
	ok(not pin.portal.turningAt, "and the portal")
	ok(H.visible(pin.auraRing.line), "the ring itself stays")
	w:leaveCombat(r)
	w:advance(0.5)
	ok(pin.auraRing:Turning() and pin.portal.turningAt, "after it both go on")
	T.clean(w)
end)

test("v3 maps: the card by the cursor names the place, stays on the map at its edges and never takes the mouse", function()
	local w, r = world()
	driver(r, "bob stone", { dest = "Orgrimmar", price = 19000, x = 0.9, y = 0.9 })
	open(w, r, ORG)
	over(w, r, 0.5, 0.5)
	local tag = r.W.Mod("UI.Map.Map").hover.tag
	ok(tag and H.visible(tag), "it shows")
	eq(tag.text:GetText(), "Orgrimmar")
	ok(r.W.Plain(tag.line:GetText()):find("1 driver", 1, true), "how many drivers go there")
	ok(tag.line:GetText():find(r.W.Money(19000), 1, true), "and from what price")
	ok(not tag:IsMouseEnabled(), "it never takes the mouse")
	driver(r, "ann lee", { dest = "Orgrimmar", price = 18000, x = 0.9, y = 0.8 })
	r.W.Fire("DRIVERS")
	w:advance(1)
	ok(tag.line:GetText():find("2 drivers", 1, true) and tag.line:GetText():find(r.W.Money(18000), 1, true), "a new driver: the words follow")
	local sc = H.rect(r.env.WorldMapFrame.ScrollContainer)
	for _, at in ipairs({ { 0.01, 0.01 }, { 0.99, 0.01 }, { 0.01, 0.99 }, { 0.99, 0.99 } }) do
		over(w, r, at[1], at[2])
		if H.visible(tag) then
			local t = H.rect(tag)
			ok(t.l >= sc.l and t.l + t.w <= sc.l + sc.w, ("inside the map's sides at %.2f, %.2f"):format(at[1], at[2]))
			ok(t.b + t.h <= sc.b + sc.h, ("and under its top at %.2f, %.2f"):format(at[1], at[2]))
		end
	end
	T.clean(w)
end)

test("v3 maps: Ride here and Wuber only stand side by side, the same height, and their words fit in every language", function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
		local w = T.newWorld()
		local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = locale })
		T.settle(w)
		driver(r, "bob stone", { dest = "Orgrimmar", x = 0.9, y = 0.9 })
		open(w, r, ORG)
		over(w, r, 0.5, 0.5)
		local ride, only = r.W.Mod("UI.Map.Map").hover.button, r.W.Map.OnlyPill()
		ok(ride and H.visible(ride) and only and H.visible(only), locale .. ": both show")
		local a, b = H.rect(ride), H.rect(only)
		eq(a.h, b.h, locale .. ": the same height") ok(math.abs(a.b - b.b) < 0.01, locale .. ": on one line")
		ok(a.l + a.w <= b.l or b.l + b.w <= a.l, locale .. ": side by side, not on each other")
		for _, x in ipairs({ ride, only }) do
			ok(x.label:GetStringWidth() <= x:GetWidth() - 16, locale .. ": the words fit: " .. tostring(x.label:GetText()))
		end
		local wide = only:GetWidth()
		r:clickOn(only)
		w:advance(0.3)
		eq(only:GetWidth(), wide, locale .. ": it keeps its size with the tick")
		T.clean(w)
	end
end)

test("v3 maps: Ride here says the player picked the place, and opens its page", function()
	local w, r = world()
	driver(r, "bob stone", { dest = "Orgrimmar", x = 0.9, y = 0.9 })
	open(w, r, ORG)
	over(w, r, 0.5, 0.5)
	local said = {}
	local real = r.W.UI.Picked
	r.W.UI.Picked = function(what, ...) said[#said + 1] = what if real then return real(what, ...) end end
	r:clickOn(r.W.Mod("UI.Map.Map").hover.button)
	w:advance(3)
	eq(said[1], "request", "picked")
	ok(r.env.WuberFrame and r.env.WuberFrame:IsShown(), "and Wuber is up")
	T.clean(w)
end)

local ROWS = {
	{ name = "Orgrimmar, Durotar", type = "CURRENT", x = 0.63, y = 0.56 },
	{ name = "Crossroads, The Barrens", type = "REACHABLE", cost = 60, x = 0.55, y = 0.36 },
	{ name = "Ratchet, The Barrens", type = "REACHABLE", cost = 90, x = 0.71, y = 0.43 },
	{ name = "Gadgetzan, Tanaris", type = "DISTANT", x = 0.61, y = 0.20 },
}
local function prices(r)
	local out = {}
	for _, p in ipairs(r.W.Mod("UI.FlightPins").Pins()) do if p.tag and H.visible(p.tag) then out[#out + 1] = r.W.Plain(p.tag.text:GetText()) end end
	table.sort(out)
	return table.concat(out, " | ")
end

test("v3 maps: the flight map's prices follow the drivers while it is open", function()
	local w, r = world()
	local d = driver(r, "bob stone", { dest = "Ratchet", price = 15000 })
	w:openTaxiMap(r, ROWS)
	w:advance(1.5)
	eq(prices(r), r.W.Money(15000), "one driver")
	d.price = 17000
	r.W.Fire("DRIVERS")
	w:advance(1)
	eq(prices(r), r.W.Money(17000), "another price: the tag says so")
	driver(r, "ann lee", { dest = "Crossroads", price = 16000 })
	for _ = 1, 20 do r.W.Fire("DRIVERS") end
	w:advance(1)
	eq(prices(r), r.W.Money(16000) .. " | " .. r.W.Money(17000), "a second driver")
	r.W.drivers["bob stone"] = nil
	r.W.Fire("DRIVERS")
	w:advance(1)
	eq(prices(r), r.W.Money(16000), "one went: so does the tag")
	w:closeTaxiMap(r)
	w:advance(1)
	r.W.Fire("DRIVERS")
	w:advance(1)
	eq(prices(r), "", "the map shut: nothing comes back")
	T.clean(w)
end)

test("v3 maps: a price tag on the flight map opens its driver, also after a redraw, and lights up under the mouse", function()
	local w, r = world()
	driver(r, "bob stone", { dest = "Ratchet", price = 15000 })
	w:openTaxiMap(r, ROWS)
	w:advance(1.5)
	local tag = r.W.Mod("UI.FlightPins").Pins()[1].tag
	r:hoverOn(tag)
	w:advance(0.1)
	ok(H.visible(tag), "it stays under the mouse")
	r.W.Fire("DRIVERS")
	w:advance(1)
	r:clickOn(r.W.Mod("UI.FlightPins").Pins()[1].tag)
	w:advance(3)
	ok(#r:findText("^Summon me") > 0, "the driver's page is up")
	T.clean(w)
end)

test("v3 maps: the flight map's prices stay whole on the map, also at a flight point on its edge", function()
	local w, r = world()
	driver(r, "bob stone", { dest = "Hammerfall", price = 125000 }) driver(r, "ann lee", { dest = "Light's Hope Chapel", price = 125000 })
	driver(r, "kit marsh", { dest = "Grom'gol", price = 125000 }) driver(r, "ivy dale", { dest = "Booty Bay", price = 125000 })
	w:openTaxiMap(r, { { name = "Undercity, Tirisfal", type = "CURRENT", x = 0.44, y = 0.18 }, { name = "Hammerfall, Arathi", type = "REACHABLE", x = 0.95, y = 0.36 },
		{ name = "Light's Hope Chapel, Eastern Plaguelands", type = "DISTANT", x = 0.93, y = 0.16 },
		{ name = "Grom'gol, Stranglethorn", type = "DISTANT", x = 0.04, y = 0.86 }, { name = "Booty Bay, Stranglethorn", type = "DISTANT", x = 0.40, y = 0.98 } })
	w:advance(1.5)
	local map, n = H.rect(r.env.TaxiRouteMap), 0
	for _, p in ipairs(r.W.Mod("UI.FlightPins").Pins()) do
		local t = p.tag and H.rect(p.tag)
		ok(t, p.node .. ": a price")
		n = n + 1
		ok(t.l >= map.l and t.l + t.w <= map.l + map.w and t.b >= map.b and t.b + t.h <= map.b + map.h, p.node .. ": its price hangs over the map's edge")
	end
	eq(n, 4, "control: four prices")
	T.clean(w)
end)
