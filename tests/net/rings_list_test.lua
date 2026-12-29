-- Tests of Net.RingList, driver side of the rings build (the second switch W.RINGS_LISTS_ON, the codec, the kind M, the
-- lighthouse, the driver-to-driver pull). The codec tests come first: pure functions, no world traffic.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

-- one client with both switches on (a netOnly driver: no window), and its RingList module
local function listClient(w, name, rewrite)
	local c = R.driver(w, name or T.ANITA, { netOnly = true, rewrite = rewrite or R.onLists })
	return c, c.W.Mod("Net.RingList")
end

local function codecWorld()
	local w = T.newWorld({ seed = 7 })
	local c, RL = listClient(w)
	return w, c, RL
end

local function row(name, state, price, age, mark)
	return { name = name, state = state or "o", price = price or 6000, age = age or 10, mark = mark == nil and 1 or mark }
end

test("rings list: the check code is two base-36 characters from one function, and changes with key, state and price", function()
	local w, c, RL = codecWorld()
	eq(table.concat({ RL.code("anita lift", "o", 5000), RL.code("anita lift", "o", 6000), RL.code("anita lift", "b", 5000), RL.code("bob test", "g", 0), RL.code("anita lift", "o", 5000, "Ratchet"), RL.code("anita lift", "o", 5000, "Orgrimmar") }, ","), "vv,ym,kp,5b,5l,n4", "the fixed vectors (no place, then Ratchet and Orgrimmar)")
	eq(RL.code("anita lift", "o", 5000, "ratchet!"), RL.code("anita lift", "o", 5000, "Ratchet"), "the place is compared by W.NormPlace")
	eq(RL.code("anita lift", "o", 5000, nil), RL.code("anita lift", "o", 5000, ""), "no place is an empty place")
	eq(RL.code("anita lift", "open", 5000), RL.code("anita lift", "o", 5000), "the state word and its letter give one code")
	eq(RL.code("anita lift", "o", 5000.7), RL.code("anita lift", "o", 5000), "the price is whole copper")
	local seen, n = {}, 0
	for i = 1, 400 do
		local code = RL.code("driver " .. i, "o", 5000 + i)
		ok(code:match("^[0-9a-z][0-9a-z]$"), "a code is two characters 0-9a-z: " .. code)
		if not seen[code] then seen[code] = true n = n + 1 end
	end
	ok(n > 250, "400 rows spread over many codes (" .. n .. ")")
	eq(#RL.codesOf({ { name = "Anita Lift", state = "o", price = 5000 }, { key = "bob test", state = "g", price = 0 } }), 2, "codesOf: one per row")
	eq(RL.codesOf({ { name = "Anita Lift", state = "o", price = 5000, place = "Ratchet" } })[1], RL.code("anita lift", "o", 5000, "Ratchet"), "codesOf uses the same code, with the place")
	T.clean(w)
end)

test("rings list: a row round trips; every limit of the row holds", function()
	local w, c, RL = codecWorld()
	local enc = RL.encodeRow(row("Anita Lift", "o", 6000, 12, 1))
	eq(enc, "Anita Lift:o:6000:12:1", "the row as sent")
	local back = RL.decodeRow(enc)
	eq(back.name, "Anita Lift", "name") eq(back.key, "anita lift", "key") eq(back.state, "o", "state")
	eq(back.price, 6000, "price") eq(back.age, 12, "age") eq(back.mark, 1, "mark")
	eq(RL.decodeRow(RL.encodeRow(row("Bob Test", "paused", 5000, 0, 0))).mark, 0, "mark 0 (hearsay)")
	eq(RL.decodeRow(RL.encodeRow(row("Bob Test", "busy", 5000, 0, true))).state, "b", "state word busy to b")
	-- a gone row carries price 0, whatever the sender gave
	eq(RL.encodeRow(row("Bob Test", "g", 7777, 3, 1)), "Bob Test:g:0:3:1", "a g row has price 0")
	eq(RL.decodeRow("Bob Test:g:0:3:1").state, "g", "a g row is read")
	eq(RL.decodeRow("Bob Test:g:5000:3:1"), nil, "a g row with a price is dropped")
	-- age capped
	eq(RL.encodeRow(row("Anita Lift", "o", 6000, 5000, 1)), "Anita Lift:o:6000:999:1", "age capped on sending")
	eq(RL.decodeRow("Anita Lift:o:6000:5000:1").age, 999, "age capped on receipt")
	eq(RL.decodeRow("Anita Lift:o:6000:123456789:1").age, 999, "a huge age is capped")
	eq(RL.decodeRow("Anita Lift:o:6000:1234567890:1"), nil, "ten digits of age: dropped")
	-- price range: W.MIN_PRICE 5000 .. MAX_PRICE 99999999
	eq(RL.decodeRow("Anita Lift:o:4999:1:1"), nil, "below the lowest fare")
	ok(RL.decodeRow("Anita Lift:o:5000:1:1"), "the lowest fare")
	ok(RL.decodeRow("Anita Lift:o:99999999:1:1"), "the highest price")
	eq(RL.decodeRow("Anita Lift:o:100000000:1:1"), nil, "above the highest price")
	eq(RL.encodeRow(row("Anita Lift", "o", 4999)), nil, "sending: below the lowest fare")
	eq(RL.encodeRow(row("Anita Lift", "o", 100000000)), nil, "sending: above the highest price")
	eq(RL.encodeRow(row("Anita Lift", "o", 6000.5)), nil, "sending: a fraction")
	-- the rest
	eq(RL.decodeRow("Anita Lift:x:6000:1:1"), nil, "an unknown state")
	eq(RL.decodeRow("Anita Lift:o:6000:1:2"), nil, "an unknown mark")
	eq(RL.decodeRow("Anita Lift:o:60.5:1:1"), nil, "a fraction in the price")
	eq(RL.decodeRow("Anita Lift:o:-6000:1:1"), nil, "a minus sign")
	eq(RL.decodeRow("Anita Lift:o:6000:1"), nil, "four parts")
	eq(RL.decodeRow("Anita Lift:o:6000:1:1:2").index, 2, "a sixth part is the index of the row's place")
	eq(RL.decodeRow("Anita Lift:o:6000:1:1").index, nil, "no index: the first place")
	eq(RL.decodeRow("Anita Lift:o:6000:1:1:0"), nil, "index 0 is bad") eq(RL.decodeRow("Anita Lift:o:6000:1:1:x"), nil, "a letter as index is bad")
	eq(RL.decodeRow("Anita Lift:o:6000:1:1:1000"), nil, "a huge index is bad")
	eq(RL.decodeRow("Anita Lift:o:6000:1:1:1:1"), nil, "seven parts")
	eq(RL.decodeRow("Anita:o:6000:1:1"), nil, "a name that is not a whisper name (one word)")
	eq(RL.decodeRow("Ani4a Lift:o:6000:1:1"), nil, "a digit in a name")
	eq(RL.decodeRow(string.rep("a", 41) .. " Lift:o:6000:1:1"), nil, "a name over 40 bytes")
	eq(RL.decodeRow(""), nil, "empty") eq(RL.decodeRow(nil), nil, "nil") eq(RL.decodeRow(5), nil, "a number")
	eq(RL.encodeRow(row("No", "o", 6000)), nil, "sending: a bad name")
	eq(RL.encodeRow(row("Anita Lift", "z", 6000)), nil, "sending: a bad state")
	eq(RL.encodeRow(nil), nil, "sending: nil")
	T.clean(w)
end)

test("rings list: an M is built within 250 bytes and 6 rows, and read back whole", function()
	local w, c, RL = codecWorld()
	local rows = {}
	for i = 1, 10 do rows[i] = row("Driver" .. string.char(96 + i) .. " Testname", "o", 5000 + i * 100, i, i % 2) end
	local f, took, used = RL.buildM("f", "Ratchet", rows)
	eq(took, 6, "at most 6 rows")
	eq(used, 6, "six entries used up")
	eq(#f, 4 + 6, "four header fields and six rows")
	local text = c.W.Encode("M", unpack(f))
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	eq(f[2], "f", "f2 is what") eq(f[3], "Ratchet", "f3 is the place") eq(f[4], "", "f4 is empty except for a second opinion")
	ok(f[1] == "0" or f[1] == "1", "f1 is the channel flag")
	local back = RL.parseM(f)
	eq(back.what, "f", "what") eq(back.place, "Ratchet", "place") eq(#back.rows, 6, "rows") eq(back.bad, 0, "none bad")
	eq(back.rows[3].name, "Driverc Testname", "a row's name") eq(back.rows[3].price, 5300, "a row's price") eq(back.rows[3].mark, 1, "a row's mark")
	-- long names: the bytes decide, not the count
	local long = {}
	for i = 1, 8 do long[i] = row("Averylongfirstname" .. string.char(96 + i) .. " Averylongsurname", "o", 5000, 999, 1) end
	local g, took2, used2 = RL.buildM("c", string.rep("x", 40), long)
	local text2 = c.W.Encode("M", unpack(g))
	ok(#text2 <= 250, "long names: at most 250 bytes: " .. #text2)
	ok(took2 >= 1 and took2 < 6, "long names: fewer rows go in (" .. took2 .. ")")
	eq(used2, took2, "used = taken when nothing was skipped")
	eq(g[3], string.rep("x", 32), "the place is cut to 32 bytes")
	-- a row that cannot be encoded is skipped, and counted as used
	local h, took3, used3 = RL.buildM("c", "Ratchet", { row("Bad", "o", 6000), row("Ana Smith", "o", 6000), row("Zed Peer", "o", 3) })
	eq(took3, 1, "only the good row goes") eq(used3, 3, "all three entries used up")
	-- second opinion: the unknown codes in field 4
	local s = RL.buildM("s", "Ratchet", { row("Ana Smith") }, { "aa", "bb", "zz" })
	eq(s[4], "aabbzz", "the asker's codes that match nothing")
	eq(RL.parseM(s).unknown[3], "zz", "read back")
	local many = {}
	for i = 1, 50 do many[i] = RL.code("k" .. i, "o", 5000) end
	eq(#RL.buildM("s", "", {}, many)[4], 60, "at most 30 codes are sent (the encoder keeps 60 bytes of a field)")
	eq(RL.buildM("c", "", {}, { "aa" })[4], "", "codes only travel in a second opinion")
	eq(RL.buildM("x", "", {}), nil, "an unknown what is not built")
	eq(RL.buildM("c", nil, nil)[3], "", "no place, no rows: still a message")
	T.clean(w)
end)

test("rings list: an M with garbage is read as far as it is good, or dropped, without an error", function()
	local w, c, RL = codecWorld()
	local good = "Ana Smith:o:6000:5:1"
	local m = RL.parseM({ "1", "c", "Ratchet", "", good, "Bob Test:o:100:5:1", "nonsense", "Zed Peer:b:7000:1000:0" })
	eq(#m.rows, 2, "two good rows") eq(m.bad, 2, "two bad rows counted") eq(m.rows[2].age, 999, "age capped") eq(m.hears, true, "hears")
	eq(RL.parseM({ "1", "z", "", "", good }), nil, "an unknown what: dropped")
	eq(RL.parseM({ "1", "", "", "", good }), nil, "no what: dropped")
	eq(RL.parseM({ "1", "c", "", "", good, good, good, good, good, good, good }), nil, "seven rows: the message is dropped")
	eq(#RL.parseM({ "1", "c", "", "", good, good, good, good, good, good }).rows, 1, "six rows, one name six times: one row, five bad")
	eq(RL.parseM({ "1", "c", "", "", good, good }).bad, 1, "a name twice in one message: the second is bad")
	eq(RL.parseM({ "0", "c", "", "", good }).hears, false, "f1 0")
	eq(RL.parseM({ "x", "c", "", "", good }).hears, false, "f1 garbage is no")
	eq(RL.parseM({ "1", "c", string.rep("Ratchet ", 5), "", good }).place, "Ratchet Ratchet Ratchet Ratchet", "a long place is cleaned and cut to 32")
	eq(RL.parseM({ "1", "c", string.rep("Ratchet ", 20), "", good }), nil, "a places field over 60 bytes: dropped")
	eq(RL.parseM({ "1", "c", "Rat~chet!", "", good }).place, "Rat chet", "a place is cleaned like a D's")
	eq(#RL.parseM({ "1", "s", "", "aabb", good }).unknown, 2, "codes read")
	eq(#RL.parseM({ "1", "s", "", "aab", good }).unknown, 0, "an odd field is no codes")
	eq(#RL.parseM({ "1", "s", "", "AABB", good }).unknown, 0, "capitals are no codes")
	eq(#RL.parseM({ "1", "s", "", string.rep("ab", 60), good }).unknown, 40, "at most 40 codes are read")
	eq(#RL.parseM({ "1", "c", "", "aabb", good }).unknown, 0, "codes mean something only in a second opinion")
	eq(RL.parseM(nil), nil, "nil") eq(RL.parseM("x"), nil, "a string") eq(RL.parseM({}), nil, "no fields")
	eq(#RL.parseM({ "1", "f", "" }).rows, 0, "no rows is a whole message")
	T.clean(w)
end)

test("rings list: the extra fields of a Q are built clean and read back; anything else asked is today's question", function()
	local w, c, RL = codecWorld()
	local f = RL.qFields("Ratchet", "l", { "aa", "bb" })
	eq(table.concat(f, "|"), "Ratchet|l|aabb", "place, ask, codes")
	eq(RL.qFields("", "d", {})[3], "", "no codes")
	eq(RL.qFields("Ratchet", "x", {}), nil, "an unknown ask") eq(RL.qFields("Ratchet", nil, {}), nil, "no ask")
	eq(RL.qFields(string.rep("a", 60), "s", "aabbcc")[1], string.rep("a", 32), "a place is cut to 32 bytes")
	eq(RL.qFields("R", "l", { "aa", "XX", "b", 5, "cc" })[3], "aacc", "bad codes are left out")
	local p = RL.parseQ({ "1", "", "", "Ratchet", "l", "aabb" })
	eq(p.place, "Ratchet", "place") eq(p.ask, "l", "ask") ok(p.codes.aa and p.codes.bb and not p.codes.cc, "codes as a set") eq(#p.list, 2, "and as a list")
	eq(RL.parseQ({ "1" }), nil, "today's Q: one field")
	eq(RL.parseQ({ "1", "", "1" }), nil, "today's Q: three fields")
	eq(RL.parseQ({ "1", "", "", "Ratchet" }), nil, "a place alone asks nothing")
	eq(RL.parseQ({ "1", "", "", "Ratchet", "" }), nil, "empty ask")
	eq(RL.parseQ({ "1", "", "", "Ratchet", "x" }), nil, "an unknown ask")
	eq(RL.parseQ({ "1", "", "", "Ratchet", "L" }), nil, "a capital is not an ask")
	eq(RL.parseQ({ "1", "", "", "", "d", "" }).place, "", "an empty place: my ring's own list")
	eq(RL.parseQ({ "1", "", "", "", "s", "aab" }).list[1], nil, "garbage codes are none")
	eq(RL.parseQ({ "1", "", "", "Rat~chet|", "l" }).place, "Rat chet", "the place is cleaned")
	eq(RL.parseQ(nil), nil, "nil")
	T.clean(w)
end)

test("rings list: 10,000 random messages are read without an error and give only whole rows", function()
	local w, c, RL = codecWorld()
	math.randomseed(12345)
	local alphabet = { "a", "b", "z", "A", "0", "1", "9", ":", ":", ":", " ", "~", "|", "-", "'", "\0", "\255", "\128", "o", "g", "Ana Smith", "6000", "5000", "999", "l", "s", "d", "f", "c" }
	local function junk(maxLen)
		local n, out = math.random(0, maxLen), {}
		for i = 1, n do out[i] = alphabet[math.random(1, #alphabet)] end
		return table.concat(out)
	end
	local pieces = { "Ana Smith:o:6000:5:1", "Bob Test:b:5500:40:0", "Cy Ran:g:0:9:1", "Ana Smith", ":o:6000:5:1" }
	local failures = 0
	for i = 1, 10000 do
		local fields = {}
		for j = 1, math.random(0, 12) do
			local r = math.random(1, 6)
			fields[j] = r == 1 and pieces[math.random(1, #pieces)] or r == 2 and tostring(math.random(0, 3)) or junk(math.random(1, 80))
		end
		local ok1, m, why = pcall(RL.parseM, fields)
		local ok2, q = pcall(RL.parseQ, fields)
		local ok3 = pcall(RL.decodeRow, junk(60))
		local ok4 = pcall(RL.encodeRow, { name = junk(30), state = junk(2), price = math.random(-5, 200000000), age = math.random(-5, 5000), mark = math.random(0, 1) })
		local ok5 = pcall(RL.buildM, ({ "f", "c", "s", "d", "q" })[math.random(1, 5)], junk(50), { { name = junk(20), state = "o", price = 6000 } }, { junk(4), "aa" })
		if not (ok1 and ok2 and ok3 and ok4 and ok5) then failures = failures + 1 end
		if ok1 and m then
			ok(#m.rows <= 6, "never more than six rows")
			for _, r in ipairs(m.rows) do
				if not (r.name:find("^%S+ %S+$") and ({ o = 1, b = 1, p = 1, g = 1 })[r.state] and r.price >= 0 and r.price <= 99999999 and r.age >= 0 and r.age <= 999 and (r.mark == 0 or r.mark == 1)) then
					failures = failures + 1
				end
			end
			if #m.place > 32 or m.place:find("[~|]") then failures = failures + 1 end
		end
	end
	eq(failures, 0, "no error and no half-clean row in 10,000 messages")
	pcall(RL.parseM, { [1] = "1", [2] = "c", [3] = {}, [4] = {}, [5] = {} })
	local okT = pcall(RL.parseM, { [1] = "1", [2] = "c", [3] = 5, [4] = {}, [5] = {} })
	ok(okT, "fields of the wrong type do not raise")
	T.clean(w)
end)

test("rings list: the kind M is known only with both switches on", function()
	local function known(c)
		return c.W.Decode("M~" .. c.W.PROTO .. "~1~c~Ratchet~~Ana Smith:o:6000:5:1") ~= nil
	end
	local w = T.newWorld({ seed = 7 })
	local off = R.driver(w, T.ANITA, { netOnly = true, rewrite = R.off })
	local first = R.driver(w, T.BOB, { netOnly = true, rewrite = R.on })
	local both = R.driver(w, T.ANA, { netOnly = true, rewrite = R.onLists })
	T.settle(w)
	w:advance(3)
	ok(not known(off), "both switches off: M is an unknown kind")
	ok(not known(first), "only the first switch: M is an unknown kind")
	ok(known(both), "both switches on: M is a kind")
	ok(both.W.Mod("Net.RingList").on(), "Mod.on() is both")
	ok(not first.W.Mod("Net.RingList").on(), "Mod.on() is false with the first switch only")
	eq(both.W.RINGS_LISTS_ON, true, "the second switch is in Core.Base") eq(off.W.RINGS_LISTS_ON, false, "and false when forced off")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The lighthouse: an open driver gives her ring's list (Net.Inbox hook, Net.RingBudget)
---------------------------------------------------------------------------

local SPOT = "Ratchet"

-- The random draws of a run differ between platforms (the hosted runners draw other numbers than a Windows PC), so a test must
-- not depend on one of them: WUBER_LIST_SEED=n runs the whole file with another seed (a sweep before a push).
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

local function dText(c, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. c.W.VERSION
end

-- an open driver with both switches on, a quiet channel copy of her own
local function lighthouse(w, name, rewrite)
	local c = R.driver(w, name or T.BOB, { netOnly = true, rewrite = rewrite or R.onLists, spot = SPOT })
	w:splitChannel(c, "copy " .. c.player.name)
	if c.W.RINGS_ON then
		c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION
		c.W.Mod("Net.RingBudget").K.PER_MIN = 30
	end
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

-- a driver (a bot) tells the client her D, by whisper: first-hand, a ring member
local function member(w, c, name, price, state, dest)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(c, price, state, dest), "WHISPER", c)
end

local function bot(w, name, spot)
	if not w:player(name) then w:addBot(name, { spot = spot or "Orgrimmar" }) end
end

-- a rider (a bot) whispers the client a Q with the extra fields
local function ask(w, c, from, place, what, codes, plain)
	bot(w, from)
	if plain then w:inject(from, "Q~1~1", "WHISPER", c) return end
	w:inject(from, c.W.Encode("Q", "1", "", "", place or "", what, codes or ""), "WHISPER", c)
end

-- the M messages the client sent to one player, read: { m = parsed, text, at }, in order; what = "f", "c", "s", "d" or nil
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

local function kTo(w, c, to)
	local out = {}
	for _, e in ipairs(w:messages("K", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local _, _, f = c.W.Decode(e.text)
			out[#out + 1] = f
		end
	end
	return out
end

local function dTo(w, c, to)
	local n = 0
	for _, e in ipairs(w:messages("D", c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then n = n + 1 end
	end
	return n
end

-- My D answer to a question is owed: it goes to the outbox at its own pace behind whatever waits there, so how soon it
-- arrives depends on the run's random timing (another platform draws other numbers). A test waits for the n-th one, up to a
-- minute, then waits 15 s more so that a duplicate would be counted too, and then counts (exactly n).
local function waitD(w, c, to, n)
	for _ = 1, 60 do
		if dTo(w, c, to) >= n then break end
		w:advance(1)
	end
	w:advance(15)
end

local function rowNames(lists)
	local out = {}
	for _, l in ipairs(lists) do
		for _, r in ipairs(l.m.rows) do out[#out + 1] = r.name end
	end
	return out
end

-- n drivers heard one second apart (the last is the freshest)
local function ring(w, c, n, price0)
	for i = 1, n do
		member(w, c, dname(i), (price0 or 6000) + i * 100)
		w:advance(1)
	end
end

test("rings list lighthouse: a rider asks for the list: my D, and up to 12 rows she lacks in at most 2 messages, freshest first", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")
	w:advance(6)
	waitD(w, c, rname(1), 1)
	eq(dTo(w, c, rname(1)), 1, "my own D went to her, as today")
	local ls = listsTo(w, c, rname(1), "f")
	ok(#ls >= 1 and #ls <= 2, "one or two first lists (" .. #ls .. ")")
	eq(ls[1].m.what, "f", "the first list is an f")
	local names = rowNames(ls)
	eq(#names, 12, "twelve rows of the fourteen")
	eq(names[1], dname(14), "the freshest first")
	eq(names[12], dname(3), "the twelfth freshest last")
	for _, l in ipairs(ls) do
		ok(#l.text <= 250, "each message within 250 bytes (" .. #l.text .. ")")
		ok(#l.m.rows <= 6, "at most six rows")
		for _, r in ipairs(l.m.rows) do eq(r.mark, 1, "first-hand rows carry mark 1") end
	end
	eq(RL.subscribers(), 1, "she is a subscriber")
	local rest = rowNames(listsTo(w, c, rname(1), "c"))
	eq(table.concat(rest, ","), dname(2) .. "," .. dname(1), "the two rows left follow as c messages in her turns")
	eq(RL.stats().rows, 14, "the stats count the rows")
	T.clean(w)
end)

test("rings list lighthouse: a renewal sends only the rows she lacks; with every code matching nothing but my D", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	local rows = {}
	for i = 1, 14 do rows[#rows + 1] = { name = dname(i), state = "open", price = 6000 + i * 100 } end
	local function codesOf(from, to)
		local list = {}
		for i = from, to do list[#list + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, SPOT) end
		return list
	end
	-- she holds the twelve freshest
	local codes12 = table.concat(codesOf(3, 14))
	ask(w, c, rname(1), "", "l", codes12)
	w:advance(5)
	local ls = listsTo(w, c, rname(1))
	eq(#rowNames(ls), 2, "first list: only the two rows her codes do not cover")
	eq(ls[1].m.what, "f", "still her first list")
	w:advance(20)
	-- a renewal with every code: nothing but my D
	local before = #listsTo(w, c, rname(1))
	ask(w, c, rname(1), "", "l", table.concat(codesOf(1, 14)))
	w:advance(5)
	eq(#listsTo(w, c, rname(1)), before, "no list for a renewal that holds everything")
	waitD(w, c, rname(1), 2)
	eq(dTo(w, c, rname(1)), 2, "my D answers, as today")
	eq(RL.subscribers(), 1, "still one subscriber")
	-- a renewal with fewer codes: a c list with the rows she lacks
	w:advance(20)
	ask(w, c, rname(1), "", "l", table.concat(codesOf(1, 13)))
	w:advance(5)
	local ls2 = listsTo(w, c, rname(1), "c")
	eq(#ls2, 1, "one c list") eq(#ls2[1].m.rows, 1, "with the one row she lacks") eq(ls2[1].m.rows[1].name, dname(14), "which one")
	T.clean(w)
end)

test("rings list lighthouse: a member changes her price: each subscriber gets one c row; a closed member goes as a g row; another place is not pushed", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 4)
	member(w, c, "Orga Test", 7000, "open", "Orgrimmar")
	w:advance(2)
	ask(w, c, rname(1), SPOT, "l", "")
	ask(w, c, rname(2), "", "l", "")
	w:advance(8)
	local base1, base2 = #listsTo(w, c, rname(1)), #listsTo(w, c, rname(2))
	eq(RL.subscribers(), 2, "two subscribers")
	-- a change at my place
	member(w, c, dname(2), 9000)
	w:advance(4)
	local l1 = listsTo(w, c, rname(1), "c")
	local l2 = listsTo(w, c, rname(2), "c")
	eq(#l1, 1, "the rider of Ratchet gets one c list") eq(#l1[1].m.rows, 1, "with one row")
	eq(l1[1].m.rows[1].name, dname(2), "the driver who changed") eq(l1[1].m.rows[1].price, 9000, "her new price")
	eq(#l2, 1, "the rider of all places gets it too")
	-- a change at another place goes only to the rider of all places
	member(w, c, "Orga Test", 8000, "open", "Orgrimmar")
	w:advance(4)
	eq(#listsTo(w, c, rname(1), "c"), 1, "the rider of Ratchet hears nothing of Orgrimmar")
	eq(#listsTo(w, c, rname(2), "c"), 2, "the rider of all places does")
	-- a member closes: a g row
	w:inject(dname(3), "X~1", "WHISPER", c)
	w:advance(4)
	local l3 = listsTo(w, c, rname(1), "c")
	eq(#l3, 2, "a second c list for the rider of Ratchet")
	local r = l3[2].m.rows[1]
	eq(r.name, dname(3), "the one who closed") eq(r.state, "g", "a g row") eq(r.price, 0, "price 0")
	-- the second change of the same driver: one row, the latest state
	member(w, c, dname(1), 9500)
	member(w, c, dname(1), 9600)
	w:advance(4)
	local l4 = listsTo(w, c, rname(1), "c")
	eq(#l4, 3, "one more list") eq(#l4[3].m.rows, 1, "one row") eq(l4[3].m.rows[1].price, 9600, "the latest state wins")
	T.clean(w)
end)

test("rings list lighthouse: the 21st rider gets my D and a K with three names, no list and no subscription; a rider already served still renews", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 6)
	for i = 1, 20 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.5)
	end
	w:advance(30)
	eq(RL.subscribers(), 20, "twenty subscribers")
	ask(w, c, rname(21), "", "l", "")
	w:advance(10)
	eq(RL.subscribers(), 20, "still twenty: the 21st is not subscribed")
	waitD(w, c, rname(21), 1)
	eq(dTo(w, c, rname(21)), 1, "my D went to her")
	eq(#listsTo(w, c, rname(21)), 0, "no list")
	local ks = kTo(w, c, rname(21))
	eq(#ks, 1, "a K")
	eq(#ks[1], 3, "with three names")
	for _, n in ipairs(ks[1]) do ok(c.W.Key(n) and c.W.Mod("Net.Rings").isMember(c.W.Key(n)), "a ring member: " .. n) end
	-- a rider already served renews
	w:advance(60) -- the budget has let the first lists go (30 whispers a minute)
	local before = #listsTo(w, c, rname(5))
	ask(w, c, rname(5), "", "l", "")
	w:advance(8)
	ok(#listsTo(w, c, rname(5)) > before, "a subscriber is still served when the lighthouse is full")
	eq(RL.subscribers(), 20, "and still twenty")
	T.clean(w)
end)

test("rings list lighthouse: another place than my ring's is a K of first-hand drivers there, never a list", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	c.W.Mod("Net.Rings").K.RING_MAX = 40 -- (the narrowing at the limit of 2.6.4, 40; the limit of 64 itself: rings_265_ring64_test)
	for i = 1, 41 do
		member(w, c, dname(i), 6000 + i * 10)
		w:advance(0.5)
	end
	for i = 1, 4 do
		member(w, c, "Or" .. alpha(i) .. " Elsewhere", 7000 + i * 10, "open", "Orgrimmar")
		w:advance(0.5)
	end
	w:advance(5)
	eq(c.W.Mod("Net.Rings").place(), SPOT, "my ring is a place ring")
	ask(w, c, rname(1), "Orgrimmar", "l", "")
	w:advance(8)
	eq(#listsTo(w, c, rname(1)), 0, "no list for another place")
	eq(RL.subscribers(), 0, "no subscription")
	local ks = kTo(w, c, rname(1))
	eq(#ks, 1, "a K") eq(#ks[1], 3, "three names")
	for _, n in ipairs(ks[1]) do ok(n:find("Elsewhere"), "a driver of Orgrimmar: " .. n) end
	-- nobody known at a third place: no K
	ask(w, c, rname(2), "Booty Bay", "l", "")
	w:advance(8)
	eq(#kTo(w, c, rname(2)), 0, "no K when nobody is known there")
	-- my D, as today: now an owed answer, handed to the outbox at its own pace behind the whispers already waiting (the ring's
	-- first D to its members is still draining here), so it comes some seconds later than the K
	waitD(w, c, rname(2), 1)
	eq(dTo(w, c, rname(2)), 1, "my D, as today (within a minute)")
	-- my own place: a list (the minute spent waiting for the D made the ring's words old, so its drivers talk again)
	for i = 1, 41 do member(w, c, dname(i), 6000 + i * 10) end
	w:advance(3)
	ask(w, c, rname(3), SPOT, "l", "")
	for _ = 1, 60 do
		if #rowNames(listsTo(w, c, rname(3), "f")) >= 12 then break end
		w:advance(1)
	end
	eq(#rowNames(listsTo(w, c, rname(3), "f")), 12, "my place: a first list of twelve")
	eq(RL.subscribers(), 1, "and a subscriber")
	T.clean(w)
end)

test("rings list lighthouse: subscriptions end after 150 s, and when the rider books or I stop driving", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), "", "l", "")
	ask(w, c, rname(3), "", "l", "")
	w:advance(5)
	eq(RL.subscribers(), 3, "three subscribers")
	-- 1 renews, 2 does not, 3 books elsewhere (150 s since the ring closure part; it was 250)
	w:advance(60)
	ask(w, c, rname(1), "", "l", "")
	w:inject(rname(3), "B~1", "WHISPER", c)
	w:advance(8)
	local renewed = #listsTo(w, c, rname(1), "c")
	eq(RL.subscribers(), 2, "the rider who booked is not served any more")
	ok(RL.subscribed(c.W.Key(rname(1))) and RL.subscribed(c.W.Key(rname(2))) and not RL.subscribed(c.W.Key(rname(3))), "which ones")
	member(w, c, dname(1), 9000)
	w:advance(4)
	eq(#listsTo(w, c, rname(3), "c"), 0, "no push for the rider who booked")
	eq(#listsTo(w, c, rname(1), "c"), renewed + 1, "a push for the one who renewed")
	w:advance(190)
	eq(RL.subscribers(), 1, "the one who did not renew: gone 260 s after her question (2.6.5: was 150)")
	local ended = #listsTo(w, c, rname(2), "c")
	member(w, c, dname(2), 9100)
	member(w, c, dname(1), 9100)
	w:advance(4)
	eq(#listsTo(w, c, rname(2), "c"), ended, "no push after the end")
	-- I stop driving: everything goes, no message
	local sent = #w:messages("M", c.player.name, "WHISPER")
	T.goOffline(c)
	w:advance(5)
	eq(RL.subscribers(), 0, "no subscriber once I stop driving")
	eq(#w:messages("M", c.player.name, "WHISPER"), sent, "and no message about it")
	T.clean(w)
end)

test("rings list lighthouse: a rider whose ride with me ended asks for the list: served and kept; during the booking before the end, not", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	bot(w, rname(1))
	local key, fb = c.W.Key(rname(1)), c.W.fallback
	-- the ride ended paid: what Net.Requests remember() notes
	fb.booked[key] = c.W.Mod("Net.Base").now()
	fb.ended = fb.ended or {}
	fb.ended[key] = fb.booked[key]
	w:advance(5)
	ask(w, c, rname(1), "", "l", "")
	w:advance(8)
	ok(#listsTo(w, c, rname(1), "f") >= 1, "the list question after the ride is answered")
	ok(RL.subscribed(key), "and the upkeep keeps her subscription")
	member(w, c, dname(1), 9000)
	w:advance(6)
	ok(#listsTo(w, c, rname(1), "c") >= 1, "a change is pushed to her")
	-- she books again: held back as before
	w:inject(rname(1), "B~1", "WHISPER", c)
	w:advance(3)
	ok(not RL.subscribed(key), "a new booking ends the subscription")
	T.clean(w)
end)

test("rings list lighthouse: a second opinion: the rows she lacks and her codes that match nothing; one a minute per sender; no subscription", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 8)
	w:advance(2)
	local mine = RL.code(c.W.Key(dname(1)), "open", 6100, SPOT)
	local codes = mine .. "zz" .. "yy"
	ask(w, c, rname(1), SPOT, "s", codes)
	w:advance(6)
	local ls = listsTo(w, c, rname(1), "s")
	eq(#ls, 1, "one second opinion")
	eq(#ls[1].m.rows, 6, "six rows (of the seven she lacks)")
	for _, r in ipairs(ls[1].m.rows) do ok(r.name ~= dname(1), "not the row she holds") eq(r.mark, 1, "as I hold them: first-hand") end
	eq(table.concat(ls[1].m.unknown, ","), "zz,yy", "her two codes that match none of my rows")
	eq(RL.subscribers(), 0, "no subscription")
	-- again at once: nothing; after a minute: again
	ask(w, c, rname(1), SPOT, "s", codes)
	w:advance(6)
	eq(#listsTo(w, c, rname(1), "s"), 1, "not twice inside a minute")
	ask(w, c, rname(2), SPOT, "s", codes)
	w:advance(6)
	eq(#listsTo(w, c, rname(2), "s"), 1, "another sender is served")
	w:advance(60)
	ask(w, c, rname(1), SPOT, "s", codes)
	w:advance(6)
	eq(#listsTo(w, c, rname(1), "s"), 2, "after a minute again")
	-- she holds everything and nothing is unknown: nothing to say
	local all = {}
	for i = 1, 8 do all[#all + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, SPOT) end
	w:advance(61)
	ask(w, c, rname(3), SPOT, "s", table.concat(all))
	w:advance(6)
	eq(#listsTo(w, c, rname(3), "s"), 0, "nothing lacking and nothing unknown: no message")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The driver's check, the pull, and who may send what
---------------------------------------------------------------------------

-- the Q messages the client whispered, read as fields: { to, f (fields), q (parseQ or nil), at }
local function qsFrom(w, c, to)
	local out = {}
	for _, e in ipairs(w:messages("Q", c.player.name, "WHISPER")) do
		if not to or (e.target and e.target:lower() == to:lower()) then
			local _, _, f = c.W.Decode(e.text)
			out[#out + 1] = { to = e.target, f = f, q = c.W.Mod("Net.RingList").parseQ(f), at = e.at, text = e.text }
		end
	end
	return out
end

-- advance until the client has whispered a check (a Q with field 5) to somebody; returns it
local function untilCheck(w, c, limit)
	for _ = 1, limit or 130 do -- 2.6.5: a check about every 60 s (was 20)
		for _, q in ipairs(qsFrom(w, c)) do
			if q.q and q.q.ask == "d" then return q end
		end
		w:advance(1)
	end
end

local function mText(c, what, place, rows, unknown)
	local f = c.W.Mod("Net.RingList").buildM(what, place, rows, unknown)
	return c.W.Encode("M", unpack(f))
end

local function mrow(name, state, price, age, mark)
	return { name = name, state = state or "open", price = price or 6000, age = age or 5, mark = mark == nil and 1 or mark }
end

test("rings list check: with lists on the ring check asks with fields 4-6 (place, d, codes); with the first switch only it is today's plain Q", function()
	local function checkFrom(rewrite)
		local w = T.newWorld({ seed = SEED })
		local c = lighthouse(w, nil, rewrite)
		member(w, c, dname(1), 6100)
		member(w, c, dname(2), 6200)
		local found
		for _ = 1, 130 do
			for _, q in ipairs(qsFrom(w, c)) do
				if q.to and q.to:find(" Test") then found = found or q end
			end
			if found then break end
			w:advance(1)
		end
		return w, c, found
	end
	local w1, c1, q1 = checkFrom(R.onLists)
	ok(q1, "a check went to a member")
	ok(q1.q, "it carries the extra fields")
	eq(q1.q.ask, "d", "field 5 is d") eq(q1.q.place, "", "field 4: my ring is everybody: no place")
	eq(#q1.q.list, 2, "field 6: the codes of the two rows I hold")
	local RL = c1.W.Mod("Net.RingList")
	ok(q1.q.codes[RL.code(c1.W.Key(dname(1)), "open", 6100, SPOT)] and q1.q.codes[RL.code(c1.W.Key(dname(2)), "open", 6200, SPOT)], "the right codes")
	eq(#q1.f, 7, "seven fields: chan, emblem, an empty one, place, ask, codes, and (2.6.5) the version")
	eq(q1.f[7], c1.W.VERSION, "field 7 is the version")
	T.clean(w1)
	local w2, c2, q2 = checkFrom(R.on)
	ok(q2, "first switch only: a check went")
	eq(q2.q, nil, "it is today's question") ok((q2.f[4] or "") == "" and (q2.f[5] or "") == "" and (q2.f[6] or "") == "", "no field 4-6 (2.6.5: field 7 says the version)")
	T.clean(w2)
end)

test("rings list check: I answer a member's check with my D and up to 6 first-hand rows she lacks; a pulled row is never passed on; a stranger's check is only today's question", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 8)
	w:advance(2)
	local function codes(list)
		local out = {}
		for _, i in ipairs(list) do out[#out + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, SPOT) end
		return table.concat(out)
	end
	-- plant a provisional row at me: the first check of mine is answered by a member with a row about Zed Peer
	local chk = untilCheck(w, c)
	ok(chk, "my check went")
	w:inject(chk.to, mText(c, "d", "", { mrow("Zed Peer", "open", 6500, 4, 1) }), "WHISPER", c)
	w:advance(2)
	eq(#RL.provisional(), 1, "a provisional row is planted")
	-- a member asks me: dname(8) holds nothing of dname(1..4)
	local asker = dname(8)
	local dBefore = dTo(w, c, asker)
	ask(w, c, asker, "", "d", codes({ 1, 2, 3, 4 }))
	w:advance(6)
	waitD(w, c, asker, dBefore + 1)
	eq(dTo(w, c, asker), dBefore + 1, "my D, as today")
	local ls = listsTo(w, c, asker, "d")
	eq(#ls, 1, "one d list")
	local names = rowNames(ls)
	eq(#names, 3, "the rows she lacks: dr5, dr6, dr7 (she is dr8)")
	for _, r in ipairs(ls[1].m.rows) do eq(r.mark, 1, "first-hand only") ok(r.name ~= "Zed Peer", "the pulled row is not passed on") end
	-- a stranger (a rider, not in my ring) asking d: only my D
	ask(w, c, rname(1), "", "d", "")
	w:advance(6)
	waitD(w, c, rname(1), 1)
	eq(dTo(w, c, rname(1)), 1, "a stranger gets my D")
	eq(#listsTo(w, c, rname(1)), 0, "and no list")
	eq(RL.subscribers(), 0, "a check is no subscription")
	T.clean(w)
end)

test("rings list pull: a pulled row is provisional (mark 0 in my lists, not in my ring, my K or my answers to drivers), checked by my own Q not before 45 s, and becomes first-hand when she answers", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local calls = {}
	local trust = c.W.Mod("Net.RingTrust")
	trust.provisional = function(from, r) calls[#calls + 1] = "prov:" .. r.name return true end
	trust.checked = function(from, key, alive) calls[#calls + 1] = "checked:" .. key .. ":" .. tostring(alive) end
	trust.goneSaid = function(from, key) calls[#calls + 1] = "gone:" .. from .. ":" .. key end
	ring(w, c, 3)
	w:addBot("Zed Peer", { spot = SPOT })
	local chk = untilCheck(w, c)
	ok(chk, "my check went")
	local pulledAt = w.time
	w:inject(chk.to, mText(c, "d", SPOT, {
		mrow("Zed Peer", "open", 6500, 4, 1),
		mrow(dname(1), "open", 9999, 1, 1), -- a driver I hold first-hand: nothing changes
		mrow(dname(2), "g", 0, 1, 1),       -- she is gone, says the informant: nothing changes either
		mrow("Hear Say", "open", 6500, 4, 0), -- hearsay between drivers: refused
	}), "WHISPER", c)
	w:advance(2)
	local prov = RL.provisional()
	eq(#prov, 1, "one provisional row") eq(prov[1].name, "Zed Peer", "Zed Peer") eq(prov[1].price, 6500, "her price")
	eq(c.W.drivers[c.W.Key(dname(1))].price, 6100, "a first-hand row is not changed by a pulled one")
	ok(c.W.drivers[c.W.Key(dname(2))], "nor removed by a g row")
	ok(not c.W.drivers[c.W.Key("Zed Peer")], "Zed Peer is not in my driver list")
	ok(not c.W.Mod("Net.Rings").isMember(c.W.Key("Zed Peer")), "nor in my ring")
	eq(table.concat(calls, ","), "prov:Zed Peer,gone:" .. c.W.Key(chk.to) .. ":" .. c.W.Key(dname(2)), "the trust part is told, and nothing else is done about a g row")
	ok(RL.stats().malformed >= 1, "the hearsay row between drivers is malformed")
	-- 2.6.5: she is NOT in the lists I give riders (a pulled row is held for my own check only), only the first-hand rows are
	ask(w, c, rname(1), "", "l", "")
	w:advance(6)
	local rows = {}
	for _, l in ipairs(listsTo(w, c, rname(1))) do for _, r in ipairs(l.m.rows) do rows[#rows + 1] = r end end
	eq(#rows, 3, "the three first-hand rows, and not the provisional one")
	for _, r in ipairs(rows) do ok(r.name ~= "Zed Peer", "the pulled row is not given to a rider") eq(r.mark, 1, "first-hand only") end
	-- never in my K, my D pushes, or my answers to drivers
	w:inject(rname(2), "Q~1~1", "WHISPER", c)
	w:advance(6)
	for _, k in ipairs(kTo(w, c, rname(2))) do for _, n in ipairs(k) do ok(n ~= "Zed Peer", "not in my K") end end
	ask(w, c, dname(3), "", "d", "")
	w:advance(6)
	for _, r in ipairs(rowNames(listsTo(w, c, dname(3), "d"))) do ok(r ~= "Zed Peer", "not passed to a driver") end
	-- my own check: a plain Q to her, in a 20 s slot, not before 45 s
	local qsToZed = function() return qsFrom(w, c, "Zed Peer") end
	eq(#qsToZed(), 0, "not asked yet")
	while w.time - pulledAt < 44 do w:advance(1) end
	eq(#qsToZed(), 0, "not asked before 45 s")
	for _ = 1, 40 do
		if #qsToZed() > 0 then break end
		w:advance(1)
	end
	local q = qsToZed()[1]
	ok(q, "asked after 45 s") ok(q.at - pulledAt >= 45, "at " .. tostring(q and q.at - pulledAt) .. " s")
	eq(q.q, nil, "a plain Q") ok((q.f[4] or "") == "" and (q.f[5] or "") == "" and (q.f[6] or "") == "", "with today's fields only (2.6.5: and the version in field 7)")
	eq(#RL.provisional(), 1, "still provisional until she answers")
	-- she answers: first-hand, a ring member, no longer provisional
	w:inject("Zed Peer", dText(c, 6500), "WHISPER", c)
	w:advance(3)
	eq(#RL.provisional(), 0, "no longer provisional")
	ok(c.W.drivers[c.W.Key("Zed Peer")], "first-hand now")
	ok(c.W.Mod("Net.Rings").isMember(c.W.Key("Zed Peer")), "and a ring member")
	ok(table.concat(calls, ","):find("checked:" .. c.W.Key("Zed Peer") .. ":true", 1, true), "the trust part hears she was alive")
	T.clean(w)
end)

test("rings list pull: a pulled row disappears when my check bounces, and dies at K.PROV_LIFE (360 s in 2.6.5) when it is never checked; at most 6 alive per informant and 60 in all", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local calls = {}
	c.W.Mod("Net.RingTrust").checked = function(from, key, alive) calls[#calls + 1] = key .. ":" .. tostring(alive) end
	ring(w, c, 3)
	local chk = untilCheck(w, c)
	local rows = {}
	for i = 1, 8 do rows[i] = mrow("Pu" .. alpha(i) .. " Ghost", "open", 6000, 3, 1) end
	-- two M's of at most six rows each: the second is not asked for, so only the first is read; the cap is per informant
	w:inject(chk.to, mText(c, "d", SPOT, { rows[1], rows[2], rows[3], rows[4], rows[5], rows[6] }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 6, "six rows from one informant")
	-- nobody of that name is online: my check bounces and the row goes
	for _ = 1, 140 do
		if #RL.provisional() < 6 then break end
		w:advance(1)
	end
	ok(#RL.provisional() < 6, "a bounced check removes the row")
	ok(#calls >= 1 and calls[1]:find(":false", 1, true), "the trust part hears she was gone")
	T.clean(w)
	-- never checked: gone at K.PROV_LIFE (2.6.5: 360 s, was 180)
	local w2 = T.newWorld({ seed = SEED })
	local c2, RL2 = lighthouse(w2)
	RL2.K.PROV_CHECK_AFTER = 100000
	ring(w2, c2, 3)
	local chk2 = untilCheck(w2, c2)
	w2:inject(chk2.to, mText(c2, "d", SPOT, { mrow("Pua Ghost", "open", 6000, 3, 1) }), "WHISPER", c2)
	local life = RL2.K.PROV_LIFE
	w2:advance(life - 10)
	eq(#RL2.provisional(), 1, "alive " .. (life - 10) .. " s on")
	w2:advance(15)
	eq(#RL2.provisional(), 0, "gone after " .. life .. " s")
	eq(#qsFrom(w2, c2, "Pua Ghost"), 0, "never asked")
	T.clean(w2)
end)

test("rings list pull: an M nobody asked for, from a non-member, an old-version driver or after the answer was taken, changes nothing", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	member(w, c, "Olda Test", 6000, "open", SPOT)
	w:inject("Olda Test", dText(c, 6000):gsub("%d+%.%d+%.%d+$", "2.6.2"), "WHISPER", c)
	w:advance(1)
	local stray = mText(c, "d", SPOT, { mrow("Zed Peer", "open", 6500, 4, 1) })
	-- nobody asked
	w:inject(dname(1), stray, "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 0, "an unasked d changes nothing")
	-- somebody asked: a check went to X; an M from Y is ignored
	local chk = untilCheck(w, c)
	ok(chk, "a check went")
	local other = dname(1) == chk.to and dname(2) or dname(1)
	w:inject(other, stray, "WHISPER", c)
	w:inject("Olda Test", stray, "WHISPER", c)
	w:inject(rname(1), stray, "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 0, "a d from somebody else, an old-version driver or a rider changes nothing")
	-- f, c and s are for riders: a driver's M f changes nothing at a driver
	w:inject(chk.to, mText(c, "f", SPOT, { mrow("Zed Peer", "open", 6500, 4, 1) }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 0, "an f changes nothing")
	-- the right one is taken once
	w:inject(chk.to, stray, "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 1, "the answer to my check is taken")
	w:inject(chk.to, mText(c, "d", SPOT, { mrow("Other Ghost", "open", 6500, 4, 1) }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 1, "a second answer to one check is not")
	T.clean(w)
end)

test("rings list switches: with only the first switch no M is sent or taken and a Q never has fields 4-6; the second switch alone does nothing", function()
	local w = T.newWorld({ seed = SEED })
	local c = lighthouse(w, nil, R.on)
	ring(w, c, 4)
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), SPOT, "s", "aabb")
	w:inject(dname(1), mText(lighthouse(T.newWorld({ seed = 1 }), T.ANA, R.onLists), "d", SPOT, { mrow("Zed Peer") }), "WHISPER", c)
	w:advance(90)
	eq(#w:messages("M", c.player.name, "WHISPER"), 0, "no M sent")
	for _, q in ipairs(qsFrom(w, c)) do ok((q.f[4] or "") == "" and (q.f[5] or "") == "" and (q.f[6] or "") == "", "a Q with no field 4-6 (2.6.5: the version is field 7)") end
	eq(c.W.Mod("Net.RingList").subscribers(), 0, "no subscriber")
	eq(c.W.Mod("Net.RingList").stats().malformed, 0, "an M is an unknown kind: nothing counted")
	T.clean(w)
end)

test("rings list pull: the provisional rows are capped per informant and in all", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	RL.K.PROV_PER_SENDER, RL.K.PROV_MAX = 2, 3
	ring(w, c, 3)
	local chk = untilCheck(w, c)
	local rows = {}
	for i = 1, 6 do rows[i] = mrow("Pu" .. alpha(i) .. " Ghost", "open", 6000, 3, 1) end
	w:inject(chk.to, mText(c, "d", SPOT, rows), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 2, "two alive from one informant")
	RL.K.PROV_PER_SENDER = 6
	local first = chk.at
	local chk2
	for _ = 1, 130 do
		for _, q in ipairs(qsFrom(w, c)) do
			if q.q and q.q.ask == "d" and q.at > first then chk2 = chk2 or q end
		end
		if chk2 then break end
		w:advance(1)
	end
	ok(chk2, "a second check went")
	w:inject(chk2.to, mText(c, "d", SPOT, { rows[3], rows[4], rows[5], rows[6] }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 3, "three in all")
	T.clean(w)
end)

-- the messages one client sent to one player: the kinds, sorted, as a text (no clock, no random delays)
local function kindsTo(w, from, to)
	local list = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == from and e.chatType == "WHISPER" and e.target and e.target:lower() == to:lower() and e.result == 0 then
			list[#list + 1] = e.text:match("^([^~]*)") .. (e.text:match("^D~") and e.text:gsub("^D~%d+~", "D~") or "")
		end
	end
	table.sort(list)
	return table.concat(list, "\n")
end

test("rings list old clients: an old rider's plain Q gets from a lists-on driver what the stripped addon gives; a stripped driver asked with fields 4-6 answers as to a plain Q", function()
	local function plainAsk(rewrite, withFields)
		local w = T.newWorld({ seed = SEED })
		local c = lighthouse(w, nil, rewrite)
		for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100) w:advance(1) end
		bot(w, rname(1))
		if withFields then ask(w, c, rname(1), "", "l", "") else w:inject(rname(1), "Q~1~1", "WHISPER", c) end
		w:advance(10)
		local kinds = kindsTo(w, c.player.name, rname(1))
		local ms = #w:messages("M", c.player.name, "WHISPER")
		T.clean(w)
		return kinds, ms
	end
	local on, onM = plainAsk(R.onLists, false)
	local stripped, stripM = plainAsk(R.strip, false)
	eq(onM, 0, "no list for a plain Q") eq(stripM, 0, "(and none from the stripped addon)")
	ok(on:find("D", 1, true), "my D was the answer")
	eq(on, stripped, "the answer to an old rider is exactly the stripped addon's")
	local sf, sfM = plainAsk(R.strip, true)
	eq(sfM, 0, "a stripped driver sends no M")
	eq(sf, stripped, "a stripped driver asked with fields 4-6 answers as to a plain Q")
	local off = plainAsk(R.off, true)
	eq(off, stripped, "with both switches off the same")
end)

test("rings list off = unchanged: three drivers, two riders asking with and without the new fields, the traffic is the stripped addon's", function()
	local names = { T.ANITA, T.BOB, T.ANA }
	local res = R.same(function(w, o)
		local cs = {}
		for i, n in ipairs(names) do
			cs[i] = R.driver(w, n, { netOnly = true, rewrite = o.rewrite, spot = SPOT })
			if i == 3 then w:splitChannel(cs[i], "other copy") end
			for _, m in ipairs(names) do
				if m ~= n then cs[i].W.db.seenDrivers[cs[i].W.Key(m)] = { name = m, addr = m, at = cs[i].env.time() - 10 } end
			end
		end
		local r1 = R.rider(w, T.TESTCHAR, { rewrite = o.rewrite })
		local r2 = R.rider(w, T.BEA, { rewrite = o.rewrite })
		w:splitChannel(r1, "rider copy")
		w:splitChannel(r2, "rider copy two")
		w:advance(15)
		for _, c in ipairs(cs) do T.goOnline(c) end
		w:advance(30)
		-- hand-built questions with the new fields, as a lists-on rider would send them
		for _, n in ipairs(names) do
			r1.W.SendTo(n, "Q", "1", "", "", SPOT, "l", "")
			r2.W.SendTo(n, "Q", "1", "", "", "", "s", "aabbcc")
		end
		w:advance(20)
		cs[1].W.Char().price = 7000
		w:advance(12)
		cs[2].W.SendTo(names[1], "Q", "1", "", "", "", "d", "aa")
		w:advance(20)
		r1.W.SendTo(names[2], "M", "1", "c", SPOT, "", "Zed Peer:o:6000:1:1")
		w:advance(20)
		T.goOffline(cs[2])
		w:advance(10)
		w:logout(cs[3])
		w:advance(60)
		local keys = {}
		for k in pairs(r1.W.drivers) do keys[#keys + 1] = k end
		table.sort(keys)
		return { drivers = keys, errors = #w.errors, violations = #w.violations }
	end)
	eq(table.concat(res.problems, "\n"), "", "off: same traffic, same saved data, same timers as the addon without the build")
	ok(#res.off.traffic > 20, "the scenario really sent messages (" .. #res.off.traffic .. ")")
end)

test("rings list budget: a lighthouse with 20 subscribers and a ring of 40 where a member changes every 10 s stays within the 30 whispers a minute, and every subscriber gets a turn", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local RB = c.W.Mod("Net.RingBudget")
	local prices = {}
	for i = 1, 40 do
		prices[i] = 6000 + i * 10
		member(w, c, dname(i), prices[i])
	end
	w:advance(75) -- the first minute after opening (free) is over
	-- the riders hold nothing: each asks for the list once and renews with the codes of the rows she was given
	local subscribed = w.time
	for i = 1, 20 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.5)
	end
	local t0 = w.time
	local changes = 0
	for step = 1, 18 do
		w:advance(10)
		changes = changes + 1
		local i = (step * 7) % 40 + 1
		prices[i] = prices[i] + 100
		member(w, c, dname(i), prices[i]) -- also keeps her first-hand word fresh
		if step % 5 == 0 then
			for j = 1, 40 do member(w, c, dname(j), prices[j]) end -- the whole ring keeps talking
		end
		if step % 9 == 0 then
			-- every rider renews with the codes of the rows the lighthouse holds now (she has them all)
			local codes = table.concat(RL.codesOf(c.W.Mod("Net.Rings").members()))
			for i = 1, 20 do ask(w, c, rname(i), "", "l", codes) end
		end
	end
	-- every asker gets my D now (no cap, no stagger: "tell every asker"), and a D answer is a budgeted whisper too, so with 20 riders
	-- renewing together the pushes wait for their turn longer than before: give them until every subscriber has had one
	local gotAll
	for step2 = 1, 40 do
		w:advance(10)
		local n = 0
		for i = 1, 20 do
			if #listsTo(w, c, rname(i), "c") >= 1 then n = n + 1 end
		end
		if n == 20 then gotAll = w.time - t0 break end
	end
	local MEASUREDTURN = tostring(gotAll)
	-- whispers the lighthouse sent that the outbox budget counts: every addon whisper that is not a ride message
	local ride = { R = true, A = true, N = true, C = true, S = true, T = true, P = true, B = true, G = true, V = true, L = true, Y = true, J = true }
	local times, kindsAt = {}, {}
	for _, e in ipairs(w.addonLog) do
		if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and not ride[e.text:match("^([^~]*)")] then
			times[#times + 1] = e.at
			kindsAt[#kindsAt + 1] = e.text:match("^([^~]*)") .. "@" .. string.format("%d", e.at - subscribed)
		end
	end
	table.sort(times)
	local worst = 0
	for i, at in ipairs(times) do
		if at >= subscribed - 1 then
			local n = 0
			for j = i, #times do
				if times[j] < at + 60 then n = n + 1 else break end
			end
			worst = math.max(worst, n)
		end
	end
	-- every whisper that is not a ride message counts: my D answers too (the outbox holds them when the minute is full);
	-- the driver's free first minute after opening is over (75 s), so the limit is strict from the first question on
	ok(worst <= 30, "in no 60 s window more than 30: " .. worst .. " " .. table.concat(kindsAt, " "))
	ok(gotAll and gotAll <= 300, "every subscriber has had a push within 300 s of the first question (measured 250 s; it was 210 s before the D answers were uncapped): " .. MEASUREDTURN)
	eq(RB.stats().dropped, 0, "nothing was dropped")
	ok(RL.subscribers() <= 20, "no more than 20 served")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Review round: a push the budget dropped, f3, the per-sender gap, check slots, the first informant, the trust call
---------------------------------------------------------------------------

test("rings list lighthouse: a push the budget dropped is staged again after 30 s, and a renewal clears the wait", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 4)
	ask(w, c, rname(1), "", "l", "")
	w:advance(8)
	-- from now the budget takes every push offer and never hands it over (as when it evicts a staged item)
	local RB = c.W.Mod("Net.RingBudget")
	local real = RB.offer
	local offers = 0
	RB.offer = function(class, key, addr, kind, fn)
		if kind == "M" and (class == "push" or class == "close") then offers = offers + 1 return true end
		return real(class, key, addr, kind, fn)
	end
	member(w, c, dname(2), 9000)
	w:advance(5)
	eq(offers, 1, "one offer is waiting")
	w:advance(20)
	eq(offers, 1, "no second one while the first may still be waiting")
	w:advance(15)
	eq(offers, 2, "staged again 30 s later")
	-- a renewal clears the wait: the next change is offered at once
	ask(w, c, rname(1), "", "l", "")
	w:advance(3)
	member(w, c, dname(3), 9100)
	w:advance(3)
	eq(offers, 3, "after her renewal the next change is offered at once")
	RB.offer = real
	T.clean(w)
end)

test("rings list lighthouse: f3 of a list is the place of its rows, on an everybody ring and on a place ring", function()
	local w = T.newWorld({ seed = SEED })
	local c = lighthouse(w)
	ring(w, c, 4)
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), SPOT, "l", "")
	w:advance(8)
	eq(listsTo(w, c, rname(1), "f")[1].m.place, SPOT, "an everybody ring, no place asked: the place of the rows")
	eq(listsTo(w, c, rname(2), "f")[1].m.place, SPOT, "an everybody ring, a place asked: that place")
	member(w, c, dname(2), 9000)
	w:advance(5)
	eq(listsTo(w, c, rname(1), "c")[1].m.place, SPOT, "a push to the rider of all: the place of the row")
	eq(listsTo(w, c, rname(2), "c")[1].m.place, SPOT, "a push to the rider of the place: that place")
	T.clean(w)
	local w2 = T.newWorld({ seed = SEED })
	local c2 = lighthouse(w2)
	c2.W.Mod("Net.Rings").K.RING_MAX = 40 -- (the narrowing at the limit of 2.6.4, 40; the limit of 64 itself: rings_265_ring64_test)
	for i = 1, 41 do
		member(w2, c2, dname(i), 6000 + i * 10)
		w2:advance(0.5)
	end
	w2:advance(5)
	eq(c2.W.Mod("Net.Rings").place(), SPOT, "a place ring")
	ask(w2, c2, rname(1), "", "l", "")
	ask(w2, c2, rname(2), SPOT, "l", "")
	w2:advance(10)
	eq(listsTo(w2, c2, rname(1), "f")[1].m.place, SPOT, "a place ring, no place asked: the ring's place")
	eq(listsTo(w2, c2, rname(2), "f")[1].m.place, SPOT, "a place ring, its place asked: the same")
	member(w2, c2, dname(2), 9000)
	w2:advance(50) -- the budget serves the ring's own news first
	local pushed = listsTo(w2, c2, rname(1), "c")
	ok(#pushed >= 1, "a push came")
	eq(pushed[1].m.place, SPOT, "a push: the ring's place")
	T.clean(w2)
end)

test("rings list lighthouse: a rider asking over and over with stale codes gets at most one list answer per 10 s; the question still renews her subscription", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 5)
	w:advance(2)
	for _ = 1, 20 do
		ask(w, c, rname(1), "", "l", "")
		w:advance(3)
	end
	local n = #listsTo(w, c, rname(1))
	ok(n >= 4 and n <= 6, "20 questions in a minute: at most 6 lists (" .. n .. ")")
	-- a second opinion inside the gap of a list answer: nothing
	w:advance(20)
	ask(w, c, rname(2), "", "l", "")
	w:advance(1)
	ask(w, c, rname(2), SPOT, "s", "zz")
	w:advance(6)
	eq(#listsTo(w, c, rname(2), "s"), 0, "a second opinion right after a list: no answer")
	-- a renewal inside the gap only refreshes: she lives 260 s from it (2.6.5: was 150)
	ask(w, c, rname(3), "", "l", "")
	w:advance(5)
	ask(w, c, rname(3), "", "l", "")
	w:advance(257)
	ok(RL.subscribed(c.W.Key(rname(3))), "alive 257 s after the refreshing question")
	w:advance(10)
	ok(not RL.subscribed(c.W.Key(rname(3))), "gone 260 s after it")
	T.clean(w)
end)

test("rings list pull: the check slot goes to a provisional row at most every other time, so member checks never fall below half", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 6)
	local chk = untilCheck(w, c)
	local pulledAt = w.time
	local rows = {}
	RL.K.PROV_LIFE = 1000 -- 2.6.5: a check every 60 s, so the rows must live long enough for several provisional slots
	for i = 1, 6 do rows[i] = mrow("Pu" .. alpha(i) .. " Ghost", "open", 6000, 3, 1) end
	w:inject(chk.to, mText(c, "d", SPOT, rows), "WHISPER", c)
	for _ = 1, 24 do
		w:advance(20)
		for i = 1, 6 do member(w, c, dname(i), 6000 + i * 100) end -- the members keep talking
	end
	local events = {}
	for _, q in ipairs(qsFrom(w, c)) do
		if q.at > pulledAt then
			if q.to:find("Ghost", 1, true) then events[#events + 1] = { at = q.at, ghost = true }
			elseif q.q and q.q.ask == "d" then events[#events + 1] = { at = q.at, ghost = false } end
		end
	end
	table.sort(events, function(a, b) return a.at < b.at end)
	local ghosts = 0
	for i, e in ipairs(events) do
		if e.ghost then
			ghosts = ghosts + 1
			ok(not (events[i + 1] and events[i + 1].ghost), "never two provisional checks in a row (at " .. string.format("%d", e.at - pulledAt) .. " s)")
		end
	end
	ok(ghosts >= 3, "the provisional rows were checked (" .. ghosts .. ")")
	T.clean(w)
end)

test("rings list pull: a second informant about a row already provisional changes nothing of it; she is only recorded, and the row counts for her", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	RL.K.PROV_PER_SENDER = 2
	RL.K.PROV_CHECK_AFTER, RL.K.PROV_LIFE = 100000, 100000 -- (2.6.5: the next member's check is 60 s away; this test is about who is recorded, not about the check of Zed, which would bounce)
	ring(w, c, 4)
	local chk1 = untilCheck(w, c)
	w:inject(chk1.to, mText(c, "d", SPOT, { mrow("Zed Peer", "open", 6500, 4, 1) }), "WHISPER", c)
	w:advance(1)
	local first = RL.provisional()[1]
	local chk2
	for _ = 1, 200 do -- (every other slot goes to Zed's own check, so the next member waits two 60 s slots)
		for _, q in ipairs(qsFrom(w, c)) do
			if q.q and q.q.ask == "d" and q.at > chk1.at and q.to ~= chk1.to then chk2 = chk2 or q end
		end
		if chk2 then break end
		w:advance(1)
	end
	ok(chk2, "a check to another member went")
	w:inject(chk2.to, mText(c, "d", SPOT, { mrow("Zed Peer", "busy", 7777, 9, 1), mrow("Aaa Ghost", "open", 6000, 1, 1), mrow("Bbb Ghost", "open", 6000, 1, 1) }), "WHISPER", c)
	w:advance(1)
	local list = RL.provisional()
	local zed
	local names = {}
	for _, p in ipairs(list) do
		names[#names + 1] = p.name
		if p.name == "Zed Peer" then zed = p end
	end
	table.sort(names)
	ok(zed, "Zed Peer is still there")
	eq(zed.state, "o", "her state is the first informant's") eq(zed.price, 6500, "her price too") eq(zed.age, 4, "and her age")
	eq(zed.from, c.W.Key(chk1.to), "the first informant stays the informant") eq(zed.at, first.at, "and the time")
	eq(zed.also and zed.also[1], c.W.Key(chk2.to), "the second informant is recorded")
	eq(table.concat(names, ","), "Aaa Ghost,Zed Peer", "and the row counted for her: one more of hers only (cap 2)")
	T.clean(w)
end)

test("rings list pull: a malformed M is reported to the trust part as well as to the guard", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local told = {}
	c.W.Mod("Net.RingTrust").malformed = function(from) told[#told + 1] = from end
	ring(w, c, 3)
	local chk = untilCheck(w, c)
	w:inject(chk.to, c.W.Encode("M", "1", "d", SPOT, "", "nonsense", "Zed Peer:o:6500:4:1"), "WHISPER", c)
	w:advance(1)
	eq(#told, 1, "told once")
	eq(told[1], c.W.Key(chk.to), "with the sender's key")
	eq(RL.stats().malformed, 1, "and counted")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Several places in one message: f3 is a list of places, a row may end with the index of its place
---------------------------------------------------------------------------

local function prow(name, place, price, age, mark, state)
	return { name = name, place = place, state = state or "open", price = price or 6000, age = age or 5, mark = mark == nil and 1 or mark }
end

test("rings list codec places: f3 lists the places, rows carry the index of theirs; round trips with 1, 3 and 5 places and an empty place", function()
	local w, c, RL = codecWorld()
	local one = RL.buildM("f", { prow("Ana Smith", "Ratchet"), prow("Bob Test", "Ratchet") })
	eq(one[3], "Ratchet", "one place: f3 is that place") eq(one[5], "Ana Smith:o:6000:5:1", "no index for the first place") eq(one[6], "Bob Test:o:6000:5:1", "and none for the second row")
	local three = RL.buildM("c", { prow("Ana Smith", "Ratchet"), prow("Bob Test", "Orgrimmar"), prow("Cy Ran", "Booty Bay"), prow("Di Ana", "Orgrimmar") })
	eq(three[3], "Ratchet;Orgrimmar;Booty Bay", "three places, the first spelling, in the order met")
	eq(three[6], "Bob Test:o:6000:5:1:2", "index 2") eq(three[7], "Cy Ran:o:6000:5:1:3", "index 3") eq(three[8], "Di Ana:o:6000:5:1:2", "a place met again keeps its index")
	local back = RL.parseM(three)
	eq(back.place, "Ratchet", "parsed.place is the first place") eq(#back.rows, 4, "four rows") eq(back.bad, 0, "none bad")
	eq(back.rows[1].place, "Ratchet", "row 1") eq(back.rows[2].place, "Orgrimmar", "row 2") eq(back.rows[3].place, "Booty Bay", "row 3") eq(back.rows[4].place, "Orgrimmar", "row 4")
	local five = RL.buildM("d", { prow("Ana Smith", "Ratchet"), prow("Bob Test", "Orgrimmar"), prow("Cy Ran", "Booty Bay"), prow("Di Ana", "Undercity"), prow("Ed Cole", "Thunder Bluff") })
	eq(five[3], "Ratchet;Orgrimmar;Booty Bay;Undercity;Thunder Bluff", "five places")
	local b5 = RL.parseM(five)
	for i, p in ipairs({ "Ratchet", "Orgrimmar", "Booty Bay", "Undercity", "Thunder Bluff" }) do eq(b5.rows[i].place, p, "five places, row " .. i) end
	-- an empty place in the middle (a driver with no destination)
	local mid = RL.buildM("c", { prow("Ana Smith", "Ratchet"), prow("Bob Test", ""), prow("Cy Ran", "Orgrimmar") })
	eq(mid[3], "Ratchet;;Orgrimmar", "an empty place is allowed") 
	local bm = RL.parseM(mid)
	eq(bm.rows[2].place, "", "the empty place is read back") eq(bm.rows[3].place, "Orgrimmar", "the next one too")
	local only = RL.buildM("c", { prow("Bob Test", "") })
	eq(only[3], "", "one empty place: f3 empty") eq(RL.parseM(only).rows[1].place, "", "read back")
	-- places are compared with W.NormPlace: the first spelling is written
	local sp = RL.buildM("c", { prow("Ana Smith", "Booty Bay"), prow("Bob Test", "booty  bay") })
	eq(sp[3], "Booty Bay", "one place in two spellings") eq(sp[6], "Bob Test:o:6000:5:1", "the same index")
	-- a pipe or semicolon in a place is cleaned out (W.Encode itself strips "|" from every field, so the list is joined by ";"); 
	eq(RL.buildM("c", { prow("Ana Smith", "Rat|chet") })[3], "Ratchet", "a pipe never goes into a place") eq(RL.buildM("c", { prow("Ana Smith", "Rat;chet") })[3], "Ratchet", "nor a semicolon")
	local wire = RL.buildM("c", { prow("Ana Smith", "Ratchet"), prow("Bob Test", "Orgrimmar") })
	local sp2 = c.W.Split(c.W.Encode("M", unpack(wire)))
	local back2 = {}
	for i = 3, #sp2 do back2[#back2 + 1] = sp2[i] end
	eq(RL.parseM(back2).rows[2].place, "Orgrimmar", "the places list survives W.Encode")
	local piped = RL.parseM({ "1", "c", "Ratchet|Orgrimmar", "", "Ana Smith:o:6000:5:1", "Bob Test:o:6000:5:1:2" })
	eq(piped.rows[2].place, "Orgrimmar", "a hand-built f3 with a pipe is read")
	-- the old call shape gives every row the place
	local old = RL.buildM("c", "Ratchet", { row("Ana Smith"), row("Bob Test") })
	eq(old[3], "Ratchet", "old shape: f3") eq(#old, 6, "and two rows")
	local ok2, took, used = RL.buildM("c", "Ratchet", { row("Ana Smith"), row("Bob Test") })
	eq(took, 2, "took") eq(used, 2, "used")
	T.clean(w)
end)

test("rings list codec places: f3 stays within 60 bytes and the message within 250; a bad index drops the row", function()
	local w, c, RL = codecWorld()
	local a, b, d = string.rep("a", 20), string.rep("b", 20), string.rep("c", 20)
	local f, took, used = RL.buildM("c", { prow("Ana Smith", a), prow("Bob Test", b), prow("Cy Ran", d), prow("Di Ana", a) })
	ok(#f[3] <= 60, "f3 at most 60 bytes (" .. #f[3] .. ")")
	eq(took, 2, "the third place does not fit in 60 bytes: its row waits for the next message")
	eq(used, 2, "used 2")
	local f2, took2 = RL.buildM("c", { prow("Ana Smith", a), prow("Bob Test", b), prow("Cy Ran", a) })
	eq(took2, 3, "the same two places: all three rows")
	local rows = {}
	for i = 1, 6 do rows[i] = prow("Averylongfirstname" .. string.char(96 + i) .. " Averylongsurname", string.rep(string.char(96 + i), 8), 99999999, 999, 1) end
	local g, tookL = RL.buildM("f", rows)
	local text = c.W.Encode("M", unpack(g))
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	ok(tookL >= 3 and tookL < 6, "long rows: fewer go in (" .. tookL .. ")")
	local parsed = RL.parseM(g)
	eq(#parsed.rows, tookL, "all of them read back") eq(parsed.rows[tookL].place, string.rep(string.char(96 + tookL), 8), "with their places")
	-- bad indexes
	local good = "Ana Smith:o:6000:5:1"
	local m = RL.parseM({ "1", "c", "Ratchet", "", good, "Bob Test:o:6000:5:1:2", "Cy Ran:o:6000:5:1:0", "Di Ana:o:6000:5:1:x", "Ed Cole:o:6000:5:1:1" })
	eq(#m.rows, 2, "the rows with a good index") eq(m.bad, 3, "three bad rows") eq(m.rows[2].place, "Ratchet", "index 1 is the first place")
	T.clean(w)
end)

test("rings list codec places: 10,000 random messages with places and indexes are read without an error", function()
	local w, c, RL = codecWorld()
	math.randomseed(777)
	local alphabet = { "a", "Z", "0", ":", ":", ";", "|", ";", " ", "~", "-", "'", "\0", "\255", "1", "2", "3", "9", "Ratchet", "Ana Smith" }
	local function junk(n)
		local out = {}
		for i = 1, math.random(0, n) do out[i] = alphabet[math.random(1, #alphabet)] end
		return table.concat(out)
	end
	local failures = 0
	for i = 1, 10000 do
		local fields = { tostring(math.random(0, 1)), ({ "f", "c", "s", "d" })[math.random(1, 4)], junk(40), junk(6) }
		for j = 1, math.random(0, 7) do
			local r = math.random(1, 3)
			fields[#fields + 1] = r == 1 and ("Ana Smith:o:6000:5:1:" .. math.random(0, 6)) or r == 2 and ("Bob Test:b:5500:40:0") or junk(30)
		end
		local okp, m = pcall(RL.parseM, fields)
		if not okp then failures = failures + 1
		elseif m then
			ok(#m.rows <= 6, "never more than six rows")
			for _, r in ipairs(m.rows) do
				if type(r.place) ~= "string" or #r.place > 32 or r.place:find("[|~;]") then failures = failures + 1 end
			end
		end
		local rows = {}
		for j = 1, math.random(0, 7) do rows[j] = prow(({ "Ana Smith", "Bob Test", "Cy Ran", "Di Ana", "Ed Cole", "Fay Moon", "Gus Bell" })[j], junk(40), math.random(4000, 7000), math.random(0, 2000), math.random(0, 1)) end
		local okb, f = pcall(RL.buildM, "c", rows)
		if not okb then failures = failures + 1
		elseif f then
			local back = RL.parseM(f)
			if not back or back.bad > 0 or #f[3] > 60 or #c.W.Encode("M", unpack(f)) > 250 then failures = failures + 1 end
		end
	end
	eq(failures, 0, "no error, and what is built is always read back whole")
	T.clean(w)
end)

local PLACES = { SPOT, "Orgrimmar", "Booty Bay", "Undercity" }

-- drivers at several places: counts[p] of them at PLACES[p]; returns the names by place
local function mixedRing(w, c, counts)
	local i, byPlace = 0, {}
	for p, n in ipairs(counts) do
		byPlace[p] = {}
		for _ = 1, n do
			i = i + 1
			member(w, c, dname(i), 6000 + i * 100, "open", PLACES[p])
			byPlace[p][#byPlace[p] + 1] = dname(i)
			w:advance(1)
		end
	end
	return byPlace
end

local function destOf(c, name)
	local d = c.W.drivers[c.W.Key(name)]
	return d and d.dest
end

-- every row of every list sits at the place the message says (the driver's own destination)
local function rowsAtTheirPlace(c, lists)
	for _, l in ipairs(lists) do
		for _, r in ipairs(l.m.rows) do
			if r.state ~= "g" then eq(destOf(c, r.name), r.place, r.name .. " is listed at her own place") end
		end
	end
end

local function allRows(lists)
	local out = {}
	for _, l in ipairs(lists) do for _, r in ipairs(l.m.rows) do out[#out + 1] = r end end
	return out
end

test("rings list places: a rider with no place picked gets 12 rows in two messages at once whatever their places; the rest follows as c, six a message", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	mixedRing(w, c, { 5, 4, 3, 2 })
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")
	w:advance(4)
	local f = listsTo(w, c, rname(1), "f")
	eq(#f, 2, "two first messages at once")
	eq(#f[1].m.rows, 6, "six rows: " .. f[1].text .. " /// " .. (f[2] and f[2].text or "")) eq(#f[2].m.rows, 6, "six rows")
	local places = {}
	for _, r in ipairs(allRows(f)) do places[r.place] = true end
	local n = 0
	for _ in pairs(places) do n = n + 1 end
	ok(n >= 2, "the twelve rows come from several places (" .. n .. ")")
	rowsAtTheirPlace(c, f)
	-- freshest first: the freshest twelve of the fourteen
	local names = rowNames(f)
	eq(names[1], dname(14), "the freshest first")
	w:advance(30)
	local c2 = listsTo(w, c, rname(1), "c")
	eq(#c2, 1, "the other two follow as one c message") eq(#c2[1].m.rows, 2, "two rows")
	rowsAtTheirPlace(c, c2)
	local seen, k = {}, 0
	for _, name in ipairs(rowNames(listsTo(w, c, rname(1)))) do
		if not seen[name] then seen[name] = true k = k + 1 end
	end
	eq(k, 14, "all fourteen drivers, each once")
	for _, l in ipairs(listsTo(w, c, rname(1))) do ok(#l.text <= 250, "within 250 bytes") end
	-- a place picked, in another spelling: that place only
	ask(w, c, rname(2), "orgrimmar", "l", "")
	w:advance(6)
	local g = listsTo(w, c, rname(2))
	eq(#g, 1, "one message") eq(#g[1].m.rows, 4, "the four of Orgrimmar") eq(g[1].m.place, PLACES[2], "its place, as the drivers write it")
	T.clean(w)
end)

test("rings list places: a change at place X goes to subscribers of X and of everything, with X in f3, and to nobody else", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local by = mixedRing(w, c, { 4, 3, 3 })
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), PLACES[2], "l", "")
	ask(w, c, rname(3), PLACES[3], "l", "")
	w:advance(40)
	local before = { #listsTo(w, c, rname(1), "c"), #listsTo(w, c, rname(2), "c"), #listsTo(w, c, rname(3), "c") }
	local orgDest = destOf(c, by[2][1])
	member(w, c, by[2][1], 9900, "open", PLACES[2])
	w:advance(6)
	local a1, a2, a3 = listsTo(w, c, rname(1), "c"), listsTo(w, c, rname(2), "c"), listsTo(w, c, rname(3), "c")
	eq(#a1, before[1] + 1, "the rider of everything gets it") eq(a1[#a1].m.rows[1].place, orgDest, "with the place") eq(a1[#a1].m.rows[1].price, 9900, "the new price")
	eq(#a2, before[2] + 1, "the rider of that place gets it") eq(a2[#a2].m.place, orgDest, "f3 is the place")
	eq(#a3, before[3], "the rider of another place does not")
	-- a driver closes at place 3
	local bbDest = destOf(c, by[3][1])
	w:inject(by[3][1], "X~1", "WHISPER", c)
	w:advance(6)
	local b1, b3 = listsTo(w, c, rname(1), "c"), listsTo(w, c, rname(3), "c")
	eq(b1[#b1].m.rows[1].place, bbDest, "the g row goes with its place") eq(b1[#b1].m.rows[1].state, "g", "a g row")
	eq(#b3, before[3] + 1, "the rider of that place gets it")
	eq(#listsTo(w, c, rname(2), "c"), before[2] + 1, "and the rider of Orgrimmar not")
	-- two places change at once: one message may hold both
	member(w, c, by[1][1], 9800, "open", PLACES[1])
	member(w, c, by[2][2], 9700, "open", PLACES[2])
	w:advance(10)
	local e1 = listsTo(w, c, rname(1), "c")
	local told = {}
	for i = #b1 + 1, #e1 do for _, r in ipairs(e1[i].m.rows) do told[r.name] = r.place end end
	eq(told[by[1][1]], destOf(c, by[1][1]), "the change at the first place is told with its place")
	eq(told[by[2][2]], destOf(c, by[2][2]), "and the one at the second")
	eq(#e1, #b1 + 1, "in one message")
	T.clean(w)
end)

test("rings list places: a second opinion is one message (two with no place asked), a driver's check one message of six rows, any places", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local by = mixedRing(w, c, { 5, 4, 3, 2 })
	w:advance(2)
	ask(w, c, rname(1), "", "s", "zz")
	w:advance(6)
	local s = listsTo(w, c, rname(1), "s")
	eq(#s, 2, "a second opinion with no place: two messages")
	eq(#s[1].m.rows, 6, "six rows") eq(#s[2].m.rows, 6, "and six")
	eq(table.concat(s[1].m.unknown, ","), "zz", "her unknown code goes in the first") eq(#s[2].m.unknown, 0, "and only there")
	rowsAtTheirPlace(c, s)
	w:advance(60)
	ask(w, c, rname(1), PLACES[3], "s", "")
	w:advance(6)
	local s2 = listsTo(w, c, rname(1), "s")
	eq(#s2, 3, "one more message") eq(#s2[3].m.rows, 3, "the three rows of the place asked") eq(s2[3].m.place, PLACES[3], "f3")
	local asker = by[4][2]
	ask(w, c, asker, "", "d", "")
	w:advance(6)
	local k = listsTo(w, c, asker, "d")
	eq(#k, 1, "one message") eq(#k[1].m.rows, 6, "six rows")
	rowsAtTheirPlace(c, k)
	for _, r in ipairs(k[1].m.rows) do eq(r.mark, 1, "first-hand") end
	T.clean(w)
end)

test("rings list places: a driver with an empty destination and a pulled row with an empty place go out with an empty place in f3", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	member(w, c, dname(1), 6100, "open", SPOT)
	member(w, c, dname(2), 6200, "open", "")
	w:advance(2)
	local own = destOf(c, dname(2))
	ask(w, c, rname(1), "", "l", "")
	w:advance(5)
	local f = listsTo(w, c, rname(1), "f")
	eq(#f, 1, "one message holds both") eq(#f[1].m.rows, 2, "two rows")
	rowsAtTheirPlace(c, f)
	local p = {}
	for _, r in ipairs(f[1].m.rows) do p[r.name] = r.place end
	eq(p[dname(1)], SPOT, "the first") eq(p[dname(2)], own, "the other with her own destination")
	local chk = untilCheck(w, c)
	w:inject(chk.to, mText(c, "d", "", { mrow("Zed Peer", "open", 6500, 4, 1) }), "WHISPER", c)
	w:advance(2)
	eq(RL.provisional()[1].place, "", "an empty place")
	ask(w, c, rname(2), "", "l", "")
	w:advance(6)
	local zed
	for _, r in ipairs(allRows(listsTo(w, c, rname(2)))) do if r.name == "Zed Peer" then zed = r end end
	ok(not zed, "2.6.5: by default a pulled row is not given to a rider")
	RL.K.PROV_TO_RIDERS = true -- the knob is still there: with it on, the codec must still carry the empty place
	ask(w, c, rname(3), "", "l", "")
	w:advance(6)
	for _, r in ipairs(allRows(listsTo(w, c, rname(3)))) do if r.name == "Zed Peer" then zed = r end end
	ok(zed, "with the knob on she is in a list") eq(zed.place, "", "with an empty place") eq(zed.mark, 0, "and mark 0")
	T.clean(w)
end)

test("rings list owed rows: what is owed is rebuilt when its message is built: a row that changed while the push waited is sent with its new price only", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	RL.K.SUB_KEEP = 250 -- (these riders never renew; real ones renew every 100 s, which this test is not about)
	ring(w, c, 20)
	w:advance(75) -- the free first minute is over: the budget is the limit now
	for i = 1, 12 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.2)
	end
	-- the last rider: wait until her two first messages are out and her owed rows have not gone yet
	local last = rname(12)
	for _ = 1, 600 do
		if #listsTo(w, c, last, "f") >= 2 then break end
		w:advance(0.5)
	end
	eq(#listsTo(w, c, last, "f"), 2, "her two first messages are out")
	eq(#listsTo(w, c, last, "c"), 0, "her owed rows have not gone yet")
	local got = {}
	for _, n in ipairs(rowNames(listsTo(w, c, last, "f"))) do got[n] = true end
	local owedName
	for i = 20, 1, -1 do if not got[dname(i)] then owedName = dname(i) break end end
	ok(owedName, "eight are still owed to her")
	member(w, c, owedName, 9000) -- her price changes while the push waits for its turn
	w:advance(60)
	local seen = {}
	for _, l in ipairs(listsTo(w, c, last, "c")) do
		for _, r in ipairs(l.m.rows) do if r.name == owedName then seen[#seen + 1] = r.price end end
	end
	local dump = {}
	for _, l in ipairs(listsTo(w, c, last, "c")) do
		local parts = {}
		for _, r in ipairs(l.m.rows) do parts[#parts + 1] = r.name .. "=" .. r.price end
		dump[#dump + 1] = table.concat(parts, ",")
	end
	ok(#seen >= 1, "she was told: " .. owedName .. " " .. table.concat(dump, " / ") .. " subs " .. RL.subscribers() .. " " .. tostring(RL.subscribed(c.W.Key(last))))
	local newSeen = false
	for _, p in ipairs(seen) do
		if p == 9000 then newSeen = true elseif newSeen then ok(false, "an old price after the new one") end
	end
	eq(seen[1], 9000, "and the first time is with the new price: " .. table.concat(seen, ","))
	T.clean(w)
end)

test("rings list lighthouse: a member who only moves to another place is news: told gone at the old place, with her new place at the new one and to everything; a renewal after a lost push repairs it", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local X, Y = SPOT, "Orgrimmar"
	for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100, "open", X) w:advance(1) end
	for i = 4, 5 do member(w, c, dname(i), 6000 + i * 100, "open", Y) w:advance(1) end
	w:advance(2)
	local mover = dname(2)
	ask(w, c, rname(1), X, "l", "") ask(w, c, rname(2), Y, "l", "") ask(w, c, rname(3), "", "l", "")
	w:advance(8)
	local function lastRow(rider)
		local last
		for _, l in ipairs(listsTo(w, c, rname(rider))) do
			for _, r in ipairs(l.m.rows) do if r.name == mover then last = r end end
		end
		return last
	end
	eq(lastRow(1) and lastRow(1).place, X, "the rider of X was given her at X")
	eq(lastRow(2), nil, "the rider of Y was not")
	eq(lastRow(3).place, X, "the rider of everything was given her at X")
	local oldCodes = {}
	for i = 1, 3 do oldCodes[#oldCodes + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, X) end
	local oldAll = table.concat(oldCodes) .. RL.code(c.W.Key(dname(4)), "open", 6400, Y) .. RL.code(c.W.Key(dname(5)), "open", 6500, Y)
	member(w, c, mover, 6200, "open", Y) -- the same state, the same price: only her destination changed
	w:advance(8)
	local r1, r2, r3 = lastRow(1), lastRow(2), lastRow(3)
	eq(r1.state, "g", "the rider of X is told she is gone") eq(r1.place, X, "at the place she was")
	eq(r2 and r2.state, "o", "the rider of Y is given her row") eq(r2.place, Y, "at the new place")
	eq(r3.state, "o", "the rider of everything is given her row") eq(r3.place, Y, "at the new place")
	-- the pushes were lost: both renew with the codes of what they held before
	local n1, n3 = #listsTo(w, c, rname(1)), #listsTo(w, c, rname(3))
	w:advance(15)
	ask(w, c, rname(1), X, "l", table.concat(oldCodes))
	ask(w, c, rname(3), "", "l", oldAll)
	w:advance(8)
	ok(#listsTo(w, c, rname(1)) > n1, "a renewal that still holds her at X is answered") eq(lastRow(1).state, "g", "with the g row again")
	ok(#listsTo(w, c, rname(3)) > n3, "a renewal that holds her at X is answered") eq(lastRow(3).place, Y, "with her row at Y")
	T.clean(w)
end)

test("rings list lighthouse: a renewal that spells the place another way refreshes the same subscription", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	for i = 1, 3 do member(w, c, dname(i), 6000 + i * 100, "open", "Orgrimmar") w:advance(1) end
	w:advance(2)
	ask(w, c, rname(1), "Orgrimmar", "l", "")
	w:advance(5)
	ask(w, c, rname(1), "orgrimmar!", "l", "") -- inside the gap: only a refresh
	w:advance(257) -- 262 s after the first question, 257 after the refresh (the keep is 260 s in 2.6.5)
	ok(RL.subscribed(c.W.Key(rname(1))), "still subscribed: the refresh counted")
	eq(RL.subscribers(), 1, "one subscriber")
	w:advance(10)
	ok(not RL.subscribed(c.W.Key(rname(1))), "and gone 260 s after the refresh")
	T.clean(w)
end)

test("rings list lighthouse: a renewal's answer sends a row she was told that has changed since before the rows never told to her", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 20)
	w:advance(75) -- the free first minute is over: the budget is the limit now
	for i = 1, 12 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.2)
	end
	local last = rname(12)
	for _ = 1, 600 do
		if #listsTo(w, c, last, "f") >= 2 then break end
		w:advance(0.5)
	end
	eq(#listsTo(w, c, last, "f"), 2, "her two first messages are out")
	eq(#listsTo(w, c, last, "c"), 0, "her owed rows wait for the budget")
	local told, codes = {}, {}
	for _, l in ipairs(listsTo(w, c, last, "f")) do
		for _, r in ipairs(l.m.rows) do told[#told + 1] = r.name codes[#codes + 1] = RL.code(r.key, r.state, r.price, r.place) end
	end
	eq(#told, 12, "she was told twelve rows")
	local changed = told[1]
	member(w, c, changed, 9000) -- a row she holds changes while its push waits
	w:advance(1.5)
	local before = #listsTo(w, c, last)
	w:advance(10) -- (a renewal inside the gap of her first question would only refresh)
	ask(w, c, last, "", "l", table.concat(codes))
	for _ = 1, 400 do
		if #listsTo(w, c, last) > before then break end
		w:advance(0.5)
	end
	local ls = listsTo(w, c, last)
	ok(#ls > before, "a message came after her renewal")
	local first = ls[before + 1]
	local at
	for i, r in ipairs(first.m.rows) do if r.name == changed then at = i end end
	eq(at, 1, "the row she holds with a new price is the first of the answer (the eight she never saw follow)")
	T.clean(w)
end)

test("rings list owed rows: a pulled row that bounced before its turn is not sent to a rider", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(75) -- the free first minute is over: the budget is the limit now, so a push waits for its turn
	for i = 1, 12 do
		member(w, c, dname(i), 6000 + i * 100) -- (the ring keeps talking)
	end
	member(w, c, dname(13), 6300) member(w, c, dname(14), 6400)
	local chk = untilCheck(w, c)
	RL.K.PROV_CHECK_AFTER = 100000 -- (my own check of her would bounce her too soon: the bounce here is the test's own)
	w:inject(chk.to, mText(c, "d", SPOT, { mrow("Pua Ghost", "open", 6000, 3, 1) }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 1, "a provisional row")
	-- twelve riders ask together: the last one's owed rows wait behind the others' answers
	for i = 1, 12 do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.2)
	end
	local last = rname(12)
	for _ = 1, 600 do
		if #listsTo(w, c, last, "f") >= 2 then break end
		w:advance(0.5)
	end
	local f = listsTo(w, c, last, "f")
	eq(#f, 2, "her two first messages are out")
	eq(#listsTo(w, c, last, "c"), 0, "nothing of her owed rows has been built yet")
	local inF = false
	for _, n in ipairs(rowNames(f)) do if n == "Pua Ghost" then inF = true end end
	eq(inF, false, "the pulled row sorts last: she is owed, not in the first twelve")
	eq(#rowNames(f), 12, "twelve rows went")
	-- her bounce comes before her turn
	c.W.Mod("Net.Base").fb.offlineUntil[c.W.Key("Pua Ghost")] = w.time + 600
	w:advance(90)
	for _, n in ipairs(rowNames(listsTo(w, c, last))) do ok(n ~= "Pua Ghost", "a bounced provisional row is never sent") end
	local k = 0
	for _, l in ipairs(listsTo(w, c, last, "c")) do k = k + #l.m.rows end
	eq(k, 2, "the other two owed rows were sent")
	T.clean(w)
end)

test("rings list check codes: the check carries the codes of my ring rows and of my provisional rows", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 5)
	local chk = untilCheck(w, c)
	w:inject(chk.to, mText(c, "d", SPOT, { mrow("Pua Ghost", "open", 6100, 3, 1), mrow("Quin Ghost", "open", 6200, 4, 1) }), "WHISPER", c)
	w:advance(1)
	eq(#RL.provisional(), 2, "two provisional rows")
	local f = RL.checkFields()
	local q = RL.parseQ({ "1", "", "", f[1], f[2], f[3] })
	eq(q.ask, "d", "a check")
	local want = {}
	for _, m in ipairs(c.W.Mod("Net.Rings").members()) do want[RL.code(m.key, m.state, m.price, m.place)] = true end
	for _, p in ipairs(RL.provisional()) do want[RL.code(p.key, p.state, p.price, p.place)] = true end
	local n = 0
	for code in pairs(want) do
		n = n + 1
		ok(q.codes[code], "the check holds the code " .. code)
	end
	ok(n >= 7, "five ring rows and two provisional ones (" .. n .. ")")
	-- only the 30 freshest are sent
	ring(w, c, 40)
	local f2 = RL.checkFields()
	local q2 = RL.parseQ({ "1", "", "", f2[1], f2[2], f2[3] })
	local cnt = 0
	for _ in pairs(q2.codes) do cnt = cnt + 1 end
	ok(cnt <= 30, "at most 30 codes (" .. cnt .. ")")
	T.clean(w)
end)

local TOWNS = { "Alpha Town", "Bravo Town", "Charlie Town", "Delta Town", "Echo Town", "Foxtrot Town", "Golf Town", "Hotel Town",
	"India Town", "Juliet Town", "Kilo Town", "Lima Town", "Mike Town", "November Town", "Oscar Town" }

-- nDrivers drivers over nPlaces places, nRiders riders ask for everything in the same minute (after the free first minute) and
-- renew every 100 s with the codes of their 30 freshest rows (the most recently told). The ring keeps talking (a driver's word
-- is stale after a while). Returns when every rider holds every row (nil when not within 900 s), the most whispers in any 60 s
-- window, the rows sent to riders in all and how many of them were sent to a rider who already held them.
local function spread(nDrivers, nPlaces, nRiders, lose)
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local RB = c.W.Mod("Net.RingBudget")
	local function talk()
		for i = 1, nDrivers do member(w, c, dname(i), 6000 + i * 10, "open", TOWNS[(i - 1) % nPlaces + 1]) end
	end
	talk()
	w:advance(75) -- the free first minute after opening is over
	talk()
	local have, upto, seq, sent, again = {}, 0, 0, 0, 0
	for i = 1, nRiders do have[rname(i):lower()] = { names = {}, at = {}, code = {}, n = 0 } end
	local function absorb()
		local list = w:messages("M", c.player.name, "WHISPER")
		for idx = upto + 1, #list do
			local e = list[idx]
			local h = e.target and have[e.target:lower()]
			if h then
				h.msgs = (h.msgs or 0) + 1
			end
			if h and lose and lose(e.target, h.msgs) then h = nil end -- this message never reached her
			if h then
				local kind, _, f = c.W.Decode(e.text)
				local m = kind == "M" and RL.parseM(f) or nil
				for _, r in ipairs(m and m.rows or {}) do
					if r.state ~= "g" then
						seq = seq + 1
						sent = sent + 1
						if h.names[r.name] then again = again + 1 else h.names[r.name] = true h.n = h.n + 1 end
						h.at[r.key], h.code[r.key] = seq, RL.code(r.key, r.state, r.price, r.place)
					end
				end
			end
		end
		upto = #list
	end
	local function codesOfRider(i)
		local h, keys = have[rname(i):lower()], {}
		for key in pairs(h.at) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b) return h.at[a] > h.at[b] end)
		local out = {}
		for j = 1, math.min(30, #keys) do out[j] = h.code[keys[j]] end
		return table.concat(out)
	end
	local t0 = w.time
	for i = 1, nRiders do
		ask(w, c, rname(i), "", "l", "")
		w:advance(0.5)
	end
	local fullAt
	local renew = t0 + 100 -- a rider renews at 100 s: her subscription lasts 250 s, so one lost renewal is survived
	for step = 1, 180 do
		w:advance(5)
		absorb()
		if step % 8 == 0 then talk() end
		if w.time >= renew then
			renew = renew + 100
			for i = 1, nRiders do ask(w, c, rname(i), "", "l", codesOfRider(i)) end
		end
		local all = true
		for i = 1, nRiders do
			if have[rname(i):lower()].n < nDrivers then all = false break end
		end
		if all then fullAt = w.time - t0 break end
	end
	local dist = {}
	for i = 1, nRiders do dist[#dist + 1] = have[rname(i):lower()].n end
	local ride = { R = true, A = true, N = true, C = true, S = true, T = true, P = true, B = true, G = true, V = true, L = true, Y = true, J = true }
	local times = {}
	for _, e in ipairs(w.addonLog) do
		if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and not ride[e.text:match("^([^~]*)")] then times[#times + 1] = e.at end
	end
	table.sort(times)
	local worst = 0
	for i, at in ipairs(times) do
		if at >= t0 - 1 then
			local n = 0
			for j = i, #times do
				if times[j] < at + 60 then n = n + 1 else break end
			end
			worst = math.max(worst, n)
		end
	end
	local dropped = RB.stats().dropped
	T.clean(w)
	return { fullAt = fullAt, worst = worst, sent = sent, again = again, held = table.concat(dist, " "), dropped = dropped }
end

test("rings list budget: 30 drivers over 15 places, 20 riders ask for everything in the same minute: all of them hold all 30 rows in time, never more than 30 whispers in a minute", function()
	local r = spread(30, 15, 20)
	ok(r.fullAt, "every rider holds all 30 rows: " .. r.held)
	-- the floor is 20 riders x (my D + 2 first messages + 3 more of 6 rows) = 120 whispers at 30 a minute = 240 s
	ok(r.fullAt and r.fullAt <= 420, "all 20 riders hold all 30 rows within 420 s (" .. tostring(r.fullAt) .. ")")
	ok(r.worst <= 30, "in no 60 s window more than 30: " .. r.worst)
	eq(r.dropped, 0, "nothing was dropped")
end)

-- A ring of 39 members is "everybody" (it narrows to my place at Net.Rings K.RING_MAX, 64 since 2.6.5; 40 when this was written).
test("rings list budget: a ring of 39 (more rows than the 30 codes a rider can send), 20 riders: never more than 30 a minute, every rider holds all 39, rows beyond her 30 codes come again only every other renewal", function()
	local r = spread(39, 13, 20)
	ok(r.fullAt, "every rider holds all 39 rows: " .. r.held)
	-- the floor is 20 x (my D + 2 + 4 messages of 6 rows) = 140 whispers = 280 s; measured 630 s (rows beyond her 30 codes are
	-- trusted for one renewal only, so they come again every other renewal, behind the rows never told: 837 rows sent for 780 needed, 57 sent again)
	ok(r.fullAt and r.fullAt <= 700, "all 20 riders hold all 39 rows within 700 s (" .. tostring(r.fullAt) .. ")")
	ok(r.worst <= 30, "in no 60 s window more than 30: " .. r.worst)
	eq(r.dropped, 0, "nothing was dropped")
	-- a row beyond her 30 codes is trusted for one renewal only, so it comes again every other renewal: a bounded cost
	ok(r.again <= 150, "rows sent again to a rider who held them: bounded (measured 57 of 837) (" .. r.again .. ")")
	eq(r.sent - r.again, 39 * 20, "each rider got each row")
end)

test("rings list budget: one M to a rider is lost in a ring of 39 (the driver noted the rows as told): she holds all 39 again within two renewals", function()
	local lost = 0
	local r = spread(39, 13, 20, function(target, n)
		if target:lower() == rname(3):lower() and n == 4 then lost = lost + 1 return true end
		if target:lower() == rname(7):lower() and n == 7 then lost = lost + 1 return true end
		return false
	end)
	eq(lost, 2, "two messages were lost")
	ok(r.fullAt, "every rider holds all 39 rows in the end: " .. r.held)
	ok(r.fullAt and r.fullAt <= 860, "within 860 s, about two renewals after the plain run of 630 s (measured 800) (" .. tostring(r.fullAt) .. ")")
	ok(r.worst <= 30, "in no 60 s window more than 30: " .. r.worst)
end)

test("rings list lighthouse: a question with EMPTY codes means she holds nothing: what I noted is forgotten and everything is sent again", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")
	w:advance(30)
	eq(#rowNames(listsTo(w, c, rname(1))), 14, "she holds all 14")
	local all = {}
	for i = 1, 14 do all[#all + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, SPOT) end
	ask(w, c, rname(1), "", "l", table.concat(all))
	w:advance(20)
	eq(#rowNames(listsTo(w, c, rname(1))), 14, "a renewal that holds everything: nothing more")
	ask(w, c, rname(1), "", "l", "") -- she reloaded, or dropped what she was told
	w:advance(30)
	eq(#rowNames(listsTo(w, c, rname(1))), 28, "everything again")
	T.clean(w)
end)

test("rings list lighthouse: a rider whose codes show a member (she heard her on the channel) is told when that member closes", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	w:advance(2)
	local all = {}
	for i = 1, 3 do all[#all + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100, SPOT) end
	ask(w, c, rname(1), "", "l", table.concat(all)) -- she holds all three already: I tell her nothing, so I never told her
	w:advance(8)
	eq(#rowNames(listsTo(w, c, rname(1))), 0, "nothing to tell her yet")
	w:inject(dname(2), "X~1", "WHISPER", c) -- a member closes
	w:advance(8)
	local g
	for _, l in ipairs(listsTo(w, c, rname(1), "c")) do
		for _, r in ipairs(l.m.rows) do if r.name == dname(2) then g = r end end
	end
	ok(g, "she is told") eq(g and g.state, "g", "with a g row")
	T.clean(w)
end)

test("rings list lighthouse: a g row for a driver who moved away goes only to a rider I told about her (or whose codes show her)", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local X, Y = SPOT, "Orgrimmar"
	ring(w, c, 20)
	w:advance(75) -- the free first minute is over: the budget is the limit now
	for i = 1, 12 do ask(w, c, rname(i), X, "l", "") w:advance(0.2) end
	local last = rname(12)
	for _ = 1, 600 do
		if #listsTo(w, c, last, "f") >= 2 then break end
		w:advance(0.5)
	end
	eq(#listsTo(w, c, last, "f"), 2, "her two first messages are out")
	eq(#listsTo(w, c, last, "c"), 0, "her owed rows wait for the budget")
	-- a driver opens at X and moves to Y while the push to her waits: I never told her about her
	member(w, c, dname(30), 6300, "open", X)
	w:advance(1.5)
	member(w, c, dname(30), 6300, "open", Y)
	w:advance(1.5)
	w:advance(120)
	for _, n in ipairs(rowNames(listsTo(w, c, last))) do ok(n ~= dname(30), "nothing about a driver she was never told about") end
	T.clean(w)
end)

test("rings list lighthouse: a renewal 120 s and 132 s after the question still finds the subscription, and the rider gets the g for a member who closed in between", function()
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	ask(w, c, rname(1), "", "l", "")
	local t0 = w.time
	w:advance(8)
	ok(#listsTo(w, c, rname(1), "f") >= 1, "a first list")
	local function keepAlive(untilAt)
		while w.time < untilAt do
			member(w, c, dname(1), 6100) member(w, c, dname(2), 6200) member(w, c, dname(3), 6300)
			w:advance(math.min(20, untilAt - w.time))
		end
	end
	member(w, c, dname(2), 6200)
	keepAlive(t0 + 120)
	ask(w, c, rname(1), "", "l", "") -- renewed at 120 s (the rider renews every 100 to 110 s, then waits for the answer)
	keepAlive(t0 + 120 + 128)
	ok(RL.subscribed(c.W.Key(rname(1))), "still subscribed 128 s after the renewal at 120 s")
	local closedAt = w.time
	w:inject(dname(2), "X~1", "WHISPER", c) -- a member closes, after the old 125 s keep had run out
	w:advance(4)
	ask(w, c, rname(1), "", "l", "") -- the next renewal, 132 s after the last
	w:advance(8)
	local g = false
	for _, l in ipairs(listsTo(w, c, rname(1))) do
		if l.at >= closedAt then
			for _, r in ipairs(l.m.rows) do if r.name == dname(2) and r.state == "g" then g = true end end
		end
	end
	ok(g, "the rider is told the member closed")
	T.clean(w)
end)

test("rings list budget: at the cap with list work waiting, plain answers do not take every slot that frees (only the real last slot of a minute)", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local RB = c.W.Mod("Net.RingBudget")
	ring(w, c, 20)
	w:advance(75) -- the free first minute is over
	for i = 1, 20 do ask(w, c, rname(i), "", "l", "") w:advance(0.5) end
	local price = 7000
	local function churn(secs)
		for _ = 1, secs do
			for _ = 1, 3 do
				price = price + 10
				member(w, c, dname(price % 20 + 1), price)
			end
			w:advance(1)
		end
	end
	for _ = 1, 300 do
		local all = true
		for i = 1, 20 do if dTo(w, c, rname(i)) < 1 then all = false break end end
		if all then break end
		churn(1)
	end
	churn(90) -- a steady state at the cap: a slot frees each time the oldest send of the minute ages out
	-- a crowd of plain askers, one every 2 s, while the list work keeps coming
	local askers = {}
	local from = #w.addonLog
	for i = 1, 30 do
		local n = "Plain Ask" .. string.char(96 + ((i - 1) % 26) + 1) .. string.char(96 + math.floor((i - 1) / 26) + 1)
		askers[n:lower()] = true
		ask(w, c, n, "", nil, nil, true)
		churn(2)
	end
	local plain, list = 0, 0
	for i = from + 1, #w.addonLog do
		local e = w.addonLog[i]
		if e.from == c.player.name and e.chatType == "WHISPER" and e.result == 0 and e.target then
			if askers[e.target:lower()] then plain = plain + 1
			elseif e.text:match("^M~") then list = list + 1 end
		end
	end
	ok(list > 0, "list work went: " .. list)
	-- (the 2.6.4 rule: after LONG_RUN list sends in a row one plain answer goes; with lists always waiting, plain answers are a
	-- small share; were every freed slot given to them, nearly all sends in this minute would be theirs)
	ok(plain <= list, "plain answers do not crowd out the lists at the cap: plain " .. plain .. ", lists " .. list)
	T.clean(w)
end)

test("rings list budget: 20 subscribers and a ring that never stops changing fill the budget with list work; a plain asker still gets my D within 30 s", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	local RB = c.W.Mod("Net.RingBudget")
	ring(w, c, 20)
	w:advance(75) -- the free first minute is over
	for i = 1, 20 do ask(w, c, rname(i), "", "l", "") w:advance(0.5) end
	local price = 7000
	local function churn(secs)
		for _ = 1, secs do
			for _ = 1, 3 do
				price = price + 10
				member(w, c, dname(price % 20 + 1), price)
			end
			w:advance(1)
		end
	end
	-- (their own D answers go first: wait until each rider has hers, so only list work is left)
	for _ = 1, 300 do
		local all = true
		for i = 1, 20 do if dTo(w, c, rname(i)) < 1 then all = false break end end
		if all then break end
		churn(1)
	end
	churn(60)
	-- (a sample at one instant: the one slot that may be left is already taken by a whisper waiting for its turn at the outbox's pace)
	ok(RB.room() <= 1 and RB.stats().staged > 0, "the budget is full of list work")
	local asker = "Plain Asker"
	ask(w, c, asker, "", nil, nil, true)
	local at = w.time
	local got
	for _ = 1, 120 do
		churn(1)
		if dTo(w, c, asker) >= 1 then got = w.time - at break end
	end
	-- (the rule: after 10 ring or list sends in a row while a plain answer waits, one plain answer goes: about 11 sends at 30 a
	-- minute, 22 s; 30 s leaves room for her K, which goes before the D)
	ok(got ~= nil and got <= 30, "a plain asker gets my D within 30 s (" .. tostring(got) .. ")")
	T.clean(w)
end)
