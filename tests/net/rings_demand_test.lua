-- Tests of the demand side of the rings build (the brief "ring closure", the lead's step 2):
--   a. with the switch on a closed window asks only favourites and seen drivers at a watched place, each at most every
--      10 minutes; an open driver and an open window are as before; with the switch off nothing changes
--   b. a rider's subscription ends soon after her window closes (no list message to a closed window after 150 s)
--   c. with the budget full, ring work (here a staged change) leaves before answers to plain questions waiting in the
--      outbox, and when the outbox is full an answer to a plain question is what is given up
-- Helpers: tests/lib/rings.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local function seenName(i)
	return "Seen Driver" .. string.char(97 + (i - 1) % 26) .. string.char(97 + math.floor((i - 1) / 26))
end

local function kindOf(e) return e.prefix == "WUBER" and tostring(e.text):match("^([^~]*)") or nil end

-- a rider with 30 seen drivers (silent bots), one of them a favourite and one last seen at a watched place; her window stays closed
local function closedScene(rewrite)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM, seed = 21 })
	local r = R.rider(w, TESTCHAR, { rewrite = rewrite })
	local stamp = r.env.time()
	for i = 1, 30 do
		local name = seenName(i)
		w:addBot(name, { spot = "Ratchet" })
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = i == 7 and "Booty Bay" or "Ratchet" }
	end
	r.W.db.favs[r.W.Key(seenName(3))] = true
	r.W.ToggleWatch("Booty Bay")
	T.settle(w)
	w:advance(31 * 60)
	local targets, n = {}, 0
	for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
		targets[m.target] = (targets[m.target] or 0) + 1
		n = n + 1
	end
	T.clean(w)
	return targets, n
end

test("rings demand: with the switch on a closed window asks only favourites and seen drivers at a watched place, each at most every 10 minutes", function()
	local off, nOff = closedScene(R.off)
	local distinctOff = 0
	for _ in pairs(off) do distinctOff = distinctOff + 1 end
	ok(distinctOff >= 10, "switch off: today's closed-window rounds ask many seen drivers (" .. distinctOff .. " names, " .. nOff .. " questions)")
	local on, nOn = closedScene(R.on)
	for name, count in pairs(on) do
		ok(name == seenName(3) or name == seenName(7), "switch on: only the favourite and the driver at the watched place are asked, not " .. name)
		ok(count <= 4, name .. " asked at most once per 10 minutes in 31 minutes (" .. count .. ")")
	end
	ok((on[seenName(3)] or 0) >= 1, "the favourite is still asked")
	ok((on[seenName(7)] or 0) >= 1, "the driver last seen at the watched place is still asked")
	ok(nOn <= 8, "a closed window costs a handful of questions in half an hour (" .. nOn .. ")")
end)

test("rings demand: a rider's subscription ends at most 260 s after her last renewal, so a closed window gets no list message after that", function()
	local w = T.newWorld({ seed = 23 })
	local d = R.driver(w, T.ANITA, { rewrite = R.onLists, spot = "Ratchet" })
	d.W.Mod("Net.Rings").K.MIN_VER = d.W.VERSION
	local o = R.driver(w, T.BOB, { rewrite = R.onLists, spot = "Ratchet" })
	o.W.Mod("Net.Rings").K.MIN_VER = o.W.VERSION
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists })
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	w:splitChannel(r, "lonely")
	r.W.db.seenDrivers[r.W.Key(T.ANITA)] = { name = T.ANITA, addr = T.ANITA, at = r.env.time() - 20, place = "Ratchet" }
	T.settle(w)
	T.goOnline(o)
	T.goOnline(d)
	w:advance(30)
	r.W.Mod("Net.RingRider").want("")
	r.W.UI.Toggle(true)
	w:advance(60)
	local RL = d.W.Mod("Net.RingList")
	ok(RL.subscribed(r.W.Key(TESTCHAR)), "the rider is subscribed to her home while the window is open")
	r.W.UI.Toggle(false)
	local closedAt = w.time
	o.W.Char().price = 7777 -- a change in the ring after the window closed
	w:advance(275)
	eq(RL.subscribed(r.W.Key(TESTCHAR)), false, "the subscription has ended 275 s after the window closed (2.6.5: the keep is 260 s)")
	local late = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == T.ANITA and e.chatType == "WHISPER" and e.target:find(TESTCHAR, 1, true) and kindOf(e) == "M" and e.at > closedAt + 260 then late = late + 1 end
	end
	eq(late, 0, "no list message to the closed window after 260 s")
	T.clean(w)
