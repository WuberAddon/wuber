-- tests/speed/heard_driver_cost_test.lua: what a busy evening costs a player whose Wuber only listens (3.0.3).
-- Every driver heard ("DRIVERS") and every rider asking ("BUSYZONES") made the minimap button's lights, the Drive tab's mark, the marks
-- over heads and every open page read the whole list again, several times a second, also with the window shut: with 120 drivers known
-- one heard driver cost 474 KB of garbage. Now the first is followed at once and those of the next second together.
--   1. the budgets, window shut and Home open (VM instructions and KB of this client's own code: tests/lib/flood_cost.lua, "count");
--   2. nothing is lost by it: the last news of a burst is on the button, the page and the map a second later, the first at once;
--   3. what calls the player (the pulse), and a driver's own page, do not wait.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local FC = dofile(T.dir .. "/lib/flood_cost.lua")(H)
local Scenes = dofile(T.dir .. "/speed/scenes.lua")

local DRIVERS = 120
local PLACES = { "Undercity", "Ratchet", "Thunder Bluff", "Crossroads", "Booty Bay", "Gadgetzan", "Tarren Mill", "Orgrimmar" }

local function world(n)
	local w, c = Scenes.world(H, { drivers = n or DRIVERS, name = "Plain Rider" }) -- (not the founder: no crown over the head)
	local keys = {}
	for k, d in pairs(c.W.drivers) do keys[#keys + 1] = k d.price = 20000 + #d.name * 100 end
	table.sort(keys)
	return w, c, keys
end

-- an evening's news for some seconds: three drivers a second with a new price, and a rider asking every second
local function evening(w, c, keys, seconds)
	local W = c.W
	for s = 1, seconds do
		for _, k in ipairs(keys) do W.drivers[k].heard = c.env.GetTime() end
		W.BusyZones.Heard("asker" .. string.char(96 + s % 26 + 1) .. " x", PLACES[s % #PLACES + 1])
		for p = 1, 3 do
			W.drivers[keys[(s * 3 + p) % #keys + 1]].price = 20000 + ((s * 7 + p) % 40) * 100
			W.DriversChanged()
			w:advance(1 / 3)
		end
	end
end

local function cost(w, c, keys)
	evening(w, c, keys, 3)
	local m = FC.meter(w, c, { pass = "count" })
	m:start()
	evening(w, c, keys, 12)
	m:stop()
	m:close()
	return m:figures()
end

test("heard driver cost: with the window shut and 120 drivers known a busy second costs under 1,000,000 instructions and 200 KB", function()
	local w, c, keys = world()
	local f = cost(w, c, keys)
	print(("heard driver cost, window shut: %.0f instructions and %.0f KB a second"):format(f.instrPerSec, f.kbPerSec))
	ok(f.instrPerSec < 1000000, ("%.0f instructions a second"):format(f.instrPerSec))
	ok(f.kbPerSec < 200, ("%.0f KB a second"):format(f.kbPerSec))
	T.clean(w)
end)

test("heard driver cost: with Home open and 120 drivers known a busy second costs under 6,000,000 instructions and 800 KB", function()
	local w, c, keys = world()
	c.W.UI.Toggle(true)
	w:advance(3)
	local f = cost(w, c, keys)
	print(("heard driver cost, Home open: %.0f instructions and %.0f KB a second"):format(f.instrPerSec, f.kbPerSec))
	ok(f.instrPerSec < 6000000, ("%.0f instructions a second"):format(f.instrPerSec))
	ok(f.kbPerSec < 800, ("%.0f KB a second"):format(f.kbPerSec))
	T.clean(w)
end)

test("heard driver cost: the button's lights follow the first news at once and the last of a burst within a second", function()
	local w, c, keys = world(3)
	local W, b = c.W, c.W.UI.state.minimap
	W.Fire("DRIVERS")
	w:advance(2)
	eq(b.badge:IsShown(), true, "drivers are open: the light is on")
	local kept = W.drivers
	W.drivers = {}
	W.Fire("DRIVERS")
	eq(b.badge:IsShown(), false, "the first news is on the button at once")
	W.drivers = kept
	W.Fire("DRIVERS")
	W.drivers = {}
	W.Fire("DRIVERS")
	W.drivers = kept
	W.Fire("DRIVERS")
	w:advance(1.1)
	eq(b.badge:IsShown(), true, "and the last of the burst a second later")
	T.clean(w)
end)

test("heard driver cost: a burst of twenty drivers in two seconds reads the lights three times, not forty", function()
	local w, c, keys = world(20)
	local W = c.W
	local Demand = W.Mod("UI.Driver.Demand")
	w:advance(2)
	local real, asked = Demand.ridersLooking, 0
	Demand.ridersLooking = function(...) asked = asked + 1 return real(...) end
	for _ = 1, 20 do
		W.Fire("DRIVERS")
		w:advance(0.1)
	end
	Demand.ridersLooking = real
	ok(asked >= 2 and asked <= 3, "asked " .. asked .. " times")
	T.clean(w)
end)

test("heard driver cost: the pulse that calls the player does not wait for the lights", function()
	local w, c = world(3)
	local W, UI = c.W, c.W.UI
	local b = UI.state.minimap
	w:advance(2)
	W.Fire("DRIVERS") -- (the lights have just been read: the next reading is a second away)
	local real, wants = UI.DriveWantsClick, true
	UI.DriveWantsClick = function() return wants end
	W.Fire("DRIVE")
	eq(b.pulse.running, true, "the button pulses at once")
	wants = false
	W.Fire("DRIVE")
	ok(not b.pulse.running, "and stops at once")
	UI.DriveWantsClick = real
	T.clean(w)
end)

test("heard driver cost: the number on the button counts the same drivers as the list's own views", function()
	local w, c, keys = world(24)
	local W, UI = c.W, c.W.UI
	W.drivers[keys[1]].state, W.drivers[keys[2]].state, W.drivers[keys[3]].dest = "busy", "paused", nil
	W.HideDriver(keys[4], true)
	W.ToggleWatch("Ratchet")
	W.ToggleWatch("Gadgetzan")
	local want = 0
	for _, d in ipairs(UI.Drivers()) do if d.state == "open" and W.IsWatched(d.dest) then want = want + 1 end end
	W.db.rides = {} -- (no usual place)
	local got = W.Mod("UI.Minimap").Data()
	ok(want > 0, "somebody goes there")
	eq(got.count, want, "the number")
	eq(got.open, true, "somebody is open")
	T.clean(w)
end)

test("heard driver cost: Home shows a driver's last price within about a second, and redraws once a second in a burst", function()
	local w, c, keys = world(4)
	local W, UI = c.W, c.W.UI
	UI.Toggle(true)
	w:advance(3)
	local real, redraws = UI.RefreshNow, 0
	UI.RefreshNow = function(...) redraws = redraws + 1 return real(...) end
	for i = 1, 20 do
		W.drivers[keys[1]].price = 30000 + i * 100
		W.Fire("DRIVERS")
		w:advance(0.1)
	end
	ok(redraws >= 1 and redraws <= 3, "redraws in two seconds: " .. redraws)
	w:advance(1.1)
	UI.RefreshNow = real
	eq(UI.state.cards[keys[1]].price:GetText(), W.MoneyShown(32000), "the last price is on the row")
	T.clean(w)
end)

test("heard driver cost: a driver's own page follows the fare within the quarter second", function()
	local w, c, keys = world(4)
	local W, UI = c.W, c.W.UI
	UI.Toggle(true)
	w:advance(2)
	UI.Show("confirm", keys[1])
	w:advance(2)
	local real, redraws = UI.RefreshNow, 0
	UI.RefreshNow = function(...) redraws = redraws + 1 return real(...) end
	W.Fire("DRIVERS")
	w:advance(0.4)
	UI.RefreshNow = real
	ok(redraws >= 1, "it was drawn again")
	T.clean(w)
end)

test("heard driver cost: the world map's pins follow a burst twice a second at most, and its last news", function()
	local w, c, keys = world(6)
	local W = c.W
	c.env.WorldMapFrame:Show()
	w:advance(3)
	local M = W.Map
	local before = M.redraws
	for i = 1, 20 do
		W.Fire("DRIVERS")
		w:advance(0.1)
	end
	local n = M.redraws - before
	ok(n >= 3 and n <= 5, "redraws in two seconds: " .. n)
	local at = M.redraws
	W.Fire("DRIVERS")
	w:advance(0.6)
	ok(M.redraws > at, "the last news is drawn")
	T.clean(w)
end)

test("heard driver cost: Kit.Calm runs the first ask at once and the rest of a gap once, at its end", function()
	local w, c = world(1)
	local n = 0
	local ask = c.W.Mod("UI.Kit").Calm(1, function() n = n + 1 end)
	ask()
	eq(n, 1, "at once")
	ask() ask() ask()
	eq(n, 1, "the others wait")
	w:advance(1.1)
	eq(n, 2, "and run together")
	w:advance(3)
	eq(n, 2, "nothing goes on by itself")
	ask()
	eq(n, 3, "after a pause at once again")
	T.clean(w)
end)
