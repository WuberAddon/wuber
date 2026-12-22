-- (3.0.0) What the map's pins, the tag by the cursor and the price tags of the flight map say, as plain data, and what their clicks do.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function world(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, opts or { spot = "Orgrimmar" })
	T.settle(w)
	return w, r
end
local function driver(r, key, o)
	local d = { key = key, name = o.name or key, dest = o.dest or "Ratchet", price = o.price or 5000, state = o.state or "open", team = 3,
		mapID = o.mapID or 1413, x = o.x or 0.5, y = o.y or 0.5, rank = o.rank, badge = o.badge, service = o.service, heard = r.env.GetTime() }
	r.W.drivers[key] = d
	return d
end
local function quiet(r, below)
	r.W.DriverList = r.W.DriverList or {}
	r.W.DriverList.Quiet = function(d) return (d.price or 0) < below end
end

test("v3 maps: what a pin shows, state by state", function()
	local w, r = world()
	local P = r.W.Mod("UI.Map.Pins")
	local out = {}
	local function data(o, chosen, glow, creator)
		return P.Data({ d = driver(r, "bob stone", o), chosen = chosen, glow = glow, creator = creator }, out)
	end
	local v = data({ price = 15000 }, false, 0.5)
	eq(v, out, "the table given is filled")
	eq(v.id, "bob stone") eq(v.state, "open") eq(v.lit, true) eq(v.pulse, false) eq(v.price, false) eq(v.can, true)
	ok(v.strength > 0.5 and v.strength < 0.6, "the glow follows the engine's figure")
	v = data({ price = 15000 }, true, 0.5)
	eq(v.pulse, true, "the chosen one") eq(v.price, r.W.Money(15000), "and its price")
	v = data({ state = "busy" }, false, 0)
	eq(v.state, "busy") eq(v.lit, false) eq(v.strength, 0) eq(v.can, true, "a click still shows a busy driver")
	v = data({ state = "paused" }, false, 0)
	eq(v.can, false, "a paused one opens nothing")
	v = data({ state = "closed" }, false, 0)
	eq(v.state, "paused", "a state the map does not know")
	v = data({ rank = 1200 }, false, 0)
	eq(v.ring, true) eq(v.rank, 1200) ok(v.rung, "a step of the ladder")
	v = data({}, false, 1, true)
	eq(v.creator, true) eq(v.pulse, true) eq(v.strength, 1)
	r.W.myKey = "bob stone"
	eq(data({}, false, 0).can, false, "my own pin opens nothing")
	T.clean(w)
end)

test("v3 maps: a very low price is a plain pin with its true price in the tip", function()
	local w, r = world()
	local P = r.W.Mod("UI.Map.Pins")
	quiet(r, 1000)
	local d = driver(r, "bob stone", { price = 500 })
	local v = P.Data({ d = d, glow = 0.7 })
	eq(v.quiet, true) eq(v.lit, false) eq(v.strength, 0) eq(v.can, true)
	eq(P.Data({ d = d, glow = 0.7, chosen = true }).quiet, false, "the driver of my own ride looks as every chosen one")
	local _, lines = P.Tip({ d = d })
	local seen
	for _, l in ipairs(lines) do seen = seen or l[1] == r.W.Money(500) end
	ok(seen, "the tip says the true price")
	T.clean(w)
end)

