-- Wuber Eats E1, containment (design "Answer 1" D). Eats cannot break rides or driving:
--   1. every Eats file made to throw at load: Wuber loads, each error goes to the game's own error handler (the fake's
--      w.errors: a file that fails to load is never Wuber's to catch), and this named set of ride and driver checks stays
--      green on the same clients: a rider requests, the Warlock driver takes the request (the invite is accepted), the
--      summon (cast, summon, accept), the pay (a trade with the fare) and the driver console (the Drive tab opens).
--   2. the error budget: Eats.Safe(where, fn) runs fn through W.Safe (the error goes to W.errorLog as every Wuber error);
--      after 3 errors inside Eats in one session Eats is off for the session: "Wuber Eats is unavailable on this client (it
--      hit an error)", EATS "off" fired. Nothing is saved as off: the next login starts on again. Errors outside Eats
--      do not count.
-- lua tests/run.lua "eats contain"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- the named ride and driver set: request, accept (invite), summon, pay; then the driver console
local function rideAndConsole(w, d, r)
	T.settle(w) T.goOnline(d) w:advance(5)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift") -- request
	w:advance(1)
	T.take(d) -- the driver takes it
	w:advance(1)
	r.W.UI.Toggle(true) w:advance(2.5)
	r:clickText("Accept invite") w:advance(1) -- accept
	DR.Do("CAST", TESTCHAR) w:advance(1)
	w:summon(d, TESTCHAR) w:advance(1)
	r:clickText("Accept summon") w:advance(3) -- summon
	eq(DR.Find(TESTCHAR) and DR.Find(TESTCHAR).state, "arrived", "summon: the rider landed")
	w:openTrade(r, d) -- pay
	w:tradeMoney(r, 5000)
	w:tradeAccept(d) w:tradeAccept(r)
	w:advance(3)
	eq(DR.session.copper, 5000, "pay: the fare was counted")
	r.W.UI.Toggle(false) w:advance(1)
	T.openDrive(d) -- the driver console
	local v = d.W.Driver.ui and d.W.Driver.ui.console
	ok(v and v.open and H.visible(v.open), "driver console: the Open pill shows")
end

test("eats contain: every Eats file throws at load: Wuber loads, the errors reach the game's handler, rides and the console work", function()
	local w = T.newWorld()
	local thrown = 0
	local function rewrite(addon, file, text)
		if addon == "Wuber" and E.isEats(file) then
			thrown = thrown + 1
			return "error(\"eats test: thrown at load\")\n" .. text
		end
		return text
	end
	local d = T.driver(w, ANITA, { spot = "Ratchet", prepare = function(_, cl) cl.rewrite = rewrite end })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", prepare = function(_, cl) cl.rewrite = rewrite end })
	eq(thrown, 2 * #E.FILES, "every Eats file of both clients threw")
	local took = E.takeEatsErrors(w)
	eq(#took, 2 * #E.FILES, "each load error reached the game's error handler")
	ok(type(d.W.UI) == "table" and type(d.W.UI.Show) == "function", "Wuber's window loaded")
	ok(type(d.W.Drive) == "table", "driving loaded")
	eq(d.W.Eats, nil, "no W.Eats (nothing half-made is published)")
	rideAndConsole(w, d, r)
	T.clean(w)
end)

test("eats contain: three Eats errors switch Eats off for the session with the error text; the next login is on again", function()
	local w = T.newWorld()
	local c = E.mage(w, TESTCHAR)
	T.settle(w)
	local W = c.W
	local Eats = W.Eats
	ok(type(Eats) == "table" and type(Eats.Safe) == "function", "Eats.Safe is there")
	if not (type(Eats) == "table" and type(Eats.Safe) == "function") then return end
	eq(Eats.IsOn(), true, "setup: on")
	-- errors outside Eats do not count
	for _ = 1, 3 do W.Safe("not eats", function() error("outside") end) end
	eq(Eats.IsOn(), true, "three errors outside Eats: still on")
	local ran = 0
	eq((Eats.Safe("test", function() ran = ran + 1 return 7 end)), true, "a handler that works returns true")
	eq(ran, 1, "it ran")
	Eats.Safe("test", function() error("eats boom 1") end)
	Eats.Safe("test", function() error("eats boom 2") end)
	eq(Eats.IsOn(), true, "two Eats errors: still on")
	Eats.Safe("test", function() error("eats boom 3") end)
	eq(Eats.IsOn(), false, "three Eats errors: off")
	eq(Eats.State(), "unavailable", "state")
	eq(select(2, E.fired(c, "EATS")), "off", "EATS off fired")
	local logged = 0
	for _, e in ipairs(W.errorLog) do if tostring(e.text):find("eats boom", 1, true) then logged = logged + 1 end end
	eq(logged, 3, "each error is in Wuber's error log")
	-- off for the session: a handler no longer runs
	ran = 0
	Eats.Safe("test", function() ran = ran + 1 end)
	eq(ran, 0, "nothing of Eats runs once it is off for the session")
	local card = E.card(c)
	ok(card and H.visible(card), "the card shows")
	eq(card and E.text(card.title), W.L["Wuber Eats is unavailable on this client (it hit an error)"], "the error text")
	-- nothing saved as off
	eq(W.db.eatsOff, nil, "not saved as off")
	for _, k in ipairs(E.keys(W.db)) do ok(not k:lower():find("eats", 1, true), "saved key " .. k) end
	w.errors = {}
	W.lastError = nil
	T.clean(w)
	-- the next login
	local w2 = T.newWorld()
	local c2 = E.mage(w2, TESTCHAR, { saved = { Wuber = W.db } })
	T.settle(w2)
	ok(type(c2.W.Eats) == "table" and c2.W.Eats.IsOn(), "the next login starts on again")
	T.clean(w2)
end)

test("eats contain: an Eats login function that throws counts once and leaves rides alone", function()
	local w = T.newWorld()
	local c = E.mage(w, TESTCHAR)
	local Eats = c.W.Eats
	ok(type(Eats) == "table" and type(Eats.Safe) == "function", "Eats.Safe is there")
	if not (type(Eats) == "table" and type(Eats.Safe) == "function") then return end
	-- the probe's own work made to throw: one error in the budget, Eats still on (it takes three)
	Eats.probeRun = function() error("eats probe boom") end
	w:advance(6)
	eq(Eats.errors, 1, "one error counted")
	eq(Eats.IsOn(), true, "still on after one")
	w.errors = {}
	c.W.lastError = nil
	T.clean(w)
end)
