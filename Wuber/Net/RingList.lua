-- Module: Net.RingList
-- Purpose: The list message (kind M) and the extra fields at the end of the question (kind Q) of the rings build, driver
--   side: the codec (building, reading and cleaning them), the lighthouse (an open driver gives her ring's list to riders,
--   pushes changes, gives a second opinion) and the driver-to-driver pull (what she does with pulled rows).
--   Part of the rings build: all of it sits behind TWO switches in Core.Base (both off): W.RINGS_ON (the whole build) and
--   W.RINGS_LISTS_ON (the list message and the new Q fields; needs W.RINGS_ON). It does nothing at load but define
--   functions and its constants table. With either switch off an M is an unknown kind, as today.
-- API: Mod.on, Mod.ensure, Mod.code, Mod.codesOf, Mod.letter, Mod.encodeRow, Mod.decodeRow, Mod.buildM, Mod.parseM,
--   Mod.qFields, Mod.parseQ, Mod.K; Mod.subscribers, Mod.subscribed, Mod.provisional, Mod.stats; for the hooks: Mod.tick,
--   Mod.asked, Mod.heard, Mod.checkFields, Mod.checkQ, Mod.provSlot
-- Internals: K (the constants table), S (the state), registered, stage, offerRows, ringRows, heldRows, lacking, lighthouse,
--   secondOpinion, driverCheck, owe, detect, pushOwed, pull, addProv, step
-- Uses: Core.Base (looked up when called: Net.Base, Net.Beacons, Net.Discovery, Net.Rings, Net.RingBudget; optional: Net.RingGuard,
--   Net.RingTrust, Net.RingRider)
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
--   f3 is the place of EVERY row of the message (the driver's own destination); a list for several places is several M,
--   one place each (the place with the most rows first). Check codes have no place in them.
--   The check code of a row: two base-36 characters of a small hash of  key|stateLetter|price  (Mod.code).
--   One limit is the encoder's: W.Encode shortens a text field to 60 bytes, so at most 30 codes (60 characters) are SENT in
--   a field; up to 40 are accepted.

local _, W = ...
local Mod = W.Module("Net.RingList", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	SUBS_MAX = 20,        -- riders one lighthouse serves
	FIRST_MESSAGES = 2,   -- messages of a first answer (one place each, up to 6 rows each); what is left is owed and follows
	SUB_KEEP = 150,       -- a subscription ends this long after the last renewal
	SECOND_GAP = 60,      -- one second opinion per sender in this time
	LIST_GAP = 10,        -- a list, renewal or second opinion answers one sender once in this time (a nearer question only refreshes)
	PENDING_RETRY = 30,   -- a push offer that may have been dropped is staged again after this long
	ASKED_KEEP = 150,     -- an M answering my own question is taken this long after I asked
	PROV_CHECK_AFTER = 45, -- a pulled (provisional) row is checked by me once it is this old
	PROV_MAX = 60,        -- provisional rows held
	PROV_PER_SENDER = 6,  -- ... from one informant
	PROV_LIFE = 180,      -- ... and how long one lives unchecked
	NAMES_MAX = 3,        -- names in the K a full or other-place lighthouse gives
	MAX_ROWS = 6,         -- rows in one M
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
-- State (nothing is saved, nothing is shown)
---------------------------------------------------------------------------

local S = {
	subs = {}, nSubs = 0,  -- key -> { key, name, addr, place ("" = all my ring), codes (set), at, owed = { key -> row }, pending }
	last = nil,            -- key -> { name, state, price, place }: my ring's rows as last seen (kept only while somebody is subscribed)
	asked = {},            -- key -> { what, at }: a question of mine that an M may answer
	second = {},           -- key -> when I last gave her a second opinion
	gap = {},              -- key -> when I last answered her list, renewal or second opinion question
	prov = {}, nProv = 0,  -- key -> { key, name, place, state (letter), price, age, at, from, checked }: pulled rows, not first-hand
	n = 0,                 -- the order owed rows were noted in
	stats = { f = 0, c = 0, s = 0, d = 0, rows = 0, malformed = 0, ignored = 0, pulled = 0, errors = 0 },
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

-- A rider who booked: a ride with me (R, or accepted, or a booked notice B), as Net.Beacons judges it, without its side effect.
local function hasBooked(key)
	local b = B()
	local at = b.fb.booked[key]
	if at and now() - at < b.NETK.BOOKED_FOR then return true end
	for _, r in ipairs(W.incoming or {}) do
		if r.buyerKey == key and r.state == "accepted" then return true end
	end
	return false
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
local function stage(class, key, suffix, addr, kind, argsFn)
	local rb = W.Mod("Net.RingBudget")
	if rb and type(rb.offer) == "function" then
		return rb.offer(class, key .. suffix, addr, kind, argsFn) ~= false
	end
	local args = argsFn()
	if args == nil then return false end
	return W.SendTo(addr, kind, unpack(args, 1, table.maxn(args))) ~= false
end

---------------------------------------------------------------------------
-- Rows I can give
---------------------------------------------------------------------------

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
	return Mod.code(r.key, r.state, r.price)
end

-- The rows of my ring (first-hand: mark 1) at place p ("" = all), without the asker.
local function ringRows(p, except)
	local t, out = now(), {}
	for _, m in ipairs(rings().members()) do
		if m.key ~= except and not hidden(m.key) and (p == "" or W.SamePlace(m.place, p)) then
			out[#out + 1] = { name = m.name, key = m.key, state = m.state, price = m.price, place = m.place, age = ageOf(t, m.at), mark = 1 }
		end
	end
	return out
end

-- Every row I hold for place p ("" = all): first-hand ones (mark 1: a driver's own D), and with withProv the provisional
-- ones (mark 0) of drivers I do not hold first-hand.
local function heldRows(p, except, withProv)
	local t, me, out = now(), myKey(), {}
	for key, d in pairs(W.drivers) do
		if key ~= me and key ~= except and d.heard and not d.told and not hidden(key) and (p == "" or W.SamePlace(d.dest, p)) then -- (a told row is hearsay: never passed on)
			out[#out + 1] = { name = d.name, key = key, state = d.state, price = d.price, place = d.dest, age = ageOf(t, d.heard), mark = 1 }
		end
	end
	if withProv then
		for key, r in pairs(S.prov) do
			if key ~= except and not W.drivers[key] and (p == "" or (r.place ~= "" and W.SamePlace(r.place, p))) then
				out[#out + 1] = { name = r.name, key = key, state = r.state, price = r.price, place = r.place, age = ageOf(t, t - (r.age + (t - r.at))), mark = 0 }
			end
		end
	end
	return sortRows(out)
end

local function lacking(rows, codes)
	local out = {}
	for _, r in ipairs(rows) do
		if not codes[rowCode(r)] then out[#out + 1] = r end
	end
	return out
end

local function cap(rows, n)
	local out = {}
	for i = 1, math.min(n, #rows) do out[i] = rows[i] end
	return out
end

-- The rows grouped by place (f3 of a message is the place of every row in it): the place with the most rows first, the
-- rows of a place keep their order, ties go to the place met first.
local function orderRows(rows)
	local groups, by = {}, {}
	for _, r in ipairs(rows) do
		local p = cleanPlace(r.place)
		local g = by[p]
		if not g then
			g = { rows = {}, first = #groups + 1 }
			by[p] = g
			groups[#groups + 1] = g
		end
		g.rows[#g.rows + 1] = r
	end
	table.sort(groups, function(a, b)
		if #a.rows ~= #b.rows then return #a.rows > #b.rows end
		return a.first < b.first
	end)
	local out = {}
	for _, g in ipairs(groups) do
		for _, r in ipairs(g.rows) do out[#out + 1] = r end
	end
	return out
end

-- Rows owed to a subscriber (they follow as c messages in her fair turns, like changes). A newer row already owed stays.
local function oweRows(sub, rows)
	local t = now()
	for _, r in ipairs(rows) do
		if r.key ~= sub.key and not sub.owed[r.key] then
			S.n = S.n + 1
			sub.owed[r.key] = { name = r.name, key = r.key, state = r.state, price = r.price, place = r.place or "", mark = r.mark,
				at = t - (r.age or 0), n = S.n }
		end
	end
end

-- Stages the rows (grouped by place, see orderRows) as M of kind what: each message holds the rows of ONE place, f3 being
-- that place, up to msgs messages. place is f3 when there is no row (a second opinion that only has unknown codes). The
-- rows left after the last message go to overflow(rows) when it is given.
local function offerRows(class, key, addr, what, place, rows, msgs, unknown, overflow)
	local queue = {}
	for i, r in ipairs(rows) do queue[i] = r end
	local fn
	fn = function()
		if not Mod.on() or not openDriver() then return nil end
		while true do
			if #queue == 0 and not (unknown and #unknown > 0) then return nil end
			local pl = queue[1] and cleanPlace(queue[1].place) or cleanPlace(place)
			local chunk = {}
			for _, r in ipairs(queue) do
				if cleanPlace(r.place) ~= pl then break end
				chunk[#chunk + 1] = r
			end
			local fields, took, used = Mod.buildM(what, pl, chunk, unknown)
			if not fields then return nil end
			for _ = 1, used do table.remove(queue, 1) end
			if took > 0 or (unknown and #unknown > 0) then
				S.stats[what] = S.stats[what] + 1
				S.stats.rows = S.stats.rows + took
				msgs, unknown = msgs - 1, nil
				if #queue > 0 then
					if msgs > 0 then stage(class, key, ":m", addr, "M", fn)
					elseif overflow then overflow(queue) end
				end
				return fields
			end
			if used == 0 then return nil end
		end
	end
	return stage(class, key, ":m", addr, "M", fn)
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
	if W.SamePlace(rp, p) then return "" end
	return nil
end

local function dropSub(key)
	if S.subs[key] then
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
	if hasBooked(key) then dropSub(key) return end
	local filter = filterFor(q.place)
	local sub = S.subs[key]
	local gapAt = S.gap[key]
	if gapAt and t - gapAt < K.LIST_GAP then
		-- asked again too soon: the question only refreshes her subscription and her codes
		if sub and filter == sub.place then sub.at, sub.codes, sub.pending = t, q.codes, false end
		return
	end
	S.gap[key] = t
	if filter == nil then
		-- another place than my ring: drivers I heard first-hand there, if any (no subscription)
		dropSub(key)
		stageNames(key, addr, namesOf(heldRows(q.place, key, false)))
		return
	end
	if not sub and S.nSubs >= K.SUBS_MAX then
		stageNames(key, addr, namesOf(sortRows(ringRows(filter, key))))
		return
	end
	local first = sub == nil
	if first then
		sub = { key = key, owed = {} }
		S.subs[key] = sub
		S.nSubs = S.nSubs + 1
		S.last = S.last or snapshot()
	end
	if sub.place ~= filter then sub.owed = {} end
	for k, r in pairs(sub.owed) do
		if r.state ~= "g" then sub.owed[k] = nil end -- what she lacks goes in this answer
	end
	sub.name, sub.addr, sub.place, sub.codes, sub.at, sub.pending = name, addr, filter, q.codes, t, false
	local rows = sortRows(ringRows(filter, key))
	for _, r in ipairs(heldRows(filter, key, true)) do
		if r.mark == 0 then rows[#rows + 1] = r end
	end
	rows = orderRows(lacking(rows, q.codes))
	if #rows > 0 then
		-- two messages now (one place each); every other row she lacks is owed to her and follows in her turns
		offerRows("answer", key, addr, first and "f" or "c", "", rows, K.FIRST_MESSAGES, nil, function(left)
			if S.subs[key] == sub then oweRows(sub, left) end
		end)
	end
end

local function secondOpinion(addr, key, q, t)
	local at = S.second[key]
	if at and t - at < K.SECOND_GAP then return end
	if S.gap[key] and t - S.gap[key] < K.LIST_GAP then return end
	S.second[key], S.gap[key] = t, t
	local mine = heldRows(q.place, key, true)
	local have = {}
	for _, r in ipairs(mine) do have[rowCode(r)] = true end
	local unknown = {}
	for _, c in ipairs(q.list) do
		if not have[c] then unknown[#unknown + 1] = c end
	end
	local rows = orderRows(lacking(mine, q.codes))
	if #rows > 0 or #unknown > 0 then
		offerRows("answer", key, addr, "s", q.place, rows, q.place == "" and 2 or 1, unknown)
	end
end

local function driverCheck(addr, key, q)
	if not rings().isMember(key) then return end
	local rows = {}
	for _, r in ipairs(heldRows(q.place, key, false)) do
		if r.mark == 1 then rows[#rows + 1] = r end
	end
	rows = orderRows(lacking(rows, q.codes))
	if #rows > 0 then offerRows("answer", key, addr, "d", q.place, rows, 1) end
end

-- Hook (Net.Inbox, a whispered Q after today's handling): a Q with field 5 asks for a list, a second opinion or a check.
function Mod.asked(addr, name, key, fields)
	if not Mod.ensure() then return end
	local ok, err = pcall(function()
		local q = Mod.parseQ(fields)
		if not q or key == myKey() or not openDriver() then return end
		local t = now()
		if q.ask == "l" then lighthouse(addr, name, key, q, t)
		elseif q.ask == "s" then secondOpinion(addr, key, q, t)
		else driverCheck(addr, key, q) end
	end)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
end

-- A row of my ring changed first-hand: each subscriber of its place is owed it (the latest state per driver wins).
local function owe(row, place)
	for _, sub in pairs(S.subs) do
		if sub.key ~= row.key and (sub.place == "" or W.SamePlace(place, sub.place)) then
			S.n = S.n + 1
			row.n = S.n
			sub.owed[row.key] = row
		end
	end
end

local function detect(t)
	local cur = snapshot()
	local last = S.last
	S.last = cur
	if not last then return end
	for key, m in pairs(cur) do
		local was = last[key]
		if not was or was.state ~= m.state or was.price ~= m.price or was.place ~= m.place then
			if was and was.place ~= m.place then
				owe({ name = was.name, key = key, state = "g", price = 0, place = was.place, mark = 1, at = t }, was.place)
			end
			owe({ name = m.name, key = key, state = m.state, price = m.price, place = m.place, mark = 1, at = t }, m.place)
		end
	end
	for key, was in pairs(last) do
		if not cur[key] then owe({ name = was.name, key = key, state = "g", price = 0, place = was.place, mark = 1, at = t }, was.place) end
	end
end

-- The owed rows of one subscriber go in one offer (the rows that do not fit wait for the next turn).
local function pushOwed(sub)
	local onlyGone = true
	for _, r in pairs(sub.owed) do
		if r.state ~= "g" then onlyGone = false end
	end
	sub.pending, sub.pendingAt = true, now()
	local ok = stage(onlyGone and "close" or "push", sub.key, ":m", sub.addr, "M", function()
		sub.pending = false
		if S.subs[sub.key] ~= sub or not Mod.on() or not openDriver() or hasBooked(sub.key) then return nil end
		-- one place per message: the place of the row noted first; the rest stays owed for her next turn
		local head
		for _, r in pairs(sub.owed) do
			if not head or r.n < head.n then head = r end
		end
		if not head then return nil end
		local pl, list, t = cleanPlace(head.place), {}, now()
		for _, r in pairs(sub.owed) do
			if cleanPlace(r.place) == pl then
				list[#list + 1] = { name = r.name, key = r.key, state = r.state, price = r.price, place = pl, age = ageOf(t, r.at), mark = r.mark or 1, n = r.n }
			end
		end
		table.sort(list, function(a, b) return a.n < b.n end)
		local fields, took, used = Mod.buildM("c", pl, list)
		for i = 1, used do sub.owed[list[i].key] = nil end
		if not fields or took == 0 then return nil end
		S.stats.c = S.stats.c + 1
		S.stats.rows = S.stats.rows + took
		return fields
	end)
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
				addProv(from, r, m.place, t)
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
			local rr = W.Mod("Net.RingRider")
			if rr and type(rr.heardM) == "function" then rr.heardM(addr, name, key, m)
			else S.stats.ignored = S.stats.ignored + 1 end
		end
	end)
	if not ok then S.stats.errors, S.lastError = S.stats.errors + 1, tostring(err) end
end

-- The three extra fields of the ring check's Q: my ring's place, "d" and the codes of the rows I hold of my ring (the
-- freshest first); nil while the lists are off or I am not an open driver.
function Mod.checkFields()
	if not Mod.ensure() or not openDriver() then return nil end
	return Mod.qFields(rings().place() or "", "d", Mod.codesOf(sortRows(ringRows("", nil))))
end

-- The fields of the ring check's Q (called by Net.Rings when it sends the check to key): today's fields (args), and the
-- three above after them when the lists are on.
function Mod.checkQ(args, key)
	local f = Mod.checkFields()
	if not f then return args end
	local out = {}
	for i, v in ipairs(args) do out[i] = v end
	while #out < 3 do out[#out + 1] = "" end
	for _, v in ipairs(f) do out[#out + 1] = v end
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
		if not p.checked and t - p.at >= K.PROV_CHECK_AFTER and (not q or t - q >= NETK.Q_GAP)
			and (not best or p.at < best.at or (p.at == best.at and key < best.key)) then
			best = p
		end
	end
	if not best then return false end
	local D = W.Mod("Net.Discovery")
	if D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	best.checked, S.provSkip = true, true
	fb.qAt[best.key], fb.qAddr[best.key] = t, best.name
	fb.qSent[#fb.qSent + 1] = t
	stage("check", best.key, "", best.name, "Q", function() return rings().qArgs() end)
	return true
end

---------------------------------------------------------------------------
-- The clock and the API
---------------------------------------------------------------------------

local function step()
	local t = now()
	local driving = openDriver()
	if not driving then
		if S.nSubs > 0 then S.subs, S.nSubs, S.last = {}, 0, nil end
		if S.nProv > 0 then S.prov, S.nProv = {}, 0 end
		S.asked = next(S.asked) and {} or S.asked
		return
	end
	for key, sub in pairs(S.subs) do
		if t - sub.at > K.SUB_KEEP or hasBooked(key) then dropSub(key) end
	end
	if S.nSubs > 0 then
		detect(t)
		for _, sub in pairs(S.subs) do
			if sub.pending and t - (sub.pendingAt or t) >= K.PENDING_RETRY then sub.pending = false end
			if not sub.pending and next(sub.owed) then pushOwed(sub) end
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
	return { lists = { f = s.f, c = s.c, s = s.s, d = s.d }, sent = s.f + s.c + s.s + s.d, rows = s.rows,
		subscribers = S.nSubs, provisional = S.nProv, malformed = s.malformed, ignored = s.ignored, pulled = s.pulled,
		errors = s.errors }
end