end)

local function botName(prefix, i)
	return string.format("%s %s%s", prefix, string.char(64 + math.floor((i - 1) / 26) + 1), string.char(97 + (i - 1) % 26))
end

test("rings demand: with the budget full a staged ring message leaves before answers to plain questions, and an answer to a plain question is what the full outbox gives up", function()
	local w = T.newWorld({ seed = 25 })
	local d = R.driver(w, T.ANITA, { rewrite = R.on })
	T.settle(w)
	w:advance(365) -- (the first free minute after opening is not part of this)
	local RB = d.W.Mod("Net.RingBudget")
	RB.K.PER_MIN = 30
	for i = 1, 30 do
		local name = botName("Dummy", i)
		w:addBot(name)
		RB.offer("answer", d.W.Key(name), name, "Q", function() return { "fill" } end)
	end
	for _ = 1, 50 do
		if RB.room() == 0 then break end
		w:advance(1) -- until the minute's 30 have left; then nothing more may go for a while
	end
	eq(RB.room(), 0, "the budget is full")
	local t0 = w.time
	for i = 1, 14 do
		local name = botName("Asker", i)
		w:addBot(name)
		d.W.SendTo(name, "K", "Plain Answer" .. i) -- answers to plain questions, waiting for the budget
	end
	w:addBot("Ring Member")
	ok(RB.offer("push", "ring member", "Ring Member", "X", function() return {} end), "the ring message is staged")
	w:advance(120)
	local order = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == T.ANITA and e.chatType == "WHISPER" and e.at >= t0 and e.result == 0 and (kindOf(e) == "K" or kindOf(e) == "X") then
			order[#order + 1] = kindOf(e)
		end
	end
	eq(order[1], "X", "the ring message is the first to leave once the budget has room (order: " .. table.concat(order, ",") .. ")")
	local plain = 0
	for _, k in ipairs(order) do if k == "K" then plain = plain + 1 end end
	ok(plain <= 12, "the full outbox gave up answers to plain questions, not the ring message (" .. plain .. " of 14 left)")
	T.clean(w)
end)

-- (a guard for the closure step: it already passes with the demand step, so it proves no closure change; see the notes)
test("rings closure: a new driver who knows one ring member and the drivers that member knows hold each other first-hand within 45 s of her opening", function()
	local w = T.newWorld({ seed = 27 })
	local A, B, C = T.ANITA, T.BOB, T.ANA
	local function mk(name, knows)
		local c = R.driver(w, name, { netOnly = true, rewrite = R.onLists, spot = "Ratchet" })
		w:splitChannel(c, "copy " .. name)
		c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
		local stamp = c.env.time()
		for _, n in ipairs(knows) do c.W.db.seenDrivers[c.W.Key(n)] = { name = n, addr = n, at = stamp - 10 } end
		return c
	end
	local a, b, c = mk(A, { B }), mk(B, { A, C }), mk(C, { B })
	T.settle(w)
	T.goOnline(b)
	T.goOnline(c)
	w:advance(60) -- B and C know each other
	T.goOnline(a)
	local t0 = w.time
	local function fh(x, name)
		local d = x.W.drivers[x.W.Key(name)]
		return d ~= nil and not d.told
	end
	local both
	for _ = 1, 120 do
		w:advance(1)
		if fh(a, C) and fh(c, A) then both = w.time - t0 break end
	end
	ok(both ~= nil and both <= 45, "A and C hold each other first-hand within 45 s of A opening (" .. tostring(both) .. " s)")
	T.clean(w)
end)

test("rings demand: with the switches on a closed window still asks the sender of a [Wuber] advert it just saw, once", function()
	local w = T.newWorld()
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists })
	T.settle(w)
	local name = "Advert Lock"
	w:addBot(name, { spot = "Orgrimmar" })
	local function asked()
		local n = 0
		for _, m in ipairs(T.msgs(w, "Q", TESTCHAR, "WHISPER")) do
			if m.target == name then n = n + 1 end
		end
		return n
	end
	w:advance(30)
	eq(asked(), 0, "nobody asks a name never heard of")
	w:chatFrom(name, "[Wuber] Summons to Ratchet 50s - I'm a Wuber driver", "CHANNEL", "Trade")
	w:advance(10)
	eq(asked(), 1, "the advertiser is asked with the window closed")
	w:advance(100)
	eq(asked(), 1, "and only once")
	T.clean(w)
end)
