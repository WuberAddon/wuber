-- Leylines 2.6.5: whispers arrive OUT OF ORDER (measured in game, 13 Dec 2026: a burst of 20 addon whispers all arrived, as
-- 1,2,3,8,4,14,...). World:reorderWhispers(seed, spread) makes the fake network do the same; here it is on, or a message is
-- simply handed over early. Every place where one whisper's meaning depends on another's:
--   lists in several parts (Z), driver rows (M, Z), "gone" and "open" (M, Z rows; a driver's own D and X), the codes of an I
--   (names sent once, then by code; places travel inside each message), the steps of a ride (A, S).
-- WUBER_LIST_SEED=n runs the file with another seed (the hosted runners draw other numbers).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local SPOT, LH, NEW = "Ratchet", "Light House", "2.6.5"

local function trow(name, price, state, age) return { name = name, state = state or "o", price = price or 6000, age = age or 5, mark = 1, place = SPOT } end
local function gone(name) return { name = name, state = "g", price = 0, age = 3, mark = 1, place = SPOT } end

local function dText(price, ver)
	return "D~1~" .. SPOT .. "~1413~500~500~" .. price .. "~~open~1~0~~" .. (ver or NEW) .. "~~~~Stormrage"
end

-- A 2.6.5 rider with no channel whose home is the bot LH, her window open at SPOT.
local function home(seed)
	local w = T.newWorld({ seed = seed })
	local r = R.rider(w, T.TESTCHAR, { rewrite = R.onLists, version = NEW, packed = true, codes = true })
	w:splitChannel(r, "lonely")
	r.W.db.seenDrivers[r.W.Key(LH)] = { name = LH, addr = LH, at = r.env.time() - 10, place = SPOT }
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	w:inject(LH, dText(6000), "WHISPER", r)
	return w, r
end

local function known(w, rows)
	for _, x in ipairs(rows) do
		if not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
end

-- A list whisper of the home, built but not yet handed over.
local function listText(w, r, kind, what, rows)
	known(w, rows)
	local RL = r.W.Mod("Net.RingList")
	local fields = kind == "Z" and RL.buildZ(what, rows, nil, SPOT) or RL.buildM(what, rows, nil, SPOT)
	return r.W.Encode(kind, unpack(fields))
end

-- ... and her next I (lh = { tab, n }), under the token of the rider's last list question.
local function iText(w, r, lh, what, rows)
	known(w, rows)
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		if m.target:lower() == LH:lower() and f[8] then lh.tok = lh.tok or f[8]:sub(1, 1) end
	end
	local RL = r.W.Mod("Net.RingList")
	lh.n = lh.n + 1
	local fields = RL.buildI(what, rows, lh.tab, lh.tok .. RL.seqChar(lh.n), what == "f" and SPOT or nil)
	return r.W.Encode("I", unpack(fields))
end

local function give(w, r, text) w:inject(LH, text, "WHISPER", r) end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] end
local function price(r, name) return listed(r, name) and listed(r, name).price end
local function syncStats(r) return r.W.Mod("Net.RingRider").listStats().sync end

local function rowsOf(r)
	local out = {}
	for key, d in pairs(r.W.drivers) do
		if d.told then out[key] = { state = d.state, price = d.price, dest = d.dest } end
	end
	return out
end

