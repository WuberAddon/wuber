-- Tests of the many-clients harness (tests/lib/swarm.lua; tools/swarm.lua is its command line).
-- Part 1: the fast clock gives exactly the same game as the stock one. The later parts (light clients, accounting,
-- the scenario engine) are in the same file.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local ANITA, BOB, ANA, BEA, CAL, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.BEA, T.CAL, T.TESTCHAR

local function lib() return dofile(T.dir .. "/lib/swarm.lua")(H) end

-- the small scenario of the proofs: one driver opens, five riders ask (their own rounds and a Q from outside), one logs out
local RIDERS = { ANA, CAL, BOB, TESTCHAR, "Zed Quick" }
local function smallScenario(Swarm, mode)
	local w = T.newWorld({ realm = H.FOUNDER_REALM, seed = 11 })
	if mode.fast then Swarm.fastClock(w) end
	local d = mode.driver(w, BEA)
	local riders = {}
	local function window(i, open) if mode.window then mode.window(riders[i], open) end end
	for i, name in ipairs(RIDERS) do
		local r = mode.rider(w, name)
		local stamp = r.env.time()
		r.W.db.seenDrivers = r.W.db.seenDrivers or {}
		r.W.db.seenDrivers[r.W.Key(BEA)] = { name = BEA, addr = BEA, at = stamp - 30 }
		riders[i] = r
	end
	window(1, true) -- two windows are open from the start: their rounds go at once and every minute, the others' every 5 minutes
	window(2, true)
	T.settle(w)
	mode.open(d)
	w:advance(20)
	for i = 1, 3 do w:inject(RIDERS[i], "Q~1~1", "WHISPER", d) end
	w:advance(40)
	w:logout(riders[3])
	window(1, false)
	w:advance(120)
	return w, d, riders
end

-- the full game window: the whole addon with its UI; the driver on Net alone (as the tests of the network do)
local function fullMode()
	return { driver = function(w, n) return T.driver(w, n, { netOnly = true, frontDoor = false }) end,
		rider = function(w, n) return T.rider(w, n, { frontDoor = false }) end,
		open = function(d) T.goOnline(d) end,
		window = function(c, open) c.W.UI.Toggle(open) end }
end

-- light clients: Core and Net only
local function lightMode(Swarm)
	return { driver = function(w, n) return Swarm.addClient(w, n, { light = true, driver = true }) end,
		rider = function(w, n) return Swarm.addClient(w, n, { light = true }) end,
		open = function(d) T.goOnline(d) end,
		window = function(c, open) Swarm.setWindow(c, open) end }
end

test("swarm fast clock: the same small game on the stock clock and the fast clock gives the same addon log", function()
	local Swarm = lib()
	local w1 = smallScenario(Swarm, setmetatable({ fast = false }, { __index = fullMode() }))
	local w2 = smallScenario(Swarm, setmetatable({ fast = true }, { __index = fullMode() }))
	T.clean(w1)
	T.clean(w2)
	local s1, s2 = Swarm.logText(w1), Swarm.logText(w2)
	ok(#w1.addonLog > 20, "the scenario sends something (" .. #w1.addonLog .. " messages)")
	eq(#w2.addonLog, #w1.addonLog, "number of addon messages")
	eq(s2, s1, "the addon log")
	eq(w2.time, w1.time, "the clock ends at the same time")
	eq(w2.drawn, w1.drawn, "the same number of frames drawn")
	ok(#w2.swarmFramers > 0, "the full clients have OnUpdate scripts: their frames are stepped")
end)

test("swarm fast clock: timers keep the stock order: ties by sequence, repeats, cancelled, dead client, errors, minimum delay", function()
	local Swarm = lib()
	local function play(fast)
		local w = T.newWorld({ seed = 5 })
		if fast then Swarm.fastClock(w) end
		local live = { alive = true, player = { name = "Live" } }
		local dead = { alive = false, player = { name = "Dead" } }
		local out = {}
		local function note(tag) return function() out[#out + 1] = tag .. "@" .. string.format("%.4f", w.time) end end
		w:after(5, note("a5"), live)
		w:after(5, note("b5"), live) -- same instant: the first made goes first
		w:after(0, note("min"), live) -- the minimum delay, never the same instant
		w:after(3, note("dead3"), dead)
		local gone = w:after(4, note("gone4"), live)
		gone.cancelled = true
		local tick = w:after(2, note("tick"), live)
		tick.every, tick.iterations = 2, 3
		local forever = w:after(7, note("forever"), live)
		forever.every = 7
		w:after(6, function() out[#out + 1] = "makes@" .. w.time w:after(1, note("child"), live) end, live)
		w:after(8, function() error("boom") end, live, "failing timer")
		w:after(9, note("after-error"), live)
		w:advance(10)
		w:advance(15) -- a second call carries on
		local errs = {}
		for _, e in ipairs(w.errors) do errs[#errs + 1] = tostring(e):match("^[^\n]*") end
		return table.concat(out, ",") .. " | " .. table.concat(errs, ";") .. " | time " .. w.time .. " frames " .. tostring(w.drawn)
	end
	local stock, fast = play(false), play(true)
	ok(stock:find("tick@1002.0000,tick@1004.0000,a5@1005.0000,b5@1005.0000", 1, true) and stock:find("forever@1014.0000", 1, true)
		and not stock:find("gone4", 1, true) and not stock:find("dead3", 1, true), "the stock run did what the test expects: " .. stock)
	eq(fast, stock, "same order, same errors, same clock")
end)

test("swarm light clients: the same small game with full clients and with light clients gives the same addon log", function()
	local Swarm = lib()
	local w1 = smallScenario(Swarm, setmetatable({ fast = true }, { __index = fullMode() }))
	local w2 = smallScenario(Swarm, setmetatable({ fast = true }, { __index = lightMode(Swarm) }))
	T.clean(w1)
	T.clean(w2)
	ok(#w1.addonLog > 20, "the scenario sends something (" .. #w1.addonLog .. " messages)")
	local s1, s2 = Swarm.logText(w1), Swarm.logText(w2)
	eq(#w2.addonLog, #w1.addonLog, "number of addon messages")
	eq(s2, s1, "the addon log")
end)

test("swarm light clients: only Core and Net are loaded; W.UI answers the window the harness sets", function()
	local Swarm = lib()
	local w = T.newWorld({ seed = 3 })
	Swarm.fastClock(w)
	local c = Swarm.addClient(w, TESTCHAR, { light = true })
	T.settle(w)
	ok(c.W.Mod("Net.Discovery") ~= nil, "the network code is there")
	eq(c.W.UI.Toggle, nil, "the window code is not")
	eq(c.W.UI.IsShown(), false, "window closed")
	Swarm.setWindow(c, true)
	eq(c.W.UI.IsShown(), true, "window open")
	Swarm.setWindow(c, false)
	eq(c.W.UI.IsShown(), false, "window closed again")
	T.clean(w)
end)

test("swarm light clients: a light client costs well under 2 MB", function()
	local Swarm = lib()
	local function mb() collectgarbage("collect") collectgarbage("collect") return collectgarbage("count") / 1024 end
	local w = T.newWorld({ seed = 3 })
	Swarm.fastClock(w)
	Swarm.addClient(w, "Warm Up", { light = true }) -- the first client of a kind also compiles the files
	local before = mb()
	for i = 1, 10 do Swarm.addClient(w, "Light" .. string.char(96 + i) .. " Client", { light = true }) end
	local per = (mb() - before) / 10
	ok(per < 2, string.format("a light client costs %.2f MB", per))
	w = nil
end)
