-- Leylines 2.6.5: the code list (kind I of Net.RingList). A driver the rider already holds from her lighthouse is not sent by
-- name again: she goes as the two-character code of the row the rider holds plus what changed. M, Q fields 1 to 7 and Z are
-- frozen; I is a new kind beside them, asked for with field 8 of a list question.
--   The codec: fixed items, round trips, every limit, more than twelve drivers a message (the bytes decide), the worst case in
--     bytes, garbage.
--   Never a wrong driver under a code: two drivers with one code, a driver who leaves and another who takes her code, a lost
--     message, a rider who reloads, a lighthouse who starts anew.
--   The gate, driver side: only a list question with field 8 from 2.6.5 or newer gets an I; everybody else gets byte for byte
--     what they got before. The gate, rider side: field 8 only after field 7, only from 2.6.5, never to a 2.6.4 driver.
--   Changes wait to go together; a driver who closed does not wait. A rider who comes back gets codes, not names.
--   Trust: the same rows by M and by I leave the rider and Net.RingTrust in the same state.
-- Clients here run at a stated version with opts.packed and opts.codes (tests/lib/rings.lua pins every other ring test to M).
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

local function row(name, state, price, age, mark, place)
	return { name = name, state = state or "o", price = price or 6000, age = age or 10, mark = mark == nil and 1 or mark, place = place }
end

local sharedCodecW, sharedCodecC, sharedCodecRL
local function codecWorld()
	if not sharedCodecW then
		sharedCodecW = T.newWorld({ seed = 7 })
		sharedCodecC = R.driver(sharedCodecW, T.ANITA, { netOnly = true, rewrite = R.onLists, version = NEW, packed = true, codes = true })
		sharedCodecRL = sharedCodecC.W.Mod("Net.RingList")
		sharedCodecRL.ensure()
	end
	return sharedCodecW, sharedCodecC, sharedCodecRL
end

-- what a row says, however it came
local function plain(r)
	return table.concat({ r.name, r.key, r.state, tostring(r.price), tostring(r.age), tostring(r.mark), tostring(r.place) }, "|")
end

local function count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- how many drivers of a table have a code no other driver of it has
local function unique(tab)
	local by, n = {}, 0
	for _, e in pairs(tab) do by[e.code] = (by[e.code] or 0) + 1 end
	for _, e in pairs(tab) do if by[e.code] == 1 then n = n + 1 end end
	return n
end

local function copy(tab)
	local out = {}
	for k, e in pairs(tab) do out[k] = { code = e.code, name = e.name, price = e.price, place = e.place } end
	return out
end

-- an I as the other side reads it: through the encoder and the decoder
local function wire(c, RL, fields, tab)
	local text = c.W.Encode("I", unpack(fields))
	local kind, _, back = c.W.Decode(text)
	return kind == "I" and RL.parseI(back, tab) or nil, text
end

-- two driver names whose open rows at the same price and place have one code (cached per price)
local cachedTwins = {}
local function twins(RL, key, price)
	local p = price or 6000
	local hit = cachedTwins[p]
	if hit then return hit[1], hit[2], hit[3] end
	local seen = {}
	for i = 1, 5000 do
		local name = dname(i)
		local code = RL.code(key(name), "o", p, SPOT)
		if seen[code] then
			cachedTwins[p] = { seen[code], name, code }
			return seen[code], name, code
		end
		seen[code] = name
	end
end

---------------------------------------------------------------------------
-- The codec
---------------------------------------------------------------------------

