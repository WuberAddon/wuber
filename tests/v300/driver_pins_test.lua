-- (3.0.0) Every driver in the list has a pin on the maps, also one who has not said yet where they stand; the player's own pin is on the
-- game's map while they are open as a driver; Wuber's own map leaves no place out. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local DESOLACE, DUROTAR, BARRENS, KALIMDOR = 1443, 1411, 1413, 1414

local function rider(opts)
	local w = T.newWorld()
	opts = opts or {}
	opts.spot = opts.spot or "Orgrimmar"
	local r = T.rider(w, T.TESTCHAR, opts)
	T.settle(w)
	return w, r
end
-- a driver known from another player's list, as the network makes the row: no position of their own; o: more fields
local function told(r, key, dest, o)
	local RR, t = r.W.Mod("Net.RingRider"), r.env.GetTime()
	local name = key:gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)
	local d = RR.inner.buildRow({ key = key, name = name, price = 15000, state = "o", age = 0 }, dest, "teller", t)
	RR.L.told[key], RR.L.lost.teller = { vouchers = { teller = t }, firsts = {} }, t
	for k, v in pairs(o or {}) do d[k] = v end
	r.W.drivers[key] = d
	eq(d.mapID, nil, "control: no position in the row")
	return d
end
local function open(w, r, map)
	ok(r.W.Map.Open(map) ~= false, "the map opens")
	w:advance(1)
end
local function pinOf(r, key)
	for _, p in ipairs(r.W.Mod("UI.Map.Base").pins) do if p.key == key and p:IsShown() then return p end end
end
local function middle(f) local a = H.rect(f) return a.l + a.w / 2, a.b + a.h / 2 end
local function apart(a, b)
	local ax, ay = middle(a)
	local bx, by = middle(b)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

test("driver pins: a driver who has not said where they stand is at their place on the game's map, zone and continent, and the row stays as it was", function()
	local w, r = rider()
	local d = told(r, "bob stone", "Shadowprey Village")
	open(w, r, DESOLACE)
	local p = pinOf(r, "bob stone")
	ok(p, "a pin in Desolace")
	eq(p.nx, 0.255) eq(p.ny, 0.715)
	eq(d.mapID, nil, "nothing is written into the row") eq(d.x, nil) eq(d.y, nil)
	open(w, r, KALIMDOR)
	ok(pinOf(r, "bob stone"), "and on the continent")
	open(w, r, BARRENS)
	eq(pinOf(r, "bob stone"), nil, "not in another zone")
	-- their own word comes: that is where they stand
	d.told, d.mapID, d.x, d.y = nil, DESOLACE, 0.30, 0.70
	open(w, r, DESOLACE)
	r.W.Fire("DRIVERS")
	w:advance(1)
	p = pinOf(r, "bob stone")
	eq(p.nx, 0.30, "the driver's own word goes before the place") eq(p.ny, 0.70)
	T.clean(w)
end)

test("driver pins: the same on OpenMap's map of the whole world", function()
	local w, r = rider({ openMap = { stitched = true } })
	told(r, "bob stone", "Shadowprey Village")
	open(w, r, DESOLACE)
	ok(r.W.Mod("UI.Map.Base").Stitched(), "control: OpenMap's own map")
	local p = pinOf(r, "bob stone")
	ok(p, "a pin")
	ok(math.abs(p.nx - 0.255) < 0.001 and math.abs(p.ny - 0.715) < 0.001, "at the village")
	T.clean(w)
end)

test("driver pins: every place Wuber knows gives such a driver a pin", function()
	local w, r = rider()
	local Base, n = r.W.Mod("UI.Map.Base"), 0
	for _, p in ipairs(r.W.PLACES) do
		local m, x, y, placed = Base.Stand({ dest = p.name })
		ok(m and x and y and placed == true, p.name .. " has no spot")
		n = n + 1
	end
	ok(n > 100, "control: all of them: " .. n)
	T.clean(w)
end)

test("driver pins: no pin for a place nobody knows, nor for a driver the player has hidden", function()
	local w, r = rider()
	told(r, "bob stone", "Unknown") told(r, "cal cole", "Behind the old mill") told(r, "dee dark", nil)
	local hidden = told(r, "eve ember", "Shadowprey Village")
	told(r, "fay fox", "Shadowprey Village")
	r.W.db.hidden = r.W.db.hidden or {}
	r.W.db.hidden[hidden.key] = true
	for _, map in ipairs({ DESOLACE, KALIMDOR }) do
		open(w, r, map)
		ok(pinOf(r, "fay fox"), "control: the one who is not hidden")
		for _, key in ipairs({ "bob stone", "cal cole", "dee dark", "eve ember" }) do eq(pinOf(r, key), nil, key .. " has no pin") end
	end
	T.clean(w)
end)

test("driver pins: several of them at one place lie side by side, the first on the spot, each to be clicked", function()
	local w, r = rider()
	local keys = { "ann ash", "bob stone", "cal cole", "dee dark", "eve ember", "fay fox" }
	for i, key in ipairs(keys) do told(r, key, "Shadowprey Village", { price = 10000 + i * 1000 }) end
	open(w, r, DESOLACE)
	local first = pinOf(r, "ann ash")
	eq(first.dx, 0, "the first on the spot") eq(first.dy, 0)
	local least
	for i, a in ipairs(keys) do
		ok(pinOf(r, a), a .. " has a pin")
		for j = i + 1, #keys do
			local far = apart(pinOf(r, a), pinOf(r, keys[j])) / H.rect(pinOf(r, a).body).w
			least = math.min(least or far, far)
		end
	end
	ok(least > 0.7, ("no pin lies under another: %.2f of a pin apart"):format(least))
	T.clean(w)
end)

