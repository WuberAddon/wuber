-- Driver list, review fixes: the privacy words match what Wuber sends, and the Sort chip tip matches the order Home shows.
-- Loaded by tests/run.lua with its helper table T (tests/driverlist/ is found by name, no line needed there).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local BASE = { "D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open", "1", "4", "", "2.3.4-dev", "", "0", "1", "", "1" }
local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE) do f[i] = v end
	f[7] = tostring(o.price or 5000)
	f[9] = o.state or "open"
	f[15] = tostring(o.queue or 0)
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

-- Finding 1: a closed driver's name is still passed on, so the privacy words must say so.
test("driver list D: a rider keeps passing a closed driver's name on, and the privacy words say so", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { saved = { Wuber = { coach = false } } })
	w:advance(15)
	beacon(w, ANITA)
	ok(r.W.drivers[H.key(ANITA)], "control: the rider heard the driver's D")
	-- the driver closes: nothing more is sent, the rider's client remembers the name
	w:advance(120)
	local peer = "Bob Stone"
	w:inject(peer, "Q~1~1", "WHISPER", r)
	w:advance(10)
	local found = false
	for _, e in ipairs(T.msgs(w, "K", TESTCHAR, "WHISPER")) do
		if H.key(e.target) == H.key(peer) and e.text:find(ANITA, 1, true) then found = true end
	end
	ok(found, "the rider's K to a peer still names the driver two minutes after the last D")
	local LW = r.W.Mod("UI.Settings.Rows").LISTWORDS
	ok(not LW.seenText:find("nothing about you is sent", 1, true), "the old promise is gone")
	for _, part in ipairs({ "service name", "summons for you", "group is full", "PvP", "passes your name", "30 minutes", "24 hours", "30 days" }) do
		ok(LW.seenText:find(part, 1, true), "the words mention: " .. part)
	end
	T.clean(w)
end)

-- Finding 2: the Sort chip tip says the order Home really shows.
test("driver list D: the Sort chip tip describes the order Home shows for Price and Ready now", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { saved = { Wuber = { coach = false } } })
	w:advance(15)
	beacon(w, "Open Dear", { price = 500000 })
	beacon(w, "Busy Cheap", { price = 100000, state = "busy", queue = 1 })
	beacon(w, "Busy Q3", { price = 50000, state = "busy", queue = 3 })
	beacon(w, "Busy Q1", { price = 200000, state = "busy", queue = 1 })
	local LB = r.W.Mod("UI.Rider.ListBar")
	local function shown()
		local out = {}
		for i, d in ipairs(LB.Apply(r.W.UI.Drivers())) do out[i] = d.key end
		return table.concat(out, ",")
	end
	LB.SetOrder("price")
	eq(shown(), "open dear,busy q3,busy cheap,busy q1", "Price: open first, then busy; cheapest first within each")
	LB.SetOrder("ready")
	eq(shown(), "open dear,busy cheap,busy q1,busy q3", "Ready now: open first, then busy by the shortest queue")
	LB.SetOrder("price")
	eq(LB.WORDS.sortTipBody, "Price: open drivers first, then busy, then paused; the cheapest first within each. Ready now: the same, but among busy drivers the shortest queue comes first."
		.. " Best: ready now first, then a complete crew, a shorter queue, a quicker usual summon, a lower price and more confirmed summons.", "the tip words ((2.6.0) Best added)")
	T.clean(w)
end)
