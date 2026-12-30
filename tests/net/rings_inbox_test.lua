-- Tests of the per-sender limits when receiving (Net.RingGuard) and its one hook in Net.Inbox (rings build, part b2).
-- With the switch off nothing changes (R.same against the stripped addon); with it on, one flooding sender is cut off while
-- honest traffic, and a ride in progress, never are.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ANITA, TESTCHAR, BOB, ANA = T.ANITA, T.TESTCHAR, T.BOB, T.ANA

local function guard(c) return c.W.Mod("Net.RingGuard") end

-- The client's clock by hand (the guard reads the same clock as the rest of Net), for the tests that need many messages.
local function handClock(c, start)
	local clock = { t = start or 5000 }
	c.env.GetTime = function() return clock.t end
	return clock
end

local function qText(c) return c.W.Encode("Q") end

local function dTo(w, from, to)
	local out = {}
	for _, m in ipairs(T.msgs(w, "D", from, "WHISPER")) do
		if m.target and m.target:lower() == to:lower() then out[#out + 1] = m end
	end
	return out
end

local function sum(t) local n = 0 for _, v in ipairs(t) do n = n + v end return n end

---------------------------------------------------------------------------
-- The flood: one sender whispers 100 Qs in a minute to a driver
---------------------------------------------------------------------------

local FLOODER = "Flood Whisperer"

local function floodScenario(w, co)
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = co.rewrite })
	T.goOnline(d)
	w:addBot(FLOODER)
	for _ = 1, 100 do
		w:inject(FLOODER, qText(d), "WHISPER", d)
		w:advance(0.6)
	end
	w:advance(5)
	return { heard = d.W.net.heard }
end