test("driver pins: the small map of the zone you are in has them too", function()
	local w, r = rider()
	local HM = r.W.Mod("UI.Rider.HomeMap")
	local here = r.env.C_Map.GetBestMapForUnit("player")
	told(r, "bob stone", "Orgrimmar") told(r, "cal cole", "Orgrimmar") told(r, "dee dark", "Ratchet") told(r, "eve ember", "Unknown")
	local d = HM.Data({ drivers = r.W.UI.Drivers() })
	eq(d.map, here)
	eq(#d.pins, 2, "the two at this place")
	eq(d.pins[1].x, 0.5) eq(d.pins[1].dx, 0)
	ok(d.pins[2].dx ~= 0 or d.pins[2].dy ~= 0, "the second beside the first")
	T.clean(w)
end)

test("driver pins: your own pin is on the game's map while you are open as a driver, says so, opens nothing, and goes when you close", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local W = d.W
	local me = W.myKey
	open(w, d, BARRENS)
	eq(pinOf(d, me), nil, "not open: no pin")
	T.goOnline(d, { price = 15000 })
	w:advance(2)
	local b = W.DriverBeacon()
	ok(b and not b.only, "control: open as a driver")
	local p = pinOf(d, me)
	ok(p, "open: it comes while the map is open")
	eq(p.nx, b.x) eq(p.ny, b.y)
	eq(W.drivers[me], nil, "it is not in the list")
	eq((W.Map.DriversTo({ name = "Ratchet" })), 0, "and not counted at the place")
	local _, lines = W.Mod("UI.Map.Pins").Tip({ d = p.data.own })
	eq(lines[#lines][1], W.L["This is you"])
	d:hoverOn(p)
	w:advance(0.5)
	eq(W.Theme.TipOwner(), p, "its card comes up")
	local shown
	local real = W.UI.Show
	W.UI.Show = function(...) shown = true return real(...) end
	d:clickOn(p)
	w:advance(1)
	W.UI.Show = real
	eq(shown, nil, "a click opens nothing")
	W.SetDriving(false)
	w:advance(2)
	eq(W.DriverBeacon(), nil, "control: closed")
	eq(pinOf(d, me), nil, "closed: the pin is gone, the map still open")
	T.clean(w)
end)

test("driver pins: a private beacon shows no pin of your own", function()
	local w, r = rider()
	local b = { dest = "Shadowprey Village", mapID = DESOLACE, x = 0.255, y = 0.715, price = 15000, state = "open", team = 3 }
	r.W.DriverBeacon = function() return b end
	open(w, r, DESOLACE)
	ok(pinOf(r, r.W.myKey), "control: a public one does")
	b.only = { ["bob stone"] = "Bob Stone" }
	r.W.Fire("DRIVE")
	w:advance(1)
	eq(pinOf(r, r.W.myKey), nil)
	T.clean(w)
end)

test("driver pins: you and another driver on the same spot: both are seen, the other one is on top and keeps rank, glow and click", function()
	local w, r = rider()
	local me = r.W.myKey
	local d = told(r, "bob stone", "Shadowprey Village")
	d.told, d.mapID, d.x, d.y = nil, DESOLACE, 0.255, 0.715
	open(w, r, DESOLACE)
	local before = pinOf(r, "bob stone").data.strength
	r.W.DriverBeacon = function()
		return { dest = "Shadowprey Village", mapID = DESOLACE, x = 0.255, y = 0.715, price = 10000, state = "open", team = 3 }
	end
	r.W.Fire("DRIVE")
	w:advance(1)
	local mine, other = pinOf(r, me), pinOf(r, "bob stone")
	ok(mine and other, "two pins")
	ok(apart(mine, other) > 0.7 * H.rect(other.body).w, "side by side")
	ok(mine:GetFrameLevel() < other:GetFrameLevel(), "the other driver's on top")
	eq(other.data.strength, before, "a cheaper fare of your own takes no glow from them")
	eq(other.data.can, true) eq(mine.data.can, false)
	eq(select(2, r.W.Map.DriversTo({ name = "Shadowprey Village" })), 15000, "nor does it name the place's price")
	T.clean(w)
end)

test("driver pins: Wuber's own map has a pin for every place with a driver, however many there are, and is drawn quickly", function()
	local w, r = rider()
	r.W.Bounty.Demand = function() return {} end
	local n, want = 0, {}
	for _, p in ipairs(r.W.PLACES) do
		local cont = r.W.PlaceWorld(p)
		if cont == 0 or cont == 1 then
			n = n + 1
			told(r, ("driver %03d"):format(n), p.name)
			want[r.W.NormPlace(p.name)] = p.name
		end
	end
	ok(n > 100, "control: more places than the map drew before: " .. n)
	local Mod = r.W.Mod("UI.Rider.WorldMap")
	local d = Mod.Data({ mode = "world" })
	for _, e in ipairs(d.drivers) do want[e.id] = nil end
	eq(next(want), nil, "a place without its pin")
	local holder = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	holder:SetSize(360, 600)
	holder:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 400, -100)
	r.W.UI.Fold.IsUnfolded = function() return true end
	Mod.Build(holder, { mode = "world" })
	ok(Mod.Refresh(), "drawn")
	local t0 = os.clock()
	for _ = 1, 5 do Mod.Refresh() end
	local ms = (os.clock() - t0) * 1000 / 5
	if os.getenv("PINS_MS") then print(("%d places: %.1f ms a redraw"):format(n, ms)) end
	ok(ms < 1500, ("one redraw of %d places took %.0f ms"):format(n, ms))
	T.clean(w)
end)
