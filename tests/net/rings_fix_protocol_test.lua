-- Tests of the protocol fixes of the rings build (the first fix round after the outside review): a rider takes a
-- ring-capable driver as her home only after an M from her (an empty f is the lighthouse's "subscribed, nothing to send"); a driver
-- who answers with her D alone (full, wrong place) is "not taken" and the search goes on without a failure; an empty destination has one
-- code on both sides; a place ring gives no other place's pulled rows to a rider of the place, and gives "everything" her other
-- first-hand rows; a g row needs mark 1 before it can count as a voice; the simple "Where to?" screen asks for every place.
-- Helpers: tests/lib/rings.lua (R.onLists: both switches on); the scene helpers are the same as in rings_list_rider_test.lua and
-- rings_list_test.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local TESTCHAR = T.TESTCHAR

local SPOT = "Ratchet"
local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5

local function alpha(i)
	local s = ""
	repeat
		s = string.char(96 + (i - 1) % 26 + 1) .. s
		i = math.floor((i - 1) / 26)
	until i == 0
	return s
end
local function dname(i) return "Dr" .. alpha(i) .. " Test" end
local function rname(i) return "Ri" .. alpha(i) .. " Rider" end

-- the rider side ----------------------------------------------------------

local function listRider(w, known, opts)
	opts = opts or {}
	local r = R.rider(w, opts.name or TESTCHAR, { rewrite = opts.rewrite or R.onLists })
	w:splitChannel(r, "lonely")
	if r.W.RINGS_ON then r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION end
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function qsFrom(w, from)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", from, "WHISPER")) do
		local _, _, f = w.clients[1].W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil }
	end
	return out
end

local function askedList(w, r, name)
	for _, q in ipairs(qsFrom(w, r.player.name)) do
		if q.to:lower() == name:lower() and q.ask == "l" then return true end
	end
	return false
end

local function dFrom(w, r, name, price, state, dest, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. (ver or r.W.VERSION) .. "~~~~Stormrage", "WHISPER", r)
end

local function mFrom(w, r, from, what, rows, place)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	for _, x in ipairs(rows or {}) do
		if not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local fields = r.W.Mod("Net.RingList").buildM(what, place == nil and SPOT or place, rows or {}, nil)
	w:inject(from, r.W.Encode("M", unpack(fields)), "WHISPER", r)
end

local function row(name, price, state, age, mark)
	return { name = name, state = state or "o", price = price or 6000, age = age or 5, mark = mark == nil and 1 or mark }
end

local LH, LH2 = "Lig Housea", "Lig Houseb"

