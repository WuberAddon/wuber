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
	eq(RL.code("anita lift", "o", 5000), "vh", "a fixed vector")
	eq(RL.code("anita lift", "o", 6000), "lq", "a fixed vector, other price")
	eq(RL.code("anita lift", "b", 5000), "1c", "a fixed vector, other state")
	eq(RL.code("bob test", "g", 0), "0n", "a fixed vector, a gone row")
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
	eq(RL.codesOf({ { name = "Anita Lift", state = "o", price = 5000 } })[1], "vh", "codesOf uses the same code")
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
	eq(RL.decodeRow("Anita Lift:o:6000:1:1:1"), nil, "six parts")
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
	eq(RL.parseM({ "1", "c", string.rep("Ratchet ", 20), "", good }).place, "Ratchet Ratchet Ratchet Ratchet", "a long place is cleaned and cut to 32")
	eq(RL.parseM({ "1", "c", "Rat|chet~!", "", good }).place, "Ratchet", "a place is cleaned like a D's")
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
	local off = R.driver(w, T.ANITA, { netOnly = true, rewrite = R.keep })
	local first = R.driver(w, T.BOB, { netOnly = true, rewrite = R.on })
	local both = R.driver(w, T.ANA, { netOnly = true, rewrite = R.onLists })
	T.settle(w)
	w:advance(3)
	ok(not known(off), "both switches off: M is an unknown kind")
	ok(not known(first), "only the first switch: M is an unknown kind")
	ok(known(both), "both switches on: M is a kind")
	ok(both.W.Mod("Net.RingList").on(), "Mod.on() is both")
	ok(not first.W.Mod("Net.RingList").on(), "Mod.on() is false with the first switch only")
	eq(both.W.RINGS_LISTS_ON, true, "the second switch is in Core.Base") eq(off.W.RINGS_LISTS_ON, false, "and false as shipped")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The lighthouse: an open driver gives her ring's list (Net.Inbox hook, Net.RingBudget)
---------------------------------------------------------------------------

local SPOT = "Ratchet"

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
	if c.W.RINGS_ON then c.W.Mod("Net.Rings").K.MIN_VER = c.W.VERSION end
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
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")
	w:advance(6)
	eq(dTo(w, c, rname(1)), 1, "my own D went to her, as today")
	local ls = listsTo(w, c, rname(1))
	ok(#ls >= 1 and #ls <= 2, "one or two lists (" .. #ls .. ")")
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
	eq(RL.stats().rows, 12, "the stats count the rows")
	T.clean(w)
end)

test("rings list lighthouse: a renewal sends only the rows she lacks; with every code matching nothing but my D", function()
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	local rows = {}
	for i = 1, 14 do rows[#rows + 1] = { name = dname(i), state = "open", price = 6000 + i * 100 } end
	local function codesOf(from, to)
		local list = {}
		for i = from, to do list[#list + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100) end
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
	local w = T.newWorld({ seed = 5 })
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
	local w = T.newWorld({ seed = 5 })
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
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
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
	eq(dTo(w, c, rname(2)), 1, "my D, as today")
	-- my own place: a list
	ask(w, c, rname(3), SPOT, "l", "")
	w:advance(8)
	eq(#rowNames(listsTo(w, c, rname(3))), 12, "my place: a first list of twelve")
	eq(RL.subscribers(), 1, "and a subscriber")
	T.clean(w)
end)

test("rings list lighthouse: subscriptions end after 150 s, and when the rider books or I stop driving", function()
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
	ring(w, c, 3)
	ask(w, c, rname(1), "", "l", "")
	ask(w, c, rname(2), "", "l", "")
	ask(w, c, rname(3), "", "l", "")
	w:advance(5)
	eq(RL.subscribers(), 3, "three subscribers")
	-- 1 renews, 2 does not, 3 books elsewhere
	w:advance(100)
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
	w:advance(50)
	eq(RL.subscribers(), 1, "the one who did not renew: gone 150 s after her question")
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

test("rings list lighthouse: a second opinion: the rows she lacks and her codes that match nothing; one a minute per sender; no subscription", function()
	local w = T.newWorld({ seed = 5 })
	local c, RL = lighthouse(w)
	ring(w, c, 8)
	w:advance(2)
	local mine = RL.code(c.W.Key(dname(1)), "open", 6100)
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
	for i = 1, 8 do all[#all + 1] = RL.code(c.W.Key(dname(i)), "open", 6000 + i * 100) end
	w:advance(61)
	ask(w, c, rname(3), SPOT, "s", table.concat(all))
	w:advance(6)
	eq(#listsTo(w, c, rname(3), "s"), 0, "nothing lacking and nothing unknown: no message")
	T.clean(w)
end)
