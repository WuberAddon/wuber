-- Tests of the rings build's outbox budget and fair turns (Net.RingBudget and its three hook lines in Net.Transport).
-- With the switch off the addon is the addon without the build (R.same); with it on, no more than 30 discovery whispers
-- leave in any rolling minute while ride messages and channel messages go at the outbox's own pace.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

-- the whisper kinds the outbox budgets (everything but a ride message; see Transport's priority())
local BUDGETED = { D = true, X = true, Q = true, K = true, F = true }
local function kindOf(e) return e.prefix == "WUBER" and tostring(e.text):match("^([^~]*)") or nil end

-- when the budgeted whispers of one sender went out (accepted by the game), oldest first
local function budgetedTimes(w, from)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.chatType == "WHISPER" and e.result == 0 and BUDGETED[kindOf(e)] then out[#out + 1] = e.at end
	end
	return out
end

-- the most whispers in any window of 60 seconds (both ends included: the strictest reading), windows starting at lo or later
local function worstWindow(times, lo)
	local worst = 0
	for i, t0 in ipairs(times) do
		if t0 >= (lo or 0) then
			local n = 0
			for j = i, #times do
				if times[j] - t0 <= 60 then n = n + 1 else break end
			end
			if n > worst then worst = n end
		end
	end
	return worst
end

local function countIn(times, lo, hi)
	local n = 0
	for _, t in ipairs(times) do
		if t >= lo and t < hi then n = n + 1 end
	end
	return n
end

local function botName(prefix, i)
	return string.format("%s %s%s", prefix, string.char(64 + math.floor((i - 1) / 26) + 1), string.char(97 + (i - 1) % 26))
end
local function riderName(i) return botName("Rida", i) end

-- the accepted whispers of one sender whose text is exactly "Q~<proto>~<mark>", in order: { at, target }
local function marked(w, from, mark)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.chatType == "WHISPER" and e.result == 0 and kindOf(e) == "Q" and e.text:match("~" .. mark .. "$") then
			out[#out + 1] = { at = e.at, target = e.target }
		end
	end
	return out
end

local function newDriver(w, opts)
	opts = opts or {}
	opts.rewrite = opts.rewrite or R.on
	local d = R.driver(w, T.ANITA, opts)
	local RB = d.W.Mod and d.W.Mod("Net.RingBudget")
	if RB and RB.K then RB.K.PER_MIN = 30 end
	return d
end

local function budget(c) return c.W.Mod("Net.RingBudget") end

-- The ring upkeep calls RB.opened() the moment a driver opens. So that a test measures the same whether or not it does, the
-- first minute (60 s) and the gap before the next one (300 s) are waited out first.
local OPEN_WAIT = 365
local function afterOpening(w) w:advance(OPEN_WAIT) end

-- n answers to dummy targets: uses the whole minute's budget (30 whispers, the first leaves the window after 60 s)
local function fill(w, d, n, from)
	local RB = budget(d)
	for i = (from or 0) + 1, (from or 0) + (n or 30) do
		local name = botName("Dummy", i)
		if not w:player(name) then w:addBot(name) end
		RB.offer("answer", d.W.Key(name), name, "Q", function() return { "fill" } end)
	end
end

local function bots(w, prefix, n)
	local out = {}
	for i = 1, n do
		out[i] = botName(prefix, i)
		w:addBot(out[i])
	end
	return out
end

---------------------------------------------------------------------------
-- Switch off: nothing changes
---------------------------------------------------------------------------

-- A driver with 60 riders asking by whisper, four times 20 seconds apart; a rider asks for a ride in the middle.
local function flood(w, co)
	local d = R.driver(w, T.ANITA, { rewrite = co.rewrite, netOnly = true })
	if co.rewrite == R.on then budget(d).K.PER_MIN = 30 end
	local r = R.rider(w, T.TESTCHAR, { rewrite = co.rewrite })
	for i = 1, 60 do w:addBot(riderName(i)) end
	T.settle(w)
	T.goOnline(d)
	afterOpening(w)
	local acceptedAt, ride
	for round = 1, 4 do
		for i = 1, 60 do w:inject(riderName(i), "Q~1", "WHISPER", d) end
		if round == 2 then
			ride = r.W.RequestRide("anita lift")
			w:advance(1)
			acceptedAt = w.time
			d.W.AcceptRequest(ride.id, 5)
			w:advance(19)
		else
			w:advance(20)
		end
	end
	w:advance(60)
	local aAt
	for _, e in ipairs(w.addonLog) do
		if e.from == T.ANITA and e.result == 0 and kindOf(e) == "A" and e.target == T.TESTCHAR then aAt = aAt or e.at end
	end
	return { sent = #budgetedTimes(w, T.ANITA), worst = worstWindow(budgetedTimes(w, T.ANITA), 0), acceptDelay = aAt and (aAt - acceptedAt) or nil }
end

test("rings outbox: switch off, a driver with 60 riders sends what the stripped addon sends", function()
	local res = R.same(flood)
	eq(#res.problems, 0, table.concat(res.problems, "\n"))
	ok(res.off.result.sent > 40, "the scenario really floods (" .. tostring(res.off.result.sent) .. " budgeted whispers)")
	T.clean(res.off.world, { throttled = true })
	T.clean(res.stripped.world, { throttled = true })
end)

---------------------------------------------------------------------------
-- Switch on: the hard limit, and rides are never held up
---------------------------------------------------------------------------

test("rings outbox: switch on, never more than 30 budgeted whispers in any 60 s, and a ride answer leaves at once", function()
	local on = R.run(flood, R.on)
	local res = on.result
	ok(res.worst <= 30, "the most budgeted whispers in any 60 s window: " .. tostring(res.worst) .. " (limit 30)")
	ok(res.sent >= 25, "the driver still sends (" .. tostring(res.sent) .. " in all)")
	ok(res.acceptDelay ~= nil, "the driver's A went out")
	ok(res.acceptDelay <= 1.5, "the ride answer left " .. tostring(res.acceptDelay) .. " s after the accept")
	T.clean(on.world, { throttled = true })
end)

---------------------------------------------------------------------------
-- The first minute
---------------------------------------------------------------------------

test("rings outbox: the first minute after opening is free, then 30 again, and no second first minute within 300 s", function()
	local w = T.newWorld({ seed = 7 })
	local d = R.driver(w, T.ANITA, { rewrite = R.on, netOnly = true })
	budget(d).K.PER_MIN = 30
	for i = 1, 60 do w:addBot(riderName(i)) end
	T.settle(w)
	T.goOnline(d)
	afterOpening(w)
	local RB = budget(d)
	local t0 = w.time
	eq(RB.opened(), true, "the first minute is given")
	ok(RB.stats().first > 55, "the first-minute state is shown in the stats")
	local second
	for k = 0, 24 do
		for i = 1, 60 do w:inject(riderName(i), "Q~1", "WHISPER", d) end
		w:advance(16)
		if k == 6 then second = RB.opened() end -- about 100 s after the first
	end
	eq(second, false, "no second first minute 100 s after the first")
	local times = budgetedTimes(w, T.ANITA)
	ok(countIn(times, t0, t0 + 60) > 30, "more than 30 whispers in the first minute: " .. countIn(times, t0, t0 + 60))
	ok(worstWindow(times, t0 + 60) <= 30, "after the first minute: at most 30 in any 60 s (" .. worstWindow(times, t0 + 60) .. ")")
	eq(RB.stats().first, 0, "the first minute is over")
	eq(RB.opened(), true, "after 300 s a new first minute is given")
	T.clean(w, { throttled = true })
end)

---------------------------------------------------------------------------
-- Staging and fair turns
---------------------------------------------------------------------------

test("rings outbox: fair turns: every target gets its turn before any gets a second, though one keeps offering", function()
	local w = T.newWorld({ seed = 3 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Turn", 20)
	fill(w, d)
	w:advance(35) -- the minute's 30 are used; the first of them leaves the window at about 60 s
	eq(RB.room(), 0, "the budget is used up")
	local order = { 1, 11, 2, 12, 3, 13, 4, 14, 5, 15, 6, 16, 7, 17, 8, 18, 9, 19, 10, 20 }
	local function offer(i)
		RB.offer("push", d.W.Key(names[i]), names[i], "Q", function() return { "push" } end)
	end
	for _, i in ipairs(order) do
		offer(1) -- target 1 keeps offering all the time
		offer(i)
		w:advance(1)
	end
	for _ = 1, 45 do offer(1) w:advance(1) end
	w:advance(30)
	local sent = marked(w, T.ANITA, "push")
	ok(#sent >= 21, "the pushes went out (" .. #sent .. ")")
	local seen = {}
	for i = 1, 20 do
		ok(sent[i] and not seen[sent[i].target], "the " .. i .. "th push goes to a target that had no turn yet (" .. tostring(sent[i] and sent[i].target) .. ")")
		if sent[i] then seen[sent[i].target] = true end
	end
	local n1 = 0
	for _, s in ipairs(sent) do if s.target == names[1] then n1 = n1 + 1 end end
	ok(n1 >= 2, "the target that keeps offering is served again after the others (" .. n1 .. " pushes)")
	eq(sent[1].target, names[1], "the earliest arrival has the first turn")
	-- the target served longest ago goes first, not the one whose news arrived first: all twenty offer again, in the
	-- opposite order, while the minute's budget is used up by answers (which go first); they are served in their old order
	local first = {}
	for i = 1, 20 do if sent[i].target ~= names[1] then first[#first + 1] = sent[i].target end end
	first[#first + 1] = names[1] -- (it was served again and again meanwhile: its last turn is the most recent)
	w:advance(5)
	fill(w, d, 30, 30)
	w:advance(1)
	for i = 20, 1, -1 do
		RB.offer("push", d.W.Key(first[i]), first[i], "Q", function() return { "again" } end)
	end
	w:advance(200)
	local second = marked(w, T.ANITA, "again")
	eq(#second, 20, "the second round went out")
	for i = 1, #second do eq(second[i].target, first[i], "the second round's " .. i .. "th turn goes to the one served longest ago") end
	T.clean(w, { throttled = true })
end)

test("rings outbox: answers go before pushes, pushes before a fresh close, and a close that waited 45 s is served like a push", function()
	-- (a) the close was offered 30 s before the budget opened: it waits behind the pushes
	local w = T.newWorld({ seed = 4 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Wait", 12)
	fill(w, d)
	w:advance(30)
	local offeredClose = w.time
	RB.offer("close", d.W.Key(names[12]), names[12], "Q", function() return { "close" } end)
	for i = 1, 10 do
		w:advance(0.5)
		RB.offer("push", d.W.Key(names[i]), names[i], "Q", function() return { "push" } end)
	end
	RB.offer("answer", d.W.Key(names[11]), names[11], "Q", function() return { "answer" } end)
	w:advance(60)
	local a, p, c = marked(w, T.ANITA, "answer"), marked(w, T.ANITA, "push"), marked(w, T.ANITA, "close")
	eq(#c, 1, "the close went out")
	eq(#p, 10, "the pushes went out")
	eq(#a, 1 + 0, "the answer went out (the fill's own answers are marked fill)")
	ok(a[1].at <= p[1].at, "the answer went first")
	ok(c[1].at >= p[#p].at, "the fresh close went after the pushes")
	ok(c[1].at - offeredClose <= 45 + 20, "and still within 45 s plus the queue time: " .. (c[1].at - offeredClose))
	T.clean(w, { throttled = true })
	-- (b) offered at 10 s, the budget opens at 60 s: after 45 s a close is served like a push: its place is by who was served
	-- longest ago (never served: by arrival), not ahead of every push
	w = T.newWorld({ seed = 5 })
	d = newDriver(w)
	T.settle(w)
	RB = budget(d)
	names = bots(w, "Wait", 12)
	RB.offer("push", d.W.Key(names[11]), names[11], "Q", function() return { "pre" } end) -- (served now: its turn is recent)
	fill(w, d, 29)
	w:advance(10)
	offeredClose = w.time
	RB.offer("close", d.W.Key(names[12]), names[12], "Q", function() return { "close" } end)
	RB.offer("close", d.W.Key(names[11]), names[11], "Q", function() return { "close" } end)
	for i = 1, 10 do
		RB.offer("push", d.W.Key(names[i]), names[i], "Q", function() return { "push" } end)
	end
	w:advance(90)
	p, c = marked(w, T.ANITA, "push"), marked(w, T.ANITA, "close")
	eq(#marked(w, T.ANITA, "pre"), 1, "the first push went at once")
	eq(#c, 2, "both closes went out")
	eq(#p, 10, "the pushes went out")
	eq(c[1].target, names[12], "the close that never had a turn, offered first, goes first like a push would")
	ok(c[1].at <= p[1].at, "an overdue close is not held behind the pushes that came after it")
	eq(c[2].target, names[11], "the close of a target served a moment ago comes after the pushes of targets never served")
	ok(c[2].at >= p[#p].at, "and is served after them, not ahead of every push")
	ok(c[2].at - offeredClose <= 90, "and still goes: " .. (c[2].at - offeredClose))
	T.clean(w, { throttled = true })
end)

test("rings outbox: a newer offer replaces the older, a nil from argsFn cancels, argsFn is called when the item is handed over", function()
	local w = T.newWorld({ seed = 6 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Rep", 4)
	fill(w, d)
	w:advance(35)
	local calls = { old = 0, new = 0, cancel = 0, late = 0 }
	local lateAt
	local k = d.W.Key
	RB.offer("push", k(names[1]), names[1], "Q", function() calls.old = calls.old + 1 return { "old" } end)
	RB.offer("push", k(names[1]), names[1], "Q", function() calls.new = calls.new + 1 return { "new" } end)
	RB.offer("push", k(names[2]), names[2], "Q", function() calls.cancel = calls.cancel + 1 return nil end)
	RB.offer("check", k(names[3]), names[3], "Q", function() calls.late = calls.late + 1 lateAt = w.time return { "late" } end)
	local offeredAt = w.time
	eq(RB.stats().staged, 3, "three staged: the newer offer took the place of the older")
	RB.offer("check", k(names[4]), names[4], "Q", function() return { "check" } end)
	RB.offer("push", k(names[4]), names[4], "Q", function() return { "pushed" } end)
	eq(RB.stats().staged, 5, "a check and a push for one target are two items")
	eq(calls.new + calls.old + calls.cancel + calls.late, 0, "nothing is asked for while the item waits")
	w:advance(60)
	eq(calls.old, 0, "the older offer's fields are never asked for")
	eq(calls.new, 1, "the newer offer's fields are asked for once")
	eq(calls.cancel, 1, "the cancelling offer was asked once")
	eq(#marked(w, T.ANITA, "old"), 0, "the older state is never sent")
	eq(#marked(w, T.ANITA, "new"), 1, "only the newer state is sent")
	eq(#marked(w, T.ANITA, "late"), 1, "a check is sent")
	ok(lateAt > offeredAt + 10, "argsFn ran when the item was handed over, not when it was offered (" .. tostring(lateAt - offeredAt) .. " s later)")
	eq(RB.stats().cancelled, 1, "one cancelled")
	-- a check and a push for the same target are two items
	T.clean(w, { throttled = true })
end)

test("rings outbox: at most 120 staged; the oldest close, then the oldest push is given up and counted", function()
	local w = T.newWorld({ seed = 8 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	fill(w, d)
	w:advance(35)
	local k = d.W.Key
	local function target(i) return botName("Cap", i) end
	for i = 1, 20 do RB.offer("close", k(target(i)), target(i), "Q", function() return { "c" } end) end
	for i = 21, 120 do RB.offer("push", k(target(i)), target(i), "Q", function() return { "p" } end) end
	eq(RB.stats().staged, 120, "120 staged")
	eq(RB.stats().dropped, 0, "nothing dropped yet")
	for i = 121, 125 do RB.offer("push", k(target(i)), target(i), "Q", function() return { "p" } end) end
	eq(RB.stats().staged, 120, "still 120")
	eq(RB.stats().dropped, 5, "five dropped")
	-- the five dropped were closes: 20 closes are now 15
	for i = 126, 145 do RB.offer("push", k(target(i)), target(i), "Q", function() return { "p" } end) end
	for i = 146, 150 do RB.offer("push", k(target(i)), target(i), "Q", function() return { "p" } end) end
	eq(RB.stats().staged, 120, "still 120 after the closes are gone")
	eq(RB.stats().dropped, 30, "pushes are given up when no close is left")
	T.clean(w, { throttled = true })
end)

---------------------------------------------------------------------------
-- The outbox: held whispers, the game's throttle, no timers left
---------------------------------------------------------------------------

test("rings outbox: held whispers wait without polling, rides and channel messages jump them, all go once the minute allows", function()
	local w = T.newWorld({ seed = 9 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Held", 5)
	fill(w, d)
	w:advance(35)
	local flushes = 0
	local flush = d.W.FlushQueue
	d.W.FlushQueue = function(...) flushes = flushes + 1 return flush(...) end
	local before = #w.addonLog
	for i = 1, 5 do d.W.SendTo(names[i], "Q", "held" .. i) end -- straight into the outbox, beyond the budget
	eq(RB.stats().held, 5, "five held")
	w:advance(1)
	local aAt0 = w.time
	d.W.SendTo(names[1], "A", "ride1") -- a ride message
	d.W.SendChannel("Q")
	w:advance(1.5)
	local rideOut, chanOut = false, false
	for i = before + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == T.ANITA and e.result == 0 and kindOf(e) == "A" then rideOut = true end
		if e.from == T.ANITA and e.result == 0 and e.chatType == "CHANNEL" and kindOf(e) == "Q" then chanOut = true end
	end
	ok(rideOut, "the ride message went out at once, past the held whispers")
	ok(chanOut, "the channel message went out at once, past the held whispers")
	w:advance(15)
	for i = before + 1, #w.addonLog do
		local e = w.addonLog[i]
		ok(not (e.from == T.ANITA and e.chatType == "WHISPER" and e.result == 0 and e.text:find("held", 1, true)), "a held whisper left before the minute allowed it")
	end
	ok(flushes <= 12, "the outbox did not poll while everything was held (" .. flushes .. " flushes in 17 s)")
	w:advance(60)
	for i = 1, 5 do
		local got = false
		for _, e in ipairs(w.addonLog) do
			if e.from == T.ANITA and e.result == 0 and e.target == names[i] and e.text:find("held" .. i, 1, true) then got = true end
		end
		ok(got, "held whisper " .. i .. " went out in the end")
	end
	eq(worstWindow(budgetedTimes(w, T.ANITA), 0) <= 30, true, "never more than 30 in 60 s")
	T.clean(w, { throttled = true })
end)

test("rings outbox: the game throttling a send is neither counted twice nor lost", function()
	local w = T.newWorld({ seed = 10 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Thr", 8)
	w.forceThrottle = 3
	for i = 1, 8 do
		RB.offer("answer", d.W.Key(names[i]), names[i], "Q", function() return { "thr" } end)
	end
	w:advance(40)
	local got, throttled = {}, 0
	for _, e in ipairs(w.addonLog) do
		if e.from == T.ANITA and e.chatType == "WHISPER" and e.text:match("~thr$") then
			if e.result == 0 then got[e.target] = (got[e.target] or 0) + 1 else throttled = throttled + 1 end
		end
	end
	eq(throttled, 3, "the game refused three sends")
	for i = 1, 8 do eq(got[names[i]], 1, names[i] .. " got exactly one whisper") end
	eq(RB.stats().sent, 8, "eight counted: the refused sends were not counted")
	T.clean(w, { throttled = true })
end)

test("rings outbox: no timer of the budget runs once nothing is staged and nothing is held", function()
	local w = T.newWorld({ seed = 11 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local mine = 0
	local after = d.env.C_Timer.After
	d.env.C_Timer.After = function(delay, fn)
		if debug.traceback():find("RingBudget", 1, true) then mine = mine + 1 end
		return after(delay, fn)
	end
	local names = bots(w, "Idle", 3)
	w:advance(30)
	eq(mine, 0, "no timer before anything is offered")
	eq(RB.stats().timer, 0, "none armed")
	fill(w, d)
	for i = 1, 3 do RB.offer("push", d.W.Key(names[i]), names[i], "Q", function() return { "idle" } end) end
	w:advance(5)
	ok(mine > 0, "while items are staged the budget has a timer (" .. mine .. ")")
	eq(RB.stats().timer, 1, "and says so")
	w:advance(120) -- the pushes went out once the minute allowed it
	eq(RB.stats().staged, 0, "nothing staged any more")
	eq(#marked(w, T.ANITA, "idle"), 3, "all three went out")
	w:advance(2)
	eq(RB.stats().timer, 0, "no timer armed")
	local seen = mine
	w:advance(120)
	eq(mine, seen, "no timer of the budget was made in two idle minutes")
	eq(d.W.QueueLength(), 0, "the outbox is empty")
	T.clean(w, { throttled = true })
end)

---------------------------------------------------------------------------
-- The classic ride
---------------------------------------------------------------------------

local function ride(w, co)
	local d = R.driver(w, T.ANITA, { rewrite = co.rewrite, netOnly = true })
	if co.rewrite == R.on then budget(d).K.PER_MIN = 30 end
	local r = R.rider(w, T.TESTCHAR, { rewrite = co.rewrite, money = 100000 })
	T.settle(w)
	T.goOnline(d)
	local rd = r.W.RequestRide("anita lift")
	w:advance(1)
	d.W.AcceptRequest(rd.id, 5)
	w:group({ T.ANITA, T.TESTCHAR })
	w:advance(1)
	w:summon(d, T.TESTCHAR)
	w:advance(1)
	r.W.AcceptSummon()
	w:advance(8)
	w:move(T.ANITA, "Orgrimmar")
	w:advance(3)
	w:openTrade(w:player(T.ANITA), w:player(T.TESTCHAR))
	w:tradeMoney(w:player(T.TESTCHAR), rd.price)
	w:tradeAccept(w:player(T.ANITA))
	w:tradeAccept(w:player(T.TESTCHAR))
	w:advance(8)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		local kind = kindOf(e)
		if not BUDGETED[kind] and e.chatType == "WHISPER" then out[#out + 1] = string.format("%s>%s %s r=%s", e.from, tostring(e.target), e.text, tostring(e.result)) end
	end
	return { ride = out, state = r.W.ride and r.W.ride.state }
end

test("rings outbox: with the switch on the classic ride sends the same ride messages as with it off", function()
	local off = R.run(ride, R.off)
	local on = R.run(ride, R.on)
	ok(#off.result.ride >= 4, "the ride sent its messages (" .. #off.result.ride .. "): " .. table.concat(off.result.ride, " | ") .. " state=" .. tostring(off.result.state))
	eq(table.concat(on.result.ride, "\n"), table.concat(off.result.ride, "\n"), "the ride messages")
	eq(on.result.state, off.result.state, "the ride's state")
	T.clean(off.world, { throttled = true })
	T.clean(on.world, { throttled = true })
end)

---------------------------------------------------------------------------
-- Review round: a flight price never jumps held whispers, a refused hand-over is not "handed", no polling while waiting
---------------------------------------------------------------------------

-- 30 direct whispers use the minute's budget; then five held whispers, a shared flight price (F, lowest priority) and a ride
-- message are queued. With the switch off nothing is held: the whispers go, and the F goes once the whole burst is back.
local function flightScenario(w, co)
	local d = R.driver(w, T.ANITA, { rewrite = co.rewrite })
	if co.rewrite == R.on then budget(d).K.PER_MIN = 30 end
	T.settle(w)
	local names = bots(w, "Fl", 7)
	for i = 1, 30 do
		local name = botName("Dummy", i)
		w:addBot(name)
		d.W.SendTo(name, "Q", "fill")
		w:advance(1)
	end
	w:advance(6) -- the burst is back
	local t0 = w.time
	for i = 1, 5 do d.W.SendTo(names[i], "Q", "held" .. i) end
	d.W.Mod("Net.Transport").enqueue("WHISPER", names[6], "F", "F~1~H")
	d.W.SendTo(names[7], "A", "ride1")
	w:advance(90)
	local at = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == T.ANITA and e.result == 0 and e.at >= t0 then
			local k = kindOf(e)
			if k == "A" then at.ride = at.ride or e.at - t0 end
			if k == "F" then at.f = at.f or e.at - t0 end
			if k == "Q" and e.text:find("held", 1, true) then at.heldLast = math.max(at.heldLast or 0, e.at - t0) end
		end
	end
	return at
end

test("rings outbox: a shared flight price never jumps held whispers and goes only when the burst is back, as with the switch off", function()
	local off = R.run(flightScenario, R.off)
	local on = R.run(flightScenario, R.on)
	ok(off.result.f and on.result.f, "the F went out in both runs")
	ok(on.result.ride <= 1.5, "the ride message goes at once with the switch on (" .. tostring(on.result.ride) .. " s)")
	ok(off.result.ride <= 1.5, "and with it off")
	ok(on.result.f >= off.result.f, "the F goes no earlier than with the switch off (" .. on.result.f .. " / " .. off.result.f .. ")")
	ok(on.result.f >= on.result.heldLast, "the F goes after the held whispers (" .. on.result.f .. " / " .. on.result.heldLast .. ")")
	ok(on.result.heldLast >= 15, "the whispers were held by the budget (" .. on.result.heldLast .. ")")
	T.clean(off.world, { throttled = true })
	T.clean(on.world, { throttled = true })
end)

test("rings outbox: a hand-over the sender refused is not counted as handed", function()
	local w = T.newWorld({ seed = 12 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local names = bots(w, "Ref", 2)
	RB.offer("answer", d.W.Key(T.ANITA), T.ANITA, "Q", function() return { "me" } end) -- (never to ourselves)
	RB.offer("answer", d.W.Key(names[1]), names[1], "Q", function() return { "ok" } end)
	w:advance(5)
	local s = RB.stats()
	eq(s.handed, 1, "one hand-over was taken")
	eq(s.failed, 1, "one was refused")
	eq(#marked(w, T.ANITA, "me"), 0, "nothing went to ourselves")
	eq(#marked(w, T.ANITA, "ok"), 1, "the other went")
	T.clean(w, { throttled = true })
end)

test("rings outbox: staged items wait for the outbox without a one-second poll and all leave", function()
	local w = T.newWorld({ seed = 13 })
	local d = newDriver(w)
	T.settle(w)
	local RB = budget(d)
	local mine = 0
	local after = d.env.C_Timer.After
	d.env.C_Timer.After = function(delay, fn)
		if debug.traceback():find("RingBudget", 1, true) then mine = mine + 1 end
		return after(delay, fn)
	end
	local names = bots(w, "Poll", 12)
	for i = 1, 12 do d.W.SendTo(names[i], "Q", "line" .. i) end -- four go at once, eight wait at one a second
	local more = bots(w, "More", 4)
	for i = 1, 4 do RB.offer("push", d.W.Key(more[i]), more[i], "Q", function() return { "staged" } end) end
	eq(RB.stats().staged, 4, "four staged behind the eight waiting")
	eq(RB.stats().timer, 0, "no look is armed: the next send of the outbox wakes the budget")
	w:advance(30)
	eq(#marked(w, T.ANITA, "staged"), 4, "all four staged whispers left")
	eq(RB.stats().staged, 0, "nothing staged any more")
	ok(mine <= 9, "the budget made " .. mine .. " timers: one look per send, no poll")
	eq(RB.stats().timer, 0, "no timer armed at the end")
	T.clean(w, { throttled = true })
end)
