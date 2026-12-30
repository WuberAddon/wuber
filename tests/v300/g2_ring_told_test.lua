-- 3.0.0: what one driver says of another. "Closed" carries how long ago that was, and an older "closed" changes nothing of a driver
-- heard since; a driver held on a channel's word keeps their place on the list until the question about it has really left and had time for an
-- answer; whoever was proven wrong closes, hides and doubts nobody any more; a driver who opens takes on whom others tell of.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)
local SPOT, TELLER, OTHER, WHO = "Ratchet", "Teller Test", "Second Teller", "Reo Driver"

local function hears(w, c, name, price, state)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. c.W.VERSION .. "~~~~Stormrage", "WHISPER", c)
end
local function rider(seed)
	local w = T.newWorld({ seed = seed or 5 })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists, packed = true, turn = true })
	w:splitChannel(r, "lonely")
	r.W.Mod("Net.Rings").K.MIN_VER = r.W.VERSION
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2)
	for _, n in ipairs({ TELLER, OTHER, WHO }) do hears(w, r, n) end
	w:advance(1)
	return w, r, r.W.Mod("Net.RingTurn"), r.W.Mod("Net.RingTrust")
end
-- a table of rows { name, state, age, price } from a driver this rider has asked for one
local function table_(r, from, rows)
	local W, RT = r.W, r.W.Mod("Net.RingTurn")
	local key, t = W.Key(from), W.Now()
	local out = {}
	for i, x in ipairs(rows) do out[i] = { key = W.Key(x[1]), name = x[1], state = x[2], age = x[3], price = x[4] or 6000, mark = 1, place = SPOT } end
	RT.TT.asked[key] = { at = t, rec = { sentAt = t }, why = "poll" }
	ok(RT.heard(key, { what = "f", form = "Z", rows = out, place = SPOT }), "control: the table is read")
end
-- the rider holds the driver on a channel's word alone
local function byChannel(r)
	local d = r.W.drivers[r.W.Key(WHO)]
	d.chanAt, d.whisperAt, d.via = r.W.Now(), r.W.Now() - 700, "CHANNEL"
	r.W.Mod("Net.Base").fb.answeredAt[d.key] = d.whisperAt
	return d
end
-- proven wrong by the rider's own checks: six rows, none of them there
local function wrong(r, from)
	local TR = r.W.Mod("Net.RingTrust")
	for i = 1, TR.K.STRIKES do TR.checked(r.W.Key(from), "nobody " .. i, false) end
	eq(TR.distrusted(r.W.Key(from)), true, "control: not believed about others any more")
end
local function told(r, name, from)
	local W, RR = r.W, r.W.Mod("Net.RingRider")
	local key, t = W.Key(name), W.Now()
	W.drivers[key] = RR.inner.buildRow({ key = key, name = name, state = "o", price = 15000, age = 5 }, SPOT, W.Key(from), t)
	RR.L.told[key] = { vouchers = { [W.Key(from)] = t }, firsts = { [W.Key(from)] = true }, tellers = { [W.Key(from)] = true }, since = t }
	return W.drivers[key], RR.L.told[key]
end

test("v300 ring: a table says how long ago a driver closed", function()
	local w = T.newWorld({ seed = 37 })
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT, packed = true, turn = true })
	w:splitChannel(c, "alone")
	T.settle(w)
	T.goOnline(c)
	hears(w, c, WHO)
	w:advance(5)
	w:inject(WHO, "X~1", "WHISPER", c)
	w:advance(2)
	eq(c.W.drivers[c.W.Key(WHO)], nil, "control: closed")
	w:advance(100)
	local RL = c.W.Mod("Net.RingList")
	local out = RL.turnTable("asker test", { "0", "", "", "", "l", "", c.W.VERSION }, c.W.BeaconFor(nil), c.W.Now())
	local m = RL.parseZ({ unpack(out[1], 2) })
	local row
	for _, x in ipairs(m.rows) do if x.key == c.W.Key(WHO) then row = x end end
	ok(row and row.state == "g", "told as closed")
	ok(row.age >= 98 and row.age <= 104, "about 100 s ago (" .. tostring(row.age) .. ")")
	T.clean(w)
end)