test("rings codes: a code item is 3 to 11 bytes, round trips, and refuses what a row refuses", function()
	local w, c, RL = codecWorld()
	eq(RL.K.CODES_MIN_VER, NEW, "the gate is 2.6.5") eq(RL.K.CODES_ON, true, "on") ok(RL.K.CODE_ITEMS > RL.K.PACKED_ROWS, "more drivers than a Z may hold")
	ok(RL.codesOn(), "a 2.6.5 client speaks the code list")
	local held = { code = "ab", price = 6000 }
	eq(RL.packCode(row("Anita Lift", "o", 6000, 10, 1), held, 0), "ab100A", "open, first-hand, the place and price she holds, 10 s: six bytes")
	eq(RL.packCode(row("Anita Lift", "o", 50000, 10, 1), held, 0), "abP00AD0S", "a new price: its digits follow")
	eq(RL.packCode(row("Anita Lift", "paused", 6000, 999, 0), held, 12), "ab4CG7", "paused, told, place 12, 999 s")
	eq(RL.packCode(row("Anita Lift", "g", 7777, 3, 1), held, 0), "ab7", "gone: the code and one character")
	eq(RL.packCode(row("Anita Lift", "g", 0, 3, 0), held, 5), "ab6", "gone, told: no place, no age, no price")
	eq(RL.packCode(row("Anita Lift", "o", 99999999, 10, 1), held, 1), "abf10A6laZD", "the highest price: eleven bytes")
	local n = 0
	for _, state in ipairs({ "o", "b", "p" }) do
		for mark = 0, 1 do
			for _, age in ipairs({ 0, 1, 61, 62, 999, 5000 }) do
				for _, price in ipairs({ 5000, 6000, 50000, 238328, 99999999 }) do
					for _, index in ipairs({ 0, 1, 2, 61 }) do
						local text = RL.packCode(row("Anita Lift", state, price, age, mark), held, index)
						local item, len = RL.unpackCode(text, 1)
						ok(item, "read back: " .. tostring(text))
						if item then
							n = n + 1
							eq(len, #text, "its length") eq(item.code, "ab", "code") eq(item.state, state, "state") eq(item.mark, mark, "mark")
							eq(item.index, index, "place index") eq(item.age, math.min(age, 999), "age")
							eq(item.price, price ~= 6000 and price or nil, "a price only when it changed")
							ok(not text:find("[^0-9A-Za-z]"), "letters and digits only: " .. text)
							ok(#text >= 6 and #text <= 11, "6 to 11 bytes: " .. #text)
						end
					end
				end
			end
		end
	end
	eq(n, 3 * 2 * 6 * 5 * 4, "every combination came back")
	local g, gsize = RL.unpackCode("ab7", 1)
	eq(g and g.state, "g", "a gone item") eq(gsize, 3, "three bytes") eq(g and g.price, nil, "no price")
	local second, slen = RL.unpackCode("=ab100Acd6", 8)
	eq(second and second.code, "cd", "an item is read where it starts") eq(slen, 3, "and says how long it is")
	-- nothing is trusted
	eq(RL.unpackCode("", 1), nil, "empty") eq(RL.unpackCode(nil, 1), nil, "nil") eq(RL.unpackCode(5, 1), nil, "a number")
	eq(RL.unpackCode("ab", 1), nil, "a code alone") eq(RL.unpackCode("AB100A", 1), nil, "a code in capitals")
	eq(RL.unpackCode("a-100A", 1), nil, "a code with a sign") eq(RL.unpackCode("ab-00A", 1), nil, "a first character that is no digit")
	eq(RL.unpackCode("abu00A", 1), nil, "a first character above 55") eq(RL.unpackCode("ab10", 1), nil, "too short")
	eq(RL.unpackCode("ab1-0A", 1), nil, "a bad place") eq(RL.unpackCode("ab10-A", 1), nil, "a bad age")
	eq(RL.unpackCode("abH00A0A", 1), nil, "a price that starts with 0") eq(RL.unpackCode("ab900A5", 1), nil, "a price below the lowest fare")
	eq(RL.unpackCode("abf00Azzzzz", 1), nil, "a price above the highest") eq(RL.unpackCode("abF", 1), nil, "a gone item with a price")
	eq(RL.unpackCode("abP00AD0", 1), nil, "a price cut short")
	-- sending
	eq(RL.packCode(row("Anita Lift", "z", 6000), held, 0), nil, "a bad state") eq(RL.packCode(row("Anita Lift", "o", 4999), held, 0), nil, "below the lowest fare")
	eq(RL.packCode(row("Anita Lift", "o", 100000000), held, 0), nil, "above the highest price") eq(RL.packCode(row("Anita Lift", "o", 6000.5), held, 0), nil, "a fraction")
	eq(RL.packCode(row("Anita Lift", "o", 6000), held, -1), nil, "place -1") eq(RL.packCode(row("Anita Lift", "o", 6000), held, 62), nil, "place 62")
	eq(RL.packCode(row("Anita Lift", "o", 6000), held, 1.5), nil, "half a place") eq(RL.packCode(row("Anita Lift", "o", 6000), nil, 0), nil, "no entry")
	eq(RL.packCode(row("Anita Lift", "o", 6000), {}, 0), nil, "an entry with no code") eq(RL.packCode(nil, held, 0), nil, "nil")
	eq(RL.seqChar(0), "0", "no number yet") eq(RL.seqChar(1), "1", "the first") eq(RL.seqChar(61), "z", "the 61st") eq(RL.seqChar(62), "1", "then 1 again")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes: an I carries more than twelve drivers, new ones by name and held ones by code, and reads as the Z of the same rows", function()
	local w, c, RL = codecWorld()
	local rows = {}
	for i = 1, 20 do rows[i] = row(dname(i), "o", 6000 + i * 100, i, 1, SPOT) end
	local tab, mine = {}, {}
	local f, took, used, refs = RL.buildI("f", rows, tab, "k1")
	ok(took > 12, "more than twelve new drivers in one whisper: " .. took) eq(used, took, "no row skipped") eq(#refs, 0, "all by name: she holds none")
	eq(f[2], "fk1", "f2: what, her token, the number") eq(f[3], SPOT, "f3 is the place") eq(count(tab), took, "my table holds them")
	local m, text = wire(c, RL, f, mine)
	ok(#text <= 250, "at most 250 bytes: " .. #text)
	eq(text, "I~" .. c.W.PROTO .. "~" .. table.concat(f, "~"), "the encoder shortened nothing")
	eq(m and m.what, "f", "what") eq(m and m.tok, "k", "token") eq(m and m.seq, "1", "number") eq(m and #m.rows, took, "rows") eq(m and m.bad, 0, "none bad")
	eq(m and m.unread, 0, "none unread")
	local rest = {}
	for i = took + 1, 20 do rest[#rest + 1] = rows[i] end
	local f2, took2 = RL.buildI("f", rest, tab, "k2")
	eq(took2, 20 - took, "the rest in a second") eq(#wire(c, RL, f2, mine).rows, took2, "read")
	eq(R.digest(mine), R.digest(tab), "her table is my table")
	-- every one of them changes state: one whisper, no name for a driver whose code is hers alone
	local alone = unique(tab)
	ok(alone >= 15, "most of twenty codes are one driver's alone: " .. alone)
	local busy = {}
	for i = 1, 20 do busy[i] = row(dname(i), "b", 6000 + i * 100, 30 + i, 1, SPOT) end
	local f3, took3, used3, refs3 = RL.buildI("c", busy, tab, "k3")
	eq(took3, 20, "twenty changes in one whisper") eq(used3, 20, "all used") eq(#refs3, alone, "by code where the code is hers alone")
	local m3, text3 = wire(c, RL, f3, mine)
	ok(#text3 <= 250, "at most 250 bytes: " .. #text3)
	if alone == 20 then
		ok(#text3 <= 140, "twenty drivers in " .. #text3 .. " bytes")
		ok(not text3:find("Test", 1, true), "no name in it") eq(f3[3], "", "no place either: every one stays where she holds her")
	end
	for i, field in ipairs(f3) do ok(#field <= 60, "field " .. i .. " is at most 60 bytes: " .. #field) end
	eq(m3 and #m3.rows, 20, "twenty rows read") eq(m3 and m3.unread, 0, "none unread") eq(m3 and m3.bad, 0, "none bad")
	local coded = 0
	local z = RL.parseZ(select(3, c.W.Decode(c.W.Encode("Z", unpack((RL.buildZ("c", busy)))))))
	for i = 1, 20 do
		local r = m3 and m3.rows[i]
		if r then
			if r.code then coded = coded + 1 end
			eq(r.name, dname(i), "row " .. i .. " is the driver I meant") eq(r.state, "b", "her new state") eq(r.price, 6000 + i * 100, "the price she holds")
			eq(r.place, SPOT, "the place she holds") eq(r.age, 30 + i, "the age")
			if z.rows[i] then eq(plain(r), plain(z.rows[i]), "row " .. i .. " reads as the Z row reads") end
		end
	end
	eq(coded, alone, "rows read under a code") eq(R.digest(mine), R.digest(tab), "the tables are still one")
	-- a new price, a new place, gone
	local f4, _, _, refs4 = RL.buildI("c", { row(dname(1), "o", 9900, 3, 1, SPOT), row(dname(2), "o", 6200, 4, 0, FAR), row(dname(3), "g", 0, 5, 1, SPOT) }, tab, "k4")
	local m4, text4 = wire(c, RL, f4, mine)
	eq(#m4.rows, 3, "three rows") eq(m4.rows[1].price, 9900, "the new price") eq(m4.rows[2].place, FAR, "the new place") eq(m4.rows[2].mark, 0, "told")
	eq(m4.rows[3].state, "g", "gone") eq(m4.rows[3].name, dname(3), "the one who left") eq(m4.rows[3].place, SPOT, "at the place she was held at")
	local k3 = c.W.Key(dname(3))
	eq(tab[k3] and tab[k3].code, RL.code(k3, "g", 0, SPOT), "a driver who left stays in my table, under the code of a gone row")
	if #refs4 == 3 then eq(f4[3], FAR, "only the new place is named") ok(#text4 <= 40, "three changes in " .. #text4 .. " bytes") end
	eq(R.digest(mine), R.digest(tab), "the tables are one")
	-- she comes back at her old price: a code and five characters, no name
	local fb, _, _, refsb = RL.buildI("c", { row(dname(3), "o", 6300, 2, 1, SPOT) }, tab, "k5")
	local mb, textb = wire(c, RL, fb, mine)
	eq(#refsb, 1, "her return goes by code") ok(not textb:find("Test", 1, true), "with no name: " .. textb) ok(#textb <= 20, "in " .. #textb .. " bytes")
	eq(mb.rows[1] and mb.rows[1].name, dname(3), "read as herself") eq(mb.rows[1] and mb.rows[1].state, "o", "open again") eq(mb.rows[1] and mb.rows[1].price, 6300, "at the price she left with")
	eq(R.digest(mine), R.digest(tab), "the tables are one")
	-- the same driver twice in one message goes once
	local f5, took5 = RL.buildI("c", { row(dname(4), "o", 6400, 1, 1, SPOT), row(dname(4), "p", 6400, 1, 1, SPOT) }, tab, "k6")
	eq(took5, 1, "one row for one driver") eq(#wire(c, RL, f5, mine).rows, 1, "one read")
	eq(RL.buildI("s", busy, tab, "k7"), nil, "a second opinion is never an I") eq(RL.buildI("d", busy, tab, "k7"), nil, "nor a driver's check")
	eq(RL.buildI("c", busy, nil, "k7"), nil, "no table, no I") eq(RL.buildI("c", busy, tab, "k"), nil, "no number, no I")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes: the worst case stays within 250 bytes: 40-byte two-part names, the highest prices, a full place field", function()
	local w, c, RL = codecWorld()
	local function longName(i, bytes, wide)
		local first = "A" .. alpha(i)
		local unit = wide and "\195\169" or "x"
		local rest = bytes - #first - 1
		local sur = "S" .. string.rep(unit, math.floor((rest - 1) / #unit))
		first = first .. string.rep("y", bytes - #first - 1 - #sur)
		return first .. " " .. sur
	end
	local worst, least, shapes, most = 0, 99, 0, 0
	local placeCache = {}
	local function normPlace(r)
		local raw = r.place or ""
		local got = placeCache[raw]
		if got == nil then
			got = RL.parseM(RL.buildM("c", { r })).rows[1].place or false
			placeCache[raw] = got
		end
		return got ~= false and got or nil
	end
	for _, bytes in ipairs({ 5, 12, 20, 33, 40 }) do
		for _, wide in ipairs({ false, true }) do
			for _, nPlaces in ipairs({ 1, 2, 5, 12 }) do
				for _, placeLen in ipairs({ 0, 7, 32 }) do
					for _, samePrice in ipairs({ true, false }) do
						local rows = {}
						for i = 1, 45 do
							local place = placeLen == 0 and "" or (string.rep("p", placeLen - 2) .. alpha((i - 1) % nPlaces + 1) .. "q")
							rows[i] = row(longName(i, bytes, wide), ({ "o", "b", "p" })[i % 3 + 1], samePrice and 99999999 or 99999999 - i, 999, i % 2, place)
						end
						local tab, mine, n = {}, {}, 0
						-- the first list in as many messages as it takes, then every driver changed (state, price and place) in as many
						for pass = 1, 2 do
							local left = {}
							for i = 1, 45 do
								local r = rows[i]
								if pass == 2 then
									r = row(r.name, ({ "b", "p", "o" })[i % 3 + 1], 99999999 - 50 - i, 998, r.mark, rows[(i % 45) + 1].place)
								end
								left[i] = r
							end
							local guard = 0
							while #left > 0 and guard < 60 do
								guard, n = guard + 1, n + 1
								local f, took, used, refs = RL.buildI(pass == 1 and "f" or "c", left, tab, "k" .. RL.seqChar(n))
								local m, text = wire(c, RL, f, mine)
								shapes = shapes + 1
								if #text > worst then worst = #text end
								if took < least then least = took end
								if took > most then most = took end
								ok(#text <= 250, "at most 250 bytes: " .. #text)
								eq(text, "I~" .. c.W.PROTO .. "~" .. table.concat(f, "~"), "the encoder shortened nothing")
								for i, field in ipairs(f) do ok(#field <= 60, "field " .. i .. " is at most 60 bytes: " .. #field) end
								ok(took >= 1 and took <= RL.K.CODE_ITEMS, "between 1 and 40 drivers: " .. took) eq(used, took, "no row skipped")
								ok(m and m.bad == 0 and m.unread == 0 and #m.rows == took, "read back whole")
								for i = 1, took do
									if m and m.rows[i] then
										eq(m.rows[i].name, left[i].name, "name") eq(m.rows[i].price, left[i].price, "price") eq(m.rows[i].state, left[i].state, "state")
										eq(m.rows[i].mark, left[i].mark, "mark") eq(m.rows[i].place, normPlace(left[i]), "place")
									end
								end
								if pass == 1 then eq(#refs, 0, "new drivers go by name") end
								for _ = 1, used do table.remove(left, 1) end
							end
							eq(#left, 0, "every row went")
						end
						eq(R.digest(mine), R.digest(tab), "the tables are one")
					end
				end
			end
		end
	end
	ok(shapes >= 600, "many messages built: " .. shapes)
	ok(worst <= 250, "the longest message of them all: " .. worst .. " bytes (the game takes 255)")
	ok(least >= 1, "the worst shape still carries a driver") ok(most > 12, "the best carries more than twelve: " .. most)
	-- the fullest fields, said outright
	local rows = {}
	for i = 1, 12 do rows[i] = row(longName(i, 40, false), "o", 99999999 - i, 999, 1, string.rep("z", 32)) end
	local tab = {}
	local f, took = RL.buildI("f", rows, tab, "k1")
	eq(#f[3], 32, "a 32-byte place") eq(#f[4], 4 + 5 + 40, "a row of 49 bytes") eq(took, 4, "four such rows fit")
	eq(#c.W.Encode("I", unpack(f)), 242, "in 242 bytes (a fifth would make 292)")
	local changed = {}
	for i = 1, 4 do changed[i] = row(rows[i].name, "b", 99999999 - 20 - i, 999, 1, string.rep("y", 32)) end
	local f2, took2, _, refs2 = RL.buildI("c", changed, tab, "k2")
	eq(took2, 4, "the same four with a new state, price and place") eq(#refs2, unique(tab) == 4 and 4 or #refs2, "by code")
	ok(#c.W.Encode("I", unpack(f2)) <= 100, "in " .. #c.W.Encode("I", unpack(f2)) .. " bytes instead of 242")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes: an I with garbage is read as far as it is good, or dropped, without an error", function()
	local w, c, RL = codecWorld()
	eq(RL.parseI(nil), nil, "nil") eq(RL.parseI({}), nil, "no fields") eq(RL.parseI({ "1", "x" }), nil, "an unknown what")
	eq(RL.parseI({ "1", "f", SPOT }), nil, "no token and number") eq(RL.parseI({ "1", "fk", SPOT }), nil, "no number")
	eq(RL.parseI({ "1", "fk12", SPOT }), nil, "too long") eq(RL.parseI({ "1", "sk1", SPOT }), nil, "a second opinion is no I")
	eq(RL.parseI({ "1", "f-1", SPOT }), nil, "a token that is no letter or digit")
	eq(RL.parseI({ "1", "fk1", string.rep("p", 61) }), nil, "a places field over 60 bytes")
	local tab = {}
	local m = RL.parseI({ "1", "fk1", SPOT }, tab)
	eq(m and #m.rows, 0, "an empty list is a list") eq(m and m.place, SPOT, "with its place")
	m = RL.parseI({ "1", "fk1", SPOT, "P101D0SAna Smith", "P102D0SBob", "1103Bea Jones" }, tab)
	eq(#m.rows, 2, "the good rows around a bad one") eq(m.bad, 1, "one bad") eq(m.rows[2].price, 50000, "the price of the row before still holds")
	eq(#RL.parseI({ "1", "fk1", SPOT, "P101D0SAna Smith", "nonsense", "1103Bea Jones" }, {}).rows, 1, "a row that cannot be read at all passes no price on, as in a Z")
	local code = tab[c.W.Key("Ana Smith")].code
	eq(code, RL.code(c.W.Key("Ana Smith"), "o", 50000, SPOT), "the table holds the code of the row as said")
	m = RL.parseI({ "1", "ck2", "", "=" .. code .. "300A" }, tab)
	eq(#m.rows, 1, "a code of the table is read") eq(m.rows[1].name, "Ana Smith", "as its driver") eq(m.rows[1].state, "b", "with the new state")
	eq(m.rows[1].price, 50000, "and the price held") eq(m.rows[1].code, code, "the row says which code it came under")
	m = RL.parseI({ "1", "ck3", "", "=zz100A" }, tab)
	eq(#m.rows, 0, "a code the table does not hold gives no row") eq(m.unread, 1, "it is unread") eq(m.bad, 0, "not bad")
	m = RL.parseI({ "1", "ck3", "", "=" .. tab[c.W.Key("Ana Smith")].code .. "100A" }, nil)
	eq(#m.rows, 0, "without a table no code is read") eq(m.unread, 1, "unread")
	m = RL.parseI({ "1", "ck3", "", "=" }, tab)
	eq(m.bad, 1, "an empty code field is bad")
	m = RL.parseI({ "1", "ck3", "", "=" .. tab[c.W.Key("Ana Smith")].code .. "100A" .. "x" }, tab)
	eq(#m.rows, 1, "the item before the rubbish is read") eq(m.bad, 1, "the rubbish is bad")
	m = RL.parseI({ "1", "ck3", "", "=" .. tab[c.W.Key("Ana Smith")].code .. "120A" }, tab)
	eq(#m.rows, 0, "a place index with no place") eq(m.bad, 1, "is bad")
	-- a driver told as gone by name has no price in the table: her return must bring one
	local t2 = {}
	eq(#RL.parseI({ "1", "ck1", SPOT, "7103Cal Stone" }, t2).rows, 1, "a gone row by name")
	local gcode = t2[c.W.Key("Cal Stone")].code
	m = RL.parseI({ "1", "ck2", "", "=" .. gcode .. "100A" }, t2)
	eq(#m.rows, 0, "an item that opens her with no price") eq(m.bad, 1, "is bad: there is none to take")
	m = RL.parseI({ "1", "ck2", "", "=" .. gcode .. "P00AD0S" }, t2)
	eq(m.rows[1] and m.rows[1].price, 50000, "with a price she is read") eq(m.rows[1] and m.rows[1].name, "Cal Stone", "as herself")
	local many = { "1", "ck3", "" }
	for i = 1, 3 do many[#many + 1] = "=" .. string.rep("zz7", 14) end
	eq(RL.parseI(many, tab), nil, "more than forty drivers: dropped whole")
	many[#many] = "=" .. string.rep("zz7", 12)
	eq(RL.parseI(many, tab).unread, 40, "forty are read (here: none of them known)")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Never a wrong driver under a code (the codec and the tables)
---------------------------------------------------------------------------

test("rings codes: two drivers with one code both go by name; a code two drivers of her table have is never read", function()
	local w, c, RL = codecWorld()
	local A, B, X = twins(RL, c.W.Key)
	ok(A and B, "two names with one code were found")
	eq(RL.code(c.W.Key(A), "o", 6000, SPOT), RL.code(c.W.Key(B), "o", 6000, SPOT), "they have one code: " .. tostring(X))
	local tab, mine = {}, {}
	wire(c, RL, RL.buildI("f", { row(A, "o", 6000, 1, 1, SPOT), row(B, "o", 6000, 2, 1, SPOT), row("Ana Smith", "o", 6100, 3, 1, SPOT) }, tab, "k1"), mine)
	eq(tab[c.W.Key(A)].code, tab[c.W.Key(B)].code, "both are in my table under the one code")
	local f, took, _, refs = RL.buildI("c", { row(A, "o", 7000, 1, 1, SPOT), row("Ana Smith", "b", 6100, 3, 1, SPOT) }, tab, "k2")
	eq(took, 2, "both rows go") eq(#refs, 1, "one by code") eq(refs[1] and refs[1].key, c.W.Key("Ana Smith"), "the driver whose code is hers alone")
	local m, text = wire(c, RL, f, mine)
	ok(text:find(A, 1, true), "the twin goes by name")
	eq(#m.rows, 2, "two rows read") eq(m.unread, 0, "none unread")
	for _, r in ipairs(m.rows) do
		if r.key == c.W.Key(A) then eq(r.price, 7000, "the twin has her new price") eq(r.code, nil, "read by name") end
		ok(r.key ~= c.W.Key(B), "the other twin is not touched")
	end
	-- a message that names the shared code anyway (a broken or lying sender): no row, never the wrong twin
	local stale = { [c.W.Key(A)] = { code = X, name = A, price = 6000, place = SPOT }, [c.W.Key(B)] = { code = X, name = B, price = 6000, place = SPOT } }
	local bad = RL.parseI({ "1", "ck3", "", "=" .. X .. "300A" }, stale)
	eq(#bad.rows, 0, "a code two drivers have gives no row") eq(bad.unread, 1, "it is unread")
	eq(stale[c.W.Key(A)].price, 6000, "and her table is as it was")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes: a driver leaves and another takes her code: read in order the code is the newcomer, and a table that missed the leaving reads nothing under it", function()
	local w, c, RL = codecWorld()
	local A, B, X = twins(RL, c.W.Key)
	local kA, kB = c.W.Key(A), c.W.Key(B)
	local tab, mine, late = {}, {}, {}
	local f1 = RL.buildI("f", { row(A, "o", 6000, 1, 1, SPOT) }, tab, "k1")
	wire(c, RL, f1, mine) wire(c, RL, f1, late)
	local f2, _, _, refs2 = RL.buildI("c", { row(A, "g", 0, 1, 1, SPOT) }, tab, "k2") -- she leaves
	eq(refs2[1] and refs2[1].code, X, "her leaving goes under her code") ok(tab[kA] and tab[kA].code ~= X, "and her entry now has the code of a driver who left")
	wire(c, RL, f2, mine)
	local f3, _, _, refs3 = RL.buildI("c", { row(B, "o", 6000, 1, 1, SPOT) }, tab, "k3") -- the newcomer, whose row has the same code
	eq(#refs3, 0, "the newcomer goes by name") eq(tab[kB].code, X, "and now holds the code")
	wire(c, RL, f3, mine)
	local f4, _, _, refs4 = RL.buildI("c", { row(B, "b", 6000, 1, 1, SPOT) }, tab, "k4")
	eq(refs4[1] and refs4[1].code, X, "her change goes under the code the first driver had") eq(refs4[1] and refs4[1].key, kB, "meaning the newcomer")
	local m = wire(c, RL, f4, mine)
	eq(#m.rows, 1, "read in order: one row") eq(m.rows[1].key, kB, "the newcomer") eq(m.rows[1].state, "b", "busy") ok(mine[kA].code ~= X, "the first driver no longer has the code")
	-- a table that missed the leaving (message 2) but got the newcomer's row: two drivers under the code, so it reads nothing
	wire(c, RL, f3, late)
	local l = wire(c, RL, f4, late)
	eq(#l.rows, 0, "no row") eq(l.unread, 1, "unread: never the driver who left")
	eq(late[kA].code, X, "the first driver's entry is untouched")
	-- (a table that missed messages 2 AND 3 would read the code as the first driver: the numbers in f2 are what stops that,
	-- and the rider tests below prove she never reads a message out of turn)
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The gate, driver side: the lighthouse
---------------------------------------------------------------------------

local NEWR, MIDR, OLDR = "New Rider", "Mid Rider", "Old Rider"

local function dText(ver, price, state, dest)
	return "D~1~" .. (dest or SPOT) .. "~1413~500~500~" .. (price or 6000) .. "~~" .. (state or "open") .. "~1~0~~" .. ver
end

local function lighthouse(w, codes)
	local c = R.driver(w, T.BOB, { netOnly = true, rewrite = R.onLists, spot = SPOT, version = NEW, packed = true, codes = codes ~= false })
	w:splitChannel(c, "copy " .. c.player.name)
	T.settle(w)
	T.goOnline(c)
	return c, c.W.Mod("Net.RingList")
end

local function member(w, c, name, price, state)
	if not w:player(name) then w:addBot(name, { spot = SPOT }) end
	w:inject(name, dText(NEW, price, state), "WHISPER", c)
end

-- a rider (a bot) whispers the client a Q with the extra fields; ver: field 7, sync: field 8
local function ask(w, c, from, place, what, codes, ver, sync)
	if not w:player(from) then w:addBot(from, { spot = FAR }) end
	local f = { "Q", "1", "", "", place or "", what, codes or "" }
	if ver ~= nil then f[#f + 1] = ver end
	if sync ~= nil then f[#f + 1] = sync end
	w:inject(from, c.W.Encode(unpack(f)), "WHISPER", c)
end

-- every list message the client sent to one player, in order: "kind text"
local function listTexts(w, c, to)
	local out = {}
	for _, e in ipairs(w:messages(nil, c.player.name, "WHISPER")) do
		local kind = e.text:match("^(%u)~")
		if e.target and e.target:lower() == to:lower() and (kind == "M" or kind == "Z" or kind == "I") then out[#out + 1] = e.text end
	end
	return out
end

local function kindsOf(texts)
	local n = { M = 0, Z = 0, I = 0 }
	for _, t in ipairs(texts) do n[t:sub(1, 1)] = n[t:sub(1, 1)] + 1 end
	return n
end

-- the I messages the client sent to one player, read in order as she reads them (her table starts empty with each token);
-- also her table at the end, and the rows she holds by then (driver -> { code }: what her renewal's codes are made of)
local function iTo(w, c, to)
	local out, RL, tab, tok, holds = {}, c.W.Mod("Net.RingList"), {}, nil, {}
	for _, text in ipairs(listTexts(w, c, to)) do
		if text:sub(1, 1) == "I" then
			local _, _, f = c.W.Decode(text)
			local _, t2, seq = RL.peekI(f)
			if t2 ~= tok then tab, tok = {}, t2 end
			local m = RL.parseI(f, tab)
			for _, r in ipairs(m and m.rows or {}) do
				holds[r.key] = r.state ~= "g" and { code = RL.code(r.key, r.state, r.price, r.place) } or nil
			end
			out[#out + 1] = { m = m, text = text, tok = t2, seq = seq }
		end
	end
	return out, tab, holds
end

local function rowSet(c, texts)
	local RL, out, tab = c.W.Mod("Net.RingList"), {}, {}
	for _, text in ipairs(texts) do
		local kind, _, f = c.W.Decode(text)
		local m = kind == "M" and RL.parseM(f) or kind == "Z" and RL.parseZ(f) or kind == "I" and RL.parseI(f, tab)
		for _, r in ipairs(m and m.rows or {}) do out[#out + 1] = table.concat({ r.name, r.state, tostring(r.price), tostring(r.mark), tostring(r.place) }, ":") end
	end
	table.sort(out)
	return out
end

local function codesOf(tab)
	local list = {}
	for _, e in pairs(tab) do list[#list + 1] = e.code end
	table.sort(list)
	return table.concat(list)
end

local function ring(w, c, n)
	for i = 1, n do
		member(w, c, dname(i), 6000 + i * 100)
		w:advance(1)
	end
end

-- time passes and the ring's members stay: each says her D again every 30 s (prices: what each charges now)
local function keep(w, c, n, seconds, prices)
	for s = 1, seconds do
		w:advance(1)
		if s % 30 == 0 then
			for i = 1, n do member(w, c, dname(i), prices and prices[i] or 6000 + i * 100) end
		end
	end
end

local function gate(codes)
	local w = T.newWorld({ seed = SEED + 1 })
	local c, RL = lighthouse(w, codes)
	ring(w, c, 20)
	w:advance(3)
	ask(w, c, OLDR, "", "l", "") w:advance(20)
	ask(w, c, MIDR, "", "l", "", NEW) w:advance(20)
	ask(w, c, NEWR, "", "l", "", NEW, "k0") w:advance(20)
	ask(w, c, "Odd Rider", "", "l", "", OLD, "k0") w:advance(20)
	ask(w, c, "Bad Rider", "", "l", "", NEW, "k") w:advance(20)
	ask(w, c, "Sad Rider", "", "l", "", NEW, "k0x") w:advance(20)
	ask(w, c, "Dot Rider", "", "l", "", NEW, "k.") w:advance(20)
	ask(w, c, "Sec Rider", "", "s", "", NEW, "k0") w:advance(20)
	return w, c, RL
end

test("rings codes lighthouse: only a list question with field 8 from 2.6.5 gets an I; everybody else gets byte for byte what they got without it", function()
	local w, c, RL = gate(true)
	local w0, c0 = gate(false) -- the same morning with the code list switched off: the lighthouse of before
	local new = kindsOf(listTexts(w, c, NEWR))
	ok(new.I >= 1, "the asker with field 8 got I (" .. new.I .. ")") eq(new.M + new.Z, 0, "and no M or Z")
	eq(kindsOf(listTexts(w0, c0, NEWR)).I, 0, "switched off she gets none")
	for _, who in ipairs({ OLDR, MIDR, "Odd Rider", "Bad Rider", "Sad Rider", "Dot Rider", "Sec Rider" }) do
		local a, b = listTexts(w, c, who), listTexts(w0, c0, who)
		ok(#a >= 1, who .. " got a list (" .. #a .. " messages)")
		eq(kindsOf(a).I, 0, who .. " got no I")
		eq(table.concat(a, "\n"), table.concat(b, "\n"), who .. " got byte for byte the messages of a lighthouse without the code list")
	end
	eq(kindsOf(listTexts(w, c, OLDR)).Z, 0, "no version: M alone") ok(kindsOf(listTexts(w, c, MIDR)).Z >= 1, "a version and no field 8: Z")
	eq(kindsOf(listTexts(w, c, "Odd Rider")).Z, 0, "field 8 from a 2.6.4 asker: M alone")
	ok(kindsOf(listTexts(w, c, "Bad Rider")).Z >= 1, "a field 8 of one character: Z") ok(kindsOf(listTexts(w, c, "Sec Rider")).M + kindsOf(listTexts(w, c, "Sec Rider")).Z >= 1, "a second opinion: never I")
	-- the I list is the Z list
	eq(table.concat(rowSet(c, listTexts(w, c, NEWR)), ","), table.concat(rowSet(c, listTexts(w, c, MIDR)), ","), "the rows by I are the rows by Z")
	ok(new.I <= kindsOf(listTexts(w, c, MIDR)).Z, "in no more whispers (" .. new.I .. " I, " .. kindsOf(listTexts(w, c, MIDR)).Z .. " Z)")
	local is = iTo(w, c, NEWR)
	eq(is[1].tok, "k", "her token comes back") eq(is[1].seq, "1", "the first is number 1") eq(is[1].m.what, "f", "a first list")
	if is[2] then eq(is[2].seq, "2", "the second is number 2") end
	for _, e in ipairs(listTexts(w, c, NEWR)) do ok(#e <= 250, "at most 250 bytes: " .. #e) ok(not e:find("[%z\1-\31\127-\255]"), "plain printable text") end
	eq(#w.errors + #w0.errors, 0, "no error")
	T.clean(w) T.clean(w0)
end)

-- a lighthouse with a ring of n, and one rider who reads the code list and has had her first list
local function served(seed, n)
	local w = T.newWorld({ seed = seed })
	local c, RL = lighthouse(w, true)
	ring(w, c, n or 10)
	w:advance(3)
	ask(w, c, NEWR, "", "l", "", NEW, "k0")
	w:advance(8)
	return w, c, RL
end

test("rings codes lighthouse: changes wait and go together as codes in one whisper; a newly open driver does not wait, a driver who closed does", function()
	local w, c, RL = served(SEED + 2)
	RL.K.HOLD_AFTER = 0 -- (as for a rider who has been subscribed a while: the next test has the first 90 s)
	ask(w, c, MIDR, "", "l", "", NEW) -- a rider who reads Z beside her
	w:advance(8)
	local is, tab = iTo(w, c, NEWR)
	local n0, z0 = #is, kindsOf(listTexts(w, c, MIDR)).Z
	eq(table.concat(rowSet(c, listTexts(w, c, NEWR)), ","), table.concat(rowSet(c, listTexts(w, c, MIDR)), ","), "both hold the same first list")
	local was = {}
	for i = 1, 3 do was[i] = tab[c.W.Key(dname(i))] and tab[c.W.Key(dname(i))].code end
	member(w, c, dname(1), 9100) w:advance(5)
	member(w, c, dname(2), 9200) w:advance(5)
	member(w, c, dname(3), 9300) w:advance(4)
	eq(#iTo(w, c, NEWR), n0, "fourteen seconds on, the code rider's changes are still waiting")
	ok(kindsOf(listTexts(w, c, MIDR)).Z - z0 >= 2, "the Z rider has had them one by one (" .. (kindsOf(listTexts(w, c, MIDR)).Z - z0) .. " whispers)")
	w:advance(12)
	is, tab = iTo(w, c, NEWR)
	eq(#is, n0 + 1, "then ONE whisper")
	local last = is[#is]
	eq(last.m.what, "c", "of changes") eq(#last.m.rows, 3, "with the three drivers") eq(last.m.unread, 0, "all read")
	local seen = {}
	for _, r in ipairs(last.m.rows) do seen[r.key] = r end
	for i = 1, 3 do
		local r = seen[c.W.Key(dname(i))]
		ok(r, "driver " .. i .. " is in it")
		if r then eq(r.price, 9000 + i * 100, "with her new price") eq(r.name, dname(i), "read as herself") eq(r.code, was[i], "under the code of the row the rider held") end
	end
	ok(not last.text:find("Test", 1, true), "no name in it: " .. last.text) ok(#last.text <= 60, "three changes in " .. #last.text .. " bytes")
	ok(RL.stats().codes.held >= 1, "the lighthouse counts the batch it held")
	-- a driver opens while another change waits: both go at once (a rider is never kept waiting for a driver she could book)
	eq(RL.K.NEW_HOLD, 0, "a newly open driver waits for nothing") eq(RL.K.GONE_HOLD, 20, "a driver who closed waits as a change does")
	local n1 = #is
	member(w, c, dname(4), 9400) w:advance(2)
	member(w, c, "Newly Open", 7700)
	w:advance(4)
	is = iTo(w, c, NEWR)
	eq(#is, n1 + 1, "the new driver went within seconds, in one whisper")
	local got = {}
	for _, r in ipairs(is[#is].m.rows) do got[r.key] = r end
	local fresh = got[c.W.Key("Newly Open")]
	eq(fresh and fresh.state, "o", "the new driver is told as open") eq(fresh and fresh.price, 7700, "with her price") eq(fresh and fresh.code, nil, "by name")
	eq(got[c.W.Key(dname(4))] and got[c.W.Key(dname(4))].price, 9400, "and the waiting change went with her")
	-- a driver closes: her row waits like a change, then goes as a three-byte item
	local n2 = #is
	w:inject(dname(5), "X~1", "WHISPER", c)
	w:advance(8)
	eq(#iTo(w, c, NEWR), n2, "eight seconds on, the closing still waits")
	w:advance(16)
	is = iTo(w, c, NEWR)
	eq(#is, n2 + 1, "then it goes")
	got = {}
	for _, r in ipairs(is[#is].m.rows) do got[r.key] = r end
	eq(got[c.W.Key(dname(5))] and got[c.W.Key(dname(5))].state, "g", "the driver who closed is told as gone")
	ok(got[c.W.Key(dname(5))] and got[c.W.Key(dname(5))].code, "by her code")
	-- she opens again: back at once, and by code (she never left the table)
	local n3 = #is
	member(w, c, dname(5), 6500)
	w:advance(4)
	is = iTo(w, c, NEWR)
	eq(#is, n3 + 1, "a driver who opens again is told within seconds")
	got = {}
	for _, r in ipairs(is[#is].m.rows) do got[r.key] = r end
	eq(got[c.W.Key(dname(5))] and got[c.W.Key(dname(5))].state, "o", "open again") ok(got[c.W.Key(dname(5))] and got[c.W.Key(dname(5))].code, "by code, not by name")
	ok(RL.stats().codes.items >= 5, "code items sent: " .. RL.stats().codes.items)
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes lighthouse: in her first 90 s a rider gets every change at once, as before; after that they wait; a full table starts anew", function()
	local w, c, RL = served(SEED + 6)
	eq(RL.K.HOLD_AFTER, 90, "a subscription is settled after 90 s") eq(RL.K.PUSH_HOLD, 20, "then changes wait up to 20 s")
	local n0 = #iTo(w, c, NEWR)
	member(w, c, dname(1), 9100) w:advance(4)
	local is = iTo(w, c, NEWR)
	eq(#is, n0 + 1, "a new subscriber has the change within seconds") ok(is[#is].m.rows[1] and is[#is].m.rows[1].code, "by code")
	local prices = {}
	for i = 1, 10 do prices[i] = 6000 + i * 100 end
	prices[1] = 9100
	keep(w, c, 10, 95, prices)
	eq(#iTo(w, c, NEWR), n0 + 1, "nothing changed meanwhile")
	prices[2] = 9200
	member(w, c, dname(2), 9200) w:advance(10)
	eq(#iTo(w, c, NEWR), n0 + 1, "a settled subscriber: ten seconds on the change still waits")
	w:advance(14)
	eq(#iTo(w, c, NEWR), n0 + 2, "and goes within 24 s")
	-- the table is full: mine is emptied after this message, and the next change goes by name
	RL.K.HOLD_AFTER, RL.K.TAB_MAX = 0, 5
	member(w, c, dname(3), 9300) w:advance(25)
	is = iTo(w, c, NEWR)
	ok(is[#is].m.rows[1] and is[#is].m.rows[1].code, "the change that fills the table still goes by code")
	member(w, c, dname(4), 9400) w:advance(25)
	is = iTo(w, c, NEWR)
	eq(is[#is].m.rows[1] and is[#is].m.rows[1].name, dname(4), "the next change is read") eq(is[#is].m.rows[1] and is[#is].m.rows[1].code, nil, "by name: the lighthouse emptied her table")
	eq(is[#is].m.unread, 0, "and the rider, whose table still holds everybody, reads it all")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes lighthouse: a renewal in step keeps the table; a new token, or a number she never sent, starts it empty and the next rows go by name", function()
	local w, c, RL = served(SEED + 3)
	local is, tab, holds = iTo(w, c, NEWR)
	local n0, rows0 = #is, #rowSet(c, listTexts(w, c, NEWR))
	ok(n0 >= 1 and rows0 >= 10, "she has her first list (" .. rows0 .. " rows)")
	w:advance(12)
	ask(w, c, NEWR, "", "l", codesOf(holds), NEW, "k" .. is[#is].seq) -- her renewal: she holds everything, and read every I
	w:advance(3)
	eq(#iTo(w, c, NEWR), n0, "nothing new to say: no whisper") eq(RL.stats().codes.resets, 0, "the table stays")
	member(w, c, dname(6), 9600) w:advance(25)
	is, tab, holds = iTo(w, c, NEWR)
	eq(#is, n0 + 1, "a change after the renewal")
	eq(is[#is].m.rows[1] and is[#is].m.rows[1].key, c.W.Key(dname(6)), "is read as the driver meant") ok(is[#is].m.rows[1] and is[#is].m.rows[1].code, "under her code")
	ok(not is[#is].text:find("Test", 1, true), "with no name")
	-- she lost a message: a new token
	ask(w, c, NEWR, "", "l", codesOf(holds), NEW, "m0")
	w:advance(3)
	eq(RL.stats().codes.resets, 1, "a new token: the lighthouse starts an empty table")
	eq(#iTo(w, c, NEWR), n0 + 1, "her codes show she holds every row: nothing is sent again")
	member(w, c, dname(7), 9700) w:advance(25)
	is, tab, holds = iTo(w, c, NEWR)
	local last = is[#is]
	eq(last.tok, "m", "the new token comes back") eq(last.seq, "1", "counted from her number")
	eq(last.m.rows[1] and last.m.rows[1].name, dname(7), "the change is read") eq(last.m.rows[1] and last.m.rows[1].code, nil, "by name, not by code")
	ok(last.text:find(dname(7), 1, true), "the name is in it")
	-- a number the lighthouse never sent under this token
	w:advance(12)
	ask(w, c, NEWR, "", "l", codesOf(holds), NEW, "m9")
	w:advance(3)
	eq(RL.stats().codes.resets, 2, "a number she never sent: an empty table again")
	member(w, c, dname(7), 9750) w:advance(25)
	is = iTo(w, c, NEWR)
	eq(is[#is].seq, "A", "counted on from the rider's number (9, so 10)") eq(is[#is].m.rows[1] and is[#is].m.rows[1].code, nil, "and by name")
	-- she holds nothing (she reloaded): every row again, by name
	local before = #is
	w:advance(12)
	ask(w, c, NEWR, "", "l", "", NEW, "n0")
	w:advance(8)
	is = iTo(w, c, NEWR)
	local names, coded = 0, 0
	for i = before + 1, #is do
		eq(is[i].tok, "n", "her newest token")
		for _, r in ipairs(is[i].m.rows) do
			if r.code then coded = coded + 1 else names = names + 1 end
		end
	end
	eq(coded, 0, "a rider who holds nothing gets no code") eq(names, rows0, "and every row by name")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes lighthouse: a rider who comes back after her subscription ended gets the drivers she holds as codes, not names; a table kept too long is gone", function()
	local w, c, RL = served(SEED + 4)
	local is, tab = iTo(w, c, NEWR)
	local n0, rows0, alone = #is, #rowSet(c, listTexts(w, c, NEWR)), unique(tab)
	keep(w, c, 10, 300)
	eq(RL.stats().subscribers, 0, "her subscription ended") eq(RL.stats().codes.kept, 1, "her table is kept")
	eq(#iTo(w, c, NEWR), n0, "nothing was sent meanwhile")
	ask(w, c, NEWR, "", "l", "", NEW, "k" .. is[#is].seq) -- she opens her window again: the same token, no first-hand rows
	w:advance(8)
	is = iTo(w, c, NEWR)
	ok(#is > n0, "she is answered")
	local coded, names, bytes = 0, 0, 0
	for i = n0 + 1, #is do
		eq(is[i].m.what, "f", "a first list") eq(is[i].m.unread, 0, "every code is read")
		bytes = bytes + #is[i].text
		for _, r in ipairs(is[i].m.rows) do
			if r.code then coded = coded + 1 else names = names + 1 end
		end
	end
	eq(coded + names, rows0, "the whole list again") eq(coded, alone, "every driver whose code is hers alone by code (" .. coded .. " of " .. rows0 .. ")")
	ok(coded >= rows0 - 2, "nearly all of them")
	eq(#is - n0, 1, "in one whisper") ok(bytes <= 12 + rows0 * 8 + names * 20, "of " .. bytes .. " bytes")
	eq(RL.stats().codes.kept, 0, "the kept table is hers again")
	-- kept too long
	RL.K.TAB_KEEP = 30
	local n1 = #is
	keep(w, c, 10, 320)
	eq(RL.stats().codes.kept, 0, "after K.TAB_KEEP the table is dropped")
	ask(w, c, NEWR, "", "l", "", NEW, "k" .. is[#is].seq)
	w:advance(8)
	is = iTo(w, c, NEWR)
	coded = 0
	for i = n1 + 1, #is do
		for _, r in ipairs(is[i].m.rows) do if r.code then coded = coded + 1 end end
	end
	ok(#is > n1, "she is answered") eq(coded, 0, "by name: the lighthouse holds no table of hers")
	eq(is[n1 + 1].seq, RL.seqChar((is[n1].seq:byte() < 58 and is[n1].seq:byte() - 48 or 0) + 1), "numbered on from her number")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes lighthouse: an I the outbox refuses uses no number and empties the table; past K.SEQ_AHEAD unconfirmed numbers she sends Z until the rider renews", function()
	local w, c, RL = served(SEED + 5)
	local is, tab = iTo(w, c, NEWR)
	local n0 = #is
	local send, refuse = c.W.SendTo, true
	c.W.SendTo = function(addr, kind, ...)
		if kind == "I" and refuse then refuse = false return false end
		return send(addr, kind, ...)
	end
	member(w, c, dname(1), 9100) w:advance(25)
	eq(#iTo(w, c, NEWR), n0, "the refused I never left") eq(refuse, false, "(it was refused)")
	member(w, c, dname(2), 9200) w:advance(25)
	is = iTo(w, c, NEWR)
	eq(#is, n0 + 1, "the next change goes")
	eq(is[#is].seq, RL.seqChar(n0 + 1), "under the number the refused one did not use: the rider sees no gap")
	eq(is[#is].m.rows[1] and is[#is].m.rows[1].code, nil, "by name: the table started empty") eq(is[#is].m.unread, 0, "nothing unread")
	c.W.SendTo = send
	-- numbers running ahead of what her renewals confirmed
	RL.K.SEQ_AHEAD = n0 + 2
	member(w, c, dname(3), 9300) w:advance(25)
	is = iTo(w, c, NEWR)
	eq(#is, n0 + 2, "one more I")
	local z0 = kindsOf(listTexts(w, c, NEWR)).Z
	member(w, c, dname(4), 9400) w:advance(25)
	eq(#iTo(w, c, NEWR), n0 + 2, "then no I") eq(kindsOf(listTexts(w, c, NEWR)).Z, z0 + 1, "but a Z: the numbers may not run further ahead")
	is, tab = iTo(w, c, NEWR)
	ask(w, c, NEWR, "", "l", "", NEW, "k" .. is[#is].seq) -- (no codes: she asks for everything, to keep this short)
	w:advance(8)
	local after = iTo(w, c, NEWR)
	ok(#after > n0 + 2, "after her renewal she gets I again")
	eq(after[#after].m.unread, 0, "and reads every code: a Z in between changes no table")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- The rider side (a bot is the lighthouse; world:inject gives her D and her lists)
---------------------------------------------------------------------------

local TESTCHAR = T.TESTCHAR
local LH = "Light House"

local function listRider(w, known, ver, codes)
	local r = R.rider(w, TESTCHAR, { rewrite = R.onLists, version = ver or NEW, packed = true, codes = codes ~= false })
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

local function trow(name, price, state) return { name = name, state = state or "o", price = price or 6000, age = 5, mark = 1 } end
local function gone(name) return { name = name, state = "g", price = 0, age = 3, mark = 1 } end

local function handHome(seed, ver, codes, before)
	local w = T.newWorld({ seed = seed })
	local r = listRider(w, { LH }, ver, codes)
	w:addBot(LH, { spot = SPOT })
	T.settle(w)
	if before then before(w, r) end
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	w:advance(4)
	return w, r
end

local function listQs(w, r)
	local out = {}
	for _, q in ipairs(qsFrom(w, r)) do
		if q.to:lower() == LH:lower() and q.ask == "l" then out[#out + 1] = q end
	end
	return out
end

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

local function listed(r, name) return r.W.drivers[r.W.Key(name)] end

-- field 8 of the rider's last list question to the home: her token, the number of the last I she read
local function syncOf(w, r)
	local qs = listQs(w, r)
	local f8 = qs[#qs] and qs[#qs].fields[8] or ""
	return f8:sub(1, 1), f8:sub(2, 2), f8
end

-- The bot lighthouse's side of the code list: lh = { tab, n, tok }. Her next I (numbered n + 1, under the token of the rider's
-- last question when lh has none yet) with these rows; opt.lost: built (her table moves on) but never delivered.
local function iFrom(w, r, lh, what, rows, opt)
	opt = opt or {}
	for _, x in ipairs(rows) do
		x.place = x.place or SPOT
		if not opt.invented and not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local RL = r.W.Mod("Net.RingList")
	lh.n = lh.n + 1
	lh.tok = lh.tok or (syncOf(w, r))
	local fields, _, _, refs = RL.buildI(what, rows, lh.tab, lh.tok .. RL.seqChar(lh.n), what == "f" and SPOT or nil) -- (as the lighthouse: a c names no place of its own)
	local text = r.W.Encode("I", unpack(fields))
	if not opt.lost then w:inject(LH, text, "WHISPER", r) end
	return text, refs
end

local function zFrom(w, r, kind, from, what, rows, unknown, invented)
	if not w:player(from) then w:addBot(from, { spot = SPOT }) end
	for _, x in ipairs(rows or {}) do
		x.place = x.place or SPOT
		if not invented and not w:player(x.name) then w:addBot(x.name, { spot = SPOT }) end
	end
	local RL = r.W.Mod("Net.RingList")
	local fields = kind == "Z" and RL.buildZ(what, rows, unknown, SPOT) or RL.buildM(what, rows, unknown, SPOT)
	local text = r.W.Encode(kind, unpack(fields))
	w:inject(from, text, "WHISPER", r)
	return text
end

local function drivers(r)
	local out = {}
	for key, d in pairs(r.W.drivers) do out[key] = { told = d.told == true, state = d.state, price = d.price, dest = d.dest } end
	return out
end

test("rings codes rider: her list question carries field 8 after her version; a 2.6.4 home gets the 2.6.4 question byte for byte; below 2.6.5 or switched off there is no field 8 and an I is ignored", function()
	local w, r = handHome(SEED + 20, NEW, true)
	local qs = listQs(w, r)
	ok(#qs >= 1, "a list question went to the home")
	if qs[1] then
		eq(#qs[1].fields, 8, "eight fields") eq(qs[1].fields[7], NEW, "field 7 is her version")
		ok(qs[1].fields[8]:match("^%w0$"), "field 8 is her token and 0, nothing read yet: " .. tostring(qs[1].fields[8]))
		eq(qs[1].text, r.W.Encode("Q", qs[1].fields[1], "", "", SPOT, "l", qs[1].fields[6], NEW, qs[1].fields[8]), "the question of 2.6.5 with one field added")
		ok(#qs[1].text <= 250, "within 250 bytes")
	end
	for _, q in ipairs(qsFrom(w, r)) do
		if q.ask ~= "l" then ok(#q.fields <= 7, "no field 8 on a question that asks for no list (" .. tostring(q.ask) .. ")") end
	end
	T.clean(w)
	-- a home whose D showed 2.6.4
	w, r = handHome(SEED + 21, NEW, true, function(w2, r2) dFrom(w2, r2, LH, OLD) end)
	qs = listQs(w, r)
	ok(#qs >= 1, "a list question went to the 2.6.4 home")
	if qs[1] then
		eq(#qs[1].fields, 6, "six fields: neither field 7 nor 8")
		eq(qs[1].text, r.W.Encode("Q", qs[1].fields[1], "", "", SPOT, "l", qs[1].fields[6]), "byte for byte the 2.6.4 question")
	end
	T.clean(w)
	-- the code list switched off: the question of the packed list, and an I is ignored
	w, r = handHome(SEED + 22, NEW, false)
	qs = listQs(w, r)
	if qs[1] then
		eq(#qs[1].fields, 7, "seven fields: no field 8")
		eq(qs[1].text, r.W.Encode("Q", qs[1].fields[1], "", "", SPOT, "l", qs[1].fields[6], NEW), "byte for byte the question of the packed list")
	end
	dFrom(w, r, LH, NEW)
	w:addBot("Ana Smith", { spot = SPOT })
	w:inject(LH, r.W.Encode("I", "1", "fk1", SPOT, "P101D0SAna Smith"), "WHISPER", r)
	w:advance(2)
	eq(listed(r, "Ana Smith"), nil, "switched off: an I is ignored")
	T.clean(w)
	-- a rider of 2.6.4
	w, r = handHome(SEED + 23, OLD, true)
	qs = listQs(w, r)
	if qs[1] then eq(#qs[1].fields, 6, "a 2.6.4 rider adds neither field") end
	ok(not r.W.Mod("Net.RingList").codesOn(), "she does not speak the code list")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

-- The same morning told to the rider as Z or as I: a first list of four, then a price, a state and a leaving.
local function story(kind)
	local w, r = handHome(SEED + 24, NEW, true)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH, NEW)
	local lh, texts = { tab = {}, n = 0 }, {}
	local function say(what, rows)
		if kind == "I" then texts[#texts + 1] = iFrom(w, r, lh, what, rows) else texts[#texts + 1] = zFrom(w, r, kind, LH, what, rows) end
		w:advance(2)
	end
	say("f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300), trow("Dee Marsh", 6400) })
	local first = R.digest(drivers(r))
	say("c", { trow("Bea Jones", 7000), trow("Cal Stone", 6300, "b"), gone("Ana Smith") })
	say("c", { trow("Dee Marsh", 6400, "p"), trow("Eve Lind", 6500) })
	local out = { first = first, drivers = drivers(r), texts = texts, home = tostring(Mod.home()), sync = Mod.listStats().sync, errors = #w.errors,
		bea = listed(r, "Bea Jones") and listed(r, "Bea Jones").price, ana = listed(r, "Ana Smith") ~= nil, eve = listed(r, "Eve Lind") ~= nil,
		malformed = r.W.Mod("Net.RingList").stats().malformed }
	T.clean(w)
	return out
end

test("rings codes rider: rows told by code end as the rows told by Z or M: the same drivers, states, prices; the change whisper has no name in it", function()
	local i, z, m = story("I"), story("Z"), story("M")
	eq(i.home, z.home, "the same home") ok(i.home ~= "nil", "and she has one")
	eq(i.first, z.first, "the first list is the same list")
	eq(R.digest(i.drivers), R.digest(z.drivers), "after the changes: the same drivers with the same state, price and place as by Z")
	eq(R.digest(i.drivers), R.digest(m.drivers), "and as by M")
	eq(i.bea, 7000, "the new price came through a code") eq(i.ana, false, "the driver who left is gone") eq(i.eve, true, "a new driver came by name")
	ok(not i.texts[2]:find("Jones", 1, true) and not i.texts[2]:find("Stone", 1, true) and not i.texts[2]:find("Smith", 1, true), "no name in the change whisper: " .. i.texts[2])
	ok(#i.texts[2] <= #z.texts[2] * 0.6, "well under the bytes of the Z (" .. #i.texts[2] .. " / " .. #z.texts[2] .. ")")
	ok(#z.texts[2] < #m.texts[2], "(and the Z is shorter than the M: " .. #m.texts[2] .. ")")
	eq(i.sync.read, 4, "four rows read under a code") eq(i.sync.breaks, 0, "no token ended") eq(i.sync.unread, 0, "nothing unread")
	eq(z.sync.read, 0, "by Z: none") eq(i.malformed, 0, "nothing malformed")
	eq(i.errors + z.errors + m.errors, 0, "no error")
end)

test("rings codes rider: a lost message: the next one is not read by code, her rows stay as they were, and she asks again within seconds with a new token", function()
	local w, r = handHome(SEED + 25, NEW, true)
	local Mod = r.W.Mod("Net.RingRider")
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300) })
	w:advance(2)
	eq(Mod.home(), r.W.Key(LH), "she has her home") eq(listed(r, "Bea Jones") and listed(r, "Bea Jones").price, 6200, "and its rows")
	local tok0 = syncOf(w, r)
	iFrom(w, r, lh, "c", { gone("Ana Smith") }, { lost = true }) -- number 2 never arrives
	iFrom(w, r, lh, "c", { trow("Bea Jones", 9999) }) -- number 3: a code item
	w:advance(2)
	eq(listed(r, "Bea Jones").price, 6200, "the row is as it was: a code after a gap is not read")
	eq(Mod.listStats().sync.breaks, 1, "her token ended") eq(Mod.listStats().sync.read, 0, "nothing was read under a code")
	iFrom(w, r, lh, "c", { trow("Cal Stone", 8888) }) -- number 4, still under the old token
	w:advance(2)
	eq(listed(r, "Cal Stone").price, 6300, "a later message under the old token is not read either") eq(Mod.listStats().sync.breaks, 1, "(and ends nothing twice)")
	local before = #listQs(w, r)
	tend(w, r, NEW, 20)
	local qs = listQs(w, r)
	eq(#qs, before + 1, "she asked her home again within 20 s")
	local tok1, last1 = syncOf(w, r)
	ok(tok1 ~= tok0 and tok1:match("^%w$"), "with a new token (" .. tostring(tok0) .. " -> " .. tostring(tok1) .. ")") eq(last1, "0", "and nothing read under it")
	-- the lighthouse starts anew for the token and says what her codes lack, by name
	lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "c", { gone("Ana Smith"), trow("Bea Jones", 9999), trow("Cal Stone", 8888) })
	w:advance(2)
	eq(listed(r, "Ana Smith"), nil, "now the driver who left is gone") eq(listed(r, "Bea Jones").price, 9999, "and the prices are right") eq(listed(r, "Cal Stone").price, 8888, "both")
	iFrom(w, r, lh, "c", { trow("Bea Jones", 7777) })
	w:advance(2)
	eq(listed(r, "Bea Jones").price, 7777, "and codes are read again under the new token") eq(Mod.listStats().sync.read, 1, "one row by code")
	eq(Mod.home(), r.W.Key(LH), "she kept her home throughout")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

-- A leaves (2), B takes her code (3), B turns busy under that code (4). lost: the numbers that never arrive.
local function takeover(lost)
	local w, r = handHome(SEED + 26, NEW, true)
	local Mod, RL = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingList")
	local A, B, X = twins(RL, r.W.Key)
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "f", { trow(A), trow("Dee Marsh", 6400) })
	w:advance(2)
	local a0 = listed(r, A) and (listed(r, A).state .. ":" .. listed(r, A).price)
	iFrom(w, r, lh, "c", { gone(A) }, { lost = lost[2] }) w:advance(1)
	iFrom(w, r, lh, "c", { trow(B) }, { lost = lost[3] }) w:advance(1)
	local _, refs = iFrom(w, r, lh, "c", { trow(B, 6000, "b") }, { lost = lost[4] })
	w:advance(2)
	local out = { A = A, B = B, X = X, ref = refs[1], a0 = a0, a = listed(r, A) and (listed(r, A).state .. ":" .. listed(r, A).price),
		b = listed(r, B) and listed(r, B).state, sync = Mod.listStats().sync, w = w, r = r }
	return out
end

test("rings codes rider: a driver logs off and another takes her code: never the first driver under it, whatever was lost on the way", function()
	local all = takeover({})
	eq(all.ref and all.ref.code, all.X, "the lighthouse sent the newcomer's change under the code the first driver had")
	eq(all.ref and all.ref.key, all.r.W.Key(all.B), "meaning the newcomer")
	eq(all.a, nil, "nothing lost: the first driver is gone") ok(all.b and all.b ~= "open", "and the newcomer is busy: " .. tostring(all.b))
	eq(all.sync.breaks, 0, "no token ended") eq(all.sync.read, 2, "two rows read by code")
	eq(#all.w.errors, 0, "no error") T.clean(all.w)
	-- the leaving and the newcomer's row lost: under the code she still holds the first driver
	local two = takeover({ [2] = true, [3] = true })
	eq(two.a, two.a0, "the first driver's row is exactly as it was: not busy") eq(two.b, nil, "the newcomer is not listed")
	eq(two.sync.read, 0, "nothing was read under a code") eq(two.sync.breaks, 1, "the gap ended her token")
	eq(#two.w.errors, 0, "no error") T.clean(two.w)
	-- only the leaving lost
	local one = takeover({ [2] = true })
	eq(one.a, one.a0, "the first driver's row is as it was") eq(one.b, "open", "the newcomer came by name and is open: her change was not read under the old token")
	eq(one.sync.read, 0, "nothing was read under a code") eq(one.sync.breaks, 1, "one token ended")
	-- her renewal: the lighthouse says what her codes lack by name, and all is right
	tend(one.w, one.r, NEW, 20)
	local lh = { tab = {}, n = 0 }
	iFrom(one.w, one.r, lh, "c", { gone(one.A), trow(one.B, 6000, "b") })
	one.w:advance(2)
	eq(listed(one.r, one.A), nil, "after her renewal the first driver is gone") ok(listed(one.r, one.B).state ~= "open", "and the newcomer is busy")
	eq(#one.w.errors, 0, "no error") T.clean(one.w)
	-- only the newcomer's row lost
	local three = takeover({ [3] = true })
	eq(three.a, nil, "the leaving was read") eq(three.b, nil, "the newcomer never came, and nothing is listed under her code")
	eq(three.sync.breaks, 1, "the gap ended her token")
	eq(#three.w.errors, 0, "no error") T.clean(three.w)
end)

test("rings codes rider: a rider who reloads starts with no table and reads no code of the lighthouse's old numbers; a foreign token and a repeated number are not read", function()
	local w, r = handHome(SEED + 27, NEW, true)
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) })
	w:advance(2)
	iFrom(w, r, lh, "c", { trow("Ana Smith", 6150) })
	w:advance(2)
	eq(listed(r, "Ana Smith").price, 6150, "codes are read")
	local tok0 = syncOf(w, r)
	-- a repeated number
	lh.n = lh.n - 1
	local keepTab = copy(lh.tab)
	iFrom(w, r, lh, "c", { trow("Ana Smith", 6199) })
	w:advance(2)
	eq(listed(r, "Ana Smith").price, 6150, "a number she has read already is not read again")
	eq(r.W.Mod("Net.RingRider").listStats().sync.breaks, 1, "and ends her token")
	lh.tab = keepTab
	-- she reloads
	local r2 = w:reload(r)
	r2.W.VERSION = NEW -- (the harness reloads at the version of the tree: she is still a 2.6.5 client)
	r2.W.Mod("Net.RingList").K.TURN_ON = false -- (the reload loads the switches as shipped: this scene is the home's code list)
	w:splitChannel(r2, "lonely")
	w:advance(2)
	r2.W.Mod("Net.RingRider").want(SPOT)
	r2.W.UI.Toggle(true)
	w:advance(4)
	local _, last = syncOf(w, r2)
	eq(last, "0", "after a reload her question says: nothing read")
	dFrom(w, r2, LH, NEW)
	iFrom(w, r2, lh, "c", { trow("Bea Jones", 9999) }) -- the lighthouse has not had her new question yet: her old token, her old numbers
	w:advance(2)
	ok(not (listed(r2, "Bea Jones") and listed(r2, "Bea Jones").price == 9999), "a code from before the reload is not read")
	eq(r2.W.Mod("Net.RingRider").listStats().sync.read, 0, "nothing read under a code")
	-- a foreign token, the right number
	local tok2 = syncOf(w, r2)
	local other = tok2 == "q" and "r" or "q"
	w:inject(LH, r2.W.Encode("I", "1", "c" .. other .. "1", "", "=" .. lh.tab[r2.W.Key("Bea Jones")].code .. "100A"), "WHISPER", r2)
	w:advance(2)
	eq(r2.W.Mod("Net.RingRider").listStats().sync.read, 0, "a token that is not hers: not read")
	-- the lighthouse hears her new question and starts anew: by name, then by code
	lh = { tab = {}, n = 0 }
	iFrom(w, r2, lh, "f", { trow("Ana Smith", 6150), trow("Bea Jones", 9999) })
	w:advance(2)
	eq(listed(r2, "Bea Jones") and listed(r2, "Bea Jones").price, 9999, "the first list after the reload comes by name")
	iFrom(w, r2, lh, "c", { trow("Bea Jones", 8000) })
	w:advance(2)
	eq(listed(r2, "Bea Jones").price, 8000, "and then codes are read") eq(r2.W.Mod("Net.RingRider").listStats().sync.read, 1, "one row by code")
	ok(tok0 ~= nil, "(she had a token before)")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes rider: an error while an I is being read ends her token: the half-read table is never used", function()
	local w, r = handHome(SEED + 19, NEW, true)
	local Mod, RL = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingList")
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) })
	w:advance(2)
	local real, errs = RL.parseI, RL.stats().errors
	RL.parseI = function() error("broken on purpose") end
	iFrom(w, r, lh, "c", { trow("Ana Smith", 6150) })
	w:advance(1)
	RL.parseI = real
	eq(RL.stats().errors, errs + 1, "the error is counted, not shown") eq(Mod.listStats().sync.breaks, 1, "and her token ends")
	iFrom(w, r, lh, "c", { trow("Bea Jones", 9999) }) -- the next number, under the old token
	w:advance(2)
	eq(listed(r, "Bea Jones").price, 6200, "the next message is not read by code") eq(Mod.listStats().sync.read, 0, "nothing was read under a code")
	T.clean(w)
end)

test("rings codes rider: a table past K.TAB_MAX drivers ends her token: the rows are kept, the next question has a new token", function()
	local w, r = handHome(SEED + 29, NEW, true)
	local Mod = r.W.Mod("Net.RingRider")
	r.W.Mod("Net.RingList").K.TAB_MAX = 3
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	local tok0 = syncOf(w, r)
	iFrom(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300) })
	w:advance(2)
	eq(Mod.listStats().sync.breaks, 0, "three drivers: within the table")
	iFrom(w, r, lh, "c", { trow("Dee Marsh", 6400) })
	w:advance(2)
	eq(Mod.listStats().sync.breaks, 1, "a fourth: her token ends") ok(listed(r, "Dee Marsh") and listed(r, "Ana Smith"), "and every row is kept")
	tend(w, r, NEW, 20)
	local tok1, last1 = syncOf(w, r)
	ok(tok1 ~= tok0, "her next question has a new token") eq(last1, "0", "and nothing read under it")
	eq(Mod.home(), r.W.Key(LH), "she kept her home")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

test("rings codes rider: a Z from her home between two I changes no table; a bad I counts as malformed as a bad M does", function()
	local w, r = handHome(SEED + 28, NEW, true)
	local RL, G, Mod = r.W.Mod("Net.RingList"), r.W.Mod("Net.RingGuard"), r.W.Mod("Net.RingRider")
	dFrom(w, r, LH, NEW)
	local lh = { tab = {}, n = 0 }
	iFrom(w, r, lh, "f", { trow("Ana Smith", 6100), trow("Bea Jones", 6200) })
	w:advance(2)
	zFrom(w, r, "Z", LH, "c", { trow("Ana Smith", 6500) })
	w:advance(2)
	eq(listed(r, "Ana Smith").price, 6500, "the Z is read as ever")
	iFrom(w, r, lh, "c", { trow("Ana Smith", 6600), trow("Bea Jones", 6700) })
	w:advance(2)
	eq(listed(r, "Ana Smith").price, 6600, "and the next I is read by code") eq(listed(r, "Bea Jones").price, 6700, "both rows")
	eq(Mod.listStats().sync.breaks, 0, "no token ended") eq(Mod.listStats().sync.read, 2, "two rows by code")
	local before = RL.stats().malformed
	local tok = syncOf(w, r)
	w:inject(LH, r.W.Encode("I", "1", "c" .. tok .. RL.seqChar(lh.n + 1), "", "P101D0SCal Stone", "nonsense"), "WHISPER", r)
	w:advance(1)
	eq(RL.stats().malformed, before + 1, "a bad row: malformed") eq(Mod.listStats().sync.breaks, 1, "and her token ends: the table may have missed a row")
	w:inject(LH, r.W.Encode("I", "1", "x", ""), "WHISPER", r)
	w:advance(1)
	eq(RL.stats().malformed, before + 2, "an I that cannot be read: malformed")
	local many = { "I", "1", "ck1", "" }
	for _ = 1, 3 do many[#many + 1] = "=" .. string.rep("zz7", 14) end
	w:inject(LH, r.W.Encode(unpack(many)), "WHISPER", r)
	w:advance(1)
	eq(RL.stats().malformed, before + 3, "more than forty drivers: malformed")
	ok(G.ignored(r.W.Key(LH)), "three malformed lists in a minute: the sender is ignored, as with M")
	eq(#w.errors, 0, "no error")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Trust: the same rows by M and by I
---------------------------------------------------------------------------

-- The lying home of the packed-list tests (three invented names among three real ones, then a second opinion that knows
-- none of the invented), with the home's lists as kind "M" or "I". The second opinion is an M in both.
local function lyingHome(kind)
	local w, r = handHome(SEED + 30, NEW, true)
	local Mod, TR, codec = r.W.Mod("Net.RingRider"), r.W.Mod("Net.RingTrust"), r.W.Mod("Net.RingList")
	local SO = "Sec Opinion"
	dFrom(w, r, SO, NEW, 6200)
	dFrom(w, r, LH, NEW)
	local fakes = { "Fake Onea", "Fake Twob", "Fake Threec" }
	local lh = { tab = {}, n = 0 }
	local function say(what, rows, invented)
		if kind == "I" then iFrom(w, r, lh, what, rows, { invented = invented }) else zFrom(w, r, "M", LH, what, rows, nil, invented) end
	end
	say("f", { trow(fakes[1], 5500), trow(fakes[2], 5600), trow(fakes[3], 5700) }, true)
	say("c", { trow("Ana Smith", 6100), trow("Bea Jones", 6200), trow("Cal Stone", 6300) })
	w:advance(2)
	say("c", { trow("Bea Jones", 6250), trow(fakes[2], 5650) }, true) -- (by I: two code items)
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
	zFrom(w, r, "M", SO, "s", {}, unknown)
	tend(w, r, NEW, 90)
	local qs = {}
	for _, q in ipairs(qsFrom(w, r)) do qs[#qs + 1] = q.to:lower() .. ":" .. tostring(q.ask) end
	local rider = Mod.stats()
	local read = rider.lists and rider.lists.sync and rider.lists.sync.read
	if rider.lists then rider.lists.sync = nil end -- (how the rows came is the one thing that differs)
	local out = { told0 = told0, asked = gotQ ~= nil, drivers = drivers(r), trust = TR.stats(), rider = rider, questions = qs, read = read,
		marked = TR.marked(r.W.Key(LH)), distrusted = TR.distrusted(r.W.Key(LH)), home = tostring(Mod.home()),
		fakesLeft = (listed(r, fakes[1]) and 1 or 0) + (listed(r, fakes[2]) and 1 or 0) + (listed(r, fakes[3]) and 1 or 0),
		errors = #w.errors }
	T.clean(w)
	return out
end

test("rings codes trust: the same rows by M and by I end in the same verdicts: the same rows held, strikes, marked home and questions", function()
	local m, i = lyingHome("M"), lyingHome("I")
	eq(m.told0, 6, "by M: six told rows") eq(i.told0, 6, "by I: six told rows")
	ok(m.asked and i.asked, "a second opinion was asked in both")
	eq(i.read, 2, "by I two rows came under a code") eq(m.read, 0, "by M none")
	eq(i.fakesLeft, 0, "by I: the invented names are gone after the second opinion") eq(m.fakesLeft, 0, "by M: gone too")
	eq(R.digest(i.drivers), R.digest(m.drivers), "the same drivers, told or not, with the same state, price and place")
	eq(R.digest(i.trust), R.digest(m.trust), "Net.RingTrust's numbers are the same")
	eq(R.digest(i.rider), R.digest(m.rider), "the rider part's numbers are the same")
	eq(tostring(i.marked), tostring(m.marked), "the home is marked alike") eq(tostring(i.distrusted), tostring(m.distrusted), "and distrusted alike")
	eq(i.home, m.home, "the same home at the end")
	eq(table.concat(i.questions, ","), table.concat(m.questions, ","), "she whispered the same questions to the same drivers")
	eq(i.errors + m.errors, 0, "no error")
end)

---------------------------------------------------------------------------
-- Real clients: fourteen drivers at one place, a rider of 2.6.5 and one of 2.6.4
---------------------------------------------------------------------------

local function scene(riderVer, codes)
	local w = T.newWorld({ seed = SEED + 40 })
	local ds = {}
	for i = 1, 14 do ds[i] = R.driver(w, dname(i), { netOnly = true, rewrite = R.onLists, spot = SPOT, version = NEW, packed = true, codes = codes }) end
	T.settle(w)
	for i = 1, 14 do T.goOnline(ds[i], { price = 6000 + i * 100 }) end
	w:advance(30)
	local r = listRider(w, { dname(1) }, riderVer, codes)
	r.W.Mod("Net.RingRider").want(SPOT)
	r.W.UI.Toggle(true)
	local at
	for s = 1, 120 do
		w:advance(1)
		local n = 0
		for i = 1, 14 do if listed(r, dname(i)) then n = n + 1 end end
		if n == 14 then at = s break end
	end
	-- a driver logs off; the rider's row of her goes
	w:logout(ds[9])
	local goneAt
	for s = 1, 240 do
		w:advance(1)
		local d = listed(r, dname(9))
		if not d or d.state ~= "open" then goneAt = s break end
	end
	w:advance(260) -- renewals
	local to = r.player.name:lower()
	local n = { M = 0, Z = 0, I = 0, S = 0 } -- (S: a second opinion, which is an M or a Z whatever she reads)
	for _, e in ipairs(w:messages(nil, nil, "WHISPER")) do
		local kind = e.text:match("^(%u)~")
		if n[kind] and e.target and e.target:lower() == to then
			local _, _, f = r.W.Decode(e.text)
			if kind ~= "I" and f and f[2] == "s" then n.S = n.S + 1 else n[kind] = n[kind] + 1 end
		end
	end
	local left = 0
	for i = 1, 14 do if i ~= 9 and listed(r, dname(i)) then left = left + 1 end end
	local out = { at = at, goneAt = goneAt, n = n, left = left, sync = r.W.Mod("Net.RingRider").listStats().sync, errors = #w.errors,
		}
	T.clean(w)
	return out
end

test("rings codes: fourteen 2.6.5 drivers: a 2.6.5 rider lists them from I alone, loses the driver who logged off, never breaks; a 2.6.4 rider beside the same drivers gets M alone", function()
	local new, old, packed = scene(NEW, true), scene(OLD, true), scene(NEW, false)
	ok(new.at, "the 2.6.5 rider lists all fourteen within two minutes") ok(old.at, "the 2.6.4 rider too") ok(packed.at, "and the rider of the packed list")
	ok(new.n.I >= 1, "the 2.6.5 rider got I (" .. new.n.I .. ")") eq(new.n.M + new.n.Z, 0, "and neither M nor Z")
	eq(old.n.I + old.n.Z, 0, "the 2.6.4 rider got neither I nor Z") ok(old.n.M >= 3, "she got M (" .. old.n.M .. ")")
	eq(packed.n.I, 0, "with the code list off nobody gets an I") ok(packed.n.Z >= 1, "the rider gets Z (" .. packed.n.Z .. ")")
	ok(new.n.I <= packed.n.Z, "the code list takes no more list whispers than the packed list: " .. new.n.I .. " I against " .. packed.n.Z .. " Z")
	ok(new.goneAt, "the driver who logged off left the 2.6.5 rider's list") ok(old.goneAt, "and the 2.6.4 rider's")
	eq(new.left, 13, "the other thirteen are still listed after the renewals") eq(new.sync.breaks, 0, "her token never ended") eq(new.sync.unread, 0, "no code went unread")
	eq(new.errors + old.errors + packed.errors, 0, "no error")
end)
