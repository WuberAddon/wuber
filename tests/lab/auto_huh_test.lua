-- Auto Huh (lab/WuberLabBar/AutoHuh.lua): the Lab marks odd moments itself, one test per rule. The engine is pure (lines in, marks
-- out); the wiring test runs it inside the fake game with Wuber Lab, Wuber's trip list and W.Error.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle = T.newWorld, T.settle

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
local BAR_DIR = H.root .. "/lab/WuberLabBar"
if not H.exists(BAR_DIR .. "/AutoHuh.lua") then
	test("auto huh: AutoHuh.lua not found (skipped)", function() end)
	return
end

-- the pure engine: loaded with no Wuber Lab around, so only the module's table is made
local function loadEngine()
	local env = setmetatable({}, { __index = _G })
	local fn = assert(loadfile(BAR_DIR .. "/AutoHuh.lua"))
	setfenv(fn, env)
	fn("WuberLabBar", {})
	return env.WuberLabAutoHuh
end

local function rig(trips)
	local A = loadEngine()
	local out = { A = A, marks = {}, scheduled = {} }
	trips = trips or {}
	out.trips = trips
	out.e = A.new({
		mark = function(code, detail, at) out.marks[#out.marks + 1] = { code = code, detail = detail, at = at } end,
		tripExists = function(id) return trips[id] == true end,
		schedule = function(s) out.scheduled[#out.scheduled + 1] = s end,
	})
	return out
end

local function ride(id, state, extra)
	return ("%s;%s;from=-;dt=0.0;tot=0.0;drv=Mia Runner;dest=Undercity;price=5000;fake=no%s"):format(id, state, extra or "")
end

local function codes(r)
	local t = {}
	for _, m in ipairs(r.marks) do t[#t + 1] = m.code end
	return table.concat(t, ",")
end

test("auto huh: a driver who already invited us declines -> declined_after_invite", function()
	local r = rig()
	r.e:feed("ride", ride("K1", "requesting"), 100)
	r.e:feed("ride", ride("K1", "invited"), 101)
	eq(codes(r), "", "a normal request and invite: no mark")
	r.e:feed("ride", ride("K1", "declined", ";reason=closed"), 103)
	eq(codes(r), "declined_after_invite")
	ok(r.marks[1].detail:find("Mia Runner", 1, true) and r.marks[1].detail:find("closed", 1, true) and r.marks[1].detail:find("invited", 1, true), r.marks[1].detail)
end)

test("auto huh: a decline without an invite is normal; a driver we had already joined is not", function()
	local r = rig()
	r.e:feed("ride", ride("K1", "requesting"), 100)
	r.e:feed("ride", ride("K1", "declined", ";reason=busy"), 101)
	eq(codes(r), "", "busy before any invite: no mark")
	r.e:feed("ride", ride("K2", "requesting"), 200)
	r.e:feed("ridef", "K2;autoAccepted=true", 201)
	r.e:feed("ride", ride("K2", "declined", ";reason=full"), 202)
	eq(codes(r), "declined_after_invite", "we auto-accepted their invite, then the decline")
	ok(r.marks[1].detail:find("we had joined", 1, true), r.marks[1].detail)
end)

test("auto huh: a summoning driver's decline marks too (summoning, portal)", function()
	for _, s in ipairs({ "summoning", "portal", "arrived" }) do
		local r = rig()
		r.e:feed("ride", ride("K1", s), 100)
		r.e:feed("ride", ride("K1", "declined", ";reason=blocked"), 105)
		eq(codes(r), "declined_after_invite", s)
	end
end)

test("auto huh: a Lab fake ride is never marked", function()
	local r = rig()
	r.e:feed("ride", ride("F1", "invited"):gsub("fake=no", "fake=yes"), 100)
	r.e:feed("ride", ride("F1", "declined", ";reason=closed"):gsub("fake=no", "fake=yes"), 101)
	r.e:feed("ride", ride("F1", "arrived"):gsub("fake=no", "fake=yes"), 102)
	r.e:tick(200)
	eq(codes(r), "")
end)

test("auto huh: the Sorry screen while a driver is with us -> sorry_while_driver_active", function()
	local r = rig()
	r.e:feed("trail", "10:00:00 screen Ride/home", 100)
	r.e:feed("trail", "10:00:01 screen Ride/sorry", 101)
	eq(codes(r), "", "Sorry with no ride at all: nothing to contradict")
	r.e:feed("ride", ride("K1", "summoning"), 110)
	r.e:feed("trail", "10:00:20 screen Ride/found", 112)
	r.e:feed("trail", "10:00:21 screen Ride/sorry @ Ride/found", 113)
	eq(codes(r), "sorry_while_driver_active")
	ok(r.marks[1].detail:find("summoning", 1, true), r.marks[1].detail)
	local r2 = rig()
	r2.e:feed("ride", ride("K1", "declined", ";reason=busy"), 110)
	r2.e:feed("trail", "10:00:21 screen Ride/sorry", 111)
	eq(codes(r2), "", "Sorry after a real decline is the right screen")
end)

test("auto huh: landed with no trip row -> no_trip_row after TRIP_WAIT; a row, or an unknown list, is fine", function()
	local r = rig({})
	r.e:feed("ride", ride("K1", "arrived"), 100)
	eq(#r.scheduled, 1, "a tick was asked for")
	r.e:tick(105)
	eq(codes(r), "", "not due yet")
	r.e:tick(100 + r.A.TRIP_WAIT + 0.5)
	eq(codes(r), "no_trip_row")
	-- the row exists
	local ok1 = rig({ K2 = true })
	ok1.e:feed("ride", ride("K2", "arrived"), 100)
	ok1.e:feed("ride", ride("K2", "done"), 130)
	ok1.e:tick(300)
	eq(codes(ok1), "", "a trip row: nothing")
	-- arrived, then done: checked once
	local once = rig({})
	once.e:feed("ride", ride("K3", "arrived"), 100)
	once.e:feed("ride", ride("K3", "done"), 101)
	eq(#once.scheduled, 1, "one check per ride")
	-- the list can't be read (nil): no mark
	local A = loadEngine()
	local marks = {}
	local e = A.new({ mark = function(c) marks[#marks + 1] = c end, tripExists = function() return nil end, schedule = function() end })
	e:feed("ride", ride("K4", "arrived"), 100)
	e:tick(200)
	eq(#marks, 0, "unknown is not missing")
end)

test("auto huh: no_trip_row fires for arrived or paying only, never declined rides", function()
	-- declined -> done: never reached arrived or paying, so no_trip_row must NOT fire
	local dec = rig({})
	dec.e:feed("ride", ride("D1", "requesting"), 100)
	dec.e:feed("ride", ride("D1", "declined", ";reason=busy"), 101)
	dec.e:feed("ride", ride("D1", "done"), 102)
	dec.e:tick(200)
	eq(codes(dec), "", "declined -> done must not fire no_trip_row")
	-- arrived -> declined: declined rides never fire no_trip_row
	local decAfter = rig({})
	decAfter.e:feed("ride", ride("D2", "arrived"), 100)
	decAfter.e:feed("ride", ride("D2", "declined", ";reason=closed"), 101)
	decAfter.e:tick(200)
	eq(codes(decAfter), "declined_after_invite", "arrived then declined must not fire no_trip_row")
	-- paying without prior arrived -> no_trip_row fires
	local pay = rig({})
	pay.e:feed("ride", ride("P1", "paying"), 100)
	eq(#pay.scheduled, 1, "paying schedules a trip check")
	pay.e:tick(100 + pay.A.TRIP_WAIT + 0.5)
	eq(codes(pay), "no_trip_row", "paying with no trip row fires no_trip_row")
end)

test("auto huh: a watched button that did nothing in 5 s -> button_nothing", function()
	local r = rig()
	r.e:feed("trail", '10:00:00 click "Order" on Eats @ Eats/shop', 100)
	eq(#r.scheduled, 1)
	r.e:feed("trail", '10:00:01 hover "Back" on Eats', 101)
	r.e:feed("ui", "tooltip 'Back' (3 different)", 101.5)
	r.e:tick(104)
	eq(codes(r), "", "not 5 s yet")
	r.e:tick(105.5)
	eq(codes(r), "button_nothing")
	ok(r.marks[1].detail:find("'Order' clicked", 1, true), r.marks[1].detail)
end)

test("auto huh: a watched button that did something is fine (screen, ride line, message, whisper)", function()
	local effects = {
		{ "trail", "10:00:01 screen Eats/ordered" }, { "trail", "10:00:01 open window" },
		{ "ride", ride("K1", "requesting") }, { "msg>", "Q W>Mia Runner Q~1" }, { "whsp", "> Mia Runner: WTB summon" },
		{ "click", "macro: /w Mia" }, { "fire", "EATS placed an order" }, { "fire", "PAGE confirm" }, { "ridef", "K1;position=1" },
	}
	for i, ef in ipairs(effects) do
		local r = rig()
		r.e:feed("trail", '10:00:00 click "Request summon" on Ride @ Ride/confirm', 100)
		r.e:feed(ef[1], ef[2], 101)
		r.e:tick(110)
		eq(codes(r), "", "effect " .. i .. " " .. ef[1])
	end
	-- background noise is not an effect
	local noise = rig()
	noise.e:feed("trail", '10:00:00 click "Order" on Eats', 100)
	noise.e:feed("fire", "DRIVERS n=4 abc", 101)
	noise.e:feed("fire", "COMMUNITY nil", 102)
	noise.e:feed("trail", '10:00:02 hover "Order" on Eats', 102)
	noise.e:tick(106)
	eq(codes(noise), "button_nothing", "driver-list noise and hovers do not count")
end)

test("auto huh: other buttons are not watched", function()
	local r = rig()
	r.e:feed("trail", '10:00:00 click "Settings" on Drive @ Drive/console', 100)
	eq(#r.scheduled, 0)
	r.e:tick(200)
	eq(codes(r), "")
end)

test("auto huh: a caught Wuber error -> caught_error, short, and the same one is not repeated", function()
	local r = rig()
	r.e:error("UI.Window", "attempt to index a nil value " .. ("x"):rep(200), 100)
	eq(codes(r), "caught_error")
	ok(#r.marks[1].detail < 100, "short: " .. #r.marks[1].detail)
	r.e:error("UI.Window", "attempt to index a nil value " .. ("x"):rep(200), 110)
	eq(#r.marks, 1, "the same error 10 s later is dropped")
	r.e:error("UI.Window", "attempt to index a nil value " .. ("x"):rep(200), 100 + r.A.SAME_GAP + 1)
	eq(#r.marks, 2, "and allowed again after the gap")
	r.e:error("Net.Rides", "another one", 111)
	eq(#r.marks, 3, "a different error is its own mark")
end)

test("auto huh: at most MAX_MARKS marks in a session; muted means none", function()
	local r = rig()
	for i = 1, r.A.MAX_MARKS + 10 do r.e:error("w", "e" .. i, i * 100) end
	eq(#r.marks, r.A.MAX_MARKS)
	local A = loadEngine()
	local got = 0
	local e = A.new({ mark = function() got = got + 1 end, muted = function() return true end })
	e:error("w", "x", 1)
	eq(got, 0, "muted")
end)

test("auto huh: the module and its toc line", function()
	local toc = io.open(BAR_DIR .. "/WuberLabBar.toc", "r"):read("*a")
	local a, b = toc:find("AutoHuh.lua", 1, true), toc:find("Bar.lua\n", 1, true)
	ok(a, "AutoHuh.lua is in the toc")
	ok(a < toc:find("\nBar.lua", 1, true), "loaded before Bar.lua")
	ok(H.exists(LAB_DIR .. "/WuberLab.toc"), "the Lab is there")
end)

---------------------------------------------------------------------------
-- In the fake game: the real Lab, Wuber's trip list, W.Error
---------------------------------------------------------------------------

local function wired()
	H.ADDONS.WuberLab = LAB_DIR
	local w = newWorld()
	local c = w:addClient("Anita Lift", { spot = "Undercity", class = "WARLOCK", money = 100000, addons = { "Wuber", "WuberLab" },
		allowMissing = not T.HAVE_UI, screenW = 1920, screenH = 1080 })
	settle(w)
	c.env.Screenshot = function() end
	local fn = assert(loadfile(BAR_DIR .. "/AutoHuh.lua"))
	setfenv(fn, c.env)
	fn("WuberLabBar", {})
	local A = c.env.WuberLabAutoHuh
	local L = c.ns.WuberLab
	return w, c, A, L
end

local function huhLines(c)
	local db = c.env.WuberLabDB
	local ch = db and db.chars and db.chars[c.player.name]
	local out = {}
	for _, l in ipairs(ch and ch.lines or {}) do
		local k, rest = l:match("^[%d%.]+|[^|]*|([^|]*)|(.*)$")
		if k == "huh" then out[#out + 1] = rest end
	end
	return out
end

test("auto huh: wired into the Lab, a contradiction writes a Huh line with the last 30 s of the trail", function()
	local w, c, A, L = wired()
	ok(A.install(L), "installed")
	ok(not A.install(L), "once only")
	L.Log("ride", ride("K1", "invited"))
	w:advance(1)
	L.Log("ride", ride("K1", "declined", ";reason=closed"))
	w:advance(1)
	local lines = huhLines(c)
	eq(#lines, 1, "one mark: " .. table.concat(lines, " / "))
	ok(lines[1]:find("AUTO declined_after_invite:", 1, true), lines[1])
	ok(lines[1]:find("last 30 s:", 1, true), "the trail summary is there: " .. lines[1])
	eq(#(c.errors or {}), 0, "no errors")
	eq(#c.env.WuberLabDB.chars[c.player.name].lines > 0, true)
end)

test("auto huh: wired, W.Error (a caught error) marks, and a second mark inside SNAP_GAP is a line without a screenshot", function()
	local w, c, A, L = wired()
	A.install(L)
	local shots = 0
	c.env.Screenshot = function() shots = shots + 1 end
	c.W.Error("Test.where", "boom")
	w:advance(1)
	local lines = huhLines(c)
	eq(#lines, 1)
	ok(lines[1]:find("AUTO caught_error: Test.where: boom", 1, true), lines[1])
	c.W.Error("Test.where", "bang")
	w:advance(1)
	eq(#huhLines(c), 2, "two marks")
	ok(shots <= 1, "at most one screenshot inside the gap: " .. shots)
end)

test("auto huh: wired, a landed ride with no trip row is marked after 10 s; a row stops it", function()
	local w, c, A, L = wired()
	A.install(L)
	L.Log("ride", ride("NOROW", "arrived"))
	c.W.db.rides = c.W.db.rides or {}
	c.W.db.rides[#c.W.db.rides + 1] = { id = "HASROW", at = 1, price = 0 }
	L.Log("ride", ride("HASROW", "arrived"))
	w:advance(11)
	local lines = huhLines(c)
	eq(#lines, 1, table.concat(lines, " / "))
	ok(lines[1]:find("AUTO no_trip_row:", 1, true), lines[1])
end)

test("auto huh: wired, the Order button that does nothing is marked after 5 s", function()
	local w, c, A, L = wired()
	A.install(L)
	L.Log("trail", '10:00:00 click "Order" on Eats @ Eats/shop')
	w:advance(6)
	local lines = huhLines(c)
	eq(#lines, 1, table.concat(lines, " / "))
	ok(lines[1]:find("AUTO button_nothing: 'Order' clicked", 1, true), lines[1])
end)

test("auto huh: wired, nothing is marked while the Lab's Auto check runs", function()
	local w, c, A, L = wired()
	A.install(L)
	local was = L.AutoRunning
	L.AutoRunning = function() return true end
	L.Log("ride", ride("K1", "invited"))
	L.Log("ride", ride("K1", "declined", ";reason=closed"))
	w:advance(1)
	eq(#huhLines(c), 0)
	L.AutoRunning = was
end)