test("v300 ring: a 'closed' older than a driver's own word costs neither that driver nor the one who says it anything; a newer one counts", function()
	for _, new in ipairs({ false, true }) do
		local w, r, RT, TR = rider()
		local d = byChannel(r)
		w:advance(20)
		table_(r, TELLER, { { WHO, "g", new and 2 or 90 } })
		eq(RT.TT.doubt[d.key] ~= nil, new, new and "a newer one: in doubt" or "an older one: no doubt")
		eq(TR.stats().suspicions, new and 1 or 0, new and "asked" or "no question")
		-- the same of a driver only told of
		local d2, meta = told(r, "Tod Driver", OTHER)
		w:advance(20)
		table_(r, TELLER, { { "Tod Driver", "g", new and 2 or 90 } })
		eq(meta.goneAt ~= nil, new, "a passed-on row: closed only by a newer word")
		ok(r.W.drivers[d2.key], "and listed")
		T.clean(w)
	end
end)

test("v300 ring: a driver whom a table calls closed keeps their place while the question still waits to leave, and has time to answer after that", function()
	local w, r, RT = rider()
	local d = byChannel(r)
	local rb, held = r.W.Mod("Net.RingBudget"), nil
	local offer = rb.offer
	rb.offer = function(class, key, addr, kind, args, done)
		if key == d.key .. ":v" then held = done return true end
		return offer(class, key, addr, kind, args, done)
	end
	-- (no other question of this rider to the same driver before or meanwhile)
	r.W.Mod("Net.RingRider").L.tried[d.key] = r.W.Now() + 600
	r.W.Mod("Net.Base").fb.qAt[d.key] = nil
	table_(r, TELLER, { { WHO, "g", 1 } })
	for _ = 1, 10 do if held then break end w:advance(1) end
	ok(held, "control: the question is with the outbox")
	for i = 1, 25 do
		w:advance(1)
		ok(r.W.drivers[d.key] == d and not d.told, "still their own row " .. i .. " s on")
	end
	held("sent")
	w:advance(r.W.Mod("Net.RingRider").K.DOUBT_WAIT - 2)
	ok(not d.told, "and while an answer may come")
	w:advance(4)
	eq(d.told, true, "no answer: passed on only")
	T.clean(w)
end)

test("v300 ring: whoever was proven wrong about others closes, hides and doubts nobody", function()
	local w, r, RT, TR = rider()
	local d = byChannel(r)
	local d2, meta = told(r, "Tod Driver", OTHER)
	table_(r, TELLER, { { WHO, "g", 0 } })
	ok(RT.TT.doubt[d.key], "control: believed at first")
	eq(TR.stats().suspicions, 1, "control: to be asked")
	wrong(r, TELLER)
	w:advance(2)
	eq(RT.TT.doubt[d.key], nil, "the doubt ends with the trust")
	eq(TR.stats().suspicions, 0, "and so does the question")
	table_(r, TELLER, { { WHO, "g", 0 }, { "Tod Driver", "g", 0 } })
	eq(RT.TT.doubt[d.key], nil, "no new doubt")
	eq(meta.goneAt, nil, "a passed-on row is not closed")
	table_(r, TELLER, { { "Tod Driver", "p", 0, 9000 } })
	eq(d2.state, "open", "nor paused") eq(d2.price, 15000, "nor priced")
	ok(meta.vouchers[r.W.Key(TELLER)], "but it stays as long as before")
	table_(r, OTHER, { { "Tod Driver", "b", 0, 9000 } })
	eq(d2.state, "busy", "a driver who is believed still brings the news") eq(d2.price, 9000, "and the price")
	T.clean(w)
end)

test("v300 ring: who opens as a driver takes on a driver they were only told of from another driver's answer", function()
	local w = T.newWorld({ seed = 5 })
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT })
	w:splitChannel(c, "alone")
	c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
	T.settle(w)
	T.goOnline(c)
	hears(w, c, TELLER)
	w:advance(2)
	local RL, TR = c.W.Mod("Net.RingList"), c.W.Mod("Net.RingTrust")
	local to
	for _ = 1, 130 do
		for _, m in ipairs(T.msgs(w, "Q", c.player.name, "WHISPER")) do
			local _, _, f = c.W.Decode(m.text)
			if f[5] == "d" then to = m.target end
		end
		if to then break end
		w:advance(1)
	end
	ok(to, "control: the other driver was asked")
	told(c, "Tod Driver", OTHER)
	told(c, "Toe Driver", OTHER)
	w:inject(to, c.W.Encode("M", unpack((RL.buildM("d", SPOT, {
		{ name = "Tod Driver", state = "open", price = 6500, age = 4, mark = 1 }, { name = "Toe Driver", state = "g", price = 0, age = 4, mark = 1 } })))), "WHISPER", c)
	w:advance(1)
	local p = RL.provisional()
	eq(#p, 1, "one driver to ask") eq(p[1] and p[1].name, "Tod Driver", "the one who is open")
	eq(TR.stats().suspicions, 0, "'closed' of a driver never heard is no report to check")
	T.clean(w)
end)
