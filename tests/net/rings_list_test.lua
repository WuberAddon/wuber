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
