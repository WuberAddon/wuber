-- Module: Net.RingList
-- Purpose: The list message (kind M) and the extra fields at the end of the question (kind Q) of the rings build, driver
--   side: the codec (building, reading and cleaning them), the lighthouse (an open driver gives her ring's list to riders,
--   pushes changes, gives a second opinion) and the driver-to-driver pull (what she does with pulled rows).
--   Part of the rings build: all of it sits behind TWO switches in Core.Base (both off): W.RINGS_ON (the whole build) and
--   W.RINGS_LISTS_ON (the list message and the new Q fields; needs W.RINGS_ON). It does nothing at load but define
--   functions and its constants table. With either switch off an M is an unknown kind, as today.
-- API: Mod.on, Mod.ensure, Mod.code, Mod.codesOf, Mod.letter, Mod.encodeRow, Mod.decodeRow, Mod.buildM, Mod.parseM,
--   Mod.qFields, Mod.parseQ, Mod.K
-- Internals: K (the constants table), registered
-- Uses: Core.Base (looked up when called: Net.Base, Net.Beacons, Net.Discovery)
-- Later: Net.Inbox and Net.Beacons call in through one-line hooks (marked "-- rings"); Net.RingRider builds on the codec
-- Events: none at load; the kind M is registered (W.NetKind) the first time a call finds both switches on
-- Standalone: no
-- Test: tests/net/rings_list_test.lua
-- From: new in Wuber 2.6.4
--
-- The wire (the codec below is the one place that knows it):
--   Q (by whisper), new fields after today's three: 4 = the place wanted (at most 32 bytes, cleaned like the place of a D),
--     5 = what is asked ("l" the list, "s" a second opinion, "d" a driver's check), 6 = the check codes of the rows the
--     asker already holds (two characters each). Anything else in field 5 is today's question.
--   M (by whisper only): M~proto~f1~f2~f3~f4~row~row...  f1 "1"/"0" the sender hears the channel, f2 what this is
--     ("f" first list, "c" changes, "s" second opinion, "d" answer to a driver's check), f3 the place, f4 for "s" the
--     asker's codes that match none of the sender's rows. A row is name:state:price:age:mark (state o b p g, price in
--     whole copper, age in seconds 0..999, mark 1 = heard from her myself, 0 = told). At most 6 rows, 250 bytes.
--   The check code of a row: two base-36 characters of a small hash of  key|stateLetter|price  (Mod.code).
--   One limit is the encoder's: W.Encode shortens a text field to 60 bytes, so at most 30 codes (60 characters) are SENT in
--   a field; up to 40 are accepted.

local _, W = ...
local Mod = W.Module("Net.RingList", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	SUBS_MAX = 20,        -- riders one lighthouse serves
	FIRST_ROWS = 12,      -- rows of a first list (in at most FIRST_MESSAGES messages)
	FIRST_MESSAGES = 2,
	SUB_KEEP = 150,       -- a subscription ends this long after the last renewal
	SECOND_GAP = 60,      -- one second opinion per sender in this time
	ASKED_KEEP = 150,     -- an M answering my own question is taken this long after I asked
	PROV_CHECK_AFTER = 45, -- a pulled (provisional) row is checked by me once it is this old
	PROV_MAX = 60,        -- provisional rows held
	PROV_PER_SENDER = 6,  -- ... from one informant
	PROV_LIFE = 180,      -- ... and how long one lives unchecked
	NAMES_MAX = 3,        -- names in the K a full or other-place lighthouse gives
	MAX_ROWS = 7,         -- rows in one M
	MAX_BYTES = 250,      -- bytes of one M
	PLACE_MAX = 32,       -- bytes of a place
	AGE_MAX = 999,        -- age in seconds on the wire
	CODES_SEND = 30,      -- codes put in a field (W.Encode keeps 60 bytes of a text field)
	CODES_RECV = 40,      -- codes read from a field
}
Mod.K = K

-- True when this build carries both switches and both are on. The one question every list hook asks.
function Mod.on()
	return W.RINGS_ON == true and W.RINGS_LISTS_ON == true
end

local registered = false

-- Registers the kind M (whisper only) the first time both switches are on; false while they are not. Called from every
-- entry of this module, and once a second by the beacon clock, so an M that comes is known.
function Mod.ensure()
	if not Mod.on() then return false end
	if not registered then
		registered = true
		W.NetKind("M", {}, function(...) return Mod.heard(...) end)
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

-- The check code of a row: two characters 0-9a-z. Collisions are possible (1,296 values): it only ever says "do I need to
-- be sent this row".
function Mod.code(key, state, price)
	local s = tostring(key or "") .. "|" .. (Mod.letter(state) or "?") .. "|" .. string.format("%d", wholeCopper(price))
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end -- exact in a double
	h = h % 1296
	local a = math.floor(h / 36)
	return DIGITS:sub(a + 1, a + 1) .. DIGITS:sub(h - a * 36 + 1, h - a * 36 + 1)
end

-- The codes of a list of rows ({ key or name, state, price }), in order.
function Mod.codesOf(rows)
	local out = {}
	for _, r in ipairs(rows or {}) do
		if type(r) == "table" then
			out[#out + 1] = Mod.code(r.key or W.Key(r.name), r.state, r.price)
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
	return W.CleanDest(text)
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

-- One row field read: { name, key, state (a letter), price, age, mark (1 or 0) }, or nil, why. Nothing is trusted: the
-- name must pass the rule for a name to whisper, the price must be in range, the age is capped.
function Mod.decodeRow(text)
	if type(text) ~= "string" or #text > 100 then return nil, "row" end
	local n, s, p, a, m = text:match("^([^:]*):([^:]*):([^:]*):([^:]*):([^:]*)$")
	if not n then return nil, "row" end
	local name = goodName(n)
	if not name then return nil, "name" end
	if not (s == "o" or s == "b" or s == "p" or s == "g") then return nil, "state" end
	if not (p:match("^%d+$") and #p <= 9 and a:match("^%d+$") and #a <= 9) then return nil, "number" end
	if not (m == "0" or m == "1") then return nil, "mark" end
	local price = tonumber(p)
	if s == "g" then
		if price ~= 0 then return nil, "price" end
	elseif price < W.MIN_PRICE or price > W.Mod("Net.Base").NETK.MAX_PRICE then
		return nil, "price"
	end
	local key = W.Key(name)
	if not key then return nil, "name" end
	return { name = name, key = key, state = s, price = price, age = math.min(tonumber(a), K.AGE_MAX), mark = tonumber(m) }
end

local function hearsFlag()
	local B = W.Mod("Net.Beacons")
	local ok, v = pcall(function() return B.chanFlag() end)
	return ok and v == "1" and "1" or "0"
end

-- The fields of one M for W.SendTo(name, "M", unpack(fields)): what is "f", "c", "s" or "d", place the place of the rows,
-- rows a list of { name, state, price, age, mark } in the order wanted, unknownCodes (only for "s") the asker's codes
-- that match none of my rows. Rows are added while they fit in K.MAX_BYTES and K.MAX_ROWS; a row that cannot be encoded is
-- skipped. Returns the fields, how many rows went in, and how many entries of rows were used up (taken or skipped), so
-- the caller can go on from there. nil when what is not one of the four.
function Mod.buildM(what, place, rows, unknownCodes)
	if not (what == "f" or what == "c" or what == "s" or what == "d") then return nil end
	local fields = { hearsFlag(), what, cleanPlace(place), what == "s" and codesText(unknownCodes) or "" }
	local len = #("M~" .. tostring(W.PROTO))
	for _, f in ipairs(fields) do len = len + 1 + #f end
	local took, used = 0, 0
	for _, row in ipairs(rows or {}) do
		if took >= K.MAX_ROWS then break end
		local enc = Mod.encodeRow(row)
		if enc then
			if len + 1 + #enc > K.MAX_BYTES then break end
			fields[#fields + 1] = enc
			len = len + 1 + #enc
			took = took + 1
		end
		used = used + 1
	end
	return fields, took, used
end

-- An M read (the fields W.Decode gave): { hears (bool), what, place, unknown = { codes }, rows = { rows }, bad = n (rows
-- dropped) }, or nil, why for an unknown what or more than K.MAX_ROWS rows (the whole message is dropped).
function Mod.parseM(fields)
	if type(fields) ~= "table" then return nil, "fields" end
	local what = type(fields[2]) == "string" and W.Clean(fields[2], 4) or ""
	if not (what == "f" or what == "c" or what == "s" or what == "d") then return nil, "what" end
	if #fields - 4 > K.MAX_ROWS then return nil, "rows" end
	local m = { hears = fields[1] == "1", what = what, place = cleanPlace(fields[3]), rows = {}, bad = 0,
		unknown = what == "s" and parseCodes(fields[4]) or {} }
	local seen = {}
	for i = 5, #fields do
		local row = Mod.decodeRow(fields[i])
		if row and not seen[row.key] then
			seen[row.key] = true
			m.rows[#m.rows + 1] = row
		else
			m.bad = m.bad + 1
		end
	end
	return m
end

-- The three extra fields of a Q (4, 5, 6): the place, what is asked ("l", "s", "d"), and the codes the asker holds (a list
-- of codes or a text of them). nil for anything else asked.
function Mod.qFields(place, ask, codes)
	if not (ask == "l" or ask == "s" or ask == "d") then return nil end
	return { cleanPlace(place), ask, codesText(codes) }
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
	return { place = cleanPlace(fields[4]), ask = ask, codes = set, list = list }
end

---------------------------------------------------------------------------
-- What comes in (filled in by the next parts)
---------------------------------------------------------------------------

-- The handler of the kind M: addr, name, key, fields, chan, viaComm, proto (Net.Inbox, whisper only).
function Mod.heard(addr, name, key, fields, chan)
	if not Mod.on() then return end
end

-- The beacon clock (hook in Net.Beacons tickBeacon, once a second).
function Mod.tick()
	Mod.ensure()
end
