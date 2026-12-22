-- Leylines 2.6.5: the packed list (kind Z of Net.RingList). One whisper holds up to 12 drivers instead of 6, so a busy
-- lighthouse spends fewer whispers on a list. The 2.6.4 messages M and Q are frozen; Z is a new kind beside them.
--   The codec: fixed rows, round trips, every limit, the worst case in bytes, garbage.
--   The gate, driver side: a question without field 7 (2.6.4, or older) is answered with M exactly as before; a question whose
--     field 7 says 2.6.5 or newer with Z; a driver's check always with M.
--   The gate, rider side: a driver whose own D showed 2.6.4 gets the question byte for byte as 2.6.4 sends it; a rider of an
--     old home still works; a rider below 2.6.5 never adds the field.
--   Trust: the same rows by M and by Z leave the rider and Net.RingTrust in the same state.
--   (A mixed realm, 2.6.4 as released beside 2.6.5, is proven in rings_c_mixed_test: no Z ever goes to a 2.6.4 client.)
-- Clients here run at a stated version (opts.version) with the version floors as built, and with opts.packed (tests/lib/rings.lua:
-- every other ring test pins the lists to M, so it tests the frozen format at any version).
-- WUBER_LIST_SEED=n runs the whole file with another seed (a sweep before a push: the hosted runners draw other numbers).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local SEED = tonumber(os.getenv("WUBER_LIST_SEED")) or 5
local SPOT, FAR = "Ratchet", "Orgrimmar"
local NEW, OLD = "2.6.5", "2.6.4"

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

local function row(name, state, price, age, mark, place)
	return { name = name, state = state or "o", price = price or 6000, age = age or 10, mark = mark == nil and 1 or mark, place = place }
end

-- one client of the stated version with both switches and the packed list on, and its RingList module
local function codecWorld()
	local w = T.newWorld({ seed = 7 })
	local c = R.driver(w, T.ANITA, { netOnly = true, rewrite = R.onLists, version = NEW, packed = true })
	local RL = c.W.Mod("Net.RingList")
	RL.ensure()
	return w, c, RL
end

-- the fields of a parsed row that an M and a Z must agree on
local function rowText(r)
	return table.concat({ r.name, r.key, r.state, tostring(r.price), tostring(r.age), tostring(r.mark), tostring(r.index), tostring(r.place) }, "|")
end

---------------------------------------------------------------------------
-- The codec
---------------------------------------------------------------------------