test("rings inbox: switch off, a flood of 100 Qs from one sender gives exactly the traffic of the stripped addon", function()
	local res = R.same(floodScenario)
	eq(table.concat(res.problems, "\n"), "", "off = unchanged")
	ok(#res.off.traffic > 0, "the scenario really sent something")
	eq(res.off.result.heard, 100, "with the switch off every one of the 100 is heard")
	T.clean(res.off.world)
end)

test("rings inbox: switch on, the flood is answered for what the limit lets in, then not for 300 s, then again", function()
	local w = T.newWorld({ seed = 42 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	T.goOnline(d)
	local K = guard(d).K
	w:addBot(FLOODER)
	local heard0, key = d.W.net.heard, d.W.Key(FLOODER)
	local d0 = #dTo(w, ANITA, FLOODER)
	local startAt = w.time
	for _ = 1, 100 do
		w:inject(FLOODER, qText(d), "WHISPER", d)
		w:advance(0.6)
	end
	eq(d.W.net.heard - heard0, K.WHISPER_PER_MIN, "only the Qs inside the limit were heard")
	local accepted = K.WHISPER_PER_MIN * 0.6
	local most = math.floor(accepted / d.W.Mod("Net.Base").NETK.REPLY_QUIET) + 1
	local answered = #dTo(w, ANITA, FLOODER) - d0
	ok(answered >= 1 and answered <= most, "answers at most what the accepted Qs can cause: " .. answered .. " of at most " .. most)
	ok(guard(d).ignored(key), "the sender is ignored")

	-- no trace of a dropped message
	local function snap()
		local db = {}
		for k, v in pairs(d.env.WuberDB) do if k ~= "log" then db[k] = v end end -- (3.0.0: the log of the bug report counts it, see below)
		return { heard = d.W.net.heard, db = R.digest(db), fb = R.digest(d.W.fallback), log = #w.addonLog, timers = #w.timers }
	end
	local before = snap()
	w:inject(FLOODER, qText(d), "WHISPER", d)
	local after = snap()
	eq(after.heard, before.heard, "W.net.heard shows no trace")
	eq(after.db, before.db, "saved data (contacts) show no trace")
	for _, r in ipairs(d.W.Mod("Core.Log").rows()) do
		if r.ev == "msg.dropped" then eq(tostring(r.why) .. " " .. (r.who or ""), "not-shown-here ", "the log says that one was left out, not whose and not why") end
	end
	eq(after.fb, before.fb, "the whisper-fallback state (riders, K sent, reply times) shows no trace")
	eq(after.log, before.log, "nothing was sent")
	eq(after.timers, before.timers, "no answer is waiting")

	-- silent until 300 s after the cut, then answers again
	w:advance(250)
	local silent = #dTo(w, ANITA, FLOODER)
	w:inject(FLOODER, qText(d), "WHISPER", d)
	w:advance(3)
	eq(#dTo(w, ANITA, FLOODER), silent, "still nothing at 250 s into the ignoring")
	w:advance(100)
	local heard1 = d.W.net.heard
	w:inject(FLOODER, qText(d), "WHISPER", d)
	w:advance(3)
	eq(d.W.net.heard, heard1 + 1, "heard again after the 300 s")
	eq(#dTo(w, ANITA, FLOODER), silent + 1, "answered again after the 300 s")
	ok(w.time - startAt > K.IGNORE_FOR, "(the clock really passed the ignore time)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The numbers: each limit is at least twice what an honest client can send
---------------------------------------------------------------------------

-- What one honest client can send to one receiver in a minute, from the code (the same figures as in Net/RingGuard.lua):
local HONEST = {
	-- (worked out from the constants in the code, not measured in the game)
	WHISPER_PER_MIN = 22, -- D pushes 12 (BEACON_GAP 5 s), Q 2 (Q_GAP 45 s), F 1 (FLY_GAP 60 s), X 1, K 1, a bounty W 1
	                      -- (Bounty SENDER_GAP 60 s), Eats position O/E 4 (POSITION_EVERY 15 s)
	CHANNEL_PER_MIN = 18, -- D 12 (BEACON_GAP 5 s), Q 3 (PING_GAP 20 s), X 1, bounty W 1 (Bounty GAP 60 s),
	                      -- Eats courier beacon E 1 (BEACON_EVERY 60 s)
	ROUTE_PER_MIN = 3,    -- Q and K to a guild and a group, each at most once per GROUP_SOON_GAP 120 s
	RIDE_PER_MIN = 15,    -- R with its resends (RESEND_AFTER 8 s) and C, a driver's A, S stages and P
	LIST_PER_MIN = 25,    -- one lighthouse to one rider: first answer 2, 9 more owed rows of 63 (rings of 64 since 2.6.5), a second answer 2, a push per 5 s 12
}

test("rings inbox: every limit is at least twice the honest maximum", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local K = guard(c).K
	for name, honest in pairs(HONEST) do
		ok(K[name] >= 2 * honest, name .. " = " .. tostring(K[name]) .. " is at least twice " .. honest)
	end
	eq(K.IGNORE_FOR, 300, "ignored for 300 s")
	eq(K.SENDERS_MAX, 300, "300 senders tracked at most")
	eq(K.MALFORMED_MAX, 3, "3 malformed in a minute")
	T.clean(w)
end)

test("rings inbox: an honest sender at the honest maximum, on every road, is never dropped", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local cases = {
		{ "WHISPER_PER_MIN", "D", "WHISPER" }, { "CHANNEL_PER_MIN", "D", "CHANNEL" }, { "ROUTE_PER_MIN", "Q", "GUILD" },
		{ "RIDE_PER_MIN", "S", "WHISPER" }, { "LIST_PER_MIN", "M", "WHISPER" },
	}
	for i, case in ipairs(cases) do
		local key = "honest" .. i
		local n = HONEST[case[1]]
		for m = 1, n * 3 do -- three minutes at the honest maximum, evenly spread
			clock.t = clock.t + 60 / n
			eq(G.drop(key, case[2], case[3]), false, case[1] .. ": message " .. m)
		end
	end
	eq(G.stats().dropped, 0, "nothing dropped")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- An honest busy minute, with real clients
---------------------------------------------------------------------------

test("rings inbox: switch on, a rider asking as often as the code allows and a driver changing price every few seconds are never limited", function()
	local w = T.newWorld({ seed = 7 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	-- the rider asks by whisper; the driver changes her price faster than the rider may ask (2.6.5: no push of a change)
	w:inject(TESTCHAR, qText(r), "WHISPER", d)
	w:advance(2)
	local pushed0 = #dTo(w, ANITA, TESTCHAR)
	for i = 1, 12 do -- the fastest pace of the real code: one change every BEACON_GAP (5 s)
		d.W.Char().price = 15000 + i * 100
		w:advance(5.2)
		r.W.Ping() -- the rider's own pace: the code lets one Ping through every PING_GAP (20 s)
		if i % 4 == 0 then w:inject(TESTCHAR, qText(r), "WHISPER", d) end -- and a whispered question, about as often
	end
	w:advance(20)
	w:inject(TESTCHAR, qText(r), "WHISPER", d)
	w:advance(5)
	local answered = #dTo(w, ANITA, TESTCHAR) - pushed0
	ok(answered >= 2 and answered <= 6, "her questions were answered, and nothing more was sent: " .. answered .. " D")
	eq(r.W.drivers[r.W.Key(ANITA)].price, 16200, "the rider has the last price")
	for _, c in ipairs({ d, r }) do
		eq(guard(c).stats().dropped, 0, c.player.name .. ": nothing dropped")
		ok(guard(c).stats().seen > 0, c.player.name .. ": the guard saw the messages")
	end
	T.clean(w)
end)

local function fullRide(w, d, r)
	local ride = r.W.RequestRide(r.W.Key(ANITA))
	ok(ride, "requested")
	w:advance(1)
	eq(#d.W.incoming, 1, "the driver holds the request")
	ok(d.W.AcceptRequest(d.W.incoming[1].id, 5, d.W.incoming[1].buyer), "accepted")
	w:advance(1)
	eq(r.W.ride.state, "accepted", "the rider sees the accept")
	for _, stage in ipairs({ "summoning", "portal", "arrived", "paid", "done" }) do
		d.W.SendStage(r.W.ride.id, stage, TESTCHAR)
		w:advance(1)
		ok(r.W.ride, "the ride is still there after stage " .. stage)
	end
	r.W.Rate(5)
	w:advance(2)
	r.W.ClearRide()
	w:advance(1)
end

test("rings inbox: switch on, a full ride with every stage twice in a row between the same two players is never limited", function()
	local w = T.newWorld({ seed = 9 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	fullRide(w, d, r)
	d.W.incoming = {}
	fullRide(w, d, r)
	for _, c in ipairs({ d, r }) do
		eq(guard(c).stats().dropped, 0, c.player.name .. ": nothing dropped")
	end
	T.clean(w)
end)

test("rings inbox: switch on, a founder answering a Q with names and flight prices is not limited", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM, seed = 3 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	for _ = 1, 6 do
		r.W.Ping()
		w:advance(20)
	end
	for _, c in ipairs({ d, r }) do
		eq(guard(c).stats().dropped, 0, c.player.name .. ": nothing dropped")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A ride in progress is never cut off
---------------------------------------------------------------------------

test("rings inbox: a sender over the discovery limit can still complete a ride with us", function()
	local w = T.newWorld({ seed = 11 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	local K = guard(d).K
	-- the rider's name is flooded over the discovery limit (somebody whispers as her, or her client is faulty)
	for _ = 1, K.WHISPER_PER_MIN + 10 do
		w:inject(TESTCHAR, qText(r), "WHISPER", d)
		w:advance(0.2)
	end
	ok(guard(d).ignored(d.W.Key(TESTCHAR)), "the rider is over the discovery limit")
	local rideDropped = guard(d).stats().droppedRide
	fullRide(w, d, r)
	eq(guard(d).stats().droppedRide, rideDropped, "no ride message of hers was dropped")
	eq(guard(r).stats().droppedRide, 0, "none of the driver's either")
	T.clean(w)
end)

test("rings inbox: the driver of our ride is never cut off, whatever the counters say; a stranger is", function()
	local w = T.newWorld({ seed = 13 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	local K = guard(r).K
	local droppedBefore
	r.W.RequestRide(r.W.Key(ANITA))
	w:advance(1)
	ok(d.W.AcceptRequest(d.W.incoming[1].id, 5, d.W.incoming[1].buyer), "accepted")
	w:advance(1)
	local id = r.W.ride.id
	local clock = handClock(r, r.env.GetTime())
	local flood = K.RIDE_PER_MIN * 4
	for i = 1, K.RIDE_PER_MIN * 3 do -- queue places at a pace far over the ride limit (the ceiling is 4 times it)
		clock.t = clock.t + 0.1
		w:inject(ANITA, "P~1~" .. id .. "~" .. (i % 5 + 1) .. "~60", "WHISPER", r)
	end
	eq(guard(r).stats().droppedRide, 0, "not one message of the ride's driver dropped")
	eq(guard(r).ignored(r.W.Key(ANITA)), false, "the driver is not ignored")
	-- far over even the ceiling: dropped for that minute only, never a 300 s cut-off
	for i = 1, flood do
		clock.t = clock.t + 0.1
		w:inject(ANITA, "P~1~" .. id .. "~" .. (i % 5 + 1) .. "~60", "WHISPER", r)
	end
	ok(guard(r).stats().droppedRide > 0, "over the ceiling some were dropped")
	eq(guard(r).ignored(r.W.Key(ANITA)), false, "but the driver is not cut off")
	clock.t = clock.t + guard(r).K.WINDOW + 1
	droppedBefore = guard(r).stats().droppedRide
	w:inject(ANITA, "P~1~" .. id .. "~2~60", "WHISPER", r)
	eq(guard(r).stats().droppedRide, droppedBefore, "the next minute it is heard again")
	-- his discovery whispers are still limited
	for _ = 1, K.WHISPER_PER_MIN + 5 do
		clock.t = clock.t + 0.1
		w:inject(ANITA, qText(d), "WHISPER", r)
	end
	ok(guard(r).stats().droppedWhisper > 0, "his discovery whispers are limited")
	-- the ride goes on to its end
	d.W.SendStage(id, "summoning", TESTCHAR)
	w:advance(1)
	eq(r.W.ride.state, "summoning", "a stage still arrives")
	-- a stranger with the same flood is cut at the ride limit and then ignored for everything
	local stranger = "Mallory Stray"
	for _ = 1, flood do
		clock.t = clock.t + 0.1
		w:inject(stranger, "P~1~" .. id .. "~1~60", "WHISPER", r)
	end
	ok(guard(r).stats().droppedRide >= flood - K.RIDE_PER_MIN, "the stranger's flood was cut")
	ok(guard(r).ignored(r.W.Key(stranger)), "the stranger is ignored")
	eq(guard(r).drop(r.W.Key(stranger), "Q", "WHISPER"), true, "over the ride limit means ignored for everything")
	T.clean(w)
end)

test("rings inbox: a stranger whose request is only held is limited at the ride limit; an accepted buyer has a high ceiling for one minute only", function()
	local w = T.newWorld({ seed = 17 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	local r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	r.W.RequestRide(r.W.Key(ANITA))
	w:advance(1)
	eq(#d.W.incoming, 1, "held")
	eq(d.W.incoming[1].state, "new", "held, not accepted")
	local K = guard(d).K
	local clock = handClock(d, d.env.GetTime())
	local key = d.W.Key(TESTCHAR)
	local passed = 0
	for _ = 1, K.RIDE_PER_MIN * 3 do
		clock.t = clock.t + 0.1
		if not guard(d).drop(key, "C", "WHISPER") then passed = passed + 1 end
	end
	eq(passed, K.RIDE_PER_MIN - 1, "a held request buys no more than the ride limit (the R that made it was the first)")
	ok(guard(d).ignored(key), "and the sender is cut off")
	-- accepted: a high ceiling, over it only for that minute
	w = T.newWorld({ seed = 18 })
	d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	r = R.rider(w, TESTCHAR, { rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	r.W.RequestRide(r.W.Key(ANITA))
	w:advance(1)
	ok(d.W.AcceptRequest(d.W.incoming[1].id, 5, d.W.incoming[1].buyer), "accepted")
	w:advance(1)
	eq(d.W.incoming[1].state, "accepted", "accepted")
	clock = handClock(d, d.env.GetTime())
	passed = 0
	for _ = 1, 200 do -- the same R again and again inside a minute
		clock.t = clock.t + 0.25
		if not guard(d).drop(key, "R", "WHISPER") then passed = passed + 1 end
	end
	eq(passed, 4 * K.RIDE_PER_MIN, "at most four times the ride limit is handled")
	eq(guard(d).ignored(key), false, "no 300 s cut-off for a protected sender")
	clock.t = clock.t + K.WINDOW + 1
	eq(guard(d).drop(key, "R", "WHISPER"), false, "handled again in the next minute")
	T.clean(w)
end)

test("rings inbox: a sender that is cut off stays cut off when 400 other names fill and churn the table", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local K = G.K
	for _ = 1, K.WHISPER_PER_MIN + 1 do
		clock.t = clock.t + 0.05
		G.drop("victim", "Q", "WHISPER")
	end
	eq(G.drop("victim", "Q", "WHISPER"), true, "cut off")
	for i = 1, 400 do
		clock.t = clock.t + 0.05
		G.drop("name" .. i, "Q", "WHISPER")
	end
	ok(G.stats().senders <= K.SENDERS_MAX, "still bounded: " .. G.stats().senders)
	eq(G.drop("victim", "Q", "WHISPER"), true, "still cut off")
	eq(G.cutOff("victim").whisper, true, "the whisper class is the one cut off")
	clock.t = clock.t + K.IGNORE_FOR + 1
	eq(G.drop("victim", "Q", "WHISPER"), false, "heard again after 300 s")
	T.clean(w)
end)

test("rings inbox: ignored() is the ignore list or a cut-off for discovery messages; cutOff() names the classes", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local K = G.K
	eq(next(G.cutOff("nobody")), nil, "nothing cut off for a stranger to the guard")
	for _ = 1, K.ROUTE_PER_MIN + 1 do
		clock.t = clock.t + 0.1
		G.drop("r", "Q", "GUILD")
	end
	eq(G.cutOff("r").route, true, "the route class is cut off")
	eq(G.cutOff("r").whisper, nil, "the whisper class is not")
	eq(G.ignored("r"), true, "a discovery cut-off counts as ignored")
	G.ignore("i", 30, "x")
	eq(G.cutOff("i").ignore, true, "the ignore list is named")
	for _ = 1, K.RIDE_PER_MIN + 1 do
		clock.t = clock.t + 0.1
		G.drop("p", "S", "WHISPER")
	end
	eq(G.cutOff("p").all, true, "over the ride limit: all")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The classes
---------------------------------------------------------------------------

test("rings inbox: the classes are independent; a sender over the ride limit is ignored for everything", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local K = G.K
	local function pour(key, kind, chan, n)
		local last
		for _ = 1, n do clock.t = clock.t + 0.05 last = G.drop(key, kind, chan) end
		return last
	end
	-- over the whisper limit: whispers go, channel / guild / ride do not
	eq(pour("a", "Q", "WHISPER", K.WHISPER_PER_MIN), false, "inside the whisper limit")
	eq(G.drop("a", "Q", "WHISPER"), true, "over it: dropped")
	eq(G.drop("a", "D", "CHANNEL"), false, "channel still heard")
	eq(G.drop("a", "Q", "GUILD"), false, "guild still heard")
	eq(G.drop("a", "R", "WHISPER"), false, "a ride message still heard")
	-- over the channel limit
	eq(pour("b", "D", "CHANNEL", K.CHANNEL_PER_MIN), false, "inside the channel limit")
	eq(G.drop("b", "D", "CHANNEL"), true, "over it: dropped")
	eq(G.drop("b", "Q", "WHISPER"), false, "whispers still heard")
	eq(G.drop("b", "S", "WHISPER"), false, "ride messages still heard")
	-- over the guild and group limit
	eq(pour("c", "Q", "GUILD", K.ROUTE_PER_MIN), false, "inside the route limit")
	eq(G.drop("c", "Q", "PARTY"), true, "over it, group and guild share it: dropped")
	eq(G.drop("c", "Q", "WHISPER"), false, "whispers still heard")
	-- over the ride limit: ignored for everything
	eq(pour("d", "S", "WHISPER", K.RIDE_PER_MIN), false, "inside the ride limit")
	eq(G.drop("d", "S", "WHISPER"), true, "over it: dropped")
	eq(G.drop("d", "Q", "WHISPER"), true, "and so is a whisper")
	eq(G.drop("d", "D", "CHANNEL"), true, "and the channel")
	-- the 300 s
	clock.t = clock.t + K.IGNORE_FOR - 5
	eq(G.drop("a", "Q", "WHISPER"), true, "still cut shortly before 300 s")
	clock.t = clock.t + 10
	eq(G.drop("a", "Q", "WHISPER"), false, "heard after 300 s")
	eq(G.drop("d", "Q", "WHISPER"), false, "the ride-limit sender too")
	T.clean(w)
end)

test("rings inbox: list messages (kind M by whisper) have their own limit and count inside the whisper limit", function()
	-- the list module is not built yet, so kind M is unknown to the inbox: the guard is called directly
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local K = G.K
	for _ = 1, K.LIST_PER_MIN do
		clock.t = clock.t + 0.1
		eq(G.drop("m", "M", "WHISPER"), false, "a list inside the limit")
	end
	clock.t = clock.t + 0.1
	eq(G.drop("m", "M", "WHISPER"), true, "the next list is dropped")
	eq(G.stats().droppedList, 1, "counted as a list drop")
	eq(G.drop("m", "Q", "WHISPER"), false, "other whispers still pass (the list class only)")
	-- they count inside the whisper limit: the rest of it is what is left
	for _ = 1, K.WHISPER_PER_MIN - K.LIST_PER_MIN - 1 do
		clock.t = clock.t + 0.1
		eq(G.drop("m", "K", "WHISPER"), false, "whisper inside the limit")
	end
	clock.t = clock.t + 0.1
	eq(G.drop("m", "K", "WHISPER"), true, "the lists were counted inside the whisper limit")
	T.clean(w)
end)

test("rings inbox: how a kind is classed: a new kind is a discovery kind unless it is listed as a ride kind", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G = guard(c)
	for _, kind in ipairs({ "R", "A", "N", "C", "S", "T", "P", "B", "G", "L", "Y", "J", "V" }) do
		ok(G.RIDE_KINDS[kind], kind .. " is a ride kind")
	end
	for _, kind in ipairs({ "D", "X", "Q", "K", "M", "F", "W", "H", "E", "O", "Z" }) do
		ok(not G.RIDE_KINDS[kind], kind .. " is not")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The hook, the road checks and our own echo
---------------------------------------------------------------------------

test("rings inbox: the guild and group road is guarded, a road the inbox refuses is not counted, our own echo is never counted", function()
	local w = T.newWorld({ seed = 5 })
	local d = R.driver(w, ANITA, { netOnly = true, rewrite = R.on })
	T.goOnline(d)
	T.settle(w)
	local G = guard(d)
	local K = G.K
	local seen0 = G.stats().seen
	for _ = 1, K.ROUTE_PER_MIN + 4 do w:inject(BOB, qText(d), "GUILD", d) end
	eq(G.stats().seen - seen0, K.ROUTE_PER_MIN + 4, "every guild Q passed the guard")
	eq(G.stats().droppedRoute, 4, "four were over the guild limit")
	-- an R over the channel is refused by the inbox itself: the guard never sees it
	local seen1 = G.stats().seen
	w:inject(BOB, d.W.Encode("R", "abc", "x", 1, 0, ""), "CHANNEL", d)
	eq(G.stats().seen, seen1, "a kind on a road it may not use is not counted")
	-- our own echo
	w:inject(ANITA, qText(d), "CHANNEL", d)
	eq(G.stats().seen, seen1, "our own echo is not counted")
	-- the hook lines of Net.Inbox are real hooks, and there are two
	local text = R.readFile(T.H.ADDONS.Wuber .. "/Net/Inbox.lua")
	local n = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		if line:find("RINGS_ON", 1, true) then
			if line:find("RingGuard", 1, true) then n = n + 1 end -- (the list part has a hook line of its own here)
			ok(R.isHookLine(line), "a hook line: " .. line)
		end
	end
	eq(n, 2, "two guard hook lines in Net/Inbox.lua")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The bounds
---------------------------------------------------------------------------

test("rings inbox: 1,000 different senders leave at most 300 entries and the cost per message stays flat", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local steps, hooked = 0, false
	local function cost(first, last)
		local n0 = steps
		for i = first, last do
			clock.t = clock.t + 0.01
			G.drop("sender" .. i, "Q", "WHISPER")
		end
		return (steps - n0) / (last - first + 1)
	end
	if debug and debug.sethook then
		debug.sethook(function() steps = steps + 1 end, "", 1)
		hooked = true
	end
	local early = cost(1, 100)
	cost(101, 800)
	local late = cost(801, 1000)
	if hooked then debug.sethook() end
	eq(G.stats().senders, G.K.SENDERS_MAX, "300 senders tracked")
	if hooked then
		ok(late <= early * 1.5 + 20, "the work per message stayed flat: " .. early .. " then " .. late .. " VM steps")
	end
	T.clean(w)
end)

test("rings inbox: an entry idle for 10 minutes is pruned by the next message, with no timer", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	for i = 1, 50 do G.drop("idle" .. i, "Q", "WHISPER") end
	eq(G.stats().senders, 50, "fifty tracked")
	clock.t = clock.t + G.K.IDLE_AFTER - 1
	G.drop("fresh", "Q", "WHISPER")
	eq(G.stats().senders, 51, "not yet")
	clock.t = clock.t + 2
	G.drop("fresh", "Q", "WHISPER")
	eq(G.stats().senders, 1, "only the one that spoke is left")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The ignore list, faulty versions, statistics
---------------------------------------------------------------------------

test("rings inbox: RG.ignore and RG.ignored: for a time, until the session ends, discovery only", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	eq(G.ignored("x"), false, "not ignored")
	G.ignore("x", 60, "test")
	eq(G.ignored("x"), true, "ignored")
	eq(G.drop("x", "Q", "WHISPER"), true, "its whisper is dropped")
	eq(G.drop("x", "D", "CHANNEL"), true, "its channel message is dropped")
	eq(G.drop("x", "R", "WHISPER"), false, "a ride message goes by the ride limit alone")
	clock.t = clock.t + 61
	eq(G.ignored("x"), false, "not after the time")
	eq(G.drop("x", "Q", "WHISPER"), false, "heard again")
	G.ignore("y", nil, "forever")
	clock.t = clock.t + 86400
	eq(G.ignored("y"), true, "nil seconds: until the session ends")
	eq(G.drop("y", "Q", "WHISPER"), true, "still dropped a day later")
	ok(G.stats().ignoredNow >= 1, "counted as ignored now")
	eq(G.ignore(42, 5, "a bad key"), false, "a key that is not a string is refused")
	eq(G.ignore("z", "soon", "x"), false, "seconds that are not a number are refused")
	eq(G.ignore("z", -5, "x"), false, "negative seconds are refused")
	eq(G.ignored("z"), false, "and nothing was ignored")
	eq(G.ignore("w", 30, "x"), true, "a number is taken")
	T.clean(w)
end)

test("rings inbox: RG.malformed: three in a minute from one sender and she is ignored for 300 s", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	G.malformed("f", "M")
	G.malformed("f", "M")
	eq(G.ignored("f"), false, "two are not enough")
	clock.t = clock.t + 61
	G.malformed("f", "M")
	eq(G.ignored("f"), false, "two minutes apart do not add up")
	G.malformed("f", "M")
	G.malformed("f", "M")
	eq(G.ignored("f"), true, "three inside a minute")
	eq(G.drop("f", "Q", "WHISPER"), true, "dropped")
	clock.t = clock.t + G.K.IGNORE_FOR + 1
	eq(G.ignored("f"), false, "back after 300 s")
	T.clean(w)
end)

test("rings inbox: RG.stats gives plain numbers and the guard shows nothing and keeps nothing saved", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G = guard(c)
	local db0 = R.digest(c.env.WuberDB)
	G.drop("s", "Q", "WHISPER")
	local s = G.stats()
	for k, v in pairs(s) do eq(type(v), "number", "stats." .. k .. " is a number") end
	for _, k in ipairs({ "seen", "dropped", "droppedWhisper", "droppedList", "droppedChannel", "droppedRoute", "droppedRide", "senders", "ignoredNow" }) do
		ok(s[k] ~= nil, "stats." .. k)
	end
	eq(R.digest(c.env.WuberDB), db0, "no saved data")
	T.clean(w)
end)

test("rings inbox: the guard registers no event and no timer, and with the switch off it does not exist for the inbox", function()
	-- by the file: no registration call outside comments
	local text = R.readFile(T.H.ADDONS.Wuber .. "/Net/RingGuard.lua")
	for n, line in (text .. "\n"):gmatch("()([^\n]*)\n") do
		local code = line:gsub("%-%-.*$", "")
		for _, pat in ipairs({ "W%.On%(", "W%.After%(", "W%.Every%(", "C_Timer", "RegisterEvent", "W%.NetKind%(", "W%.OnLogin%(" }) do
			ok(not code:find(pat), "RingGuard.lua registers nothing: " .. line)
		end
	end
	-- by the world: the same pending timers with the switch on and off, after the client has settled
	local counts = {}
	for i, rewrite in ipairs({ R.off, R.on }) do
		local w = T.newWorld({ seed = 21 })
		R.rider(w, TESTCHAR, { rewrite = rewrite })
		T.settle(w)
		counts[i] = #w.timers
		T.clean(w)
	end
	eq(counts[2], counts[1], "no timer of the guard")
end)
