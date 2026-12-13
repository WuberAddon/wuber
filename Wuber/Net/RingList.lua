-- Module: Net.RingList
-- Purpose: The list message (kind M) and the extra fields at the end of the question (kind Q) of the rings build, driver
--   side: the codec (building, reading and cleaning them), the lighthouse (an open driver gives her ring's list to riders,
--   pushes changes, gives a second opinion) and the driver-to-driver pull (what she does with pulled rows).
--   Part of the rings build: all of it sits behind TWO switches in Core.Base (both off): W.RINGS_ON (the whole build) and
--   W.RINGS_LISTS_ON (the list message and the new Q fields; needs W.RINGS_ON). It does nothing at load but define
--   functions and its constants table. With either switch off an M is an unknown kind, as today.
-- API: Mod.on, Mod.ensure, Mod.code, Mod.codesOf, Mod.letter, Mod.encodeRow, Mod.decodeRow, Mod.buildM, Mod.parseM,
--   Mod.qFields, Mod.parseQ, Mod.K; Mod.subscribers, Mod.subscribed, Mod.provisional, Mod.stats; for the hooks: Mod.tick,
--   Mod.asked, Mod.heard, Mod.checkFields, Mod.checkQ, Mod.provSlot; for the trust part: Mod.dropFrom; the packed list
--   (2.6.5): Mod.packRow, Mod.unpackRow, Mod.buildZ, Mod.parseZ, Mod.verFor, Mod.heardZ; the code list (2.6.5): Mod.packCode,
--   Mod.unpackCode, Mod.buildI, Mod.parseI, Mod.peekI, Mod.seqChar, Mod.codesOn, Mod.heardI
-- Internals: K (the constants table), S (the state), registered, stage, offerRows, ringRows, heldRows, lacking, lighthouse,
--   secondOpinion, driverCheck, owe, detect, pushOwed, pull, addProv, step, placeFlag, readHeader (also Mod.readHeader), noteNamed
-- Uses: Core.Base (looked up when called: Net.Base, Net.Beacons, Net.Discovery, Net.Rings, Net.RingBudget; optional: Net.RingGuard,
--   Net.RingTrust, Net.RingRider)
-- Later: Net.Inbox and Net.Beacons call in through one-line hooks (marked "-- rings"); Net.RingRider builds on the codec
-- Events: none at load; the kind M is registered (W.NetKind) the first time a call finds both switches on
-- Standalone: no
-- Test: tests/net/rings_list_test.lua
-- What a rider holds (sub.held, noted with the time) is noted when a message is BUILT, not when the send worked: the budget
--   and the outbox give no word back. A failed or lost send therefore costs at most this: a row her full field of codes (30)
--   leaves out is trusted for one renewal only (told since her previous renewal), and then sent again; an empty field of codes
--   always means "I hold nothing" and clears the record.
-- From: new in Wuber 2.6.4
--
-- The wire (the codec below is the one place that knows it):
--   Q (by whisper), new fields after today's three: 4 = the place wanted (at most 32 bytes, cleaned like the place of a D),
--     5 = what is asked ("l" the list, "s" a second opinion, "d" a driver's check), 6 = the check codes of the rows the
--     asker already holds (two characters each). Anything else in field 5 is today's question.
--   M (by whisper only): M~proto~f1~f2~f3~f4~row~row...  f1 "1"/"0" the sender hears the channel, f2 what this is
--     ("f" first list, "c" changes, "s" second opinion, "d" answer to a driver's check), f3 the places of the rows, f4 for
--     "s" the asker's codes that match none of the sender's rows. A row is name:state:price:age:mark[:i] (state o b p g,
--     price in whole copper, age in seconds 0..999, mark 1 = heard from her myself, 0 = told, i = the 1-based index of the
--     row's place in f3; no ":i" means place 1). At most 6 rows, 250 bytes.
--   f3 is a LIST of places joined by ";" (W.Encode strips "|" from a field, so "|" cannot be the separator; a cleaned place
--     has no ";"), at most 60 bytes in all and 32 a place; each place is a driver's own destination as her D carries it, and
--     one message may hold rows of several places (an empty place is allowed: "Ratchet;;Orgrimmar"). The first spelling of
--     a place met is the one written; places compare by W.NormPlace. A row whose index points at no place is bad.
--   The check code of a row: two base-36 characters of a small hash of  key|stateLetter|price|place  (Mod.code), the place
--     being W.NormPlace of the cleaned place ("" when none), so a driver who only moves to another place is news.
--   One limit is the encoder's: W.Encode shortens a text field to 60 bytes, so at most 30 codes (60 characters) are SENT in
--   a field; up to 40 are accepted.
--
-- The packed list (kind Z, new in 2.6.5): the same rows as an M in fewer bytes, so one whisper holds up to K.PACKED_ROWS
-- (12) drivers instead of 6 and a busy lighthouse spends fewer whispers on a list. M and Q are frozen as 2.6.4 shipped them;
-- Z is another kind beside them, and plain printable text like them (letters and digits before the name; no raw bytes).
--   Z (by whisper only): Z~proto~f1~f2~f3~f4~row~row...  f1, f3 and f4 are those of an M, f2 is "f", "c" or "s" (a driver's
--     check is always answered by an M: it is one message either way). (spec B12 v2) f1 of a Z or an I is "0" or the place
--     (1 to K.CHAN_PLACE_MAX) of the channel name she speaks on, "1" on WuberNet as in an M; a reader takes "hears" from any whole
--     number of 1 or more and the place only from 1 to K.CHAN_PLACE_MAX. An M's f1 stays "1"/"0". A row is  H P AA price Name  written with no
--     separator; every character before the name is one of 0-9A-Za-z, read as a base-62 digit (0-9 = 0..9, A-Z = 10..35,
--     a-z = 36..61):
--       H      n * 8 + state * 2 + mark: state 0 = o, 1 = b, 2 = p, 3 = g; mark 1 = heard from her myself, 0 = told; n = how
--              many price characters follow the age (1 to 6; the highest price allowed today takes 5), or 0 = the price of
--              the row before it in this message. A g row has n 0 and no price (price 0), and is never "the row before".
--              (So H is at most 55; a row after one that could not be read cannot borrow a price and is bad too.)
--       P      the 1-based index of the row's place in f3 (1 to 61)
--       AA     the age in seconds (0..999; read values above it are capped), two digits
--       price  n digits: whole copper, no leading "0"
--       Name   the rest of the field: the driver's name, as in an M
--     So a row is the name plus 4 to 9 bytes (an M row: the name plus 12 to 21), and it carries exactly what an M row
--     carries: name, state, price, age, mark and place. Example: "P101D0SAnita Lift" is Anita Lift, open, heard first-hand,
--     at place 1, 1 s ago, for 50000 copper; "1103Bob Test" after it is Bob Test, open, first-hand, place 1, 3 s ago, the same
--     price. At most K.PACKED_ROWS rows and K.MAX_BYTES (250) bytes; a row field is at most 49 bytes (the encoder keeps 60).
--     Rows are added only while the message fits, as in an M, so the worst case (40-byte names, the highest prices, a full
--     place field and 30 codes) still ends within 250 bytes: then two rows in 201 bytes (four in 241 without the codes; an
--     M: three). The game takes 255.
--     With names of up to 14 bytes at one place and one price, twelve rows fit.
--   Who gets a Z (the version gate): only an asker whose question says she reads it. A list question ("l") or a
--     second-opinion question ("s") may carry a SEVENTH field: the asker's own version (as a D carries it, at most 12
--     bytes). Fields 1 to 6 are untouched, and 2.6.4 reads no field after the sixth, so the field is backward-compatible. The
--     asker adds it only when her own version is at least K.PACKED_MIN_VER (2.6.5), and never for a driver whose own D
--     showed an older version: that driver gets the question byte for byte as 2.6.4 sends it. (A driver whose version she
--     does not know yet, a name from her seen list, gets the field: most first lists are asked that way.) A lighthouse
--     answers with Z (first list, changes, second opinion) when field 7 is a version of at least K.PACKED_MIN_VER, and with
--     M in every other case: no field, an older version, a garbled one. A subscriber's changes follow the form of her last
--     list question. K.PACKED_ON = false switches all of it off (no field 7, no Z sent, a Z received is ignored).
--   Trust is unchanged: a Z is read into the same table as an M (Mod.parseZ gives what Mod.parseM gives for the same rows)
--     and goes down the same road (Net.RingRider.heardM, Net.RingTrust); rows go one hop and no further. The one difference
--     is the count: a message may hold 12 rows, which is what a first answer of two M holds.
--
-- The code list (kind I, new in 2.6.5): its wire, its tables and why a code never names a wrong driver are in
-- docs/MODULE-GUIDE.md, "Net.RingList: the code list" (moved there whole; this module was at its line cap).

local _, W = ...
local Mod = W.Module("Net.RingList", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	SUBS_MAX = 20,        -- riders one lighthouse serves
	FIRST_MESSAGES = 2,   -- messages of a first answer (up to 6 rows each, any places); what is left is owed and follows
	SUB_KEEP = 260,       -- a subscription ends this long after the last renewal (a rider renews every 200 s, 220 at most (2.6.4: 100), while her
	                      -- window is open: so a closed window costs at most this long of changes; a lost renewal costs a re-subscription,
	                      -- whose first list carries only the rows her codes lack)
	SECOND_GAP = 60,      -- one second opinion per sender in this time
	LIST_GAP = 10,        -- a list, renewal or second opinion answers one sender once in this time (a nearer question only refreshes)
	PENDING_RETRY = 30,   -- a push offer that may have been dropped is staged again after this long
	ASKED_KEEP = 150,     -- an M answering my own question is taken this long after I asked
	PROV_CHECK_AFTER = 45, -- a pulled (provisional) row is checked by me once it is this old
	PROV_MAX = 60,        -- provisional rows held
	PROV_PER_SENDER = 6,  -- ... from one informant
	PROV_LIFE = 360,      -- ... and how long one lives unchecked (2.6.5: was 180; a ring check comes about every 60 s now, and only every
	                      -- other one checks a pulled row, so 180 s let most of them lapse unchecked)
	NAMES_MAX = 3,        -- names in the K a full or other-place lighthouse gives
	MAX_ROWS = 6,         -- rows in one M
	MAX_BYTES = 250,      -- bytes of one M
	PLACE_MAX = 32,       -- bytes of a place
	PLACES_BYTES = 60,    -- bytes of f3 (the places of one message, joined by ";" (W.Encode strips "|" from a field, so the wire cannot carry it); the encoder keeps 60 bytes of a field)
	AGE_MAX = 999,        -- age in seconds on the wire
	CODES_SEND = 30,      -- codes put in a field (W.Encode keeps 60 bytes of a text field)
	CODES_RECV = 40,      -- codes read from a field
	PROV_TO_RIDERS = false, -- pulled (provisional) rows are not given to riders: a driver's check answer is hearsay to me, and a lying
	                      -- driver's invented names would reach the riders of honest lighthouses (they are still checked and used for my ring)
	PACKED_ON = true,     -- 2.6.5: the packed list (kind Z). false: no field 7 in my questions, no Z sent, a Z received is ignored
	PACKED_MIN_VER = "2.6.5", -- the first release that reads a Z: sent only to an asker whose question carries this version or a newer one
	PACKED_ROWS = 12,     -- rows in one Z (what a first answer of FIRST_MESSAGES M holds)
	CODES_ON = true,      -- 2.6.5: the code list (kind I). false: no field 8 in my questions, no I sent, an I received is ignored
	CODES_MIN_VER = "2.6.5", -- the first release that reads an I
	CODE_ITEMS = 40,      -- drivers in one I at most (full rows and code items together; the bytes decide first)
	SEQ_AHEAD = 50,       -- I messages built for one rider beyond the last number her renewal confirmed: past it she gets Z until she renews
	TAB_KEEP = 1800,      -- a rider's table is kept this long after her subscription ended
	TABS_MAX = 40,        -- ... for at most this many riders
	TAB_MAX = 120,        -- drivers in one table: past it the lighthouse empties hers, and the rider ends her token (so both start anew)
	HOLD_AFTER = 90,      -- a subscription this old is settled: only then do changes wait (a rider who has just opened her window gets every change at once, as before)
	PUSH_HOLD = 20,       -- changes for a settled rider who reads I wait this long for more changes ...
	PUSH_FULL = 8,        -- ... or until this many are owed
	GONE_HOLD = 20,       -- ... a driver who closed or left waits this long (as a change does)
	NEW_HOLD = 0,         -- ... and a driver she does not hold from me yet waits only this long: a newly open driver is told at once
	-- 2.6.5, ask in turn (the rider side is Net.RingRider): a rider asks one open driver at a time for her table
	TURN_ON = true,       -- false: a list question with a version is answered as a lighthouse, and a rider keeps one home (the tests of that design)
	TURN_MIN_VER = "2.6.5", -- a list question whose field 7 says this version or a newer one asks for my table
	TABLE_ROWS = 12,      -- rows in one table (one packed list; two M for an asker who reads no packed list)
	X_KEEP = 300,         -- (2.6.5) a driver's own X is kept this long: a table's older word of her builds no row
	CLOSED_TELL = 300,    -- a driver I held first-hand who closed or left is told as gone in my tables this long
	HINT_GAP = 20,        -- the one name a table question may carry: I ask at most one such name in this many seconds ...
	HINT_SAME = 300,      -- ... and the same name at most once in this long (fifty riders naming one ghost cost one question)
	CHAN_PLACE_MAX = 400, -- (spec B12 v2) a table header's channel place is a whole number from 1 to this; anything else is no place
}
Mod.K = K

-- True when this build carries both switches and both are on. The one question every list hook asks.
function Mod.on()
	if not (W.RINGS_ON == true and W.RINGS_LISTS_ON == true) then return false end
	-- a faulty version in the field (three malformed lists in a minute) switches the lists off for the session (the trust part)
	local tr = W.Mod("Net.RingTrust")
	return not (tr and type(tr.listsOk) == "function" and tr.listsOk() == false)
end

local registered = false

-- Registers the kind M (whisper only) the first time both switches are on; false while they are not. Called from every
-- entry of this module, and once a second by the beacon clock, so an M that comes is known.
function Mod.ensure()
	if not Mod.on() then return false end
	if not registered then
		registered = true
		W.NetKind("M", {}, function(...) return Mod.heard(...) end)
		W.NetKind("Z", {}, function(...) return Mod.heardZ(...) end) -- 2.6.5: the packed list (an older Wuber drops the kind)
		W.NetKind("I", {}, function(...) return Mod.heardI(...) end) -- 2.6.5: the code list (the same)
		W.Mod("Net.Beacons").turnTable = Mod.turnTable -- 2.6.5: the answer to a table question goes with the plain answers
	end
	return true
end

---------------------------------------------------------------------------
-- The codec (pure functions: no state, no clock)
---------------------------------------------------------------------------

local LETTER = { open = "o", busy = "b", paused = "p", gone = "g", closed = "g", o = "o", b = "b", p = "p", g = "g" }
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

-- The state letter (o b p g) of a driver's state word or of a letter; nil for anything else.
function Mod.letter(state)
	return type(state) == "string" and LETTER[state] or nil
end

local function wholeCopper(price)
	local n = tonumber(price)
	if not n or n ~= n then return 0 end
	n = math.floor(n)
	if n < 0 then return 0 end
	if n > 999999999 then return 999999999 end
	return n
end

-- The check code of a row: two characters 0-9a-z of a hash of key, state letter, price and the row's place (W.NormPlace of
-- the cleaned place, "" when none), so a driver who only moves is news too. Collisions are possible (1,296 values): it only
-- ever says "do I need to be sent this row".
function Mod.code(key, state, price, place)
	local np = type(place) == "string" and W.NormPlace(W.CleanDest(place)) or ""
	local s = tostring(key or "") .. "|" .. (Mod.letter(state) or "?") .. "|" .. string.format("%d", wholeCopper(price)) .. "|" .. np
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end -- exact in a double
	h = (h + math.floor(h / 65536)) % 1296 -- the high bits are folded in: the low ones alone mix badly
	local a = math.floor(h / 36)
	return DIGITS:sub(a + 1, a + 1) .. DIGITS:sub(h - a * 36 + 1, h - a * 36 + 1)
end

-- The codes of a list of rows ({ key or name, state, price }), in order.
function Mod.codesOf(rows)
	local out = {}
	for _, r in ipairs(rows or {}) do
		if type(r) == "table" then
			out[#out + 1] = Mod.code(r.key or W.Key(r.name), r.state, r.price, r.place)
		end
	end
	return out
end

-- Codes as the text of a field: a list of two-character codes (or a text of them) cut to CODES_SEND, bad ones left out.
local function codesText(codes)
	local out = {}
	if type(codes) == "string" then
		for c in codes:gmatch("%w%w") do out[#out + 1] = c end
	elseif type(codes) == "table" then
		for _, c in ipairs(codes) do out[#out + 1] = c end
	end
	local good = {}
	for _, c in ipairs(out) do
		if type(c) == "string" and c:match("^[0-9a-z][0-9a-z]$") then
			good[#good + 1] = c
			if #good >= K.CODES_SEND then break end
		end
	end
	return table.concat(good)
end

-- The codes of a field received, in order, at most CODES_RECV; a field that is not whole pairs of 0-9a-z gives none.
local function parseCodes(text)
	local list = {}
	if type(text) ~= "string" then return list end
	text = W.Clean(text, 200)
	if text == "" or #text % 2 ~= 0 or text:find("[^0-9a-z]") then return list end
	for i = 1, math.min(#text, K.CODES_RECV * 2), 2 do list[#list + 1] = text:sub(i, i + 1) end
	return list
end

local function goodName(name)
	local D = W.Mod("Net.Discovery")
	return D and D.goodName(name) or nil
end

local function cleanPlace(text)
	if type(text) ~= "string" then return "" end
	return (W.CleanDest(text):gsub("[|;]", ""))
end

-- One row as the text of a field, or nil, why when it cannot go (a bad name, a state not known, a price out of range).
-- The age is capped to AGE_MAX; a "g" row carries price 0.
function Mod.encodeRow(row)
	if type(row) ~= "table" then return nil, "row" end
	local name = goodName(row.name)
	if not name then return nil, "name" end
	local letter = Mod.letter(row.state)
	if not letter then return nil, "state" end
	local price = 0
	if letter ~= "g" then
		price = tonumber(row.price)
		local B = W.Mod("Net.Base")
		if not price or price ~= price or math.floor(price) ~= price or price < W.MIN_PRICE or price > B.NETK.MAX_PRICE then
			return nil, "price"
		end
	end
	local age = math.min(wholeCopper(row.age), K.AGE_MAX)
	local mark = (row.mark == 1 or row.mark == true or row.mark == "1") and "1" or "0"
	return name .. ":" .. letter .. ":" .. string.format("%d", price) .. ":" .. string.format("%d", age) .. ":" .. mark
end

-- One row field read: { name, key, state (a letter), price, age, mark (1 or 0), index (the place index, or nil) }, or nil,
-- why. Nothing is trusted: the name must pass the rule for a name to whisper, the price must be in range, the age is capped,
-- the index is a whole number from 1 to 99.
function Mod.decodeRow(text)
	if type(text) ~= "string" or #text > 100 then return nil, "row" end
	local n, s, p, a, m, ix = text:match("^([^:]*):([^:]*):([^:]*):([^:]*):([^:]*):([^:]*)$")
	if not n then
		n, s, p, a, m = text:match("^([^:]*):([^:]*):([^:]*):([^:]*):([^:]*)$")
		ix = nil
	end
	if not n then return nil, "row" end
	local name = goodName(n)
	if not name then return nil, "name" end
	if not (s == "o" or s == "b" or s == "p" or s == "g") then return nil, "state" end
	if not (p:match("^%d+$") and #p <= 9 and a:match("^%d+$") and #a <= 9) then return nil, "number" end
	if not (m == "0" or m == "1") then return nil, "mark" end
	local index
	if ix then
		if not (ix:match("^%d+$") and #ix <= 2) then return nil, "index" end
		index = tonumber(ix)
		if index < 1 then return nil, "index" end
	end
	local price = tonumber(p)
	if s == "g" then
		if price ~= 0 then return nil, "price" end
	elseif price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then
		return nil, "price"
	end
	local key = W.Key(name)
	if not key then return nil, "name" end
	return { name = name, key = key, state = s, price = price, age = math.min(tonumber(a), K.AGE_MAX), mark = tonumber(m), index = index }
end

local function hearsFlag()
	local B = W.Mod("Net.Beacons")
	local ok, v = pcall(function() return B.chanFlag() end)
	return ok and v == "1" and "1" or "0"
end

-- (spec B12 v2) The first header field of a 2.6.5 table (Z, I): W.ChannelPlaceFlag() when the channel walk gives it ("0", or the
-- place 1 to K.CHAN_PLACE_MAX she speaks on; WuberNet is "1", the same byte as today), else today's flag. An M keeps hearsFlag.
local function placeFlag()
	if type(W.ChannelPlaceFlag) == "function" then
		local ok, v = pcall(W.ChannelPlaceFlag)
		local n = ok and tonumber(v) or nil
		if n and n == math.floor(n) and n >= 0 and n <= K.CHAN_PLACE_MAX then return tostring(n) end
	end
	return hearsFlag()
end

-- (spec B12 v2) A table's first header field read: hears = a whole number of 1 or more (2.6.4's "1" too); the place = that
-- number when it is 1 to K.CHAN_PLACE_MAX, else nil ("abc", "0", "-3", "2.5", "401": no place).
local function readHeader(v)
	local n = type(v) == "string" and v:match("^[1-9]%d*$") and tonumber(v) or nil
	if not n then return false, nil end
	return true, (n <= K.CHAN_PLACE_MAX) and n or nil
end
Mod.readHeader = readHeader

-- The fields of one M for W.SendTo(name, "M", unpack(fields)): what is "f", "c", "s" or "d"; rows a list of
-- { name, place, state, price, age, mark } in the order wanted (each row carries the place it is at: the driver's own
-- destination); unknownCodes (only for "s") the asker's codes that match none of my rows; place only the place f3 names when no row
-- is in the message. Several places travel in one message: f3 is their list joined by ";" (at most K.PLACES_BYTES bytes, each
-- place at most 32; the first spelling met is the one written, places compare by W.NormPlace), and a row ends with ":i", the
-- index of its place, unless that is the first. Rows are added while the message fits in K.MAX_BYTES, K.MAX_ROWS and f3 fits;
-- the first row that does not fit ends the message (it waits for the next). A row that cannot be encoded is skipped.
-- Returns the fields, how many rows went in, and how many entries of rows were used up (taken or skipped), so the caller
-- can go on from there. nil when what is not one of the four.
-- The old call shape buildM(what, place, rows, unknownCodes) still works: every row gets that place.
function Mod.buildM(what, a, b, c)
	if not (what == "f" or what == "c" or what == "s" or what == "d") then return nil end
	local rows, unknown, place
	if type(a) == "table" then
		rows, unknown, place = a, b, c
	else
		place, unknown, rows = a, c, {}
		for i, r in ipairs(b or {}) do
			local copy = {}
			for k, v in pairs(r) do copy[k] = v end
			copy.place = a
			rows[i] = copy
		end
	end
	local hears, f4 = hearsFlag(), what == "s" and codesText(unknown) or ""
	local base = #("M~" .. tostring(W.PROTO)) + 1 + #hears + 1 + #what + 1 + #f4
	local list, index, f3len, rowsLen = {}, {}, 0, 0
	local encoded, took, used = {}, 0, 0
	for _, row in ipairs(rows or {}) do
		if took >= K.MAX_ROWS then break end
		local enc = Mod.encodeRow(row)
		if enc then
			local p = cleanPlace(type(row) == "table" and row.place or "")
			local np = W.NormPlace(p)
			local at = index[np]
			local newF3 = f3len
			if not at then newF3 = f3len + (#list > 0 and 1 or 0) + #p end
			if newF3 > K.PLACES_BYTES then break end
			local suffix = ((at or #list + 1) > 1) and (":" .. (at or #list + 1)) or ""
			if base + 1 + newF3 + rowsLen + 1 + #enc + #suffix > K.MAX_BYTES then break end
			if not at then
				list[#list + 1] = p
				index[np] = #list
				f3len = newF3
			end
			encoded[#encoded + 1] = enc .. suffix
			rowsLen = rowsLen + 1 + #enc + #suffix
			took = took + 1
		end
		used = used + 1
	end
	if #list == 0 then list[1] = cleanPlace(place) end
	local fields = { hears, what, table.concat(list, ";"), f4 }
	for _, e in ipairs(encoded) do fields[#fields + 1] = e end
	return fields, took, used
end

-- The places of an f3, cleaned (";" on the wire; a hand-built message may use "|" too); an empty field is one empty place.
local function splitPlaces(text)
	local out, from = {}, 1
	while true do
		local s = text:find("[;|]", from)
		if not s then
			out[#out + 1] = cleanPlace(text:sub(from))
			return out
		end
		out[#out + 1] = cleanPlace(text:sub(from, s - 1))
		from = s + 1
	end
end

-- An M read (the fields W.Decode gave): { hears (bool), what, place (the first place), places = { every place of f3 },
-- unknown = { codes }, rows = { rows, each with its place }, bad = n (rows dropped) }, or nil, why for an unknown what, a
-- places field over K.PLACES_BYTES, or more than K.MAX_ROWS rows (the whole message is dropped). A row whose index points at
-- no place is bad.
function Mod.parseM(fields)
	if type(fields) ~= "table" then return nil, "fields" end
	local what = type(fields[2]) == "string" and W.Clean(fields[2], 4) or ""
	if not (what == "f" or what == "c" or what == "s" or what == "d") then return nil, "what" end
	if #fields - 4 > K.MAX_ROWS then return nil, "rows" end
	local raw = type(fields[3]) == "string" and fields[3] or ""
	if #raw > K.PLACES_BYTES then return nil, "places" end
	local places = splitPlaces(raw)
	local m = { hears = fields[1] == "1", what = what, place = places[1], places = places, rows = {}, bad = 0,
		unknown = what == "s" and parseCodes(fields[4]) or {} }
	local seen = {}
	for i = 5, #fields do
		local row = Mod.decodeRow(fields[i])
		local p = row and places[row.index or 1]
		if row and p and not seen[row.key] then
			seen[row.key] = true
			row.place = p
			m.rows[#m.rows + 1] = row
		else
			m.bad = m.bad + 1
		end
	end
	return m
end

-- The three extra fields of a Q (4, 5, 6): the place, what is asked ("l", "s", "d"), and the codes the asker holds (a list
-- of codes or a text of them). nil for anything else asked.
-- ver (2.6.5, optional): the asker's version as field 7 of a list or second-opinion question, which asks for the packed
-- list (Mod.verFor decides whether it is given); never on a driver's check.
-- sync (2.6.5, optional): field 8 of a list question, the asker's token and the number of the last code list she read (two
-- characters 0-9A-Za-z); only after a version, only on "l".
-- hint (2.6.5, optional): field 9 of a list question that carries a version, one open driver's name (the asker heard her
-- herself, and the asked driver's last table lacked her); field 8 is then empty when there is no sync.
-- held (2.6.5, optional): field 10 "1" of such a question: the asker holds the asked driver's own row (her D), so her table
-- may come without it (Net.Beacons turnAnswer); fields 8 and 9 are then empty when unused.
function Mod.qFields(place, ask, codes, ver, sync, hint, held)
	if not (ask == "l" or ask == "s" or ask == "d") then return nil end
	local out = { cleanPlace(place), ask, codesText(codes) }
	if ask ~= "d" and type(ver) == "string" then
		ver = W.Clean(ver, 12)
		if ver ~= "" then out[4] = ver end
	end
	if out[4] and ask == "l" and type(sync) == "string" and sync:match("^%w%w$") then out[5] = sync end
	local h = out[4] and ask == "l" and type(hint) == "string" and goodName(hint) or nil
	if h then
		out[5] = out[5] or ""
		out[6] = h
	end
	if out[4] and ask == "l" and held then out[5], out[6], out[7] = out[5] or "", out[6] or "", "1" end
	return out
end

-- The extra fields of a Q read: { place, ask, codes = set, list = { codes } }, or nil for today's question (field 5 absent
-- or anything but l, s, d).
function Mod.parseQ(fields)
	if type(fields) ~= "table" then return nil end
	local ask = type(fields[5]) == "string" and W.Clean(fields[5], 4) or ""
	if not (ask == "l" or ask == "s" or ask == "d") then return nil end
	local list = parseCodes(fields[6])
	local set = {}
	for _, c in ipairs(list) do set[c] = true end
	-- (2.6.5) field 7: the asker's version; one that reads the packed list is answered with Z instead of M
	local ver = type(fields[7]) == "string" and W.Clean(fields[7], 12) or ""
	local packed = K.PACKED_ON == true and ask ~= "d" and ver ~= "" and W.VerAtLeast(ver, K.PACKED_MIN_VER) == true
	-- (2.6.5) field 8 of a list question: her token and the last code list she read; she reads the code list (kind I)
	local sync = type(fields[8]) == "string" and fields[8]:match("^%w%w$") and fields[8] or nil
	if not (sync and packed and ask == "l" and K.CODES_ON == true and W.VerAtLeast(ver, K.CODES_MIN_VER) == true) then sync = nil end
	-- (2.6.5) a list question with a version of K.TURN_MIN_VER or newer asks for my table (turn), and field 9 may name one
	-- open driver the asker heard herself (hint)
	local turn = K.TURN_ON == true and ask == "l" and ver ~= "" and W.VerAtLeast(ver, K.TURN_MIN_VER) == true
	local hint = turn and type(fields[9]) == "string" and goodName(fields[9]) or nil
	return { place = cleanPlace(fields[4]), ask = ask, codes = set, list = list, ver = ver, packed = packed, sync = sync,
		turn = turn, hint = hint or nil }
end

---------------------------------------------------------------------------
-- The packed list (kind Z, 2.6.5): the codec (pure functions; the wire is in the header)
---------------------------------------------------------------------------

local P = { DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", STATE = { o = 0, b = 1, p = 2, g = 3 },
	LETTERS = { "o", "b", "p", "g" } }

-- A whole number 0 or more in base 62, shortest form, or filled with "0" to width.
function P.to(n, width)
	local s = ""
	repeat
		local d = n % 62
		s = P.DIGITS:sub(d + 1, d + 1) .. s
		n = (n - d) / 62
	until n == 0
	while width and #s < width do s = "0" .. s end
	return s
end

-- The number of base-62 digits, or nil for an empty text or any other character.
function P.from(s)
	if s == "" or s:find("[^0-9A-Za-z]") then return nil end
	local n = 0
	for i = 1, #s do
		local b = s:byte(i)
		n = n * 62 + (b <= 57 and b - 48 or (b <= 90 and b - 55 or b - 61))
	end
	return n
end

-- One row as the text of a packed field, or nil, why (the same rows Mod.encodeRow refuses: a bad name, a state not known, a
-- price out of range; and a place index outside 1..61). index: the 1-based place of the row in f3. prev: the price of the
-- row before it in the message (nil: none): the same price again is left out. Returns the text and the price the next row
-- may leave out (a g row carries no price and passes prev on).
function Mod.packRow(row, index, prev)
	if type(row) ~= "table" then return nil, "row" end
	local name = goodName(row.name)
	if not name then return nil, "name" end
	local letter = Mod.letter(row.state)
	if not letter then return nil, "state" end
	index = index == nil and 1 or index
	if type(index) ~= "number" or index < 1 or index > 61 or math.floor(index) ~= index then return nil, "index" end
	local digits, after = "", prev
	if letter ~= "g" then
		local price = tonumber(row.price)
		if not price or price ~= price or math.floor(price) ~= price or price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then
			return nil, "price"
		end
		if price ~= prev then digits = P.to(price) end
		if #digits > 6 then return nil, "price" end
		after = price
	end
	local age = math.min(wholeCopper(row.age), K.AGE_MAX)
	local mark = (row.mark == 1 or row.mark == true or row.mark == "1") and 1 or 0
	return P.to(#digits * 8 + P.STATE[letter] * 2 + mark) .. P.to(index) .. P.to(age, 2) .. digits .. name, after
end

-- One packed row read: the table Mod.decodeRow gives ({ name, key, state, price, age, mark, index }), or nil, why. prev: the
-- price of the row before it. The third value is the price the next row may leave out: this row's price when its first
-- characters could be read (also when its name is bad), nil when they could not. Nothing is trusted, as in an M.
function Mod.unpackRow(text, prev)
	if type(text) ~= "string" or #text < 5 or #text > 60 then return nil, "row", nil end
	local head, index, age = P.from(text:sub(1, 1)), P.from(text:sub(2, 2)), P.from(text:sub(3, 4))
	if not (head and index and age) or head > 55 then return nil, "head", nil end
	local n, s, mark = math.floor(head / 8), P.LETTERS[math.floor(head % 8 / 2) + 1], head % 2
	local price, after = 0, prev
	if s == "g" then
		if n ~= 0 then return nil, "price", nil end
	else
		price = prev
		if n > 0 then
			local digits = text:sub(5, 4 + n)
			price = #digits == n and digits:sub(1, 1) ~= "0" and P.from(digits) or nil
		end
		if not price or price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then return nil, "price", nil end
		after = price
	end
	if index < 1 then return nil, "index", after end
	local name = goodName(text:sub(5 + n))
	local key = name and W.Key(name)
	if not key then return nil, "name", after end
	return { name = name, key = key, state = s, price = price, age = math.min(age, K.AGE_MAX), mark = mark, index = index }, nil, after
end

-- The fields of one Z for W.SendTo(name, "Z", unpack(fields)): as Mod.buildM in its first call shape (what "f", "c" or "s";
-- rows each with its place; unknownCodes for "s"; place = f3 when no row is in the message), with packed rows: up to
-- K.PACKED_ROWS of them while the message fits in K.MAX_BYTES and f3 in K.PLACES_BYTES. The rows keep their order. Returns
-- the fields, how many rows went in and how many entries were used up; nil for another what.
function Mod.buildZ(what, rows, unknown, place)
	if not (what == "f" or what == "c" or what == "s") then return nil end
	local hears, f4 = placeFlag(), what == "s" and codesText(unknown) or ""
	local base = #("Z~" .. tostring(W.PROTO)) + 1 + #hears + 1 + #what + 1 + #f4
	local list, index, f3len, rowsLen = {}, {}, 0, 0
	local encoded, took, used, prev = {}, 0, 0, nil
	for _, row in ipairs(type(rows) == "table" and rows or {}) do
		if took >= K.PACKED_ROWS then break end
		local p = cleanPlace(type(row) == "table" and row.place or "")
		local np = W.NormPlace(p)
		local at = index[np]
		local enc, after = Mod.packRow(row, at or #list + 1, prev)
		if enc then
			local newF3 = f3len
			if not at then newF3 = f3len + (#list > 0 and 1 or 0) + #p end
			if newF3 > K.PLACES_BYTES then break end
			if base + 1 + newF3 + rowsLen + 1 + #enc > K.MAX_BYTES then break end
			if not at then
				list[#list + 1] = p
				index[np] = #list
				f3len = newF3
			end
			encoded[#encoded + 1] = enc
			rowsLen = rowsLen + 1 + #enc
			took, prev = took + 1, after
		end
		used = used + 1
	end
	if #list == 0 then list[1] = cleanPlace(place) end
	local fields = { hears, what, table.concat(list, ";"), f4 }
	for _, e in ipairs(encoded) do fields[#fields + 1] = e end
	return fields, took, used
end

-- A Z read (the fields W.Decode gave): the table Mod.parseM gives for an M of the same rows, or nil, why for an unknown
-- what (a "d" too), a places field over K.PLACES_BYTES, or more than K.PACKED_ROWS rows (the whole message is dropped).
function Mod.parseZ(fields)
	if type(fields) ~= "table" then return nil, "fields" end
	local what = type(fields[2]) == "string" and W.Clean(fields[2], 4) or ""
	if not (what == "f" or what == "c" or what == "s") then return nil, "what" end
	if #fields - 4 > K.PACKED_ROWS then return nil, "rows" end
	local raw = type(fields[3]) == "string" and fields[3] or ""
	if #raw > K.PLACES_BYTES then return nil, "places" end
	local places = splitPlaces(raw)
	local hears, chanPlace = readHeader(fields[1])
	local m = { hears = hears, chanPlace = chanPlace, what = what, place = places[1], places = places, rows = {}, bad = 0,
		unknown = what == "s" and parseCodes(fields[4]) or {} }
	local seen, prev = {}, nil
	for i = 5, #fields do
		local row, _, after = Mod.unpackRow(fields[i], prev)
		prev = after
		local p = row and places[row.index]
		if row and p and not seen[row.key] then
			seen[row.key] = true
			row.place = p
			if row.index == 1 then row.index = nil end -- (as an M row of the first place: no index)
			m.rows[#m.rows + 1] = row
		else
			m.bad = m.bad + 1
		end
	end
	return m
end

-- Field 7 of a list or second-opinion question to this driver: my own version, when it reads the packed list; nil when it
-- does not, and nil for a driver whose own D showed a version that does not send it (her question is then byte for byte
-- the 2.6.4 one). A driver I do not hold first-hand (her version is not known yet) gets the field: 2.6.4 does not read it.
function Mod.verFor(key)
	if K.PACKED_ON ~= true or type(W.VERSION) ~= "string" or not W.VerAtLeast(W.VERSION, K.PACKED_MIN_VER) then return nil end
	local d = type(key) == "string" and (W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])) or nil
	if type(d) == "table" and not d.told and not (d.ver ~= nil and W.VerAtLeast(d.ver, K.PACKED_MIN_VER)) then return nil end
	return W.Clean(W.VERSION, 12)
end

---------------------------------------------------------------------------
-- The code list (kind I, 2.6.5): the codec (the wire and the rules are in the header)
---------------------------------------------------------------------------

local C = {} -- the helpers of the code list (one local for them all)

-- The character of a list number: "0" for none yet, then 1 to 61 and round again.
function C.seq(n)
	if type(n) ~= "number" or n <= 0 then return "0" end
	return P.to((n - 1) % 61 + 1)
end
Mod.seqChar = C.seq

-- The one driver of a table who has this code, or nil when none or several have it.
function C.owner(tab, code)
	local found
	for key, e in pairs(tab) do
		if e.code == code then
			if found then return nil end
			found = key
		end
	end
	return found
end

-- What a message said of a driver, noted in a table: her code, name, price and place as said. A driver who left stays in the
-- table under the code of a "gone" row at that place (price: the one she had, when the leaving came as a code item; 0 when
-- it came by name), so that her return goes by code too.
function C.note(tab, key, name, letter, price, place)
	tab[key] = { code = Mod.code(key, letter, letter == "g" and 0 or price, place), name = name, price = price, place = place }
end

function C.count(tab)
	local n = 0
	for _ in pairs(tab) do n = n + 1 end
	return n
end

-- Does this client speak the code list? (the switch, the packed list it rides on, and its own version)
function Mod.codesOn()
	return K.CODES_ON == true and K.PACKED_ON == true and type(W.VERSION) == "string" and W.VerAtLeast(W.VERSION, K.CODES_MIN_VER) == true
end

-- One code item, or nil, why. held: the table's entry of the driver ({ code, price, ... }); index: the 1-based index of the
-- row's place in f3, or 0 = the place she holds. A g item is the code and one character.
function Mod.packCode(row, held, index)
	if type(row) ~= "table" or type(held) ~= "table" or type(held.code) ~= "string" then return nil, "row" end
	local letter = Mod.letter(row.state)
	if not letter then return nil, "state" end
	local mark = (row.mark == 1 or row.mark == true or row.mark == "1") and 1 or 0
	if letter == "g" then return held.code .. P.to(6 + mark) end
	if type(index) ~= "number" or index < 0 or index > 61 or math.floor(index) ~= index then return nil, "index" end
	local price = tonumber(row.price)
	if not price or price ~= price or math.floor(price) ~= price or price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then
		return nil, "price"
	end
	local digits = price ~= held.price and P.to(price) or ""
	if #digits > 6 then return nil, "price" end
	local age = math.min(wholeCopper(row.age), K.AGE_MAX)
	return held.code .. P.to(#digits * 8 + P.STATE[letter] * 2 + mark) .. P.to(index) .. P.to(age, 2) .. digits
end

-- One code item read at byte at of a code field: { code, state, mark, index (0: the place she holds), age, price (nil: the
-- price she holds) } and its length in bytes; or nil, why. Nothing is trusted.
function Mod.unpackCode(text, at)
	if type(text) ~= "string" then return nil, "item" end
	at = at or 1
	local code = text:sub(at, at + 1)
	local head = #text >= at + 2 and P.from(text:sub(at + 2, at + 2)) or nil
	if not code:match("^[0-9a-z][0-9a-z]$") or not head or head > 55 then return nil, "head" end
	local n, s, mark = math.floor(head / 8), P.LETTERS[math.floor(head % 8 / 2) + 1], head % 2
	if s == "g" then
		if n ~= 0 then return nil, "price" end
		return { code = code, state = "g", mark = mark, index = 0, age = 0 }, 3
	end
	if #text < at + 5 + n then return nil, "short" end
	local index, age = P.from(text:sub(at + 3, at + 3)), P.from(text:sub(at + 4, at + 5))
	if not (index and age) then return nil, "head" end
	local price
	if n > 0 then
		local digits = text:sub(at + 6, at + 5 + n)
		price = digits:sub(1, 1) ~= "0" and P.from(digits) or nil
		if not price or price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then return nil, "price" end
	end
	return { code = code, state = s, mark = mark, index = index, age = math.min(age, K.AGE_MAX), price = price }, 6 + n
end

-- The fields of one I for W.SendTo(name, "I", unpack(fields)). what: "f" or "c"; rows as for Mod.buildZ, each with its place;
-- tab: this rider's table (it is CHANGED: every row that goes in is noted in it, in order); sync: the two characters after
-- what in f2 (her token and this message's number); place: f3 when no row names a place. A driver the table holds under a
-- code of her own goes as a code item, any other as a full row. Rows are added while the message fits in K.MAX_BYTES, f3 in
-- K.PLACES_BYTES and K.CODE_ITEMS; the first that does not fit ends the message. A row that cannot be encoded, or names a
-- driver already in this message, is skipped. Returns the fields, how many rows went in, how many entries were used up, and
-- the code items in order as { code, key }; nil for another what or without a table.
function Mod.buildI(what, rows, tab, sync, place)
	if not (what == "f" or what == "c") or type(tab) ~= "table" or type(sync) ~= "string" or not sync:match("^%w%w$") then return nil end
	local hears, spare = placeFlag(), #cleanPlace(place)
	local base = #("I~" .. tostring(W.PROTO)) + 1 + #hears + 1 + 1 + #sync
	local list, index, f3len, rowsLen = {}, {}, 0, 0
	local out, refs, done = {}, {}, {}
	local took, used, prev, open = 0, 0, nil, false -- open: the last field of out is a code field
	for _, row in ipairs(type(rows) == "table" and rows or {}) do
		if took >= K.CODE_ITEMS then break end
		local key = type(row) == "table" and (row.key or W.Key(row.name)) or nil
		local letter = key and Mod.letter(row.state)
		if letter and not done[key] then
			local p = cleanPlace(row.place or "")
			local np = W.NormPlace(p)
			local held = tab[key]
			if held and C.owner(tab, held.code) ~= key then held = nil end -- (another driver has her code: the name goes)
			local stays = held ~= nil and (letter == "g" or W.NormPlace(held.place or "") == np)
			local at, newF3 = index[np], f3len
			if not stays and not at then newF3 = f3len + (#list > 0 and 1 or 0) + #p end
			local enc, after, cost
			if held then
				enc = Mod.packCode(row, held, stays and 0 or (at or #list + 1))
				if enc then cost = (open and #out[#out] + #enc <= 60) and #enc or 2 + #enc end
			else
				enc, after = Mod.packRow(row, at or #list + 1, prev)
				if enc then cost = 1 + #enc end
			end
			if enc then
				if newF3 > K.PLACES_BYTES or base + 1 + math.max(newF3, spare) + rowsLen + cost > K.MAX_BYTES then break end
				if not stays and not at then
					list[#list + 1] = p
					index[np] = #list
					f3len, at = newF3, #list
				end
				local price = letter ~= "g" and tonumber(row.price) or 0
				if held then
					if cost == #enc then out[#out] = out[#out] .. enc else out[#out + 1] = "=" .. enc end
					open = true
					refs[#refs + 1] = { code = held.code, key = key }
					C.note(tab, key, held.name, letter, letter == "g" and held.price or price, stays and held.place or list[at])
				else
					out[#out + 1] = enc
					open, prev = false, after
					C.note(tab, key, goodName(row.name), letter, price, list[at])
				end
				rowsLen = rowsLen + cost
				took, done[key] = took + 1, true
			end
		end
		used = used + 1
	end
	if #list == 0 then list[1] = cleanPlace(place) end
	local fields = { hears, what .. sync, table.concat(list, ";") }
	for _, e in ipairs(out) do fields[#fields + 1] = e end
	return fields, took, used, refs
end

-- What an I is, her token and its number, from its second field; nil when that is not the three characters of an I.
function Mod.peekI(fields)
	local f2 = type(fields) == "table" and type(fields[2]) == "string" and fields[2] or ""
	return f2:match("^([fc])(%w)(%w)$")
end

-- An I read (the fields W.Decode gave): the table Mod.parseZ gives for a Z of the same rows, plus tok, seq (the two sync
-- characters) and unread (code items no single driver of the table has: they are in no row). tab: the rider's table for
-- this lighthouse, or nil when she may not read codes from this message (every item is then unread); it is CHANGED: every
-- row read is noted in it, in order. A row read from a code item carries code. nil, why for an unknown what, a places field
-- over K.PLACES_BYTES or more than K.CODE_ITEMS drivers (the whole message is dropped, the table untouched).
function Mod.parseI(fields, tab)
	if type(fields) ~= "table" then return nil, "fields" end
	local what, tok, seq = Mod.peekI(fields)
	if not what then return nil, "what" end
	local raw = type(fields[3]) == "string" and fields[3] or ""
	if #raw > K.PLACES_BYTES then return nil, "places" end
	local places = splitPlaces(raw)
	if type(tab) ~= "table" then tab = nil end
	-- first what every field says, in order, with no table
	local said, bad, prev = {}, 0, nil
	for i = 4, #fields do
		local f = fields[i]
		if type(f) == "string" and f:sub(1, 1) == "=" then
			local at = 2
			if #f < 4 then bad = bad + 1 end
			while at <= #f do
				local item, len = Mod.unpackCode(f, at)
				if not item then bad = bad + 1 break end
				said[#said + 1] = item
				at = at + len
			end
		else
			local row, _, after = Mod.unpackRow(f, prev)
			prev = after
			if row then said[#said + 1] = row else bad = bad + 1 end
		end
	end
	if #said > K.CODE_ITEMS then return nil, "rows" end
	local hears, chanPlace = readHeader(fields[1])
	local m = { hears = hears, chanPlace = chanPlace, what = what, tok = tok, seq = seq, place = places[1], places = places, rows = {}, bad = bad,
		unread = 0, unknown = {} }
	local seen = {}
	for _, s in ipairs(said) do
		if s.code then
			local key = tab and C.owner(tab, s.code) or nil
			local held = key and tab[key]
			local p = held and (s.index == 0 and held.place or places[s.index])
			local price = held and (s.state == "g" and 0 or s.price or held.price)
			if not held then
				m.unread = m.unread + 1
			elseif p == nil or seen[key] or (s.state ~= "g" and price < W.MIN_PRICE) then -- (no price said, and none held: she left by name)
				m.bad = m.bad + 1
			else
				seen[key] = true
				m.rows[#m.rows + 1] = { name = held.name, key = key, state = s.state, price = price, age = s.age, mark = s.mark, place = p, code = s.code }
				C.note(tab, key, held.name, s.state, s.state == "g" and held.price or price, p)
			end
		else
			local p = places[s.index]
			if p and not seen[s.key] then
				seen[s.key] = true
				s.place = p
				if s.index == 1 then s.index = nil end
				m.rows[#m.rows + 1] = s
				if tab then C.note(tab, s.key, s.name, s.state, s.price, p) end
			else
				m.bad = m.bad + 1
			end
		end
	end
	return m
end

---------------------------------------------------------------------------
-- State (nothing is saved, nothing is shown)
---------------------------------------------------------------------------

local S = {
	deck = nil,            -- (spec A4 v2) keys of the drivers I hold, shuffled: the next ones go in my next table when I hold more than 11
	subs = {}, nSubs = 0,  -- key -> { key, name, addr, place ("" = all my ring), codes (set), at, owed = { key -> row }, pending }
	last = nil,            -- key -> { name, state, price, place }: my ring's rows as last seen (kept only while somebody is subscribed)
	asked = {},            -- key -> { what, at }: a question of mine that an M may answer
	second = {},           -- key -> when I last gave her a second opinion
	gap = {},              -- key -> when I last answered her list, renewal or second opinion question
	prov = {}, nProv = 0,  -- key -> { key, name, place, state (letter), price, age, at, from, checked }: pulled rows, not first-hand
	n = 0,                 -- the order owed rows were noted in
	stats = { f = 0, c = 0, s = 0, d = 0, z = 0, rows = 0, malformed = 0, ignored = 0, pulled = 0, errors = 0,
		i = 0, items = 0, ifull = 0, resets = 0, held = 0, tables = 0, hints = 0, hintsHeard = 0 }, -- (2.6.5, the code list: I messages, code items and full rows in them, tables started anew, batches held; tables and the names they carried)
	held1 = nil,           -- (2.6.5, tables) key -> { name, place }: the drivers I held first-hand at my last look (only while I drive)
	closed = {},           -- key -> { name, place, at }: drivers I held first-hand who closed or left lately (told as gone in my tables)
	hint = {}, hintLast = nil, -- key -> when I asked a name a rider's table question carried, and when I last asked one
	saidX = {}, -- key -> when she said X to me (2.6.5: only that, or a bounce, makes her a gone row of my tables)
	xAt = {}, -- key -> the same, kept K.X_KEEP s (a table's older word of her builds no row: Net.RingRider)
	kept = {}, nKept = 0,  -- key -> { ep, seq, acked, tab, at }: the tables of riders whose subscription ended (the code list)
	lastError = nil,
}

local function B() return W.Mod("Net.Base") end
local function now() return B().now() end
local function rings() return W.Mod("Net.Rings") end
local function myKey() return B().myKey() end
local function openDriver() return W.BeaconFor and W.BeaconFor(nil) or nil end

local function hidden(key)
	return W.IsHidden and W.IsHidden(key) or false
end

-- A rider who booked, as Net.Beacons judges it for the answer to a question (askerBooked: a ride with me that ended
-- before the question does not count). asked: when the rider last asked me.
local function hasBooked(key, asked)
	return W.Mod("Net.Beacons").askerBooked(key, asked)
end

local function trustCall(name, ...)
	local tr = W.Mod("Net.RingTrust")
	if tr and type(tr[name]) == "function" then return tr[name](...) end
	return nil
end

local function malformed(key)
	S.stats.malformed = S.stats.malformed + 1
	local g = W.Mod("Net.RingGuard")
	if g and type(g.malformed) == "function" then g.malformed(key, "M") end
	trustCall("malformed", key)
end

-- Stages one whisper through the budget (key gets a suffix so a list never replaces the ring upkeep's own message to the
-- same player); direct only while the budget is not there.
local function stage(class, key, suffix, addr, kind, argsFn, done)
	local rb = W.Mod("Net.RingBudget")
	if rb and type(rb.offer) == "function" then
		return rb.offer(class, key .. suffix, addr, kind, argsFn, done) ~= false
	end
	local args = argsFn()
	if args == nil then
		if done then done("cancelled") end
		return false
	end
	local sent = W.SendTo(addr, kind, unpack(args, 1, table.maxn(args))) ~= false
	if done then done(sent and "sent" or "refused") end
	return sent
end

---------------------------------------------------------------------------
-- Rows I can give
---------------------------------------------------------------------------

-- Two places are the same place when W.NormPlace says so (the one rule of this module); an empty place is no place.
local function same(a, b)
	local na = W.NormPlace(a)
	return na ~= "" and na == W.NormPlace(b)
end

local function sortRows(rows)
	table.sort(rows, function(a, b)
		if a.mark ~= b.mark then return a.mark > b.mark end
		if a.age ~= b.age then return a.age < b.age end
		return a.key < b.key
	end)
	return rows
end

local function ageOf(t, at)
	return math.min(K.AGE_MAX, math.max(0, math.floor(t - (at or t))))
end

local function rowCode(r)
	return Mod.code(r.key, r.state, r.price, r.place)
end

-- Two place filters ("" = every place) are the same when W.NormPlace says so.
local function sameFilter(a, b)
	return W.NormPlace(a or "") == W.NormPlace(b or "")
end

-- The rows of my ring (first-hand: mark 1) at place p ("" = all), without the asker.
local function ringRows(p, except)
	local t, out = now(), {}
	for _, m in ipairs(rings().members()) do
		if m.key ~= except and not hidden(m.key) and (p == "" or same(m.place, p)) then
			out[#out + 1] = { name = m.name, key = m.key, state = m.state, price = m.price, place = m.place, age = ageOf(t, m.at), mark = 1 }
		end
	end
	return out
end

-- A provisional row that is still worth giving: not bounced since (my own whisper to her failed), not first-hand now.
local function liveProv(key, r)
	local off = B().fb.offlineUntil[key]
	return not W.drivers[key] and not (off and now() < off)
end

-- Every row I hold for place p ("" = all): first-hand ones (mark 1: a driver's own D), and with withProv the provisional
-- ones (mark 0) of drivers I do not hold first-hand.
local function heldRows(p, except, withProv)
	local t, me, out = now(), myKey(), {}
	for key, d in pairs(W.drivers) do
		if key ~= me and key ~= except and d.heard and not d.told and not hidden(key) and (p == "" or same(d.dest, p)) then -- (a told row is hearsay: never passed on)
			out[#out + 1] = { name = d.name, key = key, state = d.state, price = d.price, place = d.dest, age = ageOf(t, d.heard), mark = 1 }
		end
	end
	if withProv then
		for key, r in pairs(S.prov) do
			if key ~= except and liveProv(key, r) and (p == "" or (r.place ~= "" and same(r.place, p))) then
				out[#out + 1] = { name = r.name, key = key, state = r.state, price = r.price, place = r.place, age = ageOf(t, t - (r.age + (t - r.at))), mark = 0 }
			end
		end
	end
	return sortRows(out)
end

-- The row of a driver as I hold it now (nil when I hold none): first-hand from her own D, else (unless firstHandOnly) the
-- provisional row.
local function currentRow(key, firstHandOnly)
	local t = now()
	local d = W.drivers[key]
	if d and d.heard and not d.told and not hidden(key) then -- (a told row is hearsay: it is never given on as this client's own word)
		return { name = d.name, key = key, state = d.state, price = d.price, place = d.dest, age = ageOf(t, d.heard), mark = 1 }
	end
	local r = S.prov[key]
	if not firstHandOnly and r and liveProv(key, r) then
		return { name = r.name, key = key, state = r.state, price = r.price, place = r.place, age = ageOf(t, t - (r.age + (t - r.at))), mark = 0 }
	end
	return nil
end

local function lacking(rows, codes, held)
	local out = {}
	for _, r in ipairs(rows) do
		local code, h = rowCode(r), held and held[r.key]
		if not (codes[code] or (h and h.code == code)) then out[#out + 1] = r end
	end
	return out
end

-- What I owe a subscriber is KEYS: { n (the order noted), name, place, gone }. The row itself is built from what I hold when
-- its message is built, so an old price never follows a new one. An entry already owed stays unless it is newer news.
-- code: the check code of the row as it was when noted (what a rider who heard her elsewhere may hold), so a g row can go to a
-- rider whose codes show it.
local function oweKey(sub, key, name, place, gone, code)
	S.n = S.n + 1
	sub.owed[key] = { n = S.n, name = name, place = place or "", gone = gone and true or false, at = now(), code = code }
end

local function oweRows(sub, rows)
	for _, r in ipairs(rows) do
		if r.key ~= sub.key and not sub.owed[r.key] then oweKey(sub, r.key, r.name, r.place, r.state == "g", rowCode(r)) end
	end
end

-- Whether she holds this row already: what I told her of this driver (sub.held[key] = { code, place }), else her last codes.
local function hasRow(sub, row)
	local code, h = rowCode(row), sub.held[row.key]
	if h and not h.gone then return h.code == code end
	return sub.codes ~= nil and sub.codes[code] == true
end

-- Notes what a message told her: a row she holds now (its code and place), a g row she does not.
-- A g row leaves a note of what she held (gone = true) while her codes still show it, so a lost g is told again.
-- It is noted when the message is BUILT, not when the send worked (the budget and the outbox give no word back); the time is
-- kept (at) so a row her full codes leave out is trusted only for one renewal, which bounds what a lost whisper can cost.
local function noteHeld(sub, r)
	local h = sub.held[r.key]
	if r.state ~= "g" then
		sub.told[r.key] = rowCode(r) -- the version told (a row that has changed since is news again)
		sub.held[r.key] = { code = rowCode(r), place = r.place or "", at = now() }
	elseif h then
		sub.held[r.key] = { code = h.code, place = h.place, gone = true, at = now() }
	end
end

-- Stages the rows as M of kind what, up to msgs messages of up to 6 rows of any places (f3 lists the places). The rows are
-- looked up again when each message is built: a driver gone since is left out. opts: unknown (codes, only for "s"), place
-- (f3 when no row is in the message), firstHand (only rows I heard myself), sub (her sent codes are noted), overflow(rows)
-- (what is left after the last message), packed (2.6.5: she reads the packed list: the messages are Z of up to 12 rows).
local function offerRows(class, key, addr, what, rows, msgs, opts)
	opts = opts or {}
	local queue, unknown = {}, opts.unknown
	local kind, build = "M", Mod.buildM
	if opts.packed and K.PACKED_ON == true then kind, build = "Z", Mod.buildZ end
	local sub = opts.sub
	if sub and (what == "f" or what == "c") and C.kind(sub, opts.packed) == "I" then kind = "I" end -- (2.6.5: she reads the code list)
	for i, r in ipairs(rows) do queue[i] = r end
	local fn
	fn = function()
		if not Mod.on() or not openDriver() then return nil end
		if kind == "I" and (S.subs[sub.key] ~= sub or not sub.sync) then return nil end -- (her table is gone: nothing can be numbered)
		while true do
			local fresh = {}
			for _, r in ipairs(queue) do
				if r.state == "g" then fresh[#fresh + 1] = r -- a gone row (told as it was last known)
				else
					local cur = currentRow(r.key, opts.firstHand)
					if cur then fresh[#fresh + 1] = cur end
				end
			end
			queue = fresh
			if #queue == 0 and not (unknown and #unknown > 0) then return nil end
			local fields, took, used, refs
			if kind == "I" then fields, took, used, refs = Mod.buildI(what, queue, sub.tab, sub.ep .. C.seq(sub.seq + 1), opts.place)
			else fields, took, used = build(what, queue, unknown, opts.place) end
			if not fields then return nil end
			for i = 1, used do
				local r = table.remove(queue, 1)
				if opts.sub and i <= used and S.subs[opts.sub.key] == opts.sub then noteHeld(opts.sub, r) end
			end
			if took > 0 or (unknown and #unknown > 0) then
				S.stats[what] = S.stats[what] + 1
				if kind == "Z" then S.stats.z = S.stats.z + 1 end
				if kind == "I" then C.sent(sub, took, refs) end
				S.stats.rows = S.stats.rows + took
				msgs, unknown = msgs - 1, nil
				if #queue > 0 then
					if msgs > 0 then stage(class, key, ":m", addr, kind, fn, kind == "I" and C.done(sub) or nil)
					elseif opts.overflow then opts.overflow(queue) end
				end
				return fields
			end
			if used == 0 then return nil end
		end
	end
	return stage(class, key, ":m", addr, kind, fn, kind == "I" and C.done(sub) or nil)
end

local function stageNames(key, addr, names)
	if #names == 0 then return false end
	return stage("answer", key, ":k", addr, "K", function()
		if not Mod.on() or not openDriver() then return nil end
		local out = {}
		for i, n in ipairs(names) do out[i] = n end
		return out
	end)
end

-- Up to NAMES_MAX names of rows (freshest first) as a K carries them.
local function namesOf(rows)
	local out = {}
	for _, r in ipairs(rows) do
		if r.mark == 1 and goodName(r.name) then
			out[#out + 1] = goodName(r.name)
			if #out >= K.NAMES_MAX then break end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- The lighthouse (an open driver gives her ring's list)
---------------------------------------------------------------------------

-- The place filter my ring answers for the place p asked ("" = all my ring's rows), or nil when p is another place
-- than the place my ring is.
local function filterFor(p)
	if p == "" then return "" end
	local rp = rings().place()
	if rp == nil then return p end
	if same(rp, p) then return "" end
	return nil
end

-- (2.6.5, the code list) A rider's table outlives her subscription for K.TAB_KEEP s (at most K.TABS_MAX tables; the oldest
-- goes first): when she opens her window again, the drivers she still holds go to her as codes.
function C.keep(key, sub)
	if not (sub.sync and type(sub.tab) == "table" and next(sub.tab) ~= nil) then return end
	if not S.kept[key] then S.nKept = S.nKept + 1 end
	S.kept[key] = { ep = sub.ep, seq = sub.seq, acked = sub.acked, tab = sub.tab, at = now() }
	while S.nKept > K.TABS_MAX do
		local oldest
		for k, e in pairs(S.kept) do
			if not oldest or e.at < S.kept[oldest].at or (e.at == S.kept[oldest].at and k < oldest) then oldest = k end
		end
		S.kept[oldest], S.nKept = nil, S.nKept - 1
	end
end

-- Her list question's field 8 (q.sync: her token and the number of the last I she read) against what I hold for her. The
-- same token and a number I did send since her last renewal: we are in step (that number is confirmed). Anything else (a
-- new token, a number I never sent, no table of mine): an empty table for her token, counted on from her number. A
-- question without the field: she reads no I. Returns true when a table of mine was thrown away.
function C.sync(sub, key, q)
	if not q.sync then
		sub.sync, sub.ep, sub.tab = false, nil, nil
		return false
	end
	local tok, s = q.sync:sub(1, 1), q.sync:sub(2, 2)
	if not sub.sync and S.kept[key] then
		local kept = S.kept[key]
		S.kept[key], S.nKept = nil, S.nKept - 1
		sub.sync, sub.ep, sub.seq, sub.acked, sub.tab = true, kept.ep, kept.seq, kept.acked, kept.tab
	end
	if sub.sync and sub.ep == tok then
		for n = sub.acked, sub.seq do
			if C.seq(n) == s then
				sub.acked = n
				return false
			end
		end
	end
	local had = sub.sync == true and next(sub.tab) ~= nil
	local n = s == "0" and 0 or P.from(s)
	sub.sync, sub.ep, sub.seq, sub.acked, sub.tab = true, tok, n, n, {}
	if had then S.stats.resets = S.stats.resets + 1 end
	return had
end

-- The kind a list (f or c) for this subscriber goes as: I when her question said she reads the code list and her numbers are
-- within reach, else Z when she reads the packed list, else M.
function C.kind(sub, packed)
	if sub and sub.sync and K.CODES_ON == true and K.PACKED_ON == true and sub.seq - sub.acked < K.SEQ_AHEAD then return "I" end
	if packed and K.PACKED_ON == true then return "Z" end
	return "M"
end

-- An I for her was built: its number is used up, and the stats count it.
function C.sent(sub, took, refs)
	sub.seq = sub.seq + 1
	local n = type(refs) == "table" and #refs or 0
	S.stats.i, S.stats.items, S.stats.ifull = S.stats.i + 1, S.stats.items + n, S.stats.ifull + (took or 0) - n
	if C.count(sub.tab) > K.TAB_MAX then sub.tab = {} end -- (mine may be emptied at any time; she ends her token at the same size)
end

-- Are her owed changes sent now? A rider who reads the code list and has been subscribed a while gets them together: they
-- wait up to K.PUSH_HOLD s for more (or until K.PUSH_FULL are owed), so one whisper carries what several would. A driver she
-- does not hold from me (new, or back after she left) waits only K.NEW_HOLD s and takes the waiting changes with her.
-- Everybody else: at once, as in 2.6.4.
function C.due(sub, t)
	if not (sub.sync and K.CODES_ON == true and K.PUSH_HOLD > 0) or t - (sub.since or t) < K.HOLD_AFTER then return true end
	local first = not sub.owedSince
	if first then sub.owedSince = t end
	local waited = t - sub.owedSince
	local due = waited >= K.PUSH_HOLD
	if not due then
		local n = 0
		for key, e in pairs(sub.owed) do
			n = n + 1
			local h = sub.held[key]
			if e.gone then
				due = due or waited >= K.GONE_HOLD
			elseif (not h or h.gone) and (sub.place == "" or same(e.place, sub.place)) then
				due = due or waited >= K.NEW_HOLD
			end
		end
		due = due or n >= K.PUSH_FULL
	end
	if first and not due then S.stats.held = S.stats.held + 1 end
	return due
end

-- The outbox refused an I that was built for her: its number was never sent, and my table holds what it said. The number is
-- used again and my table starts empty (her table still holds every driver mine will hold).
function C.refused(sub)
	if not sub.sync then return end
	sub.tab = {}
	if sub.seq > sub.acked then sub.seq = sub.seq - 1 end
end

-- The done function of a staged list for her (Net.RingBudget tells what became of it).
function C.done(sub)
	return function(outcome)
		if outcome == "refused" then C.refused(sub) end
	end
end

local function dropSub(key)
	if S.subs[key] then
		C.keep(key, S.subs[key])
		S.subs[key] = nil
		S.nSubs = S.nSubs - 1
		if S.nSubs <= 0 then S.nSubs, S.last = 0, nil end
	end
end

local function snapshot()
	local last = {}
	for _, m in ipairs(rings().members()) do
		last[m.key] = { name = m.name, state = m.state, price = m.price, place = m.place, at = m.at }
	end
	return last
end

local function lighthouse(addr, name, key, q, t)
	if hasBooked(key, t) then dropSub(key) return end
	local filter = filterFor(q.place)
	local sub = S.subs[key]
	local gapAt = S.gap[key]
	if gapAt and t - gapAt < K.LIST_GAP then
		-- asked again too soon: the question only refreshes her subscription and her codes
		if sub and sameFilter(filter, sub.place) then
			sub.at, sub.codes, sub.pending, sub.packed = t, q.codes, false, q.packed == true
			C.sync(sub, key, q)
		end
		return sub == nil and "turned away" or nil
	end
	S.gap[key] = t
	if filter == nil then
		-- another place than my ring: drivers I heard first-hand there, if any (no subscription)
		dropSub(key)
		stageNames(key, addr, namesOf(heldRows(q.place, key, false)))
		return "turned away"
	end
	if not sub and S.nSubs >= K.SUBS_MAX then
		stageNames(key, addr, namesOf(sortRows(ringRows(filter, key))))
		return "turned away"
	end
	local first = sub == nil
	if first then
		sub = { key = key, owed = {}, held = {}, told = {}, since = t }
		S.subs[key] = sub
		S.nSubs = S.nSubs + 1
		S.last = S.last or snapshot()
	end
	if not sameFilter(sub.place, filter) then sub.owed, sub.held, sub.told = {}, {}, {} end
	if #q.list == 0 then sub.told = {} end -- she holds nothing: every row is new to her again
	for k, e in pairs(sub.owed) do
		if not e.gone then sub.owed[k] = nil end -- what she lacks goes in this answer
	end
	-- what I told her stays known across renewals while her codes still show it. A full field of codes (30) covers only her
	-- freshest rows, so a row I told her that it leaves out is trusted only if I told her since her previous renewal (her codes
	-- may not hold it yet); otherwise she may have lost it, and it is sent again. An EMPTY field always means "I hold nothing
	-- from you": what I noted is forgotten and everything is sent.
	-- (2.6.5: a rider who starts a new token lost a list of mine: what I told her since her previous renewal is not trusted)
	local full = not C.sync(sub, key, q) and #q.list >= K.CODES_SEND
	local prev = sub.at or 0
	local held = {}
	if #q.list > 0 then
		for k, h in pairs(sub.held) do
			if q.codes[h.code] or (full and not h.gone and (h.at or 0) >= prev) then held[k] = h end
		end
	end
	sub.name, sub.addr, sub.place, sub.codes, sub.held, sub.at, sub.pending = name, addr, filter, q.codes, held, t, false
	sub.packed = q.packed == true -- (2.6.5: her question says she reads the packed list; her changes follow her last question)
	sub.owedSince = nil -- (what she lacks goes in this answer: a held batch starts anew)
	local rows = ringRows(filter, key)
	-- (what she asked for decides the extra rows: a place ring answers a rider of its own place with filter "", but the pulled
	-- rows of other places are not hers; a rider of everything gets the first-hand rows of other places too once my ring has
	-- narrowed to my place and so leaves them out)
	local narrowed, inRing = rings().place() ~= nil, {}
	for _, r in ipairs(rows) do inRing[r.key] = true end
	for _, r in ipairs(heldRows(q.place, key, K.PROV_TO_RIDERS)) do
		if (r.mark == 0 or (narrowed and q.place == "")) and not inRing[r.key] then rows[#rows + 1] = r end
	end
	rows = lacking(rows, q.codes, held)
	-- a row she holds that is no longer in her place (the driver left, or moved to another place) is told as gone
	for k, h in pairs(held) do
		local cur = currentRow(k, false)
		if not cur or (filter ~= "" and not same(cur.place, filter)) then
			rows[#rows + 1] = { name = (cur and cur.name) or (W.drivers[k] and W.drivers[k].name) or k, key = k, state = "g", price = 0, place = h.place, age = 0, mark = 1 }
		end
	end
	rows = sortRows(rows)
	-- order of the answer: g rows, then rows she was told that have changed since (she may act on an old price), then rows I
	-- never told her, then rows I told her in this very version (she may hold them beyond her 30 codes, or have lost them): those
	-- last, so that they cannot keep the missing ones out of an answer of two messages for good
	do
		local news, fresh, again = {}, {}, {}
		for _, r in ipairs(rows) do
			local was = r.state ~= "g" and sub.told[r.key]
			if not was then fresh[#fresh + 1] = r
			elseif was ~= rowCode(r) then news[#news + 1] = r
			else again[#again + 1] = r end
		end
		-- (a g row has no told version: it sits in fresh, and is put in front of everything below)
		local out = {}
		for _, r in ipairs(rows) do if r.state == "g" then out[#out + 1] = r end end
		for _, r in ipairs(news) do out[#out + 1] = r end
		for _, r in ipairs(fresh) do if r.state ~= "g" then out[#out + 1] = r end end
		for _, r in ipairs(again) do out[#out + 1] = r end
		rows = out
	end
	if #rows > 0 then
		-- two messages now, whatever the places; every other row she lacks is owed to her and follows in her turns
		offerRows("answer", key, addr, first and "f" or "c", rows, K.FIRST_MESSAGES, { sub = sub, packed = sub.packed, overflow = function(left)
			if S.subs[key] == sub then
				oweRows(sub, left)
				sub.owedSince = now() - K.PUSH_HOLD -- (the rest of an answer is no change to wait with)
			end
		end })
	elseif first then
		-- subscribed and nothing to send: an empty f says so. Without it her home could not tell "you are served" from a full
		-- or wrong-place lighthouse, who answers with her D alone. (A renewal with nothing new sends nothing.)
		local kind = C.kind(sub, sub.packed)
		local packed = kind == "Z"
		stage("answer", key, ":m", addr, kind, function()
			if S.subs[key] ~= sub or not Mod.on() or not openDriver() then return nil end
			if kind == "I" and not sub.sync then return nil end
			S.stats.f = S.stats.f + 1
			if kind == "I" then
				local fields = Mod.buildI("f", {}, sub.tab, sub.ep .. C.seq(sub.seq + 1), q.place)
				C.sent(sub, 0, nil)
				return fields
			end
			if packed then
				S.stats.z = S.stats.z + 1
				return (Mod.buildZ("f", {}, nil, q.place))
			end
			return (Mod.buildM("f", {}, nil, q.place))
		end, kind == "I" and C.done(sub) or nil)
	end
end

local function secondOpinion(addr, key, q, t)
	local at = S.second[key]
	if at and t - at < K.SECOND_GAP then return end
	if S.gap[key] and t - S.gap[key] < K.LIST_GAP then return end
	S.second[key], S.gap[key] = t, t
	local mine = heldRows(q.place, key, K.PROV_TO_RIDERS)
	local have = {}
	-- (what I know counts my pulled rows too: only what I send leaves them out, or an honest home's drivers that I hold
	-- only as pulled rows would be reported unknown and get her caught)
	for _, r in ipairs(heldRows(q.place, key, true)) do have[rowCode(r)] = true end
	local unknown = {}
	for _, c in ipairs(q.list) do
		if not have[c] then unknown[#unknown + 1] = c end
	end
	local rows = lacking(mine, q.codes)
	if #rows > 0 or #unknown > 0 then
		offerRows("answer", key, addr, "s", rows, q.place == "" and 2 or 1, { unknown = unknown, place = q.place, packed = q.packed })
	end
end

local function driverCheck(addr, key, q)
	if not rings().isMember(key) then return end
	local rows = {}
	for _, r in ipairs(heldRows(q.place, key, false)) do
		if r.mark == 1 then rows[#rows + 1] = r end
	end
	rows = lacking(rows, q.codes)
	if #rows > 0 then offerRows("answer", key, addr, "d", rows, 1, { place = q.place, firstHand = true }) end
end

---------------------------------------------------------------------------
-- Ask in turn (2.6.5): my table to a rider who asks for it, and the one name her question may carry
---------------------------------------------------------------------------

-- A rider who has a ride with me now (an accepted request): she is not looking. (Only that: a rider I served earlier, or one
-- who booked somebody else and is back, asks again and is answered like anybody.)
local function onRideWithMe(key)
	for _, r in ipairs(W.incoming or {}) do
		if r.buyerKey == key and r.state == "accepted" then return true end
	end
	return false
end

-- Every driver I hold first-hand at place p ("" = all), the freshest first, then those who closed or left in the last
-- K.CLOSED_TELL seconds as gone rows; at most K.TABLE_ROWS, open rows first. Never a told row, never a pulled one.
-- (spec A4 v2) When more than K.TABLE_ROWS - 1 qualify, that many are drawn at random for each answer: never "the freshest",
-- which a live channel makes the same rows in every driver's table.
local function tableRows(p, except, t)
	local rows = heldRows(p, except, false)
	local keep = K.TABLE_ROWS - 1
	if #rows > keep then
		-- drawn from my own shuffled deck of the drivers I hold, the next ones each answer: random, and an asker who asks me
		-- again hears the others before anybody twice (a newcomer joins the deck's end; a spent deck is shuffled anew)
		local byKey, picked = {}, {}
		for _, r in ipairs(rows) do byKey[r.key] = r end
		local deck, inDeck = S.deck or {}, {}
		for _, k in ipairs(deck) do inDeck[k] = true end
		local fresh = {}
		for k in pairs(byKey) do
			if not inDeck[k] then fresh[#fresh + 1] = k end
		end
		table.sort(fresh)
		for i = #fresh, 2, -1 do
			local j = math.random(1, i)
			fresh[i], fresh[j] = fresh[j], fresh[i]
		end
		for _, k in ipairs(fresh) do deck[#deck + 1] = k end
		local pass = 0
		while #picked < keep and pass < 2 do
			while #deck > 0 and #picked < keep do
				local k = table.remove(deck, 1)
				if byKey[k] and not picked[k] then picked[k] = true picked[#picked + 1] = byKey[k] end
			end
			if #picked < keep then
				-- a spent deck: every driver I hold, shuffled anew
				for k in pairs(byKey) do
					if not picked[k] then deck[#deck + 1] = k end
				end
				table.sort(deck)
				for i = #deck, 2, -1 do
					local j = math.random(1, i)
					deck[i], deck[j] = deck[j], deck[i]
				end
			end
			pass = pass + 1
		end
		S.deck = deck
		rows = {}
		for i = 1, #picked do rows[i] = picked[i] end
		sortRows(rows)
	end
	local have = {}
	for _, r in ipairs(rows) do have[r.key] = true end
	local gone = {}
	for key, e in pairs(S.closed) do
		if key ~= except and not have[key] and t - e.at < K.CLOSED_TELL and not hidden(key) and (p == "" or same(e.place, p)) then
			gone[#gone + 1] = { name = e.name, key = key, state = "g", price = 0, place = e.place, age = 0, mark = 1, at = e.at }
		end
	end
	table.sort(gone, function(a, b)
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	for _, r in ipairs(gone) do rows[#rows + 1] = r end
	while #rows > K.TABLE_ROWS do table.remove(rows) end
	return rows
end

-- Hook (Net.Inbox, an X): she said she closed (2.6.5).
function Mod.saidX(key)
	if type(key) == "string" then S.saidX[key], S.xAt[key] = now(), now() end
end

-- When she last said X to me (kept K.X_KEEP s): a table's word of her older than that builds no row (Net.RingRider).
function Mod.saidXAt(key)
	return S.xAt[key]
end

-- Hook (Net.Inbox, a whispered Q): true when it is a table question I answer (Net.Beacons then owes her turnTable).
function Mod.turnQ(fields)
	if not Mod.ensure() or K.TURN_ON ~= true then return false end
	local q = Mod.parseQ(fields)
	return q ~= nil and q.turn == true
end

-- A table question (Net.Beacons turnAnswer calls this when her answer's turn comes, on the footing of a plain answer): my
-- table as one packed list (two M for an asker who reads no packed list), my own row first (from my beacon b: her row of me
-- is refreshed by it, never built from it), even when I hold nobody else, so she knows I answered. Returns the messages
-- ({ kind, fields... }), how many rows of other drivers they hold, and went(), which the sender calls once the table has really
-- left: only then does the K.LIST_GAP start and the table count, so one discarded under load or refused costs her nothing. nil
-- when no table is owed (she is on a ride with me, or a table went to her in the last K.LIST_GAP s). No subscription and
-- nothing pushed later: she asks another driver next time.
function Mod.turnTable(key, fields, b, t)
	if not Mod.ensure() then return nil end
	local q = Mod.parseQ(fields)
	if not (q and q.turn) or onRideWithMe(key) then return nil end
	local gapAt = S.gap[key]
	if gapAt and t - gapAt < K.LIST_GAP then return nil end
	local rows = tableRows(q.place, key, t)
	local others = #rows
	local me = W.CleanName(W.UnitName("player"))
	if type(b) == "table" and me and (q.place == "" or same(b.dest, q.place)) then
		table.insert(rows, 1, { name = me, key = myKey(), state = b.state, price = b.price, place = b.dest, age = 0, mark = 1 })
		if #rows > K.TABLE_ROWS then table.remove(rows) others = others - 1 end
	end
	local packed = q.packed == true and K.PACKED_ON == true
	local out = {}
	for _ = 1, packed and 1 or 2 do
		local fields2, _, used = (packed and Mod.buildZ or Mod.buildM)("f", rows, nil, q.place)
		if not fields2 then break end
		out[#out + 1] = { packed and "Z" or "M", unpack(fields2, 1, table.maxn(fields2)) }
		for _ = 1, used do table.remove(rows, 1) end
		if #rows == 0 or used == 0 then break end
	end
	if #out == 0 then return nil end
	return out, others, function()
		S.gap[key] = t
		dropSub(key) -- (a subscription she held from an older question of hers is over: tables replace it)
		S.stats.tables = S.stats.tables + 1
		S.stats.f = S.stats.f + #out
		if packed then S.stats.z = S.stats.z + #out end
	end
end

-- The one name a table question carried: an open driver the rider heard herself that my last table to her lacked. A name I
-- hold first-hand already costs nothing; otherwise I ask her once with a plain question, so her own D makes her mine and the
-- ring keeps us fresh from then on. At most one such question in K.HINT_GAP s and one per name in K.HINT_SAME s (fifty
-- riders naming one ghost cost one question); never a name whose whisper bounced lately, never one asked in the last
-- NETK.Q_GAP; through the outbox budget like a ring check (it waits behind answers).
local function hintAsk(name, t)
	local good = goodName(name)
	if not good then return end
	local okK, key = pcall(W.Key, good)
	if not okK or type(key) ~= "string" or key == myKey() or hidden(key) then return end
	local d = W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])
	if d and not d.told then return end
	S.stats.hintsHeard = S.stats.hintsHeard + 1
	if S.hint[key] and t - S.hint[key] < K.HINT_SAME then return end
	if S.hintLast and t - S.hintLast < K.HINT_GAP then return end
	local b = B()
	local fb = b.fb
	if type(b.away) == "function" and b.away(key, t) then return end
	local off = fb.offlineUntil[key]
	if off and off > t then return end
	if fb.qAt[key] and t - fb.qAt[key] < b.NETK.Q_GAP then return end
	local D = W.Mod("Net.Discovery")
	if D and type(D.capLeft) == "function" and D.capLeft(fb.qSent, t, b.NETK.Q_CAP, 70) <= 0 then return end
	S.hint[key], S.hintLast = t, t
	S.stats.hints = S.stats.hints + 1
	fb.qAt[key], fb.qAddr[key] = t, good
	fb.qSent[#fb.qSent + 1] = t
	stage("check", key, ":h", good, "Q", function() return rings().qArgs() end)
end

-- Hook (Net.Inbox, a whispered Q after today's handling): a Q with field 5 asks for a list, a second opinion or a check.
function Mod.asked(addr, name, key, fields)
	if not Mod.ensure() then return end
	local ok, err = pcall(function()
		local q = Mod.parseQ(fields)
		if not q or key == myKey() or not openDriver() then return end
		local t = now()
		-- (a rider turned away and a driver's check are not riders for the plain pushes of my D: today's handler has just enrolled her)
		if q.ask == "l" and q.turn then
			-- (2.6.5) she asks in turn: my table goes with the plain answers (Net.Beacons turnAnswer); here the one name she told me
			if q.hint then hintAsk(q.hint, t) end
		elseif q.ask == "l" then
			if lighthouse(addr, name, key, q, t) == "turned away" then B().fb.riders[key] = nil end
		elseif q.ask == "s" then secondOpinion(addr, key, q, t)
		else
			B().fb.riders[key] = nil
			driverCheck(addr, key, q)
		end
	end)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
end

-- A row of my ring changed first-hand: each subscriber of its place is owed it (the latest state per driver wins).
local function owe(key, name, place, gone, code)
	for _, sub in pairs(S.subs) do
		if sub.key ~= key and (sub.place == "" or same(place, sub.place)) then oweKey(sub, key, name, place, gone, code) end
	end
end

local function detect()
	local cur = snapshot()
	local last = S.last
	S.last = cur
	if not last then return end
	for key, m in pairs(cur) do
		local was = last[key]
		if not was or was.state ~= m.state or was.price ~= m.price or was.place ~= m.place then
			if was and was.place ~= m.place then owe(key, was.name, was.place, true, Mod.code(key, was.state, was.price, was.place)) end
			owe(key, m.name, m.place, false, Mod.code(key, m.state, m.price, m.place))
		end
	end
	for key, was in pairs(last) do
		if not cur[key] then owe(key, was.name, was.place, true, Mod.code(key, was.state, was.price, was.place)) end
	end
end

-- The owed keys of one subscriber go in one offer: when it is handed over the rows are built from what I hold then, in the
-- order noted; a driver gone since (and not told as gone), or whose row she has already, is left out. What does not fit
-- (6 rows, 250 bytes) stays owed for her next turn.
local function pushOwed(sub)
	local onlyGone = true
	for _, e in pairs(sub.owed) do
		if not e.gone then onlyGone = false end
	end
	sub.pending, sub.pendingAt = true, now()
	local kind = C.kind(sub, sub.packed) -- (2.6.5: her changes go as she reads lists: I, Z or M)
	local packed = kind == "Z"
	local ok = stage(onlyGone and "close" or "push", sub.key, ":m", sub.addr, kind, function()
		sub.pending = false
		if S.subs[sub.key] ~= sub or not Mod.on() or not openDriver() or hasBooked(sub.key, sub.at) then return nil end
		if kind == "I" and not sub.sync then return nil end -- (she no longer reads I: the changes stay owed and go in her form)
		local keys, t = {}, now()
		for key, e in pairs(sub.owed) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b) return sub.owed[a].n < sub.owed[b].n end)
		local list = {}
		for _, key in ipairs(keys) do
			local e, row = sub.owed[key], currentRow(key, false)
			local away = row and sub.place ~= "" and not same(row.place, sub.place) -- she left this subscriber's place
			if row and not away then
				if hasRow(sub, row) then sub.owed[key] = nil else list[#list + 1] = row end
			elseif e.gone or away then
				-- told as gone at the place I told her about, and only to one I told or whose codes show the old row
				-- (a closed driver as well as a move: the same condition)
				local h = sub.held[key]
				if h or (e.code and sub.codes and sub.codes[e.code]) then
					list[#list + 1] = { name = e.name, key = key, state = "g", price = 0, place = (h and h.place) or e.place, age = ageOf(t, e.at), mark = 1 }
				else
					sub.owed[key] = nil
				end
			else
				sub.owed[key] = nil
			end
		end
		local fields, took, used, refs
		if kind == "I" then fields, took, used, refs = Mod.buildI("c", list, sub.tab, sub.ep .. C.seq(sub.seq + 1))
		else fields, took, used = (packed and Mod.buildZ or Mod.buildM)("c", list) end
		for i = 1, used or 0 do
			sub.owed[list[i].key] = nil
			noteHeld(sub, list[i])
		end
		if next(sub.owed) == nil then sub.owedSince = nil end -- (what did not fit follows at once: it has waited already)
		if not fields or took == 0 then return nil end
		S.stats.c = S.stats.c + 1
		if packed then S.stats.z = S.stats.z + 1 end
		if kind == "I" then C.sent(sub, took, refs) end
		S.stats.rows = S.stats.rows + took
		return fields
	end, kind == "I" and C.done(sub) or nil)
	if not ok then sub.pending = false end
end

---------------------------------------------------------------------------
-- The driver-to-driver pull (what I do with the rows another driver gave me)
---------------------------------------------------------------------------

local function dropProv(key)
	if S.prov[key] then
		S.prov[key] = nil
		S.nProv = S.nProv - 1
	end
end

local function addProv(from, r, place, t)
	local function countFor(who)
		local n = 0
		for _, o in pairs(S.prov) do
			local also = false
			for _, k in ipairs(o.also) do
				if k == who then also = true end
			end
			if o.from == who or also then n = n + 1 end
		end
		return n
	end
	local p = S.prov[r.key]
	if p then
		-- the first informant's word stays; a later one is only recorded (at most 3), and the row counts for her too
		local seen = p.from == from
		for _, k in ipairs(p.also) do
			if k == from then seen = true end
		end
		if not seen and #p.also < 3 and countFor(from) < K.PROV_PER_SENDER then p.also[#p.also + 1] = from end
		return
	end
	if S.nProv >= K.PROV_MAX or hidden(r.key) then return end
	local off = B().fb.offlineUntil[r.key]
	if off and t < off then return end
	if countFor(from) >= K.PROV_PER_SENDER then return end
	if trustCall("provisional", from, r) == false then return end
	S.prov[r.key] = { key = r.key, name = r.name, place = place or "", state = r.state, price = r.price, age = r.age, at = t, from = from, also = {}, checked = false }
	S.nProv = S.nProv + 1
	S.stats.pulled = S.stats.pulled + 1
end

local function pull(from, m, t)
	local me = myKey()
	for _, r in ipairs(m.rows) do
		if r.mark ~= 1 then
			malformed(from) -- a driver passes on only what she heard herself
		elseif r.key ~= me and r.key ~= from then
			local held = W.drivers[r.key] or (W.hiddenDrivers and W.hiddenDrivers[r.key])
			if held then
				if r.state == "g" then trustCall("goneSaid", from, r.key) end
			elseif r.state ~= "g" then
				addProv(from, r, r.place or m.place, t)
			end
		end
	end
end

-- The handler of the kind M: addr, name, key, fields, chan, viaComm, proto (Net.Inbox, whisper only).
function Mod.heard(addr, name, key, fields, chan)
	if not Mod.on() or chan ~= "WHISPER" then return end
	local ok, err = pcall(function()
		local m = Mod.parseM(fields)
		if not m or m.bad > 0 then malformed(key) end
		if not m then return end
		local t = now()
		if m.what == "d" then
			local a = S.asked[key]
			if not (a and a.what == "d" and t - a.at <= K.ASKED_KEEP and openDriver() and rings().isMember(key)) then
				S.stats.ignored = S.stats.ignored + 1
				return
			end
			S.asked[key] = nil
			pull(key, m, t)
		else
			-- f, c and s are for riders: the rider side takes them (when it is there and asked for them)
			m.form = "M" -- (2.6.5: the form it came in; a table question answered with an M came from a 2.6.4 driver)
			local rr = W.Mod("Net.RingRider")
			if rr and type(rr.heardM) == "function" then rr.heardM(addr, name, key, m)
			else S.stats.ignored = S.stats.ignored + 1 end
		end
	end)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
end

-- (spec B12 v2) The answering driver's own table header named the place she speaks on: one voice of hers for the channel
-- walk (Net.ChannelSlots.noteNamed, when that module is in this build). Nothing else here reads it.
local function noteNamed(key, place)
	if not place or not W.modules["Net.ChannelSlots"] then return end
	local cs = W.Mod("Net.ChannelSlots")
	if type(cs.noteNamed) == "function" then pcall(cs.noteNamed, key, place) end
end

-- The handler of the kind Z, the packed list (2.6.5; Net.Inbox, whisper only): read into the table an M gives and handed to
-- the rider side like an M. A driver's check is never answered with a Z, so there is no "d" here.
function Mod.heardZ(addr, name, key, fields, chan)
	if not Mod.on() or K.PACKED_ON ~= true or chan ~= "WHISPER" then return end
	local ok, err = pcall(function()
		local m = Mod.parseZ(fields)
		if not m or m.bad > 0 then malformed(key) end
		if not m then return end
		m.form = "Z"
		noteNamed(key, m.chanPlace)
		local rr = W.Mod("Net.RingRider")
		if rr and type(rr.heardM) == "function" then rr.heardM(addr, name, key, m)
		else S.stats.ignored = S.stats.ignored + 1 end
	end)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
end

-- The handler of the kind I, the code list (2.6.5; Net.Inbox, whisper only). The rider side says whether codes may be read
-- from this message (its token is hers and its number the next: Net.RingRider.syncTab gives her table for this sender);
-- the message is then read into the table an M gives and handed on like an M. Codes that could not be read, or a row that
-- could not, end her token (Net.RingRider.syncNote); only a row that cannot be read at all counts as malformed.
function Mod.heardI(addr, name, key, fields, chan)
	if not Mod.on() or K.CODES_ON ~= true or K.PACKED_ON ~= true or chan ~= "WHISPER" then return end
	local rr, tok, tab
	local ok, err = pcall(function()
		rr = W.Mod("Net.RingRider")
		local what, t2, seq = Mod.peekI(fields)
		tok = t2
		-- (2.6.5: one that overtook the number before it waits for it: Net.RingRider.syncHold)
		if what and rr and type(rr.syncHold) == "function"
			and rr.syncHold(key, t2, seq, function() Mod.heardI(addr, name, key, fields, chan) end) then return end
		tab = what and rr and type(rr.syncTab) == "function" and rr.syncTab(key, t2, seq) or nil
		local m = Mod.parseI(fields, tab)
		if rr and type(rr.syncNote) == "function" then
			local read = 0
			for _, row in ipairs(m and m.rows or {}) do
				if row.code then read = read + 1 end
			end
			if m then rr.syncNote(key, m.tok, m.unread, m.bad, read) elseif tok then rr.syncNote(key, tok, 0, 1, 0) end
		end
		tab = nil -- (her table is settled: read whole, or her token ended)
		if not m or m.bad > 0 then malformed(key) end
		if not m then return end
		m.form = "I"
		noteNamed(key, m.chanPlace)
		if rr and type(rr.heardM) == "function" then rr.heardM(addr, name, key, m)
		else S.stats.ignored = S.stats.ignored + 1 end
		if rr and type(rr.syncNext) == "function" then rr.syncNext(key) end
	end)
	if not ok then
		S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err)
		-- an error while her table was being read: it may hold half a message, so the token ends
		if tab and rr and type(rr.syncNote) == "function" then pcall(rr.syncNote, key, tok, 0, 1, 0) end
	end
end

-- The three extra fields of the ring check's Q: my ring's place, "d" and the codes of the rows I hold of my ring (the
-- freshest first); nil while the lists are off or I am not an open driver.
function Mod.checkFields()
	if not Mod.ensure() or not openDriver() then return nil end
	local rows = ringRows("", nil)
	for _, r in ipairs(heldRows("", nil, true)) do
		if r.mark == 0 then rows[#rows + 1] = r end
	end
	table.sort(rows, function(a, b)
		if a.age ~= b.age then return a.age < b.age end
		return a.key < b.key
	end)
	return Mod.qFields(rings().place() or "", "d", Mod.codesOf(rows))
end

-- The fields of the ring check's Q (called by Net.Rings when it sends the check to key): today's fields (args), and the
-- three above after them when the lists are on.
function Mod.checkQ(args, key)
	local f = Mod.checkFields()
	if not f then return args end
	-- (2.6.5: today's fields are 1 to 3 and field 7, the version; the check writes 4 to 6, the version stays in 7)
	local out = {}
	for i = 1, 3 do out[i] = args[i] or "" end
	for _, v in ipairs(f) do out[#out + 1] = v end
	if type(args[7]) == "string" and args[7] ~= "" then out[7] = args[7] end
	if key then S.asked[key] = { what = "d", at = now() } end
	return out
end

-- The ring check's slot (called by Net.Rings before it picks a member): the oldest provisional row that is old enough is
-- asked by a plain Q of my own. True when the slot was used.
function Mod.provSlot(t)
	if not Mod.on() or S.nProv == 0 or not openDriver() then return false end
	if S.provSkip then
		S.provSkip = false -- the slot after a provisional check is a member's
		return false
	end
	t = t or now()
	local b = B()
	local fb, NETK = b.fb, b.NETK
	local best
	for key, p in pairs(S.prov) do
		local q = fb.qAt[key]
		if not p.checked and not p.waiting and t - p.at >= K.PROV_CHECK_AFTER and (not q or t - q >= NETK.Q_GAP)
			and (not best or p.at < best.at or (p.at == best.at and key < best.key)) then
			best = p
		end
	end
	if not best then return false end
	local D = W.Mod("Net.Discovery")
	if D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	-- the row counts as checked only when the outbox really sent the whisper (its done function says so); any other outcome
	-- (replaced by an answer to the same key, dropped, refused, cancelled) puts the row back to be checked later: an unsent
	-- whisper is no check and its silence is no strike
	best.waiting, S.provSkip = true, true
	local prevAt, prevAddr = fb.qAt[best.key], fb.qAddr[best.key]
	local undone = false
	local function undo() -- nothing went out: the booking is given back, so the row is asked at the next free slot
		if undone then return end
		undone = true
		if fb.qAt[best.key] == t then fb.qAt[best.key], fb.qAddr[best.key] = prevAt, prevAddr end
		for i = #fb.qSent, 1, -1 do
			if fb.qSent[i] == t then table.remove(fb.qSent, i) break end
		end
	end
	fb.qAt[best.key], fb.qAddr[best.key] = t, best.name
	fb.qSent[#fb.qSent + 1] = t
	local row = best
	local staged = stage("check", best.key, "", best.name, "Q", function() return rings().qArgs() end, function(outcome)
		row.waiting = nil
		if outcome == "sent" then
			row.checked = true
		else
			undo()
		end
	end)
	if not staged then row.waiting = nil undo() end
	return true
end

---------------------------------------------------------------------------
-- The clock and the API
---------------------------------------------------------------------------

local function step()
	local t = now()
	local driving = openDriver()
	if S.nKept > 0 then
		for key, e in pairs(S.kept) do
			if t - e.at > K.TAB_KEEP then S.kept[key], S.nKept = nil, S.nKept - 1 end
		end
	end
	-- (2.6.5, tables) who I held first-hand a second ago and do not now: closed or left, told as gone in my tables for a while
	for key, at in pairs(S.hint) do
		if t - at >= K.HINT_SAME then S.hint[key] = nil end
	end
	for key, e in pairs(S.closed) do
		if t - e.at >= K.CLOSED_TELL then S.closed[key] = nil end
	end
	for key, at in pairs(S.saidX) do
		if t - at >= 10 then S.saidX[key] = nil end
	end
	for key, at in pairs(S.xAt) do
		if t - at >= K.X_KEEP then S.xAt[key] = nil end
	end
	if driving then
		local cur = {}
		for key, d in pairs(W.drivers) do
			if not d.told and d.heard and key ~= myKey() then cur[key] = { name = d.name, place = d.dest or "" } end
		end
		for key, e in pairs(S.held1 or {}) do
			-- (only one who said X, or whose whisper bounced: a row that merely lapsed is left out of my tables, never told as gone)
			local off = B().fb.offlineUntil[key]
			if not cur[key] and not hidden(key) and (S.saidX[key] or (off and off > t)) then S.closed[key] = { name = e.name, place = e.place, at = t } end
		end
		for key in pairs(cur) do S.closed[key] = nil end
		S.held1 = cur
	else
		S.held1 = nil
	end
	if not driving then
		if S.nSubs > 0 then S.subs, S.nSubs, S.last = {}, 0, nil end
		if S.nProv > 0 then S.prov, S.nProv = {}, 0 end
		S.asked = next(S.asked) and {} or S.asked
		return
	end
	for key, sub in pairs(S.subs) do
		if t - sub.at > K.SUB_KEEP or hasBooked(key, sub.at) then dropSub(key) end
	end
	if S.nSubs > 0 then
		detect()
		for _, sub in pairs(S.subs) do
			if sub.pending and t - (sub.pendingAt or t) >= K.PENDING_RETRY then sub.pending = false end
			if next(sub.owed) == nil then sub.owedSince = nil
			elseif not sub.pending and C.due(sub, t) then pushOwed(sub) end
		end
	end
	for key, a in pairs(S.asked) do
		if t - a.at > K.ASKED_KEEP then S.asked[key] = nil end
	end
	for key, at in pairs(S.second) do
		if t - at > K.SECOND_GAP then S.second[key] = nil end
	end
	for key, at in pairs(S.gap) do
		if t - at >= K.LIST_GAP then S.gap[key] = nil end
	end
	if S.nProv > 0 then
		local fb = B().fb
		for key, p in pairs(S.prov) do
			local held = W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])
			if held and not held.told then
				dropProv(key)
				trustCall("checked", p.from, key, true)
			else
				local off = fb.offlineUntil[key]
				if p.checked and off and t < off then
					dropProv(key)
					trustCall("checked", p.from, key, false)
				elseif t - p.at > K.PROV_LIFE then
					dropProv(key)
					if p.checked then trustCall("checked", p.from, key, false) end -- my own whisper got no answer and no bounce
				end
			end
		end
	end
end

-- The beacon clock (hook in Net.Beacons tickBeacon, once a second): registers the kind M, then the upkeep of the
-- subscriptions and of the provisional rows. Nothing while a switch is off.
function Mod.tick()
	if not Mod.ensure() then return end
	local ok, err = pcall(step)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
	trustCall("tick") -- the trust part's one-second clock (its checks of "she is gone" reports)
end

-- The trust part distrusts this informant: her provisional rows are dropped (and she is no longer a second informant).
function Mod.dropFrom(key)
	for k, p in pairs(S.prov) do
		if p.from == key then
			dropProv(k)
		else
			for i = #p.also, 1, -1 do
				if p.also[i] == key then table.remove(p.also, i) end
			end
		end
	end
end

-- How many riders I serve.
function Mod.subscribers()
	return S.nSubs
end

function Mod.subscribed(key)
	return S.subs[key] ~= nil
end

-- The provisional rows (pulled, not first-hand): copies, oldest first.
function Mod.provisional()
	local out = {}
	for _, p in pairs(S.prov) do
		out[#out + 1] = { key = p.key, name = p.name, place = p.place, state = p.state, price = p.price, age = p.age, at = p.at,
			from = p.from, also = { unpack(p.also) }, checked = p.checked }
	end
	table.sort(out, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.key < b.key
	end)
	return out
end

-- Plain numbers: lists sent by kind, rows sent, subscribers and provisional rows now, malformed seen.
function Mod.stats()
	local s = S.stats
	return { lists = { f = s.f, c = s.c, s = s.s, d = s.d }, sent = s.f + s.c + s.s + s.d, packed = s.z, rows = s.rows,
		subscribers = S.nSubs, provisional = S.nProv, malformed = s.malformed, ignored = s.ignored, pulled = s.pulled,
		tables = s.tables, hints = s.hints, hintsHeard = s.hintsHeard, lastError = S.lastError, closedTold = (function() local n = 0 for _ in pairs(S.closed) do n = n + 1 end return n end)(),
		errors = s.errors, codes = { msgs = s.i, items = s.items, full = s.ifull, resets = s.resets, held = s.held, kept = S.nKept } }
end