-- the rider wants Ratchet, knows the named bots, opens her window
local function handRider(seed, names, place)
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, names)
	for _, n in ipairs(names) do w:addBot(n, { spot = SPOT }) end
	T.settle(w)
	r.W.Mod("Net.RingRider").want(place or SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- the driver side ---------------------------------------------------------

local function dText(c, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. c.W.VERSION
end

local function lighthouse(w, name)
	local c = R.driver(w, name or T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

local function member(w, c, name, price, state, dest)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(c, price, state, dest), "WHISPER", c)
end

local function bot(w, name, spot)
	if not w:player(name) then w:addBot(name, { spot = spot or "Orgrimmar" }) end
end

local function ask(w, c, from, place, what, codes)
	bot(w, from)
	w:inject(from, c.W.Encode("Q", "1", "", "", place or "", what, codes or ""), "WHISPER", c)
end

local function listsTo(w, c, to, what)
	local out = {}
	for _, e in ipairs(w:messages("M", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local kind, _, f = c.W.Decode(e.text)
			local m = kind == "M" and c.W.Mod("Net.RingList").parseM(f) or nil
			if m and (not what or m.what == what) then out[#out + 1] = { m = m, text = e.text, at = e.at } end
		end
	end
	return out
end

local function allRows(lists)
	local out = {}
	for _, l in ipairs(lists) do
		for _, r in ipairs(l.m.rows) do out[#out + 1] = r end
	end
	return out
end

local function ring(w, c, n, price0)
	for i = 1, n do
		member(w, c, dname(i), (price0 or 6000) + i * 100)
		w:advance(1)
	end
end

---------------------------------------------------------------------------
-- P0: a home is a driver who sent an M
---------------------------------------------------------------------------

test("rings fix protocol: a ring-capable driver who answers with her D alone (full, or the wrong place) is not home: the next driver is asked and no failure is counted", function()
	local w, r = handRider(31, { LH, LH2 })
	local Mod = r.W.Mod("Net.RingRider")
	local first = askedList(w, r, LH) and LH or LH2
	local second = first == LH and LH2 or LH
	ok(first and not askedList(w, r, second), "one driver was asked first")
	dFrom(w, r, first)
	w:advance(3)
	ok(Mod.home() == nil, "her D alone does not make her home")
	w:advance(25) -- (2.6.5: the home's list answer is waited 20 s)
	ok(Mod.home() == nil, "and none came after it: she is not home")
	local st = Mod.stats().lists
	eq(st.failures, 0, "no failure counted")
	eq(st.fails, 0, "no failure in a row")
	ok(not st.backingOff, "the search does not back off")
	ok(askedList(w, r, second), "the next driver was asked")
	dFrom(w, r, second)
	mFrom(w, r, second, "f", {})
	w:advance(2)
	eq(Mod.home(), r.W.Key(second), "the driver who sent an M is home")
	T.clean(w)
end)

test("rings fix protocol: an empty f makes her home with no row told, is no malformed list, and a renewal answered by her D alone keeps the home", function()
	local w, r = handRider(32, { LH })
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", {})
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "home after an empty f")
	eq(#Mod.told(), 0, "no row told")
	eq(Mod.stats().lists.lists.f, 1, "one first list taken")
	eq(r.W.Mod("Net.RingList").stats().malformed, 0, "an empty list is not malformed")
	local g = r.W.Mod("Net.RingGuard")
	eq(g.stats().ignoredNow, 0, "nobody is ignored")
	-- a renewal with nothing new gets no M: her D alone is enough once she is home
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, 240 do -- (2.6.5: a renewal every 200 s)
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == LH:lower() and qs[i].ask then dFrom(w, r, LH) end
		end
		seen = #qs
	end
	eq(Mod.home(), r.W.Key(LH), "still home after a renewal")
	eq(Mod.stats().lists.failures, 0, "no failure")
	ok(Mod.stats().lists.questions.l >= 2, "the list question was renewed")
	T.clean(w)
end)

test("rings fix protocol: a new subscriber with nothing to send gets an empty f; a renewal with nothing new gets none", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ask(w, c, rname(1), "", "l", "")
	w:advance(8)
	local f = listsTo(w, c, rname(1), "f")
	eq(#f, 1, "one first list")
	eq(#f[1].m.rows, 0, "with no rows")
	eq(f[1].m.bad, 0, "and nothing bad in it")
	eq(RL.subscribers(), 1, "she is a subscriber")
	w:advance(20)
	ask(w, c, rname(1), "", "l", "")
	w:advance(8)
	eq(#listsTo(w, c, rname(1)), 1, "a renewal with nothing new sends no M")
	-- a first subscription whose codes show every row she needs
	ring(w, c, 3)
	w:advance(2)
	local codes = {}
	for i = 1, 3 do codes[i] = RL.code(c.W.Key(dname(i)), "o", 6000 + i * 100, SPOT) end
	ask(w, c, rname(2), "", "l", table.concat(codes))
	w:advance(8)
	local g = listsTo(w, c, rname(2), "f")
	eq(#g, 1, "a rider who holds every row is told so by an empty f")
	eq(#g[1].m.rows, 0, "with no rows")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P0: a driver's check and a rejected rider are not riders for the plain pushes
---------------------------------------------------------------------------

test("rings fix protocol: a driver's check and a rider the lighthouse turns away are not enrolled as riders; an accepted rider is", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	c.W.Mod("Net.Rings").K.RING_MAX = 40 -- (the narrowing at the limit of 2.6.4, 40; the limit of 64 itself: rings_265_ring64_test)
	for i = 1, 41 do
		member(w, c, dname(i), 6000 + i * 10)
		w:advance(0.5)
	end
	w:advance(5)
	eq(c.W.Mod("Net.Rings").place(), SPOT, "a place ring")
	local fbr = c.W.Mod("Net.Base").fb.riders
	ask(w, c, rname(1), SPOT, "l", "")
	w:advance(3)
	ok(fbr[c.W.Key(rname(1))], "a rider of my place is enrolled, as today")
	ask(w, c, rname(2), "Orgrimmar", "l", "")
	w:advance(3)
	ok(fbr[c.W.Key(rname(2))] == nil, "a rider of another place, turned away, is not")
	ask(w, c, dname(5), SPOT, "d", "")
	w:advance(3)
	ok(fbr[c.W.Key(dname(5))] == nil, "a member's check is not")
	T.clean(w)
end)

test("rings fix protocol: the 21st rider of a full lighthouse is not enrolled as a rider either", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 6)
	for i = 1, 20 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.5)
	end
	w:advance(30)
	eq(RL.subscribers(), 20, "twenty subscribers")
	local fbr = c.W.Mod("Net.Base").fb.riders
	ask(w, c, rname(21), "", "l", "")
	w:advance(10)
	eq(RL.subscribers(), 20, "the 21st is not subscribed")
	ok(fbr[c.W.Key(rname(21))] == nil, "and not enrolled")
	ok(fbr[c.W.Key(rname(20))], "a subscriber is")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 7: the empty destination has one code
---------------------------------------------------------------------------

test("rings fix protocol: a told row with an empty place is hashed with the empty place in her next question, as the driver hashes it", function()
	local w, r = handRider(33, { LH }, "")
	local RL = r.W.Mod("Net.RingList")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Bea Told", 6000) }, "")
	w:advance(2)
	local d = r.W.drivers[r.W.Key("Bea Told")]
	ok(d and d.told, "the row is told")
	local want = RL.code(r.W.Key("Bea Told"), "o", 6000, "")
	local wrong = RL.code(r.W.Key("Bea Told"), "o", 6000, "Unknown")
	ok(want ~= wrong, "the two spellings give two codes")
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, 240 do -- (2.6.5: a renewal every 200 s)
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == LH:lower() and qs[i].ask then dFrom(w, r, LH) end
		end
		seen = #qs
	end
	local last
	for _, q in ipairs(qsFrom(w, r.player.name)) do
		if q.to:lower() == LH:lower() and q.ask == "l" then last = q end
	end
	ok(last and last.fields[6], "a renewal went with codes")
	ok(last.fields[6]:find(want, 1, true) ~= nil, "it holds the code of the row with her empty place")
	ok(last.fields[6]:find(wrong, 1, true) == nil, "and not the code of the same row at 'Unknown'")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 8 and 9: a place ring's answers
---------------------------------------------------------------------------

local function mText(c, what, place, rows)
	local f = c.W.Mod("Net.RingList").buildM(what, place, rows, nil)
	return c.W.Encode("M", unpack(f))
end

local function untilCheck(w, c, limit)
	for _ = 1, limit or 60 do
		for _, e in ipairs(w:messages("Q", c.player.name, "WHISPER")) do
			local _, _, f = c.W.Decode(e.text)
			local q = c.W.Mod("Net.RingList").parseQ(f)
			if q and q.ask == "d" then return { to = e.target } end
		end
		w:advance(1)
	end
end

test("rings fix protocol: a place ring gives no rider any provisional (pulled) row, of its place or of others (2.6.5)", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	c.W.Mod("Net.Rings").K.RING_MAX = 40 -- (the narrowing at the limit of 2.6.4, 40; the limit of 64 itself: rings_265_ring64_test)
	for i = 1, 41 do
		member(w, c, dname(i), 6000 + i * 10)
		w:advance(0.5)
	end
	w:advance(5)
	eq(c.W.Mod("Net.Rings").place(), SPOT, "a place ring")
	local chk = untilCheck(w, c)
	ok(chk, "the ring check went out")
	bot(w, "Zed Peer", "Orgrimmar") -- (a player who never answers: a bounced check would take the row away)
	w:inject(chk.to, mText(c, "d", "Orgrimmar", { { name = "Zed Peer", state = "open", price = 6500, age = 4, mark = 1 } }), "WHISPER", c)
	w:advance(2)
	eq(#RL.provisional(), 1, "a provisional row at Orgrimmar")
	ask(w, c, rname(1), SPOT, "l", "")
	ask(w, c, rname(2), "", "l", "")
	w:advance(100)
	local function has(lists, name)
		for _, r in ipairs(allRows(lists)) do if r.name == name then return true end end
		return false
	end
	ok(not has(listsTo(w, c, rname(1)), "Zed Peer"), "the rider of Ratchet is not given the row at Orgrimmar")
	ok(#allRows(listsTo(w, c, rname(1))) >= 30, "but gets the ring's own rows (" .. #allRows(listsTo(w, c, rname(1))) .. ")")
	ok(not has(listsTo(w, c, rname(2)), "Zed Peer"), "the rider of everything is not given it either (2.6.5: pulled rows go to no rider)")
	T.clean(w)
end)

test("rings fix protocol: a place ring answers 'everything' with her other first-hand rows too, not only the ring's", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	c.W.Mod("Net.Rings").K.RING_MAX = 40 -- (the narrowing at the limit of 2.6.4, 40; the limit of 64 itself: rings_265_ring64_test)
	for i = 1, 41 do
		member(w, c, dname(i), 6000 + i * 10)
		w:advance(0.5)
	end
	member(w, c, "Far Awaya", 7000, "open", "Orgrimmar")
	w:advance(5)
	eq(c.W.Mod("Net.Rings").place(), SPOT, "a place ring")
	ok(not c.W.Mod("Net.Rings").isMember(c.W.Key("Far Awaya")), "the driver at Orgrimmar is not in the ring")
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), SPOT, "l", "")
	w:advance(100)
	local function has(lists, name)
		for _, r in ipairs(allRows(lists)) do if r.name == name then return true end end
		return false
	end
	ok(has(listsTo(w, c, rname(1)), "Far Awaya"), "everything includes the first-hand row at Orgrimmar")
	ok(not has(listsTo(w, c, rname(2)), "Far Awaya"), "the place Ratchet does not")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P1 11: a g row is a voice only as first-hand
---------------------------------------------------------------------------

test("rings fix protocol: a g row the home passes on as hearsay (mark 0) is no voice that a first-hand driver is gone; with mark 1 it is", function()
	local w, r = handRider(34, { LH })
	local Trust = r.W.Mod("Net.RingTrust")
	local said = {}
	Trust.goneSaid = function(from, key) said[#said + 1] = from .. ">" .. key end
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", {})
	w:advance(2)
	dFrom(w, r, "Ann Firsthand", 6500, "open", SPOT)
	w:advance(1)
	ok(r.W.drivers[r.W.Key("Ann Firsthand")] and not r.W.drivers[r.W.Key("Ann Firsthand")].told, "she is held first-hand")
	mFrom(w, r, LH, "c", { row("Ann Firsthand", 0, "g", 3, 0) })
	w:advance(2)
	eq(#said, 0, "a g row of mark 0 is no voice")
	mFrom(w, r, LH, "c", { row("Ann Firsthand", 0, "g", 3, 1) })
	w:advance(2)
	eq(#said, 1, "a g row of mark 1 is one")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- P0 3: the place picked in "Where to?"
---------------------------------------------------------------------------

test("rings fix protocol: the simple 'Where to?' screen asks her home for every place, whatever tile it shows picked", function()
	local w = T.newWorld({ seed = 35 })
	local r = listRider(w, { LH })
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	dFrom(w, r, LH) -- an open driver at Ratchet: the screen offers it as a tile and picks it
	w:advance(1)
	local W = r.W
	W.db.coach, W.db.advanced = true, false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	local ui = W.Mod("UI.Kit").ui
	-- (3.0.0) the button names the only town with a driver at once; the page keeps it as picked when it has stood there two seconds, to be read
	local where = ui.screens.home.where
	ok(ui.filter == nil and not ui.homeList and where and where.selectedPlace == SPOT, "the simple screen shows Ratchet picked, no filter")
	w:advance(5)
	W.UI.RefreshNow()
	ok(ui.filter == nil and not ui.homeList and where.selectedPlace == SPOT and ui.wherePlace == SPOT, "and keeps it picked: " .. tostring(ui.wherePlace))
	local q
	for _, x in ipairs(qsFrom(w, r.player.name)) do
		if x.to:lower() == LH:lower() and x.ask == "l" and not q then q = x end
	end
	ok(q, "a list question went to her home")
	eq(q and q.fields[4], "", "for every place (its tiles show several)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A home's hearsay rows do not live for ever on her renewals; an open driver with a ring is not asked by the open-window round
---------------------------------------------------------------------------

test("rings fix protocol: a row the home gave only as hearsay (mark 0) is not kept alive by her answering renewals; a first-hand row of hers is", function()
	local w, r = handRider(36, { LH })
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH)
	mFrom(w, r, LH, "f", { row("Pha Ntom", 6000, "o", 5, 0), row("Rea Lone", 6100, "o", 5, 1) })
	w:advance(2)
	ok(r.W.drivers[r.W.Key("Pha Ntom")] and r.W.drivers[r.W.Key("Rea Lone")], "both rows are told")
	local seen = #qsFrom(w, r.player.name)
	for _ = 1, 400 do
		w:advance(1)
		local qs = qsFrom(w, r.player.name)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == LH:lower() and qs[i].ask then dFrom(w, r, LH) end
		end
		seen = #qs
	end
	eq(Mod.home(), r.W.Key(LH), "she is still home and answering")
	ok(r.W.drivers[r.W.Key("Pha Ntom")] == nil, "the hearsay row aged out although she kept answering")
	ok(r.W.drivers[r.W.Key("Rea Lone")] ~= nil, "her first-hand row is still there")
	T.clean(w)
end)

test("rings fix protocol: an open driver whose ring has members does not ask the seen drivers in a window-open round; favourites and a pressed Ping still go", function()
	local w = T.newWorld({ seed = SEED })
	local c = lighthouse(w)
	for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100) w:advance(1) end
	w:advance(3)
	ok(c.W.Mod("Net.Rings").size() > 0, "her ring has members")
	local Mod = c.W.Mod("Net.RingRider")
	ok(Mod.skip({ key = "seen one" }, "full", false) == true, "a seen driver is not asked by the round")
	ok(Mod.skip({ key = "fav one", fav = true }, "full", false) == false, "a favourite is")
	ok(Mod.skip({ key = "seen one" }, "full", true) == false, "a pressed Ping drivers asks everybody")
	T.clean(w)
end)
