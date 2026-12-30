-- (3.0.2) Several drivers on one spot of a map: no driver gets the clicks just because their pin was drawn on top. The card names them all and
-- the click opens the place's list. Also here: the danger mark is off until switched on, and the Eats tab says where Clickers went.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local BARRENS = 1413
local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	return w, r
end
local function driver(r, key, price, x, dest, state)
	local d = { key = key, name = key, dest = dest or "Ratchet", price = price, state = state or "open", team = 3, seats = 4,
		mapID = BARRENS, x = x, y = 0.5, heard = r.env.GetTime() }
	r.W.drivers[key] = d
	return d
end
local function pinOf(r, key)
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins) do if p.key == key and p:IsShown() then return p end end
end
local function watch(r)
	local UI, log = r.W.UI, {}
	local show = UI.Show
	UI.Show = function(a, b, ...) if a == "confirm" or a == "book" then log[#log + 1] = a .. " " .. tostring(b) end return show(a, b, ...) end
	return log
end
local function card(r)
	local out, o = {}, r.W.Theme.TipOwner()
	for _, f in ipairs(r.widgets) do
		if o and f.owner == o and f.title and f.lines and f.shown then for _, s in ipairs(f.shown) do out[#out + 1] = s.words end end
	end
	return table.concat(out, " / ")
end

test("v302 pins: a click on a stack of drivers opens the place's list, whoever's pin is on top", function()
	for _, top in ipairs({ "ann", "bea", "cid" }) do
		local w, r = world()
		driver(r, "ann", 10000, 0.500) driver(r, "bea", 10000, 0.501) driver(r, "cid", 20000, 0.502)
		r.W.Map.Open(BARRENS) w:advance(1)
		local log = watch(r)
		r:hoverOn(pinOf(r, top)) w:advance(1)
		local words = card(r)
		for _, who in ipairs({ "ann", "bea", "cid" }) do ok(words:lower():find(who, 1, true), who .. " is named: " .. words) end
		ok(words:find("Click to see every driver here.", 1, true), words)
		r:clickAt(r.mouseAt.x, r.mouseAt.y) w:advance(0.2)
		eq(log[1], "book Ratchet", "from " .. top)
		T.clean(w)
	end
end)

test("v302 pins: a driver who stands alone, or beside one to another place, is booked as before", function()
	local w, r = world()
	driver(r, "ann", 10000, 0.3) driver(r, "bea", 10000, 0.6) driver(r, "cid", 10000, 0.601, "Crossroads")
	r.W.Map.Open(BARRENS) w:advance(1)
	local log = watch(r)
	r:hoverOn(pinOf(r, "ann")) w:advance(1)
	ok(not card(r):find("every driver", 1, true), card(r))
	r:clickAt(r.mouseAt.x, r.mouseAt.y) w:advance(0.2)
	eq(log[1], "confirm ann")
	eq(r.W.Mod("UI.Map.Base").Crowd(pinOf(r, "bea"), r.W.Mod("UI.Map.Base").pins, 24), nil, "another place is another choice")
	T.clean(w)
end)

test("v302 pins: a paused driver under the pin is no choice", function()
	local w, r = world()
	driver(r, "ann", 10000, 0.5) driver(r, "bea", 10000, 0.501, nil, "paused")
	r.W.Map.Open(BARRENS) w:advance(1)
	eq(r.W.Mod("UI.Map.Base").Crowd(pinOf(r, "ann"), r.W.Mod("UI.Map.Base").pins, 24), nil)
	T.clean(w)
end)

test("v302 wide map: a place with several drivers opens its list, with one driver that driver", function()
	local w, r = world()
	driver(r, "ann", 10000, 0.5) driver(r, "bea", 10000, 0.501)
	local WM = r.W.Mod("UI.Rider.WorldMap")
	local pin = WM.Data({}).drivers[1]
	eq(pin.offer.act, "place") eq(pin.offer.arg, "Ratchet")
	ok(pin.offer.tip:find("Click to see every driver here.", 1, true), pin.offer.tip)
	local log = watch(r)
	eq(WM.Acts.place("Ratchet"), true) eq(log[1], "book Ratchet")
	r.W.drivers.bea = nil
	eq(WM.Data({}).drivers[1].offer.act, "driver")
	T.clean(w)
end)

test("v302 danger: nothing is said until the switch is on", function()
	local w, r = world()
	local UI, d = r.W.UI, { raw = { danger = 2, dangerSecs = 60 } }
	eq((UI.DangerOf(d)), 0, "off at first")
	r.W.db.dangerMarks = true
	eq((UI.DangerOf(d)), 2)
	T.clean(w)
end)

test("v302 tabs: the Eats tab says where Clickers went", function()
	local w, r = world()
	r.W.UI.Toggle(true) w:advance(1)
	local b
	for _, f in ipairs(r.widgets) do if f.tabName == "Eats" then b = f end end
	ok(b, "the tab is there")
	r:hoverOn(b) w:advance(1)
	ok(card(r):find("Looking for Clickers?", 1, true) and card(r):find("I can click", 1, true), card(r))
	T.clean(w)
end)