test("reorder: the fake network delivers a burst of whispers in a seeded random order, all of it, and only when told to", function()
	local function burst(seed)
		local w = T.newWorld({ seed = 3 })
		local r = R.rider(w, T.TESTCHAR, { version = NEW })
		T.settle(w)
		local got = {}
		local f = r.env.CreateFrame("Frame")
		f:RegisterEvent("CHAT_MSG_ADDON")
		f:SetScript("OnEvent", function(_, _, prefix, text) if prefix == "WUBERTEST" then got[#got + 1] = text end end)
		r.env.C_ChatInfo.RegisterAddonMessagePrefix("WUBERTEST")
		if seed then w:reorderWhispers(seed, 1) end
		for i = 1, 20 do w:inject("Some One", tostring(i), "WHISPER", r, "WUBERTEST") end
		w:advance(3)
		return table.concat(got, ",")
	end
	local plain, a = burst(nil), burst(SEED)
	eq(plain, "1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20", "off: in the order sent")
	ok(a ~= plain, "on: another order: " .. a)
	eq(burst(SEED), a, "the same seed gives the same order")
	local n = 0
	for _ in a:gmatch("%d+") do n = n + 1 end
	eq(n, 20, "all of them arrive")
end)

-- held already: every Z is whole in itself (rows with their places), so parts add up in any order and a missing part
-- leaves no half row behind
test("reorder: a first list in two Z parts ends the same in either order, and one part alone lists only whole rows", function()
	local function run(order)
		local w, r = home(SEED + 1)
		local parts = {
			listText(w, r, "Z", "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) }),
			listText(w, r, "Z", "c", { trow("Cal Stone", 6300), trow("Dee Marsh", 6400) }),
		}
		for _, i in ipairs(order) do give(w, r, parts[i]) end
		w:advance(3)
		local out = rowsOf(r)
		T.clean(w)
		return out
	end
	local one, two, half = run({ 1, 2 }), run({ 2, 1 }), run({ 2 })
	eq(R.digest(two), R.digest(one), "the same four drivers whichever part came first")
	local n = 0
	for _, d in pairs(half) do
		n = n + 1
		ok(d.state == "open" and d.price > 0 and d.dest == SPOT, "a whole row")
	end
	eq(n, 2, "one part: its two rows and no other")
end)

for _, kind in ipairs({ "M", "Z" }) do
	test("reorder: an older " .. kind .. " row that arrives after a newer one of the same driver does not win", function()
		local w, r = home(SEED + 2)
		give(w, r, listText(w, r, kind, "f", { trow("Ana Smith", 6000, "o", 40) }))
		w:advance(2)
		local older = listText(w, r, kind, "c", { trow("Ana Smith", 6100, "o", 30) })
		local newer = listText(w, r, kind, "c", { trow("Ana Smith", 7000, "b", 1) })
		give(w, r, newer)
		give(w, r, older)
		w:advance(2)
		eq(price(r, "Ana Smith"), 7000, "the newer price stays")
		eq(listed(r, "Ana Smith").state, "busy", "and the newer state")
		T.clean(w)
	end)

	test("reorder: a " .. kind .. " 'gone' that overtook the older 'open' row never brings the driver back", function()
		local w, r = home(SEED + 3)
		give(w, r, listText(w, r, kind, "f", { trow("Ana Smith"), trow("Bea Jones") }))
		w:advance(2)
		local open = listText(w, r, kind, "c", { trow("Ana Smith", 6500), trow("Cal Stone") })
		local closed = listText(w, r, kind, "c", { gone("Ana Smith") })
		give(w, r, closed)
		give(w, r, open)
		w:advance(2)
		eq(listed(r, "Ana Smith"), nil, "she stays gone")
		ok(listed(r, "Cal Stone"), "the other row of the older message is taken")
		w:advance(10)
		give(w, r, listText(w, r, kind, "c", { trow("Ana Smith", 6600) }))
		w:advance(2)
		eq(price(r, "Ana Smith"), 6600, "seconds later her new opening is taken")
		T.clean(w)
	end)
end

test("reorder: an I that overtook the one before it waits for it: read by code, in order, and the token holds", function()
	local w, r = home(SEED + 4)
	local lh = { tab = {}, n = 0 }
	give(w, r, iText(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) }))
	w:advance(2)
	local two = iText(w, r, lh, "c", { trow("Cal Stone", 6300) })       -- the name, and so the definition of her code
	local three = iText(w, r, lh, "c", { trow("Cal Stone", 8800) })     -- her code
	local four = iText(w, r, lh, "c", { gone("Ana Smith") })
	give(w, r, four)
	give(w, r, three)
	w:advance(0.3)
	eq(listed(r, "Cal Stone"), nil, "a code before its name: nothing shown of it")
	ok(listed(r, "Ana Smith"), "and nothing of a later message either")
	give(w, r, two)
	w:advance(0.3)
	eq(price(r, "Cal Stone"), 8800, "then all of them, in order")
	eq(listed(r, "Ana Smith"), nil, "the leaving too")
	eq(syncStats(r).breaks, 0, "no token ended") eq(syncStats(r).read, 2, "two rows read by code")
	T.clean(w)
end)

test("reorder: a code whose definition never arrives is never shown wrong: the token ends and she asks again", function()
	local w, r = home(SEED + 5)
	local lh = { tab = {}, n = 0 }
	give(w, r, iText(w, r, lh, "f", { trow("Ana Smith", 6100) }))
	w:advance(2)
	iText(w, r, lh, "c", { trow("Cal Stone", 6300) }) -- built, never arrives
	give(w, r, iText(w, r, lh, "c", { trow("Cal Stone", 8800) }))
	w:advance(5)
	eq(listed(r, "Cal Stone"), nil, "not listed from a code she cannot read")
	eq(price(r, "Ana Smith"), 6100, "what she had is as it was")
	eq(syncStats(r).breaks, 1, "her token ended, so the home is asked again")
	T.clean(w)
end)

test("reorder: a morning of I whispers, all handed over at once in seeded random order, ends as when they came in order", function()
	local function run(seed)
		local w, r = home(SEED + 6)
		local lh = { tab = {}, n = 0 }
		local texts = {
			iText(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) }),
			iText(w, r, lh, "c", { trow("Cal Stone", 6300) }),
			iText(w, r, lh, "c", { trow("Bea Jones", 7000), trow("Cal Stone", 6300, "b") }),
			iText(w, r, lh, "c", { gone("Ana Smith") }),
			iText(w, r, lh, "c", { trow("Bea Jones", 7200) }),
		}
		if seed then w:reorderWhispers(seed, 1) end
		for _, t in ipairs(texts) do give(w, r, t) end
		w:advance(6)
		local out = { rows = R.digest(rowsOf(r)), breaks = syncStats(r).breaks }
		T.clean(w)
		return out
	end
	local straight = run(nil)
	for seed = SEED, SEED + 11 do
		local got = run(seed)
		eq(got.rows, straight.rows, "seed " .. seed .. ": the same rows")
		eq(got.breaks, 0, "seed " .. seed .. ": no token ended")
	end
