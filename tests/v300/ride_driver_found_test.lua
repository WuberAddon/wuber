-- 3.0.0: a driver who took the rider somewhere today is found again in a crowd. They may speak on a channel the rider does not hear;
-- everybody heard on the rider's own channel is a fresher name, so without a place of their own among those asked first they were
-- not asked for many minutes, though they were open (Net.Discovery NETK.RODE_FOR, RODE_MAX, RODE_ASK, RODE_GAP).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local FAR = "Faraway Lift"
local function questions(w, from, r, to)
	local n = 0
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.chatType == "WHISPER" and e.from == r.player.name and tostring(e.text):match("^(%w+)") == "Q" and (not to or e.target == to) then n = n + 1 end
	end
	return n
end
-- A rider with a full saved list of others, all heard later than the drivers of their rides.
local function rider(w, ago, rides)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, t = r.W, r.env.time()
	W.db.seenDrivers, W.db.rides = {}, {}
	for i = 1, 60 do
		local name = "Crowd" .. string.char(97 + math.floor((i - 1) / 26)) .. string.char(97 + (i - 1) % 26) .. " Lift"
		w:addBot(name)
		W.db.seenDrivers[W.Key(name)] = { name = name, addr = name, at = t - 5, heardOn = W.ServerId() }
	end
	for _, name in ipairs(rides or { FAR }) do
		W.db.rides[#W.db.rides + 1] = { id = "x" .. #W.db.rides, at = t - ago, driver = name, driverKey = W.Key(name), dest = "Ratchet", price = 5000, state = "done", heardOn = W.ServerId() }
	end
	return r
end

test("v300 ride driver: the driver of a ride today is among the first asked when the window opens", function()
	local w = T.newWorld()
	w:addBot(FAR)
	local r = rider(w, 1200)
	local known = r.W.KnownDrivers()
	local at
	for i, e in ipairs(known) do if e.key == r.W.Key(FAR) then at = i end end
	ok(at, "still one of the drivers this rider may ask")
	local from = #w.addonLog
	r.W.UI.Toggle(true)
	w:advance(12)
	eq(questions(w, from, r, FAR), 1, "asked once in the first 12 s")
	T.clean(w)
end)

test("v300 ride driver: a ride of two days ago gives no place among the first, and only the latest six do", function()
	local w = T.newWorld()
	local r = rider(w, 2 * 86400)
	for _, e in ipairs(r.W.KnownDrivers()) do ok(not e.rode, "an old ride counts no more: " .. e.key) end
	local names = {}
	for i = 1, 9 do names[i] = "Rode" .. string.char(96 + i) .. " Lift" end
	local r2 = rider(T.newWorld(), 600, names)
	local n = 0
	for _, e in ipairs(r2.W.KnownDrivers()) do
		if e.rode then
			n = n + 1
			ok(e.key >= r2.W.Key("Roded Lift"), "one of the latest: " .. e.key)
		end
	end
	eq(n, 6, "of nine")
	T.clean(w)
end)

test("v300 ride driver: picking a place asks the drivers of today's rides once more, three at most and each once a minute", function()
	local w = T.newWorld()
	local names = {}
	for i = 1, 5 do names[i] = "Rode" .. string.char(96 + i) .. " Lift" w:addBot(names[i]) end
	local r = rider(w, 600, names)
	r.W.UI.Toggle(true)
	w:advance(200)
	local place
	local real = r.W.UI.RiderPlaces
	r.W.UI.RiderPlaces = function() local p = real() p.picked, p.chosen = nil, place return p end
	w:advance(3)
	local function rode(from) local n = 0 for _, name in ipairs(names) do n = n + questions(w, from, r, name) end return n end
	local from = #w.addonLog
	place = "Ratchet"
	w:advance(8)
	eq(rode(from), 3, "asked at the pick")
	from = #w.addonLog
	place = "Booty Bay"
	w:advance(8)
	eq(rode(from), 2, "the next place: only those not asked in the last minute")
	from = #w.addonLog
	place = "Gadgetzan"
	w:advance(8)
	eq(rode(from), 0, "and then nobody twice in a minute")
	T.clean(w)
end)

test("v300 ride driver: every second turn for a name nobody lists goes to the driver of a ride today", function()
	local w = T.newWorld()
	w:addBot(FAR)
	local r = rider(w, 1200)
	local ask = nil
	for i = 1, 40 do
		local name, v = debug.getupvalue(r.W.Mod("Net.RingTurn").step, i)
		if name == "askUnknown" then ask = v end
	end
	ok(type(ask) == "function", "setup: the question")
	r.W.UI.Toggle(true)
	w:advance(400) -- (the opening's questions are long over)
	local fb = r.W.Mod("Net.Base").fb
	local key = r.W.Key(FAR)
	fb.qAt, fb.qSent, fb.offlineUntil, fb.bounced = {}, {}, {}, {}
	r.W.Mod("Net.RingTurn").TT.rodeLast = false
	ok(ask(w.time), "one is asked")
	ok(fb.qAt[key] ~= nil, "the driver of the ride")
	fb.qAt[key] = nil
	ok(ask(w.time), "and the next")
	eq(fb.qAt[key], nil, "goes to somebody else")
	T.clean(w)
end)

test("v300 ride driver: the page says which place was picked on Where to?", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.Mod("UI.Rider.Confirm").Typed("Ratchet")
	eq(r.W.UI.RiderPlaces().chosen, "Ratchet", "the place")
	T.clean(w)
end)
