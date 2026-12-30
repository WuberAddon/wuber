-- tests/perf/heard_cost_test.lua: what a message costs that tells this client nothing new.
--   1. A D heard on WuberNet (or on the other faction's names) has no place in this faction's walk. The walk of 400 names was gone
--      through for it at every such message; the answer is kept now, as it is for a name that has a place.
--   2. A list of names (K) in which every name is listed already, waiting to be asked or too old to be asked: the long lists of known
--      drivers and contacts decide nothing then, and are not made. A name that hangs on them still has them made, once.
--   3. What is asked many times a second (is the driver open, is the button wanted, how many riders asked) looks things up once.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function client()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet", netOnly = true })
	T.settle(w)
	return w, c, c.W
end

test("heard cost: a channel name with no place in the walk is looked for once, not at every message", function()
	local w, _, W = client()
	local slots, chan = W.Mod("Net.ChannelSlots"), W.Mod("Net.Channels")
	local other = W.Faction() == "H" and "A" or "H"
	local asked, real = 0, chan.Name
	chan.Name = function(...) asked = asked + 1 return real(...) end
	for _, name in ipairs({ "WuberNet", real(1, other), real(7, other) }) do
		eq(slots.placeOf(name), nil, name .. " has no place here")
		local once = asked
		for _ = 1, 10 do eq(slots.placeOf(name), nil, name .. " still has none") end
		eq(asked, once, name .. ": the walk is not gone through again")
	end
	eq(slots.placeOf(real(1)), 1, "the first name of our own walk")
	eq(slots.placeOf(real(3)), 3, "the third")
	eq(slots.placeOf(real(3)), 3, "the third, again")
	T.clean(w)
end)

test("heard cost: names that tell nothing new do not have the lists of known drivers made", function()
	local w, _, W = client()
	local D, fb = W.Mod("Net.Discovery"), W.Mod("Net.Base").fb
	local made, real = 0, W.KnownDrivers
	W.KnownDrivers = function(...) made = made + 1 return real(...) end
	W.drivers["bea jones"] = { key = "bea jones", name = "Bea Jones", state = "open", dest = "Ratchet", price = 10000, heard = w.time, at = w.time }
	D.heardGossip("cal reed", { "Bea Jones", "Dora Vale:45", "Edda Moss:200" })
	eq(made, 0, "one listed, two too old to ask")
	eq(fb.unconfirmed["dora vale"], nil, "a name last seen long ago is not taken")
	D.heardGossip("cal reed", { "Finn Grove", "Gwen Heath:3", "Bea Jones" })
	eq(made, 1, "two new names: the lists are made, once for both")
	ok(fb.unconfirmed["finn grove"] and fb.unconfirmed["gwen heath"], "both wait to be asked")
	D.heardGossip("ilsa kite", { "Finn Grove", "Gwen Heath:3" })
	eq(made, 1, "they wait already: nothing hangs on the lists")
	T.clean(w)
end)

test("heard cost: a known driver who did not answer is still asked at once when another player has just seen them", function()
	local w, _, W = client()
	local D, fb = W.Mod("Net.Discovery"), W.Mod("Net.Base").fb
	W.db.seenDrivers = W.db.seenDrivers or {}
	W.db.seenDrivers["dora vale"] = { name = "Dora Vale", addr = "Dora Vale", at = _G.os.time(), ruleset = W.Ruleset(), heardOn = W.ServerId and W.ServerId() or nil }
	W.db.seenDrivers["dora vale"].at = W.Mod("Net.Base").clock and W.Mod("Net.Base").clock() or W.db.seenDrivers["dora vale"].at
	fb.qAt["dora vale"] = w.time - 20
	D.heardGossip("cal reed", { "Dora Vale:4" })
	eq(fb.unconfirmed["dora vale"], nil, "she is known, not a new name")
	ok(fb.routeHeard["dora vale"], "marked to be asked")
	fb.routeHeard["dora vale"] = nil
	fb.answeredAt["dora vale"] = w.time
	D.heardGossip("cal reed", { "Dora Vale:4" })
	eq(fb.routeHeard["dora vale"], nil, "one who answered is the rounds' business")
	T.clean(w)
end)

test("heard cost: whether the driver is open looks the settings up once, and sees a change at once", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(c)
	w:advance(2)
	local W = c.W
	local DR, looks, real = W.Drive, 0, W.Char
	W.Char = function(...) looks = looks + 1 return real(...) end
	for _, name in ipairs({ "Selling", "IsOpen", "RaidOn", "ShardsShort" }) do
		looks = 0
		DR[name]()
		ok(looks <= 1, name .. " looks the settings up once: " .. looks)
	end
	eq(DR.Selling(), true, "open")
	real().drive = false
	eq(DR.Selling(), false, "closed: the change counts at once")
	eq(DR.IsOpen(), false, "closed")
	real().drive = true
	eq(DR.IsOpen(), true, "open again")
	real().mode = "raid"
	eq(DR.Selling(), false, "raid mode sells nothing")
	real().mode = "sell"
	T.clean(w)
end)

test("heard cost: the look after the floating button asks once a turn whether the button is wanted", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	T.goOnline(c)
	w:advance(20)
	local DR, asked = c.W.Drive, 0
	ok(DR.button and DR.button:IsShown(), "the button floats")
	local real = DR.Lock
	DR.Lock = function(...)
		if debug.traceback():find("Drive/Button.lua", 1, true) then asked = asked + 1 end
		return real(...)
	end
	w:advance(5) -- (twenty looks, four a second)
	ok(asked > 0, "it is looked after")
	ok(asked <= 60, "asked at most three times a look, all of the button together: " .. asked .. " in twenty looks (3.0.2: 120)")
	T.clean(w)
end)

test("heard cost: counting forty riders who asked looks each up in the log without making a table for them", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local W = c.W
	local BZ = W.BusyZones
	for i = 1, 40 do BZ.Heard("rider" .. string.char(96 + (i - 1) % 26 + 1) .. string.char(96 + math.ceil(i / 26)) .. " vale", i % 2 == 0 and "Ratchet" or nil) end
	eq(BZ.Summary().riders, 40, "forty riders")
	collectgarbage("collect")
	collectgarbage("stop")
	local ops, kb = 0, collectgarbage("count")
	debug.sethook(function() ops = ops + 100 end, "", 100)
	for _ = 1, 20 do BZ.Summary("asking") BZ.Summary() end
	debug.sethook()
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	print(("heard cost: riders counted, both ways: %d instructions, %.1f KB"):format(ops / 20, kb / 20))
	ok(kb / 20 < 8, "KB a count: " .. kb / 20)
	T.clean(w)
end)

-- BusyZones asks it inside a pcall: a name that is gone would only count last week's customers as riders who still look.
test("heard cost: the last ride of a rider is the one their customer facts have", function()
	local w = T.newWorld()
	local c = T.driver(w, T.ANITA, { spot = "Ratchet" })
	T.settle(w)
	local DR = c.W.Drive
	DR.LogRide(20000, "Cy Lock", "t", 20000)
	local last = DR.CustomerFacts("Cy Lock").last
	ok(type(last) == "number", "the ride is in the log")
	eq(DR.LastRideOf("Cy Lock"), last, "the same moment")
	eq(DR.LastRideOf("Dan Miller"), nil, "a stranger has none")
	T.clean(w)
end)
