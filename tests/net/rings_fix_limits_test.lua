-- Fixes to the limits of the rings build (part B of the review round): the list limit of the guard, ring pushes that ignore
-- a queue-only change, an answer the outbox gave up, the told-row check that no longer follows the route cut-off, and
-- the older-version drivers who already hear my D on the channel. Switch off nothing changes (rings_switch_test).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local ANITA, BOB, ANA, TESTCHAR = T.ANITA, T.BOB, T.ANA, T.TESTCHAR
local SPOT = "Ratchet"

local function guard(c) return c.W.Mod("Net.RingGuard") end

local function handClock(c, start)
	local clock = { t = start or 5000 }
	c.env.GetTime = function() return clock.t end
	return clock
end

local function letters(i)
	local s = ""
	repeat
		local r = (i - 1) % 26
		s = string.char(97 + r) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function nameOf(i) return "Dr" .. letters(i) .. " Test" end

local function dText(ver, dest, price, state)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 5000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or "2.6.3")
end

local function sentTo(w, kind, from, to, since)
	local n = 0
	for _, m in ipairs(w:messages(kind, from, "WHISPER")) do
		if m.target and m.target:lower() == to:lower() and (not since or m.at >= since) then n = n + 1 end
	end
	return n
end

local function ringDriver(w, name)
	local c = R.driver(w, name, { netOnly = true, rewrite = R.on, spot = SPOT })
	c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
	return c
end

---------------------------------------------------------------------------
-- P0 action 2: an honest lighthouse's list sync is not cut off by the guard
---------------------------------------------------------------------------