end)

-- a driver's own D and X carry no time: the sender numbers every one (2.6.5 A6 v2: one counter, field 26)
test("reorder: a driver's D, D, X in one burst never leaves her listed, and D, X, D never leaves her gone or old", function()
	local function run(seed, steps)
		local w = T.newWorld({ seed = SEED + 7 })
		local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
		local r = R.rider(w, T.TESTCHAR, { version = NEW })
		w:splitChannel(r, "lonely")
		T.settle(w)
		w:reorderWhispers(seed, 2)
		for _, p in ipairs(steps) do
			if p == "X" then d.W.SendTo(r.player.name, "X")
			else d.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, p, "", "open", 1, 0, d.W.Faction(), NEW) end
			w:advance(0.05) -- (handed over before the next, so the queue does not replace it)
		end
		w:advance(8)
		local row = listed(r, T.ANITA)
		local sent = {}
		for _, m in ipairs(T.msgs(w, nil, d.player.name, "WHISPER")) do
			if m.text:match("^[DX]~") then sent[#sent + 1] = m.text end
		end
		T.clean(w)
		return row and row.price, sent
	end
	for seed = SEED, SEED + 11 do
		eq(run(seed, { 6000, 6100, "X" }), nil, "seed " .. seed .. ": closed last: not listed")
		eq(run(seed, { 6000, "X", 6200 }), 6200, "seed " .. seed .. ": open again last: listed at the last price")
	end
	local _, sent = run(SEED, { 6000, 6100, "X" })
	eq(#sent, 3, "three whispers left")
	local n1, n2, n3 = tonumber(sent[1]:match("~(%d+)$")), tonumber(sent[2]:match("~(%d+)$")), tonumber(sent[3]:match("~(%d+)$"))
	ok(n1 and n2 and n3 and n1 < n2 and n2 < n3, "every one numbered, each higher: " .. sent[1] .. " / " .. sent[3])
	ok(#sent[2] <= 250 and #sent[3] <= 250, "within 250 bytes")
end)

-- A D of 252 bytes with a 32-byte note in field 23: no room left for a number behind it
local function longD(d, price)
	local t = { SPOT, 1413, 500, 500, price, "", "open", 1, 0, d.W.Faction(), NEW }
	for i = 12, 22 do t[i] = "" end
	t[23] = ("n"):rep(32)
	local need = 252 - #d.W.Encode("D", unpack(t, 1, 23))
	for _, i in ipairs({ 17, 6, 12 }) do
		t[i] = ("x"):rep(math.max(0, math.min(60, need)))
		need = need - #t[i]
	end
	eq(#d.W.Encode("D", unpack(t, 1, 23)), 252, "the long D is as long as meant")
	return t
end

test("reorder: a D with a long note that follows an X keeps its number: the note gives way, and it is shown", function()
	local function run(seed, steps)
		local w = T.newWorld({ seed = SEED + 9 })
		local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
		local r = R.rider(w, T.TESTCHAR, { version = NEW })
		w:splitChannel(r, "lonely")
		T.settle(w)
		if seed then w:reorderWhispers(seed, 2) end
		for _, s in ipairs(steps) do
			if s == "X" then d.W.SendTo(r.player.name, "X")
			elseif s.long then d.W.SendTo(r.player.name, "D", unpack(longD(d, s.long), 1, 23))
			else d.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, s.short, "", "open", 1, 0, d.W.Faction(), NEW) end
			w:advance(0.05)
		end
		w:advance(8)
		local sent = {}
		for _, m in ipairs(T.msgs(w, nil, d.player.name, "WHISPER")) do
			if m.text:match("^[DX]~") then sent[#sent + 1] = m.text end
		end
		local out = price(r, T.ANITA)
		T.clean(w)
		return out, sent
	end
	local got, sent = run(nil, { { short = 6000 }, "X", { long = 6200 } })
	eq(got, 6200, "in order: shown")
	eq(#sent, 3, "three whispers left")
	local k2, k3 = tonumber(sent[2]:match("~(%d+)$")), tonumber(sent[3]:match("~(%d+)$"))
	ok(k2 and k3 and k3 > k2, "the number is kept: " .. sent[3])
	ok(#sent[3] <= 255, "within 255 bytes: " .. #sent[3])
	ok(sent[3]:find("~n+~~~%d+$"), "the note is shortened, not dropped: " .. sent[3])
	for seed = SEED, SEED + 11 do
		eq(run(seed, { { short = 6000 }, "X", { long = 6200 } }), 6200, "seed " .. seed .. ": open again last: listed")
		eq(run(seed, { { short = 6000 }, { long = 6100 }, "X" }), nil, "seed " .. seed .. ": closed last: not listed")
	end
end)

-- the receiver: a D with no number has no known order (2.6.5 A6 v2: a 2.6.5 driver numbers every D and X, so one without
-- is from an older version) and is read as it arrives, short or long
test("reorder: an unnumbered D is not taken as older than a numbered X: read as it arrives, short or long", function()
	local w = T.newWorld({ seed = SEED + 10 })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	T.settle(w)
	local x = "X~1" .. ("~"):rep(26) .. "1"
	w:inject(T.ANITA, x, "WHISPER", r)
	w:inject(T.ANITA, dText(6000), "WHISPER", r)
	w:advance(1)
	eq(price(r, T.ANITA), 6000, "a short unnumbered D after a numbered X is read as it arrives")
	w:inject(T.ANITA, d.W.Encode("D", unpack(longD(d, 6200), 1, 23)), "WHISPER", r)
	w:advance(1)
	eq(price(r, T.ANITA), 6200, "the long one is read as it arrives")
	T.clean(w)
end)

-- held already: a ride only moves forward
test("reorder: a ride's 'invited' step that overtook the accept leaves the ride invited", function()
	local w = T.newWorld({ seed = SEED + 8 })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:addBot(T.ANITA, { spot = SPOT })
	T.settle(w)
	w:inject(T.ANITA, dText(6000), "WHISPER", r)
	local ride = r.W.RequestRide(T.ANITA)
	w:advance(1)
	ok(ride, "asked")
	if ride then
		w:inject(T.ANITA, "S~1~" .. ride.id .. "~invited", "WHISPER", r)
		w:inject(T.ANITA, "A~1~" .. ride.id .. "~6000~5", "WHISPER", r)
		w:advance(1)
		eq(r.W.ride and r.W.ride.state, "invited", "the older accept does not put it back")
	end
	T.clean(w)
end)

-- A6 v2: one counter for every D and X of a driver, by whisper and on a channel. A channel X and a whispered D that cross
-- end as she sent them, in both orders; so do a whispered X and a channel D sent after it.
test("reorder: A6 a channel X and a whispered D of one driver end closed in both orders; a channel D after a whispered X ends open", function()
	local B = "Crossdriver"
	local function numbered(text, n)
		local _, tildes = text:gsub("~", "~")
		return text .. ("~"):rep(26 - (tildes - 1)) .. n
	end
	local function xText(n) return numbered("X~1", n) end
	local function run(first, second)
		local w = T.newWorld({ seed = SEED })
		local r = R.rider(w, T.TESTCHAR, { version = NEW })
		r.W.db.seenDrivers[r.W.Key(B)] = { name = B, addr = B, at = r.env.time() - 10, place = SPOT }
		w:addBot(B, { spot = SPOT })
		T.settle(w)
		r.W.Mod("Net.RingRider").want(SPOT)
		r.W.UI.Toggle(true)
		local t = 0
		while t < 60 and not (r.W.OnNetwork and r.W.OnNetwork()) do w:advance(1); t = t + 1 end
		w:inject(B, numbered(dText(6000), 100), "WHISPER", r)
		w:advance(1)
		local before = price(r, B)
		for _, m in ipairs({ first, second }) do
			w:inject(B, m[1], m[2], r)
			w:advance(1)
		end
		local out = price(r, B)
		T.clean(w)
		return before, out
	end
	local dW, xC = { numbered(dText(6100), 101), "WHISPER" }, { xText(102), "CHANNEL" }
	local before, out = run(dW, xC)
	eq(before, 6000, "listed from her first D")
	eq(out, nil, "in order (D, then her X on the channel): closed")
	_, out = run(xC, dW)
	eq(out, nil, "her X on the channel first, her older D by whisper after: still closed")
	local xW, dC = { xText(101), "WHISPER" }, { numbered(dText(6200), 102), "CHANNEL" }
	_, out = run(xW, dC)
	eq(out, 6200, "in order (whispered X, then her D on the channel): open")
	_, out = run(dC, xW)
	eq(out, 6200, "her D on the channel first, her older X by whisper after: still open")
	-- one with no number (an older version) is read as it arrives
	_, out = run({ numbered(dText(6100), 101), "WHISPER" }, { "X~1", "WHISPER" })
	eq(out, nil, "an unnumbered X after a numbered D: read as it arrives")
end)

-- A6 v3: the order number comes from the SERVER's clock and the last one is saved with the character, so a PC clock put
-- back, a /reload or a crash never sends it backwards; the X wins a tie; a reader keeps her number 300 s after her X.
local function numberedText(text, n)
	local _, tildes = text:gsub("~", "~")
	return text .. ("~"):rep(26 - (tildes - 1)) .. n
end

-- (failing first: the number came from the PC clock and was not saved: a clock put back an hour and a /reload sent
-- numbers an hour lower, and a client that held her row dropped her next D and X as older)
test("reorder: A6 v3 her PC clock put back an hour and a /reload: her next D and X are read by a client that held her row", function()
	local w = T.newWorld({ seed = SEED + 11 })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	T.settle(w)
	d.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, 6000, "", "open", 1, 0, d.W.Faction(), NEW)
	w:advance(2)
	eq(price(r, T.ANITA), 6000, "listed from her first D")
	local d2 = w:reload(d)
	local server = d2.env.GetServerTime
	d2.env.time = function(t) if t then return os.time(t) end return server() - 3600 end -- (her PC clock, an hour behind)
	T.settle(w, 5)
	d2.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, 6100, "", "open", 1, 0, d2.W.Faction(), NEW)
	w:advance(2)
	eq(price(r, T.ANITA), 6100, "her D after the /reload is read")
	d2.W.SendTo(r.player.name, "X")
	w:advance(2)
	eq(listed(r, T.ANITA), nil, "her X after the /reload closes her")
	T.clean(w)
end)

test("reorder: A6 v3 a burst of four and a /reload one second later: her numbers still rise", function()
	local w = T.newWorld({ seed = SEED + 12 })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	T.settle(w)
	for i = 1, 4 do
		d.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, 6000 + i, "", "open", 1, 0, d.W.Faction(), NEW)
		w:advance(0.05)
	end
	w:advance(1)
	local d2 = w:reload(d)
	T.settle(w, 3)
	d2.W.SendTo(r.player.name, "D", SPOT, 1413, 500, 500, 6100, "", "open", 1, 0, d2.W.Faction(), NEW)
	w:advance(2)
	local nums = {}
	for _, m in ipairs(T.msgs(w, nil, T.ANITA, "WHISPER")) do
		if m.text:match("^D~") then
			local _, _, f = r.W.Decode(m.text)
			nums[#nums + 1] = tonumber(f and f[26])
		end
	end
	eq(#nums, 5, "five D left")
	local rising = true
	for i = 2, #nums do if not (nums[i] and nums[i - 1] and nums[i] > nums[i - 1]) then rising = false end end
	ok(rising, "every number higher than the one before: " .. table.concat(nums, ","))
	eq(price(r, T.ANITA), 6100, "the rider reads her D after the /reload")
	T.clean(w)
end)

test("reorder: A6 v3 an X and a D with the same number end closed in both orders", function()
	local B = "Tiedriver"
	local function run(xFirst)
		local w = T.newWorld({ seed = SEED + 13 })
		local r = R.rider(w, T.TESTCHAR, { version = NEW })
		w:splitChannel(r, "lonely")
		w:addBot(B, { spot = SPOT })
		T.settle(w)
		w:inject(B, numberedText(dText(6000), 100), "WHISPER", r)
		w:advance(1)
		local x, dd = numberedText("X~1", 200), numberedText(dText(6100), 200)
		for _, m in ipairs(xFirst and { x, dd } or { dd, x }) do
			w:inject(B, m, "WHISPER", r)
			w:advance(1)
		end
		local out = price(r, B)
		T.clean(w)
		return out
	end
	eq(run(true), nil, "her X, then a D with the same number: closed")
	eq(run(false), nil, "a D, then her X with the same number: closed")
end)

test("reorder: A6 v3 an X, her row gone, then her older D 60 s late: still closed", function()
	local B = "Latedriver"
	local w = T.newWorld({ seed = SEED + 14 })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	w:addBot(B, { spot = SPOT })
	T.settle(w)
	w:inject(B, numberedText(dText(6000), 100), "WHISPER", r)
	w:advance(1)
	eq(price(r, B), 6000, "listed")
	w:inject(B, numberedText("X~1", 102), "WHISPER", r)
	w:advance(1)
	eq(listed(r, B), nil, "her X: gone")
	w:advance(60)
	w:inject(B, numberedText(dText(6100), 101), "WHISPER", r)
	w:advance(1)
	eq(listed(r, B), nil, "her older D, 60 s late: still closed")
	T.clean(w)
end)

-- (failing first, the second PC's review of #832: an older number let through once her lapsed one was forgotten left that
-- lapsed higher number kept, so the row it made held every later D of hers against it: her next D was dropped)
test("reorder: A6 v4 a lower number read after her old one lapsed is her newest: her next D is read", function()
	local B = "Lapsedriver"
	local w = T.newWorld({ seed = SEED + 15 })
	local r = R.rider(w, T.TESTCHAR, { version = NEW })
	w:splitChannel(r, "lonely")
	w:addBot(B, { spot = SPOT })
	T.settle(w)
	w:inject(B, numberedText(dText(6000), 100), "WHISPER", r)
	w:advance(1)
	w:inject(B, numberedText("X~1", 102), "WHISPER", r)
	w:advance(1)
	eq(listed(r, B), nil, "her X: gone")
	w:advance(330) -- (past the time her number is kept after her X)
	w:inject(B, numberedText(dText(6100), 50), "WHISPER", r)
	w:advance(1)
	eq(price(r, B), 6100, "a lower number once the old one lapsed: read")
	w:inject(B, numberedText(dText(6200), 60), "WHISPER", r)
	w:advance(1)
	eq(price(r, B), 6200, "her next D, numbered higher than that one: read, not held against the lapsed number")
	T.clean(w)
end)

test("reorder: A6 v3 the longest D there can be, with fields 26 and 27, is 250 bytes or less", function()
	local w = T.newWorld({ seed = SEED + 15 })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	T.settle(w)
	local t = { ("P"):rep(64), 1413, 99999, 99999, 999999, ("s"):rep(12), "open", 1, 4, d.W.Faction(), NEW, ("b"):rep(12),
		"9", "9", ("R"):rep(40), "1", ("S"):rep(48), "3:600", "1", "9", "600", "9999", ("n"):rep(80), "1", "1", "", "400" }
	local text = d.W.Encode("D", unpack(t, 1, 27))
	ok(#text >= 240, "the D as built is at the codec's cap (" .. #text .. ")") -- (W.Encode trims long fields itself)
	local ORDER = d.W.Mod("Net.Transport").ORDER
	local out = ORDER.text({ chan = "CHANNEL", kind = "D", text = text })
	ok(#out <= 250, "it leaves at 250 bytes or less (" .. #out .. ")")
	local _, _, f = d.W.Decode(out)
	ok(f and tonumber(f[26]) ~= nil, "with her number in field 26")
	T.clean(w)
end)

-- v4: a cut never splits a letter: the longest German and Russian note, cut to the byte count, ends on a whole character.
local function wholeUtf8(s)
	local i, n = 1, #s
	while i <= n do
		local b = s:byte(i)
		local len = (b < 0x80 and 1) or (b >= 0xF0 and 4) or (b >= 0xE0 and 3) or (b >= 0xC0 and 2) or nil
		if not len or i + len - 1 > n then return false end
		for k = i + 1, i + len - 1 do
			local c = s:byte(k)
			if c < 0x80 or c >= 0xC0 then return false end
		end
		i = i + len
	end
	return true
end

-- (failing first: ORDER.fit cut a note at the byte count, so a German or Russian note could end in half a letter)
test("reorder: v4 the longest German and Russian note ends on a whole character, and the D is 250 bytes or less", function()
	local w = T.newWorld({ seed = SEED + 16 })
	local d = R.driver(w, T.ANITA, { netOnly = true, version = NEW })
	T.settle(w)
	local ORDER = d.W.Mod("Net.Transport").ORDER
	eq(ORDER.whole("ab\195"), "ab", "a lone lead byte goes")
	eq(ORDER.whole("ab\208\175"), "ab\208\175", "a whole two-byte letter stays")
	eq(ORDER.whole("ab\226\130"), "ab", "a three-byte letter cut after two bytes goes whole")
	eq(ORDER.whole("abc"), "abc", "plain text stays")
	local notes = { de = ("Größe über Straße "):rep(12), ru = ("Привет, ездим в Оргриммар "):rep(8) }
	for lang, note in pairs(notes) do
		for shift = 0, 3 do -- (every cut position against the letters' bytes)
			local t = { ("P"):rep(64 + shift), 1413, 99999, 99999, 999999, ("s"):rep(12), "open", 1, 4, d.W.Faction(), NEW,
				("b"):rep(12), "9", "9", ("R"):rep(40), "1", ("S"):rep(48), "3:600", "1", "9", "600", "9999", note, "1", "1", "", "400" }
			local text = d.W.Encode("D", unpack(t, 1, 27))
			local out = ORDER.text({ chan = "CHANNEL", kind = "D", text = text })
			ok(#out <= 250, lang .. " " .. shift .. ": 250 bytes or less (" .. #out .. ")")
			local _, _, f = d.W.Decode(out)
			ok(f and wholeUtf8(f[23] or ""), lang .. " " .. shift .. ": the note ends on a whole character")
			ok(wholeUtf8(out), lang .. " " .. shift .. ": the whole D is whole UTF-8")
		end
	end
	T.clean(w)
end)
