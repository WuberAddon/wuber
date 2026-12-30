-- Module: Eats.Net
-- Purpose: The whole Wuber Eats wire protocol, once (2.6.0): two message kinds through W.NetKind, the encoder and decoder
--   of every Eats message, the handlers later Eats modules register per sub-letter (Eats.On), and every Eats limit in one
--   table (EATS). All sending goes through Net.Transport's one throttled outbox (W.SendTo, W.SendChannel): no new path.
-- API: Eats.EATS, Eats.On, Eats.Send, Eats.SendBeacon, Eats.Encode, Eats.Decode, Eats.EncodeBeacon, Eats.DecodeBeacon,
--   Eats.SUBS, Eats.EncodeAsk, Eats.DecodeAsk, Eats.SendAsk
-- Internals: EATS, SUBS, OPTIONAL_TAIL, READ, WRITE, WHY, STAGES, handlers, int, idOk, rowsIn, rowsOut, fieldsOf, beaconFields,
--   dispatch, heardO, heardE
-- Uses: Eats.Core, Eats.Switch, Eats.Items
-- Later: Eats.Mage (E), Eats.Order (o a d x), Eats.Handover (t g), Eats.Track (w m): each registers through Eats.On
-- Events: listens login; fires (none)
-- Standalone: no
-- Test: tests/eats/net_test.lua
-- From: new in Wuber 2.6.0
--
-- Kind E, the courier beacon (a channel kind; may also come by whisper, and then counts only for its sender):
--   E~<proto>~e1~<on 1|0>~<faction H|A>~<water>~<food>~<fee copper>~<zone map id>~<title rank 0-6>     (< 40 bytes)
--   water / food: a count from the bags (0-999), or "r" (ready, set by hand: no conjured id found, design U1).
--   on 0: the Mage stopped Delivering (the buyer drops the row at once).
-- (2.8.3) Kind E, the buyer's ask ("any Mages?"), over the channel:
--   E~<proto>~e1~a~<faction H|A>                                                                          (< 20 bytes)
--   sent when a buyer comes to the Eats tab or presses something of Wuber Eats, or their window opens on that tab with no Mage listed, at most once in EATS.ASK_EVERY s; a Delivering Mage of that faction answers it
--   with her normal beacon, over the channel or by whisper to the asker (EATS.ASK_TOP, ASK_ANSWER_GAP, ASK_CALM, ASK_HUSH). 2.8.2 and older read field 2 as the
--   beacon's "on" (only 1 or 0), so their decoder drops it silently.
--   The same ask also goes by whisper to the Mages this client knows and, once in EATS.MATES_EVERY s, to the guild and the
--   group (Eats.Mage, the direct ask); it is answered with the normal beacon by whisper. 2.9.5 and older drop it silently.
-- Kind O, order traffic (whisper only; refused over the channel by Net.Inbox):
--   O~<proto>~<sub>~e1~<fields>                                                                          (< 80 bytes)
--   o order    id, zone map id, rows ("5350x2,1113x1": item id or w/f when no id is known, x stacks; 6 stacks at most),
--              level (optional, 1-99), rest (optional, 1 resting / 0 not resting / omitted unknown)
--   a accept   id, scroll (optional, 1 Mage has Scroll of Liminal Passage ready / 2 flying and ready after landing / 0 not ready / omitted old client)
--   d decline  id, why (b busy, n no answer, f full, s out of stock, d declined)
--   x cancel   id, why (c cancelled, o Eats switched off, t timed out, r cannot reach, h handed over)
--   w buyer's position     id, map id, x, y (thousandths, 0-1000), cap (1 on the last one the per-order limit allows,
--                          else left off: the other side keeps that position without the "stopped arriving" line),
--                          rest (optional, 1 resting / 0 not resting / omitted unknown)
--   m Mage's stage + position  id, stage (a accepted, r on the road, n near, h here), map id, x, y (all three empty: none),
--                          cap (as on w), scroll (optional, as on a)
--   t rating   id, stars 1-5, tag id (0-99, empty: none)
--   g the buyer's "I got it"   id
-- An unknown sub-letter, a protocol other than e1 or a malformed field: dropped silently. Extra fields at the end are
-- ignored (a later version may add some). A handler gets (msg, sender): sender = { key, name, addr } (E: viaComm too, true when
-- it came over the community's channel) as the game reported
-- it; no Eats message carries a player name. Nothing is heard or sent while Eats.IsOn() is false.
local _, W = ...
local Eats = W.Mod("Eats.Core")
local Mod = W.Module("Eats.Net", { "Eats.Core", "Eats.Switch", "Eats.Items" })
if not Eats.ENABLED then return end

-- every Eats limit (later Eats jobs only read them); docs/POLITE-SENDING.md lists each one (tests/polestar/p19)
local EATS = {
	BEACON_EVERY = 60,          -- the courier beacon goes out every this many seconds while Delivering is on (as NETK.BEACON_EVERY)
	ANSWER_WAIT = 45,           -- a Mage has this long to answer an order; no answer counts as busy
	CANCEL_WAIT = 30,           -- after a cancel the buyer waits this long before the next order (one she had not answered: only to the same Mage)
	ORDERS_PER_10MIN = 4,       -- a buyer sends at most this many orders in any 10 minutes
	PASS_ON = 5,                -- (3.0.0) an order whose Mage is not there ("No player named") goes on to the next one at most this many times
	WAITING_PER_MAGE = 3,       -- at most this many orders wait on one Mage
	LIVE_ORDERS_PER_BUYER = 1,  -- a buyer has at most this many live orders
	POSITION_EVERY = 15,        -- after the accept, a position goes to the order's other party at most once per this many seconds
	POSITIONS_PER_ORDER = 40,   -- at most this many positions per order, each way
	PIN_FADE = 45,              -- the Mage pin fades after this many seconds without a position
	PIN_HIDE = 180,             -- and is hidden after this many
	SILENT_MAGES = 3,           -- orders to this many different Mages with no answer: "Orders aren't getting through"
	COURIER_TTL = 150,          -- a courier is dropped this long after its last beacon (as NETK.DRIVER_TTL)
	HEARD_LATELY = 90,          -- (3.0.0) ... this long while nobody is asking the Mages: a list that opens has those heard just now (one beacon may get lost)
	MAX_COURIERS = 50,          -- couriers a buyer's client keeps
	MAX_BYTES = 80,             -- every Eats message is under this many bytes
	MAX_STACKS = 6,             -- an order holds at most this many stacks (a trade's six slots)
	MAX_COUNT = 999,            -- a stock count on the beacon is at most this
	MAX_FEE = 99999999,         -- a fee is at most this many copper (as NETK.MAX_PRICE)
	ASK_EVERY = 60,             -- (2.8.3) a buyer's "any Mages?" ask goes on the channel at most once in this many seconds
	ASK_TRY = 20,               -- (2.8.3) ... tried this long after the first try while the channel name is still being joined
	ASK_TOP = 3,                -- (3.0.0) so many Mages answer an ask, those who have been silent on the channel longest ...
	ASK_ANSWER_GAP = 15,        -- (2.8.3) ... the first of them over the channel when her last word there is this old (and a player is whispered to at most once in it) ...
	ASK_CALM = 45,              -- (3.0.0) ... the others when theirs is this old; else each whispers to the asker alone
	ASK_HUSH = 3,               -- (3.0.0) ... and so does everybody while another Mage's word went over the channel this lately
	ASK_TIE = 2,                -- (3.0.0) words this close together count as one moment: then the name decides who comes first
	-- the direct ask (Eats.Mage): the Mages a buyer knows, by whisper, and her guild and group, beside the channel
	DIRECT_AFTER = 8,           -- ... starts this long after the first ask of this opening of the window, a press or the Ride page's own (the channel's answer comes first)
	DIRECT_EVERY = 60,          -- ... one round of whispers in this many seconds, only while the window stays open
	DIRECT_MAX = 5,             -- ... to at most this many known Mages a round
	MATES_EVERY = 300,          -- ... one ask to the guild, to the group, and to a known Mage who did not answer, in this many seconds
	MAGES_KEPT = 10,            -- known Mages kept (saved)
	MISSED_AFTER = 75,          -- a Mage listed but not heard for this long (she missed a beacon), or who let the last ask on the channel pass, is asked in that round too
	SILENT_AFTER = 15,          -- ... and leaves the list when she has not answered that whisper by then (a name that bounces: at once)
	UNANSWERED_KEEP = 300,      -- a Mage who let an order run out is not listed again for this long, unless she stops and starts, or answers after all
	ASKER_KEEP = 330,           -- a Mage tells a player who asked her directly when she starts and stops, this long (as NETK.RIDER_KEEP)
	ASKERS_MAX = 10,            -- ... at most this many players
	ANSWERS_PER_MIN = 20,       -- ... and whispers her beacon at most this often in any 60 seconds (3.0.0; 12 before: the answers to the channel's asks count too)
}
Eats.EATS, Mod.EATS = EATS, EATS

-- the fields of each sub-letter, in order
local SUBS = {
	o = { "id", "map", "rows", "level", "rest" },
	a = { "id", "scroll" },
	d = { "id", "why" },
	x = { "id", "why" },
	w = { "id", "map", "x", "y", "cap", "rest" },
	m = { "id", "stage", "map", "x", "y", "cap", "scroll" },
	t = { "id", "stars", "tag" },
	g = { "id" },
}
Eats.SUBS = SUBS
local WHY = { d = { b = true, n = true, f = true, s = true, d = true }, x = { c = true, o = true, t = true, r = true, h = true } }
local STAGES = { a = true, r = true, n = true, h = true }

-- a whole number lo..hi from a plain field, else nil
local function int(v, lo, hi)
	v = W.Plain(v)
	if type(v) ~= "string" or not v:match("^%d+$") or #v > 9 then return nil end
	local n = tonumber(v)
	if not n or n < lo or n > hi then return nil end
	return n
end

local function idOk(v)
	v = W.Plain(v)
	return type(v) == "string" and v:match("^%w%w%w%w%w%w$") ~= nil
end

-- "5350x2,1113x1" -> { { item = 5350, stacks = 2 }, ... } (6 stacks in all at most), else nil
local function rowsIn(s)
	s = W.Plain(s)
	if type(s) ~= "string" or s == "" then return nil end
	local rows, total = {}, 0
	for part in (s .. ","):gmatch("([^,]*),") do
		local item, n = part:match("^(%w+)x(%d)$")
		if not item then return nil end
		n = tonumber(n)
		if item ~= "w" and item ~= "f" then
			item = int(item, 1, 999999)
			if not (item and Eats.IsConjured(item)) then return nil end
		end
		total = total + n
		if n < 1 or total > EATS.MAX_STACKS then return nil end
		rows[#rows + 1] = { item = item, stacks = n }
	end
	return rows
end

local function rowsOut(rows)
	if type(rows) ~= "table" then return "" end
	local parts = {}
	for _, r in ipairs(rows) do
		if type(r) ~= "table" then return "" end
		parts[#parts + 1] = tostring(r.item) .. "x" .. tostring(r.stacks)
	end
	return table.concat(parts, ",")
end

-- one field read from the wire: value, or nil and false when malformed (opt: an empty field reads as nil)
local READ = {
	id = function(v) if idOk(v) then return v, true end return nil, false end,
	map = function(v, sub) if sub == "m" and v == "" then return nil, true end local n = int(v, 1, 99999) return n, n ~= nil end,
	x = function(v, sub) if sub == "m" and v == "" then return nil, true end local n = int(v, 0, 1000) return n, n ~= nil end,
	rows = function(v) local r = rowsIn(v) return r, r ~= nil end,
	why = function(v, sub) if WHY[sub][v] then return v, true end return nil, false end,
	stage = function(v) if STAGES[v] then return v, true end return nil, false end,
	stars = function(v) local n = int(v, 1, 5) return n, n ~= nil end,
	tag = function(v) if v == "" then return nil, true end local n = int(v, 0, 99) return n, n ~= nil end,
	cap = function(v) if v == "" then return nil, true end if v == "1" then return 1, true end return nil, false end,
	level = function(v) if v == "" then return nil, true end local n = int(v, 1, 99) return n, n ~= nil end,
	rest = function(v) if v == "" then return nil, true end if v == "1" then return 1, true end if v == "0" then return 0, true end return nil, false end,
	scroll = function(v) if v == "" then return nil, true end if v == "1" then return 1, true end if v == "2" then return 2, true end if v == "0" then return 0, true end return nil, false end,
}
READ.y = READ.x

-- Eats.Decode(fields) -> { sub = ..., <fields> } or nil. fields: what W.Decode gave for an O message (field 1 the sub-letter).
function Eats.Decode(f)
	if type(f) ~= "table" then return nil end
	local sub = W.Plain(f[1])
	local spec = type(sub) == "string" and SUBS[sub]
	if not spec or W.Plain(f[2]) ~= Eats.PROTO then return nil end
	local msg = { sub = sub }
	for i, name in ipairs(spec) do
		local raw = W.Plain(f[i + 2])
		if type(raw) ~= "string" then raw = "" end
		local v, good = READ[name](raw, sub)
		if not good then return nil end
		msg[name] = v
	end
	-- (m) a position is all three fields or none
	if sub == "m" and not ((msg.map and msg.x and msg.y) or not (msg.map or msg.x or msg.y)) then return nil end
	return msg
end

-- the fields of a message as strings (sub-letter, protocol, then each field), or nil when it would not decode
local OPTIONAL_TAIL = { rest = true, level = true, cap = true, scroll = true }
local function fieldsOf(sub, t)
	local spec = SUBS[sub]
	if not spec or type(t) ~= "table" then return nil end
	local out = { sub, Eats.PROTO }
	for _, name in ipairs(spec) do
		local v = t[name]
		if name == "rows" then v = rowsOut(v)
		elseif type(v) == "number" then v = string.format("%d", math.floor(v + 0.5))
		elseif v == nil then v = ""
		else v = tostring(v) end
		out[#out + 1] = v
	end
	for i = #spec, 1, -1 do
		if OPTIONAL_TAIL[spec[i]] and out[i + 2] == "" then
			out[i + 2] = nil
		else
			break
		end
	end
	if not Eats.Decode(out) then return nil end
	return out
end

-- Eats.Encode(sub, t) -> the O message as it goes on the wire (under EATS.MAX_BYTES), or nil for a bad message
function Eats.Encode(sub, t)
	local out = fieldsOf(sub, t)
	if not out then return nil end
	local text = W.Encode("O", unpack(out))
	if #text >= EATS.MAX_BYTES then return nil end
	return text
end

local function wireBytes(kind, out)
	local len = #kind + 1 + #tostring(W.PROTO)
	for i = 1, #out do len = len + 1 + #out[i] end
	return len
end

-- Eats.Send(target, sub, t) -> true when the O message was handed to the outbox (by addon whisper, to target only)
function Eats.Send(target, sub, t)
	if not Eats.IsOn() then return false end
	local out = fieldsOf(sub, t)
	if not out or wireBytes("O", out) >= EATS.MAX_BYTES then return false end
	return W.SendTo(target, "O", unpack(out)) == true
end

local function stockOut(v)
	if v == "r" then return "r" end
	return string.format("%d", math.max(0, math.min(EATS.MAX_COUNT, math.floor(tonumber(v) or 0))))
end

local function beaconFields(t)
	if type(t) ~= "table" then return nil end
	local fac = t.faction
	if fac ~= "H" and fac ~= "A" then return nil end
	local fee = tonumber(t.fee)
	local map = tonumber(t.map)
	local rank = tonumber(t.rank)
	if not (fee and map and rank) then return nil end
	fee, map, rank = math.floor(fee), math.floor(map), math.floor(rank)
	if fee < 1 or fee > EATS.MAX_FEE or map < 0 or map > 99999 or rank < 0 or rank > 6 then return nil end
	local out = { Eats.PROTO, t.on and "1" or "0", fac, stockOut(t.water), stockOut(t.food),
		string.format("%d", fee), string.format("%d", map), string.format("%d", rank) }
	local mw, mf = tonumber(t.maxWater), tonumber(t.maxFood)
	local rw, rf = tonumber(t.readyWater), tonumber(t.readyFood)
	local f9 = (mw and mf) and string.format("%d%d", math.max(0, math.min(7, math.floor(mw))), math.max(0, math.min(7, math.floor(mf)))) or ""
	local f10 = rw and string.format("%d", math.max(0, math.min(127, math.floor(rw)))) or ""
	local f11 = rf and string.format("%d", math.max(0, math.min(127, math.floor(rf)))) or ""
	if f11 ~= "" then out[9], out[10], out[11] = f9, f10, f11
	elseif f10 ~= "" then out[9], out[10] = f9, f10
	elseif f9 ~= "" then out[9] = f9 end
	-- (2.9.24) field 12: her realm type and server (W.RealmClaimTag), for the channel carries other realm types too; "-": she does not know hers
	if t.claim == "-" or type(t.claim) == "string" and t.claim:match("^%u%d+$") and #t.claim <= 9 then
		for i = 9, 11 do out[i] = out[i] or "" end
		out[12] = t.claim
	end
	return out
end

local function stockIn(v)
	if v == "r" then return "r" end
	return int(v, 0, EATS.MAX_COUNT)
end

-- Eats.DecodeBeacon(fields) -> { on, faction, water, food, fee, map (nil when unknown), rank, maxWater, maxFood, readyWater, readyFood } or nil
function Eats.DecodeBeacon(f)
	if type(f) ~= "table" or W.Plain(f[1]) ~= Eats.PROTO then return nil end
	local on, fac = W.Plain(f[2]), W.Plain(f[3])
	if on ~= "1" and on ~= "0" then return nil end
	if fac ~= "H" and fac ~= "A" then return nil end
	local water, food = stockIn(W.Plain(f[4])), stockIn(W.Plain(f[5]))
	local fee, map, rank = int(f[6], 1, EATS.MAX_FEE), int(f[7], 0, 99999), int(f[8], 0, 6)
	if not (water and food and fee and map and rank) then return nil end
	local r9 = W.Plain(f[9])
	if type(r9) ~= "string" then r9 = "" end
	local maxWater, maxFood
	if r9 ~= "" then
		local mw, mf = r9:match("^([0-7])([0-7])$")
		if mw then maxWater, maxFood = tonumber(mw), tonumber(mf) end
	end
	local r10 = W.Plain(f[10])
	if type(r10) ~= "string" then r10 = "" end
	local readyWater = r10 ~= "" and int(r10, 0, 127) or nil
	local r11 = W.Plain(f[11])
	if type(r11) ~= "string" then r11 = "" end
	local readyFood = r11 ~= "" and int(r11, 0, 127) or nil
	local claim = W.Plain(f[12])
	claim = type(claim) == "string" and #claim <= 9 and (claim == "-" and claim or claim:match("^%u%d+$")) or nil
	return { claim = claim, on = on == "1", faction = fac, water = water, food = food, fee = fee, map = map > 0 and map or nil, rank = rank,
		maxWater = maxWater, maxFood = maxFood, readyWater = readyWater, readyFood = readyFood }
end

-- Eats.EncodeBeacon(t) -> the E message as it goes on the wire, or nil
function Eats.EncodeBeacon(t)
	local out = beaconFields(t)
	if not out then return nil end
	return W.Encode("E", unpack(out))
end

-- Eats.SendBeacon(t[, target]) -> true when an E went to the outbox: over the hidden channel, or by addon whisper to
-- target. Only while Eats is on; the "on 0" beacon (Delivering ended) may still go while Eats is switching off.
function Eats.SendBeacon(t, target)
	if not (Eats.IsOn() or (type(t) == "table" and not t.on and Eats.Built() and not Eats.broken)) then return false end
	local out = beaconFields(t)
	if not out then return false end
	if target then return W.SendTo(target, "E", unpack(out)) == true end
	return W.SendChannel("E", unpack(out)) == true
end

-- (2.8.3) the buyer's ask: the E message's fields, or nil
local function askFields(fac)
	if fac ~= "H" and fac ~= "A" then return nil end
	return { Eats.PROTO, "a", fac }
end

-- Eats.EncodeAsk(faction) -> the ask as it goes on the wire, or nil
function Eats.EncodeAsk(fac)
	local out = askFields(fac)
	if not out then return nil end
	return W.Encode("E", unpack(out))
end

-- Eats.DecodeAsk(fields) -> { faction } or nil (extra fields at the end are ignored, as everywhere in Eats)
function Eats.DecodeAsk(f)
	if type(f) ~= "table" or W.Plain(f[1]) ~= Eats.PROTO or W.Plain(f[2]) ~= "a" then return nil end
	local fac = W.Plain(f[3])
	if fac ~= "H" and fac ~= "A" then return nil end
	return { faction = fac }
end

-- Eats.SendAsk(faction[, target[, route]]) -> true when the ask went to the outbox: over the channel, by addon whisper to
-- target (a Mage this client knows), or on route ("GUILD", "PARTY", "RAID"). Only while Eats is on. The limits are
-- Eats.Mage's (AskMages, askDirect); the channel's own side budget still applies.
function Eats.SendAsk(fac, target, route)
	if not Eats.IsOn() then return false end
	local out = askFields(fac)
	if not out then return false end
	if target then return W.SendTo(target, "E", unpack(out)) == true end
	if route then return W.SendRoute(route, "E", unpack(out)) == true end
	return W.SendChannel("E", unpack(out)) == true
end

-- handlers per sub-letter ("E" for the beacon, "ask" for the buyer's ask); a later module adds its own, none replaces another
local handlers = {}
function Eats.On(sub, fn)
	if not (SUBS[sub] or sub == "E" or sub == "ask") or type(fn) ~= "function" then return false end
	handlers[sub] = handlers[sub] or {}
	handlers[sub][#handlers[sub] + 1] = fn
	return true
end

local function dispatch(sub, msg, sender)
	for _, fn in ipairs(handlers[sub] or {}) do Eats.Safe("net " .. sub, fn, msg, sender) end
end

-- (Net.Inbox, after its trust checks: O only by whisper, E over the channel or by whisper from its sender)
local function heardO(addr, name, key, f, chan)
	if chan ~= "WHISPER" or not Eats.IsOn() then return end
	local msg = Eats.Decode(f)
	if not msg then return end
	dispatch(msg.sub, msg, { key = key, name = name, addr = addr })
end

local function heardE(addr, name, key, f, chan, viaComm)
	if not Eats.IsOn() then return end
	-- (the buyer's ask: over the channel it is answered there; by whisper, guild or group by whisper, Eats.Mage)
	local ask = Eats.DecodeAsk(f)
	if ask then
		dispatch("ask", ask, { key = key, name = name, addr = addr, chan = chan, viaComm = viaComm })
		return
	end
	if chan ~= "CHANNEL" and chan ~= "WHISPER" then return end -- (a beacon never counts from the guild or the group)
	local b = Eats.DecodeBeacon(f)
	if not b then return end
	b.chan = chan
	dispatch("E", b, { key = key, name = name, addr = addr, viaComm = viaComm })
end
Mod.heardO, Mod.heardE = heardO, heardE

-- (at login: an E or O heard before login is dropped)
W.OnLogin(function()
	W.NetKind("E", { channel = true, whisperToo = true }, function(...) Eats.Safe("heardE", heardE, ...) end)
	W.NetKind("O", {}, function(...) Eats.Safe("heardO", heardO, ...) end)
end)