test("rings fix limits: an honest sync of the biggest everybody ring (63 drivers since 2.6.5) plus two changes in one minute is never dropped by the guard, and the list limit is twice the honest maximum", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, clock = guard(c), handClock(c)
	local L = c.W.Mod("Net.RingList").K
	-- what one lighthouse sends one rider in a minute, from RingList's constants: the first answer (FIRST_MESSAGES), the rest of
	-- the biggest everybody ring's rows (Net.Rings K.RING_MAX - 1) owed at one message of MAX_ROWS per second, two changes pushed in
	-- the same minute, and a second answer a LIST_GAP later
	local biggest = c.W.Mod("Net.Rings").K.RING_MAX - 1
	local drain = math.ceil((biggest - L.FIRST_MESSAGES * L.MAX_ROWS) / L.MAX_ROWS)
	local sync = L.FIRST_MESSAGES + drain
	eq(sync, 11, "2 first messages and 9 owed ones (63 rows)")
	local dropped = 0
	local function m() if G.drop("lighthouse", "M", "WHISPER") then dropped = dropped + 1 end end
	for i = 1, sync do clock.t = clock.t + 1 m() end
	for _ = 1, 2 do clock.t = clock.t + 8 m() end -- two changes
	for _ = 1, L.FIRST_MESSAGES do clock.t = clock.t + 1 m() end -- the renewal's answer
	eq(dropped, 0, "an honest sync is not dropped")
	eq(G.stats().droppedList, 0, "no list drop counted")
	eq(next(G.cutOff("lighthouse")), nil, "and she is not cut off for 300 s")
	-- the rule of the header: the limit is at least twice the most one lighthouse sends in a minute (sync + a push per BEACON_GAP)
	local honest = L.FIRST_MESSAGES + drain + L.FIRST_MESSAGES + 60 / 5
	ok(G.K.LIST_PER_MIN >= 2 * honest, "LIST_PER_MIN " .. G.K.LIST_PER_MIN .. " is at least twice " .. honest)
	ok(G.K.LIST_PER_MIN <= G.K.WHISPER_PER_MIN, "and it still sits inside the whisper limit")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P0 action 6, second bullet: a queue-only change is not pushed to the ring
---------------------------------------------------------------------------

test("rings fix limits: a ride request (queue change only) sends no D to the ring members, a price change still does", function()
	local w = T.newWorld({ seed = 7 })
	local cs, names = {}, { ANITA, BOB, ANA }
	for i, n in ipairs(names) do
		cs[i] = ringDriver(w, n)
		w:splitChannel(cs[i], "copy " .. n)
		local stamp = cs[i].env.time()
		for _, o in ipairs(names) do
			if o ~= n then cs[i].W.db.seenDrivers[cs[i].W.Key(o)] = { name = o, addr = o, at = stamp - 10 } end
		end
	end
	T.settle(w)
	for _, c in ipairs(cs) do T.goOnline(c) end
	w:advance(120)
	local a = cs[1]
	local function quiet()
		for _, c in ipairs(cs) do
			local riders = c.W.Mod("Net.Base").fb.riders
			for k in pairs(riders) do riders[k] = nil end
		end
	end
	quiet()
	local at = w.time
	a.W.incoming[#a.W.incoming + 1] = { state = "new", buyerKey = "someone else", buyer = "Someone Else", at = at }
	w:advance(3)
	quiet()
	w:advance(6)
	for _, n in ipairs({ BOB, ANA }) do
		eq(sentTo(w, "D", ANITA, n, at), 0, n .. " got no D for a queue-only change")
	end
	a.W.incoming[1] = nil
	w:advance(3)
	quiet()
	w:advance(6)
	for _, n in ipairs({ BOB, ANA }) do
		eq(sentTo(w, "D", ANITA, n, at), 0, n .. " got no D when the queue went back to nothing")
	end
	at = w.time
	a.W.Char().price = 17000
	w:advance(8)
	for _, n in ipairs({ BOB, ANA }) do
		eq(sentTo(w, "D", ANITA, n, at), 1, n .. " still gets the D of a price change")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 action 12: no D or X to an older-version driver who hears me on the channel
---------------------------------------------------------------------------

test("rings fix limits: an older-version driver at my place who was heard on the channel lately is not whispered my D; one not heard on it still is", function()
	local w = T.newWorld({ seed = 11 })
	local a = ringDriver(w, ANITA)
	T.settle(w)
	T.goOnline(a)
	for i = 1, 3 do
		w:addBot(nameOf(i), { spot = SPOT })
		w:inject(nameOf(i), dText("2.6.2"), "WHISPER", a)
	end
	local fb = a.W.Mod("Net.Base").fb
	fb.chanHeard[a.W.Key(nameOf(1))] = a.W.Mod("Net.Base").now() -- she posted on the channel just now
	w:advance(60)
	eq(sentTo(w, "D", ANITA, nameOf(1)), 0, "the old one who hears the channel is not whispered")
	eq(sentTo(w, "D", ANITA, nameOf(2)), 1, "an old one not heard on the channel is told once")
	eq(sentTo(w, "D", ANITA, nameOf(3)), 1, "so is the third")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 action 11, third bullet: the route cut-off is not the told-row check
---------------------------------------------------------------------------

test("rings fix limits: a sender cut off in the route class only still has her told rows taken; one on the ignore list or cut off for whispers or lists has not", function()
	local w = T.newWorld()
	local c = R.rider(w, TESTCHAR, { rewrite = R.on })
	local G, TR, clock = guard(c), c.W.Mod("Net.RingTrust"), handClock(c)
	local function row(n) return { key = "told " .. n, name = "Told " .. n } end
	for _ = 1, G.K.ROUTE_PER_MIN + 1 do clock.t = clock.t + 0.1 G.drop("route sender", "Q", "GUILD") end
	ok(G.cutOff("route sender").route, "she is cut off for the route class")
	eq(TR.toldRow("route sender", row(1), 1), true, "but her whispered rows are taken")
	for _ = 1, G.K.CHANNEL_PER_MIN + 1 do clock.t = clock.t + 0.1 G.drop("chan sender", "Q", "CHANNEL") end
	ok(G.cutOff("chan sender").channel, "a channel cut-off")
	eq(TR.toldRow("chan sender", row(2), 1), true, "does not stop her rows either")
	for _ = 1, G.K.WHISPER_PER_MIN + 1 do clock.t = clock.t + 0.1 G.drop("whisper sender", "K", "WHISPER") end
	eq(TR.toldRow("whisper sender", row(3), 1), false, "a whisper flood: refused")
	G.ignore("ignored sender", 300, "test")
	eq(TR.toldRow("ignored sender", row(4), 1), false, "the ignore list: refused")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 action 10: the budget never gives up a D or X answer (Beacons has already marked her as told)
---------------------------------------------------------------------------

test("rings fix limits: to make room for ring work the budget gives up a plain question, never the D or X answer Beacons already marked as told", function()
	local w = T.newWorld({ seed = 5 })
	local a = ringDriver(w, ANITA)
	T.settle(w)
	local RB = a.W.Mod("Net.RingBudget")
	RB.K.PER_MIN = 30
	local realArr, queue = RB.arrange, nil
	RB.arrange = function(q) queue = q return realArr(q) end
	local bots = {}
	for i = 1, 45 do
		bots[i] = nameOf(i)
		w:addBot(bots[i], { spot = SPOT })
	end
	for i = 1, 20 do -- 20 whispers in a minute: the budget has 10 left; the outbox's burst takes 4 of what follows, the rest waits
		a.W.SendTo(bots[i], "Q", "1")
		w:advance(1)
	end
	for i = 21, 35 do a.W.SendTo(bots[i], "Q", "1") end -- 15 plain questions: 4 go, 11 wait
	a.W.SendTo(bots[45], "D", "Ratchet", "1413", "500", "500", "5000", "", "open", "1", "0", "", a.W.VERSION)
	ok(queue ~= nil, "the outbox was seen")
	local function waitingKinds()
		local out = {}
		for _, it in ipairs(queue) do if it.chan == "WHISPER" and it.prio == 2 then out[#out + 1] = it.kind end end
		return table.concat(out, "")
	end
	eq(waitingKinds(), string.rep("Q", 11) .. "D", "eleven plain questions and the answer behind them (newest)")
	RB.offer("check", "ring check", bots[40], "Q", function() return { "1" } end)
	w:advance(0.2)
	eq(RB.stats().gaveUp, 1, "one waiting item was given up for the ring work")
	ok(waitingKinds():find("D", 1, true) ~= nil, "and it was not the answer (" .. waitingKinds() .. ")")
	T.clean(w)
end)