test("rings packed: a packed row has fixed bytes, round trips, and holds every limit of an M row", function()
	local w, c, RL = codecWorld()
	eq(RL.K.PACKED_ROWS, 12, "twelve rows a message") eq(RL.K.PACKED_MIN_VER, NEW, "the gate is 2.6.5") eq(RL.K.MAX_ROWS, 6, "an M keeps six")
	local enc, after = RL.packRow(row("Anita Lift", "o", 50000, 1, 1), 1, nil)
	eq(enc, "P101D0SAnita Lift", "the row as sent (open, first-hand, place 1, 1 s, 50000 copper)")
	eq(after, 50000, "its price is what the next row may leave out")
	eq((RL.packRow(row("Bob Test", "o", 50000, 3, 1), 1, 50000)), "1103Bob Test", "the same price again is left out")
	eq((RL.packRow(row("Bob Test", "paused", 5000, 999, 0), 12, nil)), "SCG71IeBob Test", "paused, told, place 12, 999 s, 5000 copper")
	local g, afterG = RL.packRow(row("Bob Test", "g", 7777, 3, 1), 1, 6000)
	eq(g, "7103Bob Test", "a g row carries no price, whatever the sender gave")
	eq(afterG, 6000, "and is not 'the row before' for the price")
	eq((RL.packRow(row("Anita Lift", "o", 99999999, 10, 1), 1, nil)), "f10A6laZDAnita Lift", "the highest price is five digits")
	eq(#RL.packRow(row("Anita Lift", "o", 50000, 1, 1), 1, nil) - #"Anita Lift", 7, "seven bytes beside the name here")
	eq(#RL.encodeRow(row("Anita Lift", "o", 50000, 1, 1)) - #"Anita Lift", 12, "the M row: twelve")
	-- round trips: every state, mark, some ages, prices and places
	local n = 0
	for _, state in ipairs({ "o", "b", "p", "g" }) do
		for mark = 0, 1 do
			for _, age in ipairs({ 0, 1, 61, 62, 999, 5000 }) do
				for _, price in ipairs({ 5000, 6000, 50000, 238328, 99999999 }) do
					for _, index in ipairs({ 1, 2, 61 }) do
						local text = RL.packRow(row("Anita Lift", state, price, age, mark), index, nil)
						local back = RL.unpackRow(text, nil)
						ok(back, "read back: " .. tostring(text))
						if back then
							n = n + 1
							eq(rowText(back), table.concat({ "Anita Lift", "anita lift", state, tostring(state == "g" and 0 or price),
								tostring(math.min(age, 999)), tostring(mark), tostring(index), "nil" }, "|"), "the row read is the row sent: " .. text)
							ok(not text:sub(1, #text - #"Anita Lift"):find("[^0-9A-Za-z]"), "letters and digits only before the name: " .. text)
						end
					end
				end
			end
		end
	end
	eq(n, 4 * 2 * 6 * 5 * 3, "every combination came back")
	-- the price of the row before
	local second = RL.packRow(row("Bob Test", "b", 6000, 5, 1), 1, 6000)
	local back, _, nextPrice = RL.unpackRow(second, 6000)
	eq(back and back.price, 6000, "a row with no price takes the price of the row before") eq(nextPrice, 6000, "and passes it on")
	eq(RL.unpackRow(second, nil), nil, "with no row before it, it is bad")
	eq(select(3, RL.unpackRow("P101D0SAnita", nil)), 50000, "a row with a bad name still gives its price to the next")
	eq(select(3, RL.unpackRow("~101D0SAnita Lift", 6000)), nil, "a row whose first characters cannot be read gives none")
	-- nothing is trusted
	eq(RL.unpackRow("", nil), nil, "empty") eq(RL.unpackRow(nil, nil), nil, "nil") eq(RL.unpackRow(5, nil), nil, "a number")
	eq(RL.unpackRow("P101", nil), nil, "too short")
	eq(RL.unpackRow("u101D0SAnita Lift", nil), nil, "a first character above 55")
	eq(RL.unpackRow("-101D0SAnita Lift", nil), nil, "a first character that is no digit")
	eq(RL.unpackRow("P001D0SAnita Lift", nil), nil, "place 0")
	eq(RL.unpackRow("P1-1D0SAnita Lift", nil), nil, "a bad age")
	eq(RL.unpackRow("H1010AAnita Lift", nil), nil, "a price that starts with 0")
	eq(RL.unpackRow("91015Anita Lift", nil), nil, "a price below the lowest fare")
	eq(RL.unpackRow("f101zzzzzAnita Lift", nil), nil, "a price above the highest")
	ok(RL.unpackRow("P1011IeAnita Lift", nil), "the lowest fare")
	ok(RL.unpackRow("f1016laZDAnita Lift", nil), "the highest price")
	eq(RL.unpackRow("F1031Bob Test", nil), nil, "a g row with a price")
	eq(RL.unpackRow("P101D0SAnita", nil), nil, "a name that is not a whisper name (one word)")
	eq(RL.unpackRow("P101D0SAni4a Lift", nil), nil, "a digit in a name")
	eq(RL.unpackRow("P101D0S" .. string.rep("a", 41) .. " Lift", nil), nil, "a name over 40 bytes")
	eq(RL.unpackRow("P1fz1IeAnita Lift", nil).age, 999, "an age above 999 is capped")
	-- sending: the rows an M refuses are refused
	eq(RL.packRow(row("No", "o", 6000), 1, nil), nil, "a bad name")
	eq(RL.packRow(row("Anita Lift", "z", 6000), 1, nil), nil, "a bad state")
	eq(RL.packRow(row("Anita Lift", "o", 4999), 1, nil), nil, "below the lowest fare")
	eq(RL.packRow(row("Anita Lift", "o", 100000000), 1, nil), nil, "above the highest price")
	eq(RL.packRow(row("Anita Lift", "o", 6000.5), 1, nil), nil, "a fraction")
	eq(RL.packRow(row("Anita Lift", "o", 6000), 0, nil), nil, "place 0") eq(RL.packRow(row("Anita Lift", "o", 6000), 62, nil), nil, "place 62")
	eq(RL.packRow(nil, 1, nil), nil, "nil")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed: a Z is built within 250 bytes and 12 rows, read back whole, and reads as the M of the same rows", function()
	local w, c, RL = codecWorld()
	local rows = {}
	for i = 1, 20 do rows[i] = row("Driver" .. alpha(i) .. " Test", "o", 5000, i, 1, SPOT) end
	local f, took, used = RL.buildZ("f", rows)
	eq(took, 12, "twelve rows of typical names fit") eq(used, 12, "twelve entries used up") eq(#f, 4 + 12, "four header fields and twelve rows")
	local text = c.W.Encode("Z", unpack(f))
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	eq(text, "Z~" .. c.W.PROTO .. "~" .. table.concat(f, "~"), "the encoder shortened nothing")
	eq(f[2], "f", "f2 is what") eq(f[3], "#07", "f3 is the place, by its code (2.6.5: a place of W.PLACES)") eq(f[4], "", "f4 is empty except for a second opinion")
	local _, tookM = RL.buildM("f", rows)
	eq(tookM, 6, "the M of the same rows holds six")
	local kind, _, fields = c.W.Decode(text)
	eq(kind, "Z", "Z is a kind this client reads")
	local back = RL.parseZ(fields)
	eq(back.what, "f", "what") eq(back.place, SPOT, "place") eq(#back.rows, 12, "rows") eq(back.bad, 0, "none bad")
	eq(back.rows[3].name, "Driverc Test", "a row's name") eq(back.rows[3].price, 5000, "a row's price") eq(back.rows[3].age, 3, "a row's age")
	-- the same rows by M and by Z: one table
	local mixed = { row("Ana Smith", "o", 6000, 1, 1, SPOT), row("Bea Jones", "b", 6000, 20, 0, FAR), row("Cal Stone", "g", 0, 3, 1, SPOT),
		row("Dee Marsh", "p", 75000, 999, 1, ""), row("Eve O'Neil", "o", 75000, 0, 0, FAR), row("Fay Lind-Holm", "o", 5000, 61, 1, "Booty Bay") }
	local fm, fz = RL.buildM("c", mixed), RL.buildZ("c", mixed)
	local pm = RL.parseM(select(3, c.W.Decode(c.W.Encode("M", unpack(fm)))))
	local pz = RL.parseZ(select(3, c.W.Decode(c.W.Encode("Z", unpack(fz)))))
	eq(#pm.rows, 6, "six rows by M") eq(R.digest(pz), R.digest(pm), "the Z reads as the very table the M reads as")
	eq(fz[3], "#07;#02;;#0O", "the places field is the M's, places of W.PLACES by their codes") eq(fm[3], "Ratchet;Orgrimmar;;Booty Bay", "the M's as before")
	ok(#c.W.Encode("Z", unpack(fz)) < #c.W.Encode("M", unpack(fm)), "in fewer bytes")
	-- a second opinion: the unknown codes in field 4, as in an M
	local s = RL.buildZ("s", { row("Ana Smith", "o", 6000, 1, 1, SPOT) }, { "aa", "bb", "zz" })
	eq(s[4], "aabbzz", "the asker's codes that match nothing") eq(RL.parseZ(s).unknown[3], "zz", "read back")
	eq(RL.buildZ("c", {}, { "aa" })[4], "", "codes only travel in a second opinion")
	-- a driver's check is never packed; an unknown what is not built
	eq(RL.buildZ("d", mixed), nil, "no packed answer to a driver's check") eq(RL.buildZ("x", mixed), nil, "an unknown what is not built")
	local e = RL.buildZ("f", {}, nil, SPOT)
	eq(#e, 4, "no rows: still a message") eq(e[3], "#07", "with the place asked") eq(#RL.parseZ(e).rows, 0, "read as no rows")
	-- a row that cannot be encoded is skipped, and counted as used
	local _, took3, used3 = RL.buildZ("c", { row("Bad", "o", 6000), row("Ana Smith", "o", 6000), row("Zed Peer", "o", 3) })
	eq(took3, 1, "only the good row goes") eq(used3, 3, "all three entries used up")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed: the worst case stays within 250 bytes: 40-byte two-part names, the highest prices, full place and code fields", function()
	local w, c, RL = codecWorld()
	local function longName(i, bytes, wide)
		-- "First Surname" of exactly that many bytes; wide: two-byte letters
		local first = "A" .. alpha(i)
		local unit = wide and "\195\169" or "x"
		local rest = bytes - #first - 1
		local sur = "S" .. string.rep(unit, math.floor((rest - 1) / #unit))
		first = first .. string.rep("y", bytes - #first - 1 - #sur)
		return first .. " " .. sur
	end
	local codes = {}
	for i = 1, 40 do codes[i] = RL.code("k" .. i, "o", 5000) end
	local worst, least, shapes = 0, 99, 0
	for _, bytes in ipairs({ 5, 12, 20, 33, 40 }) do
		for _, wide in ipairs({ false, true }) do
			for _, nPlaces in ipairs({ 1, 2, 5, 12 }) do
				for _, placeLen in ipairs({ 0, 7, 32 }) do
					for _, what in ipairs({ "f", "s" }) do
						for _, samePrice in ipairs({ true, false }) do
							local rows = {}
							for i = 1, 16 do
								local place = placeLen == 0 and "" or (string.rep("p", placeLen - 2) .. alpha((i - 1) % nPlaces + 1) .. "q")
								rows[i] = row(longName(i, bytes, wide), ({ "o", "b", "p" })[i % 3 + 1], samePrice and 99999999 or 99999999 - i, 999, i % 2, place)
							end
							local name1 = rows[1].name
							ok(#name1 == bytes or (wide and #name1 == bytes - 1), "the name is " .. bytes .. " bytes: " .. #name1)
							local f, took, used = RL.buildZ(what, rows, what == "s" and codes or nil)
							local text = c.W.Encode("Z", unpack(f))
							shapes = shapes + 1
							if #text > worst then worst = #text end
							if took < least then least = took end
							ok(#text <= 250, "at most 250 bytes: " .. #text)
							eq(text, "Z~" .. c.W.PROTO .. "~" .. table.concat(f, "~"), "the encoder shortened nothing")
							for i, field in ipairs(f) do ok(#field <= 60, "field " .. i .. " is at most 60 bytes: " .. #field) end
							ok(took >= 1 and took <= 12, "between 1 and 12 rows: " .. took) eq(used, took, "no row skipped")
							local kind, _, fields = c.W.Decode(text)
							local m = kind == "Z" and RL.parseZ(fields)
							ok(m and m.bad == 0 and #m.rows == took, "read back whole")
							for i = 1, took do
								if m and m.rows[i] then
									eq(m.rows[i].name, rows[i].name, "name " .. i) eq(m.rows[i].price, rows[i].price, "price " .. i)
									eq(m.rows[i].state, rows[i].state, "state " .. i) eq(m.rows[i].mark, rows[i].mark, "mark " .. i)
									eq(m.rows[i].age, 999, "age " .. i) eq(m.rows[i].place, RL.parseM(RL.buildM("c", { rows[i] })).rows[1].place, "place " .. i)
								end
							end
							local _, tookM = RL.buildM(what, rows, what == "s" and codes or nil)
							ok(took >= tookM, "never fewer rows than the M of the same rows (" .. took .. " / " .. tookM .. ")")
						end
					end
				end
			end
		end
	end
	ok(shapes >= 400, "many shapes tried: " .. shapes)
	ok(worst <= 250, "the longest message of them all: " .. worst .. " bytes (the game takes 255)")
	ok(least >= 1, "the worst shape still carries a row")
	-- the fullest fields, said outright: 40-byte names, the highest prices (all different), a 32-byte place, and for a second
	-- opinion 30 codes: 101 bytes of header and 50 a row
	local rows = {}
	for i = 1, 12 do rows[i] = row(longName(i, 40, false), "o", 99999999 - i, 999, 1, string.rep("z", 32)) end
	local f, took = RL.buildZ("s", rows, codes)
	local text = c.W.Encode("Z", unpack(f))
	eq(#f[4], 60, "thirty codes") eq(#f[3], 32, "a 32-byte place") eq(#f[5], 4 + 5 + 40, "a row of 49 bytes")
	eq(took, 2, "a second opinion: two such rows fit") eq(#text, 201, "in 201 bytes (a third would make 251)")
	local f2, took2 = RL.buildZ("f", rows)
	eq(took2, 4, "a list: four such rows fit") eq(#c.W.Encode("Z", unpack(f2)), 241, "in 241 bytes")
	eq(select(2, RL.buildM("f", rows)), 3, "the M of the same rows holds three")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed: a Z with garbage is read as far as it is good, or dropped, without an error", function()
	local w, c, RL = codecWorld()
	local good, good2 = "P101D0SAna Smith", "1105Bob Test"
	local m = RL.parseZ({ "1", "c", SPOT, "", good, good2, "91015Low Price", "nonsense" })
	eq(#m.rows, 2, "two good rows") eq(m.bad, 2, "two bad rows counted") eq(m.rows[2].price, 50000, "the price of the good row before") eq(m.hears, true, "hears")
	local m2 = RL.parseZ({ "1", "c", SPOT, "", good, "91015Low Price", good2 })
	eq(#m2.rows, 1, "a row after a row with a bad price cannot borrow one") eq(m2.bad, 2, "both are bad")
	eq(RL.parseZ({ "1", "c", SPOT, "", "1105Bob Test" }).bad, 1, "a first row with no price is bad")
	eq(RL.parseZ({ "1", "c", SPOT, "", "~~~~~", good2 }).bad, 2, "a row after an unreadable one cannot borrow a price")
	eq(RL.parseZ({ "1", "d", "", "", good }), nil, "a d: dropped (a driver's check is answered with an M)")
	eq(RL.parseZ({ "1", "z", "", "", good }), nil, "an unknown what: dropped") eq(RL.parseZ({ "1", "", "", "", good }), nil, "no what: dropped")
	local thirteen, twelve = { "1", "c", "", "" }, { "1", "c", "", "" }
	for i = 1, 13 do thirteen[#thirteen + 1] = "P101D0SDr" .. alpha(i) .. " Test" end
	for i = 1, 12 do twelve[#twelve + 1] = "P101D0SDr" .. alpha(i) .. " Test" end
	eq(RL.parseZ(thirteen), nil, "thirteen rows: the message is dropped") eq(#RL.parseZ(twelve).rows, 12, "twelve rows are read")
	eq(RL.parseZ({ "1", "c", "", "", good, good }).bad, 1, "a name twice in one message: the second is bad")
	eq(RL.parseZ({ "1", "c", SPOT, "", "P201D0SAna Smith" }).bad, 1, "a row that points at no place is bad")
	eq(RL.parseZ({ "1", "c", SPOT .. ";" .. FAR, "", "P201D0SAna Smith" }).rows[1].place, FAR, "the second place")
	eq(RL.parseZ({ "1", "c", SPOT .. ";" .. FAR, "", "P201D0SAna Smith" }).rows[1].index, 2, "its index, as an M row gives it")
	eq(RL.parseZ({ "1", "c", SPOT, "", good }).rows[1].index, nil, "the first place: no index, as in an M")
	eq(RL.parseZ({ "0", "c", "", "", good }).hears, false, "f1 0")
	eq(RL.parseZ({ "1", "c", string.rep("Ratchet ", 20), "", good }), nil, "a places field over 60 bytes: dropped")
	eq(#RL.parseZ({ "1", "s", "", "aabb", good }).unknown, 2, "codes read") eq(#RL.parseZ({ "1", "c", "", "aabb", good }).unknown, 0, "codes mean something only in a second opinion")
	eq(RL.parseZ(nil), nil, "nil") eq(RL.parseZ("x"), nil, "a string") eq(RL.parseZ({}), nil, "no fields")
	eq(#RL.parseZ({ "1", "f", "" }).rows, 0, "no rows is a whole message")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed: field 7 of a list question is the asker's version; fields 4 to 6 read as before; a driver's check never has it", function()
	local w, c, RL = codecWorld()
	local f = RL.qFields(SPOT, "l", { "aa", "bb" }, NEW)
	eq(table.concat(f, "~"), SPOT .. "~l~aabb~" .. NEW, "place, what, codes, version")
	eq(table.concat(RL.qFields(SPOT, "l", { "aa", "bb" }), "~"), SPOT .. "~l~aabb", "without a version: the three fields of 2.6.4")
	eq(#RL.qFields(SPOT, "s", {}, NEW), 4, "a second-opinion question may carry it") eq(#RL.qFields(SPOT, "d", {}, NEW), 3, "a driver's check never does")
	eq(#RL.qFields(SPOT, "l", {}, ""), 3, "an empty version is no field")
	local function q(ver, ask)
		local fields = { "1", "", "", SPOT, ask or "l", "aabb" }
		if ver ~= nil then fields[7] = ver end
		return RL.parseQ(fields)
	end
	eq(q(nil).packed, false, "no field 7: M") eq(q("").packed, false, "an empty field 7: M") eq(q(OLD).packed, false, "2.6.4: M")
	eq(q("2.6.3").packed, false, "2.6.3: M") eq(q("abc").packed, false, "a garbled version: M") eq(q("2.6").packed, false, "2.6: M")
	eq(q(NEW).packed, true, "2.6.5: Z") eq(q("2.6.5-dev").packed, true, "a test build of 2.6.5: Z") eq(q("2.7.0").packed, true, "2.7.0: Z") eq(q("3.0").packed, true, "3.0: Z")
	eq(q(NEW, "s").packed, true, "a second opinion: Z") eq(q(NEW, "d").packed, false, "a driver's check: always M")
	local with, without = q(NEW), q(nil)
	eq(with.place, without.place, "the place is read as before") eq(with.ask, without.ask, "what is asked too") eq(#with.list, 2, "and the codes")
	RL.K.PACKED_ON = false
	eq(q(NEW).packed, false, "switched off: M")
	RL.K.PACKED_ON = true
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The gate, driver side: the lighthouse
---------------------------------------------------------------------------

local function dText(ver, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. ver
end

-- an open driver of 2.6.5 with both switches on, a quiet channel copy of her own
local function lighthouse(w)
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT, version = NEW, packed = true })
	w:splitChannel(c, "copy " .. c.player.name)
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

-- a driver (a bot) tells the client her D, by whisper: first-hand, a ring member
local function member(w, c, name, price, ver)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(ver or NEW, price), "WHISPER", c)
end

-- a rider (a bot) whispers the client a Q with the extra fields; ver: field 7
local function ask(w, c, from, place, what, codes, ver)
	if not w:player(from) then w:addBot(from, { spot = FAR }) end
	if ver ~= nil then w:inject(from, c.W.Encode("Q", "1", "", "", place or "", what, codes or "", ver), "WHISPER", c)
	else w:inject(from, c.W.Encode("Q", "1", "", "", place or "", what, codes or ""), "WHISPER", c) end
end

-- the list messages of one kind ("M" or "Z") the client sent to one player, read: { m = parsed, text }, in order
local function listsTo(w, c, to, kind)
	local out, RL = {}, c.W.Mod("Net.RingList")
	for _, e in ipairs(w:messages(kind, c.player.name, "WHISPER")) do
		if e.target and e.target:lower() == to:lower() then
			local k, _, f = c.W.Decode(e.text)
			local m
			if k == "Z" then m = RL.parseZ(f) elseif k == "M" then m = RL.parseM(f) end
			if m then out[#out + 1] = { m = m, text = e.text } end
		end
	end
	return out
end

local function rowsOf(lists)
	local out = {}
	for _, l in ipairs(lists) do
		for _, r in ipairs(l.m.rows) do out[#out + 1] = table.concat({ r.name, r.state, tostring(r.price), tostring(r.mark), tostring(r.place) }, ":") end
	end
	return out
end

local function ring(w, c, n)
	for i = 1, n do
		member(w, c, dname(i), 6000 + i * 100)
		w:advance(1)
	end
end

test("rings packed lighthouse: a 2.6.4 rider gets the list as M exactly as before, a 2.6.5 rider as Z: the same 20 rows in 2 whispers instead of 4", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 20)
	w:advance(2)
	ask(w, c, rname(1), "", "l", "")          -- as 2.6.4 asks: six fields
	ask(w, c, rname(2), "", "l", "", NEW)     -- 2.6.5
	ask(w, c, rname(3), "", "l", "", OLD)     -- a version below the gate
	ask(w, c, rname(4), "", "l", "", "bogus") -- a garbled version
	w:advance(120)
	for _, i in ipairs({ 1, 3, 4 }) do
		local ms = listsTo(w, c, rname(i), "M")
		eq(#listsTo(w, c, rname(i), "Z"), 0, "rider " .. i .. ": never a Z")
		eq(#ms, 4, "rider " .. i .. ": 20 rows in four M")
		eq(#rowsOf(ms), 20, "rider " .. i .. ": all 20 rows")
		for _, l in ipairs(ms) do ok(#l.m.rows <= 6 and #l.text <= 250, "an M of at most six rows and 250 bytes") end
		eq(ms[1].m.what, "f", "the first is an f")
	end
	local zs = listsTo(w, c, rname(2), "Z")
	eq(#listsTo(w, c, rname(2), "M"), 0, "the 2.6.5 rider: no M")
	eq(#zs, 2, "20 rows in two Z")
	eq(#zs[1].m.rows, 12, "twelve in the first") eq(#zs[2].m.rows, 8, "eight in the second")
	for _, l in ipairs(zs) do
		ok(#l.text <= 250, "a Z of at most 250 bytes (" .. #l.text .. ")")
		eq(l.m.bad, 0, "no bad row")
	end
	eq(zs[1].m.what, "f", "the first is an f")
	-- the same rows, in the same order, with the same state, price, mark and place
	eq(table.concat(rowsOf(zs), ","), table.concat(rowsOf(listsTo(w, c, rname(1), "M")), ","), "the Z rows are the M rows")
	eq(RL.subscribers(), 4, "all four are subscribers")
	ok(RL.stats().packed >= 2, "the stats count the packed messages")
	-- a change is pushed to each in her own form
	member(w, c, dname(3), 9900)
	w:advance(30)
	local mAfter, zAfter = listsTo(w, c, rname(1), "M"), listsTo(w, c, rname(2), "Z")
	eq(#mAfter, 5, "the 2.6.4 rider gets the change as an M") eq(#zAfter, 3, "the 2.6.5 rider as a Z")
	eq(mAfter[5].m.what, "c", "a c") eq(zAfter[3].m.what, "c", "a c")
	eq(table.concat(rowsOf({ zAfter[3] }), ","), table.concat(rowsOf({ mAfter[5] }), ","), "the same row")
	eq(zAfter[3].m.rows[1].price, 9900, "with the new price")
	eq(#listsTo(w, c, rname(1), "Z"), 0, "still no Z to the 2.6.4 rider")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed lighthouse: a second opinion follows the asker's version; a driver's check is always answered with an M; switched off, everybody gets M", function()
	local w = T.newWorld({ seed = SEED })
	local c, RL = lighthouse(w)
	ring(w, c, 14)
	w:advance(2)
	ask(w, c, rname(1), SPOT, "s", "", NEW)
	ask(w, c, rname(2), SPOT, "s", "")
	w:advance(40)
	local z, m = listsTo(w, c, rname(1), "Z"), listsTo(w, c, rname(2), "M")
	eq(#z, 1, "a second opinion for a 2.6.5 asker: one Z") eq(#listsTo(w, c, rname(1), "M"), 0, "and no M")
	eq(#m, 1, "for a 2.6.4 asker: one M") eq(#listsTo(w, c, rname(2), "Z"), 0, "and no Z")
	eq(z[1].m.what, "s", "an s") eq(m[1].m.what, "s", "an s")
	eq(#z[1].m.rows, 12, "twelve rows in the Z") eq(#m[1].m.rows, 6, "six in the M")
	-- a ring member's check, even with a version in field 7 (hand-built: the addon never adds it to a check)
	w:inject(dname(1), c.W.Encode("Q", "1", "", "", "", "d", "", NEW), "WHISPER", c)
	w:advance(40)
	ok(#listsTo(w, c, dname(1), "M") >= 1, "the check is answered with an M")
	eq(#listsTo(w, c, dname(1), "Z"), 0, "never with a Z")
	-- switched off
	RL.K.PACKED_ON = false
	ask(w, c, rname(3), "", "l", "", NEW)
	w:advance(60)
	ok(#listsTo(w, c, rname(3), "M") >= 2, "switched off: a 2.6.5 asker gets M")
	eq(#listsTo(w, c, rname(3), "Z"), 0, "and no Z")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The gate, rider side (a bot is the lighthouse; world:inject gives her D and her lists)
---------------------------------------------------------------------------

local TESTCHAR = T.TESTCHAR
local LH = "Light House"

-- The rider: lists on, cut off from the channel, knowing the named drivers from earlier (no version known).
local function listRider(w, known, ver, packed)
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists, version = ver or NEW, packed = packed ~= false })
	w:splitChannel(r, "lonely")
	local stamp = r.env.time()
	for i, name in ipairs(known or {}) do
		r.W.db.seenDrivers[r.W.Key(name)] = { name = name, addr = name, at = stamp - 10 - i, place = SPOT }
	end
	return r
end

local function qsFrom(w, r)
	local out = {}
	for _, m in ipairs(T.msgs(w, "Q", r.player.name, "WHISPER")) do
		local _, _, f = r.W.Decode(m.text)
		out[#out + 1] = { to = m.target, at = m.at, fields = f, ask = f and f[5] ~= "" and f[5] or nil, text = m.text }
	end
	return out
end

local function dFrom(w, r, name, ver, price)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, "D~1~" .. SPOT .. "~1413~500~500~" .. (price or 6000) .. "~~open~1~0~~" .. ver .. "~~~~Stormrage", "WHISPER", r)
end

-- a list from a bot to the rider, as kind "M" or "Z"; rows { name, state, price, age, mark }; invented: no such player
local function listFrom(w, r, kind, from, what, rows, unknown, invented)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	for _, x in ipairs(rows or {}) do
		x.place = x.place or SPOT
		if not invented and not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local RL = r.W.Mod("Net.RingList")
	local fields = kind == "Z" and RL.buildZ(what, rows, unknown, SPOT) or RL.buildM(what, rows, unknown, SPOT)
	w:inject(from, r.W.Encode(kind, unpack(fields)), "WHISPER", r)
end

local function trow(name, price) return { name = name, state = "o", price = price or 6000, age = 5, mark = 1 } end

-- The rider wants Ratchet, knows only the bot, opens her window: her first list question goes to the bot.
local function handHome(seed, ver, packed, before)
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, { LH }, ver, packed)
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	if before then before(w, r) end
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

-- keeps the hand-driven home alive: whenever the rider has sent her a list question, she answers with her D
local function tend(w, r, ver, seconds)
	local seen = #qsFrom(w, r)
	for _ = 1, seconds do
		w:advance(1)
		local qs = qsFrom(w, r)
		for i = seen + 1, #qs do
			if qs[i].to:lower() == LH:lower() and qs[i].ask then dFrom(w, r, LH, ver) end
		end
		seen = #qs
	end
end

local function listQs(w, r)
	local out = {}
	for _, q in ipairs(qsFrom(w, r)) do
		if q.to:lower() == LH:lower() and q.ask == "l" then out[#out + 1] = q end
	end
	return out
end

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

test("rings packed rider: a home of 2.6.4 gets the question byte for byte as 2.6.4 sends it, answers with M, and the rider still lists her rows", function()
	-- her D (2.6.4) is heard before the window opens: the rider knows her version
	local w, r = handHome(SEED + 20, NEW, true, function(w, r) dFrom(w, r, LH, OLD) end)
	local qs = listQs(w, r)
	ok(#qs >= 1, "a list question went to the home")
	if qs[1] then
		eq(#qs[1].fields, 6, "six fields: no field 7 for a driver whose own D showed 2.6.4")
		eq(qs[1].text, r.W.Encode("Q", qs[1].fields[1], "", "", SPOT, "l", qs[1].fields[6]), "byte for byte the 2.6.4 question")
		ok(not qs[1].text:find(NEW, 1, true), "her version is nowhere in it")
	end
	dFrom(w, r, LH, OLD)
	listFrom(w, r, "M", LH, "f", {}) -- (her M: "you are served, nothing to send")
	w:advance(2)
	local Mod = r.W.Mod("Net.RingRider")
	eq(Mod.home(), r.W.Key(LH), "the 2.6.4 driver is her home")
	-- the renewal, 200 s on: still the 2.6.4 question
	tend(w, r, OLD, 260)
	qs = listQs(w, r)
	ok(#qs >= 2, "she renewed (" .. #qs .. " list questions)")
	for i, q in ipairs(qs) do eq(#q.fields, 6, "list question " .. i .. " has six fields") end
	listFrom(w, r, "M", LH, "c", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300) })
	w:advance(2)
	ok(listed(r, "Ana Smith") and listed(r, "Bea Jones") and listed(r, "Cal Stone"), "the rows of her M are listed")
	eq(listed(r, "Bea Jones").price, 6200, "with their price")
	eq(Mod.home(), r.W.Key(LH), "and she is still her home")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed rider: a driver whose version she does not know yet gets field 7 (2.6.4 does not read it); a 2.6.5 home answers with Z and the rows are listed", function()
	local w, r = handHome(SEED + 21, NEW, true)
	local qs = listQs(w, r)
	ok(#qs >= 1, "a list question went to the home")
	if qs[1] then
		eq(qs[1].fields[7], NEW, "field 7 is her version")
		eq(qs[1].text, r.W.Encode("Q", qs[1].fields[1], "", "", SPOT, "l", qs[1].fields[6]) .. "~" .. NEW, "fields 1 to 6 are the 2.6.4 question, then the version")
		eq(r.W.Mod("Net.RingList").parseQ(qs[1].fields).place, SPOT, "and they read as before")
	end
	dFrom(w, r, LH, NEW)
	listFrom(w, r, "Z", LH, "f", {}) -- (an empty Z: "you are served, nothing to send")
	w:advance(2)
	local Mod = r.W.Mod("Net.RingRider")
	eq(Mod.home(), r.W.Key(LH), "the 2.6.5 driver is her home: her Z counted as her list")
	tend(w, r, NEW, 260)
	qs = listQs(w, r)
	ok(#qs >= 2, "she renewed")
	eq(qs[#qs].fields[7], NEW, "the renewal to a 2.6.5 home carries field 7")
	local rows = {}
	for i = 1, 12 do rows[i] = trow(dname(i), 6000 + i) end
	listFrom(w, r, "Z", LH, "c", rows)
	w:advance(2)
	for i = 1, 12 do ok(listed(r, dname(i)), "row " .. i .. " of the Z is listed") end
	eq(listed(r, dname(7)).price, 6007, "with its price") eq(listed(r, dname(7)).told, true, "as a told row")
	eq(#Mod.told(), 12, "twelve told rows from one whisper")
	-- a g row in a Z takes the home's vouching away, as in an M
	listFrom(w, r, "Z", LH, "c", { { name = dname(3), state = "g", price = 0, age = 0, mark = 1 } })
	w:advance(2)
	eq(listed(r, dname(3)), nil, "a g row in a Z removes the told row")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings packed rider: a rider below 2.6.5, or with the packed list switched off, never adds field 7 and ignores a Z", function()
	for _, case in ipairs({ { ver = OLD, packed = true, why = "a 2.6.4 rider" }, { ver = NEW, packed = false, why = "switched off" } }) do
		local w, r = handHome(SEED + 22, case.ver, case.packed)
		dFrom(w, r, LH, NEW)
		tend(w, r, NEW, 5)
		local qs = listQs(w, r)
		ok(#qs >= 1, case.why .. ": a list question went out")
		for i, q in ipairs(qs) do eq(#q.fields, 6, case.why .. ": list question " .. i .. " has six fields") end
		if not case.packed then
			listFrom(w, r, "Z", LH, "f", { trow("Ana Smith", 6100) })
			w:advance(2)
			eq(listed(r, "Ana Smith"), nil, case.why .. ": a Z is ignored")
		end
		listFrom(w, r, "M", LH, "f", { trow("Bea Jones", 6200) })
		w:advance(2)
		ok(listed(r, "Bea Jones"), case.why .. ": an M is read as ever")
		eq(#w.errors, 0, "no error")
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- Trust: the same rows by M and by Z
---------------------------------------------------------------------------

-- A lying home (three invented names among three real ones), then a second opinion that knows none of the invented: the
-- scene of the rider tests, run with the lists as kind "M" or "Z". Returns what the rider and her trust part hold at the end.
local function lyingHome(kind)
	local w, r = handHome(SEED + 30, NEW, true)
	local Mod, TR, codec = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust"), r.W.Mod("Net.RingList")
	local SO = "Sec Opinion"
	dFrom(w, r, SO, NEW, 6200) -- a driver she holds first-hand
	dFrom(w, r, LH, NEW)
	local fakes = { "Fake Onea", "Fake Twob", "Fake Threec" }
	listFrom(w, r, kind, LH, "f", { trow(fakes[1], 5500), trow(fakes[2], 5600), trow(fakes[3], 5700) }, nil, true)
	listFrom(w, r, kind, LH, "c", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300) })
	w:advance(2)
	local told0 = #Mod.told()
	local gotQ
	for _ = 1, 60 do
		tend(w, r, NEW, 1)
		for _, q in ipairs(qsFrom(w, r)) do
			if q.to:lower() == SO:lower() and q.ask == "s" then gotQ = q end
		end
		if gotQ then break end
	end
	local unknown = {}
	for _, n in ipairs(fakes) do
		local d = listed(r, n)
		if d then unknown[#unknown + 1] = codec.code(r.W.Key(n), d.state, d.price, d.dest) end
	end
	listFrom(w, r, kind, SO, "s", {}, unknown)
	tend(w, r, NEW, 90)
	local drivers = {}
	for key, d in pairs(r.W.drivers) do drivers[key] = { told = d.told == true, state = d.state, price = d.price, dest = d.dest } end
	local qs = {}
	for _, q in ipairs(qsFrom(w, r)) do qs[#qs + 1] = q.to:lower() .. ":" .. tostring(q.ask) end
	local out = { told0 = told0, asked = gotQ ~= nil, drivers = drivers, trust = TR.stats(), rider = Mod.stats(), questions = qs,
		marked = TR.marked(r.W.Key(LH)), distrusted = TR.distrusted(r.W.Key(LH)), home = tostring(Mod.home()),
		fakesLeft = (listed(r, fakes[1]) and 1 or 0) + (listed(r, fakes[2]) and 1 or 0) + (listed(r, fakes[3]) and 1 or 0),
		errors = #w.errors }
	T.clean(w)
	return out
end

test("rings packed trust: the same rows by M and by Z end in the same verdicts: the same rows held, strikes, marked home and questions", function()
	local m, z = lyingHome("M"), lyingHome("Z")
	eq(m.told0, 6, "by M: six told rows") eq(z.told0, 6, "by Z: six told rows")
	ok(m.asked and z.asked, "a second opinion was asked in both")
	eq(z.fakesLeft, 0, "by Z: the invented names are gone after the second opinion") eq(m.fakesLeft, 0, "by M: gone too")
	ok(z.marked == true or z.rider.lists.dropped.sole >= 3, "the lie was acted on: the home marked, or her rows dropped as hers alone")
	eq(R.digest(z.drivers), R.digest(m.drivers), "the same drivers, told or not, with the same state, price and place")
	eq(R.digest(z.trust), R.digest(m.trust), "Net.RingTrust's numbers are the same")
	eq(R.digest(z.rider), R.digest(m.rider), "the rider part's numbers are the same")
	eq(tostring(z.marked), tostring(m.marked), "the home is marked alike") eq(tostring(z.distrusted), tostring(m.distrusted), "and distrusted alike")
	eq(z.home, m.home, "the same home at the end")
	eq(table.concat(z.questions, ","), table.concat(m.questions, ","), "she whispered the same questions to the same drivers")
	eq(z.errors + m.errors, 0, "no error")
end)

test("rings packed trust: a Z of more than twelve rows, or with a bad row, counts as malformed exactly as a bad M does", function()
	local w, r = handHome(SEED + 31, NEW, true)
	local RL, G = r.W.Mod("Net.RingList"), r.W.Mod("Net.RingGuard")
	dFrom(w, r, LH, NEW)
	local before = RL.stats().malformed
	local fields = { "1", "f", SPOT, "" }
	for i = 1, 13 do fields[#fields + 1] = "P101D0SDr" .. alpha(i) .. " Test" end
	w:inject(LH, r.W.Encode("Z", unpack(fields)), "WHISPER", r)
	w:advance(1)
	eq(RL.stats().malformed, before + 1, "thirteen rows: malformed")
	eq(listed(r, dname(1)), nil, "and no row of it is taken")
	w:inject(LH, r.W.Encode("Z", "1", "f", SPOT, "", "P101D0SAna Smith", "nonsense"), "WHISPER", r)
	w:advance(1)
	eq(RL.stats().malformed, before + 2, "a bad row: malformed")
	w:inject(LH, r.W.Encode("Z", "1", "f", SPOT, "", "nonsense"), "WHISPER", r)
	w:advance(1)
	ok(G.ignored(r.W.Key(LH)), "three malformed lists in a minute: the sender is ignored, as with M")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Real clients: fourteen drivers at one place
---------------------------------------------------------------------------

local function scene(riderVer)
	local w = T.newWorld({ seed = SEED + 40, frameStep = 1 })
	local ds = {}
	for i = 1, 14 do ds[i] = R.driver(w, dname(i), { netOnly = true, rewrite = R.onLists, spot = SPOT, version = NEW, packed = true }) end
	T.settle(w)
	for i = 1, 14 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(30) -- the drivers hear each other: a ring
	local r = listRider(w, { dname(1) }, riderVer, true)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	local at
	for s = 1, 120 do
		w:advance(1)
		local n = 0
		for i = 1, 14 do if listed(r, dname(i)) then n = n + 1 end end
		if n == 14 then at = s break end
	end
	local to = r.player.name:lower()
	local count = { M = 0, Z = 0 }
	for _, kind in ipairs({ "M", "Z" }) do
		for _, e in ipairs(w:messages(kind, nil, "WHISPER")) do
			if e.target and e.target:lower() == to then count[kind] = count[kind] + 1 end
		end
	end
	local errors = #w.errors
	T.clean(w)
	return at, count, errors
end

test("rings packed: fourteen 2.6.5 drivers at one place: a 2.6.5 rider who knows one lists all fourteen from Z alone, a 2.6.4 rider from M alone and in more whispers", function()
	local atNew, new, e1 = scene(NEW)
	local atOld, old, e2 = scene(OLD)
	ok(atNew, "the 2.6.5 rider lists all fourteen within two minutes") ok(atOld, "the 2.6.4 rider too")
	eq(new.M, 0, "the 2.6.5 rider got no M") ok(new.Z >= 1, "she got Z (" .. new.Z .. ")")
	eq(old.Z, 0, "the 2.6.4 rider got no Z") ok(old.M >= 3, "she got M (" .. old.M .. ")")
	ok(new.Z < old.M, "fewer list whispers for the same list: " .. new.Z .. " Z against " .. old.M .. " M")
	eq(e1 + e2, 0, "no error")
end)