test("v3 maps: the tip's last line says what a click does", function()
	local w, r = world()
	local P, L = r.W.Mod("UI.Map.Pins"), r.W.L
	local function last(o) local _, lines = P.Tip({ d = driver(r, "bob stone", o) }) return lines[#lines][1] end
	eq(last({}), L["Click to request"])
	eq(last({ state = "busy" }), L["Click to see this driver."], "nobody can be asked while they are busy")
	eq(last({ state = "paused" }), L["Can't take requests now"])
	T.clean(w)
end)

test("v3 maps: the map's data keeps a driver's table from redraw to redraw, whatever the order", function()
	local w, r = world()
	local M = r.W.Mod("UI.Map.Map")
	driver(r, "bob stone", { price = 5000, x = 0.2 }) driver(r, "mia runner", { price = 9000, x = 0.6 })
	driver(r, "off map", { price = 9000, x = 5 })
	local a = { at = function(_, x, y) if x <= 1 then return x, y end end, chosen = "mia runner" }
	local out = M.Data(a)
	eq(#out.pins, 2, "who is not on this map has no pin")
	local by = {}
	for _, p in ipairs(out.pins) do by[p.id] = p end
	eq(by["mia runner"].chosen, true) eq(by["bob stone"].chosen, false) eq(by["bob stone"].x, 0.2)
	r.W.drivers["mia runner"].price = 100
	local again = M.Data(a, out)
	for _, p in ipairs(again.pins) do eq(p, by[p.id], p.id .. ": the same table") end
	r.W.drivers["bob stone"] = nil
	eq(#M.Data(a, out).pins, 1, "gone: no pin")
	T.clean(w)
end)

test("v3 maps: the tag by the cursor shows no very low price as the lowest", function()
	local w, r = world()
	local M = r.W.Mod("UI.Map.Map")
	driver(r, "bob stone", { price = 10500 }) driver(r, "mia runner", { price = 19000 })
	eq(M.PlaceData({ name = "Ratchet" }).price, 10500)
	quiet(r, 11000)
	local v = M.PlaceData({ name = "Ratchet" })
	eq(v.n, 2, "both are counted") eq(v.price, 19000)
	r.W.drivers["mia runner"] = nil
	v = M.PlaceData({ name = "Ratchet" })
	eq(v.n, 1) eq(v.price, nil, "only a very low one: no price in the headline")
	ok(not r.W.Map.TagText({ name = "Ratchet" }):find("from", 1, true), "nor in the line")
	v = M.PlaceData({ name = "Everlook" })
	eq(v.drivers, r.W.L["no drivers yet"])
	T.clean(w)
end)

test("v3 maps: the flight map's tags as data: the cheapest open driver of each point, a very low price last", function()
	local w, r = world()
	local F = r.W.Mod("UI.FlightPins")
	driver(r, "bob stone", { price = 19000 }) driver(r, "mia runner", { price = 10500 }) driver(r, "zed north", { price = 10100, state = "busy" })
	driver(r, "ann lee", { price = 10700, dest = "Everlook" })
	local points = { { name = "Orgrimmar, Durotar", kind = "CURRENT" }, { name = "Ratchet, The Barrens", kind = "REACHABLE" }, { name = "Everlook, Winterspring", kind = "DISTANT" } }
	local out = F.Data(points)
	eq(#out, 2) eq(out[1].at, 2) eq(out[1].driver, "mia runner") eq(out[1].price, 10500) eq(out[1].cantFly, false)
	eq(out[2].driver, "ann lee") eq(out[2].cantFly, true) eq(out[2].fly, nil)
	quiet(r, 11000)
	local one = out[1]
	out = F.Data(points, out)
	eq(out[1], one, "the same table") eq(out[1].driver, "bob stone", "the very low price is no headline") eq(out[1].quiet, false)
	eq(out[2].driver, "ann lee", "nobody else goes there: at the true price") eq(out[2].price, 10700) eq(out[2].quiet, true)
	T.clean(w)
end)

test("v3 maps: every click that opens a driver or a place says the player picked it, before the page is drawn", function()
	local w, r = world()
	local UI, log = r.W.UI, {}
	UI.Picked = function(name, what) log[#log + 1] = "picked " .. name .. (what and " " .. what or "") return true end
	UI.Show = function(screen, a) log[#log + 1] = "show " .. screen .. " " .. tostring(a) return true end
	UI.Toggle = function() log[#log + 1] = "window" end
	driver(r, "bob stone", {}) driver(r, "zed north", { state = "paused" })
	local function run(mod, act, a)
		log = {}
		local did = UI.Act(r.W.Mod(mod), act, a)
		return did, table.concat(log, ", ")
	end
	local did, said = run("UI.Map.Pins", "open", "bob stone")
	eq(did, true) eq(said, "picked request, show confirm bob stone")
	did, said = run("UI.Map.Pins", "open", "zed north")
	eq(did, false) eq(said, "", "a paused driver opens nothing")
	did, said = run("UI.Map.Map", "book", { name = "Ratchet" })
	eq(did, true) eq(said, "picked request, show book Ratchet")
	did, said = run("UI.FlightPins", "open", "bob stone")
	eq(did, true) eq(said, "picked request, window, show confirm bob stone")
	did, said = run("UI.FlightPins", "open", nil)
	eq(did, false) eq(said, "")
	T.clean(w)
end)
