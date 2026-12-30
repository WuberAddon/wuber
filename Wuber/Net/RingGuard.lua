-- Module: Net.RingGuard
-- Purpose: Per-sender limits on receiving in the rings build and the ignore list that lasts until the player logs
--   out. One player (a faulty version, or somebody hostile) can whisper a client hundreds of messages a minute; the game
--   still delivers them, so all this module can do is answer nothing and do no work for a sender over the limit.
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table. It registers no event and no timer, ever.
-- API: Mod.drop, Mod.ignore, Mod.ignored, Mod.cutOff, Mod.malformed, Mod.stats, Mod.reset, Mod.K, Mod.RIDE_KINDS
-- Internals: K (the constants table), RIDE_KINDS, the per-sender table S (a list in order of last use), the ignore list ign
-- Uses: Core.Base; at call time only: Net.Base (the clock, W.ride, W.incoming)
-- Later: Net.Inbox calls Mod.drop through two one-line hooks; the trust module (strikes) and the list module call
--   Mod.ignore and Mod.malformed
-- Events: (none, ever)
-- Standalone: no
-- Test: tests/net/rings_inbox_test.lua
-- From: new in Wuber 2.6.4
--
-- What it does with the switch on: for every Wuber addon message from another player, after the inbox has checked that the
-- kind is known and came over an allowed road and before anything is counted, remembered or answered, Mod.drop(key, kind,
-- chan) says whether to ignore the message completely. It counts per sender in a rolling 60 seconds:
--   whisper class  every kind that is not a ride kind, by whisper (D, X, Q, K, M, F and the kinds added later)
--   list class     kind M by whisper (counted in the whisper class as well)
--   channel class  any kind over the channel
--   route class    any kind over guild, party or raid (only a Q and a K get that far)
--   ride class     the ride kinds (RIDE_KINDS), by whisper
-- A sender over a limit is dropped in that class for IGNORE_FOR seconds. A sender over the ride limit is dropped for
-- everything. The messages of the driver of our ride and of the buyer of a request we hold are never dropped (a ride in
-- progress is never cut off for long): the driver of our ride (W.ride) and a buyer whose request we ACCEPTED have a high
-- ceiling of K.PROTECTED_FACTOR times the ride limit a minute (4 x 30 = 120), and over it a message is dropped for that
-- minute only, never for 300 s. A buyer whose request is only held (state "new") has no protection at all: one R from a
-- stranger must not buy unlimited traffic, nor an uncapped A back for each R. Their discovery whispers stay limited.
--
-- The limits, each at least twice what an honest client can send to one receiver in a minute (figures from the code):
--   whisper  K.WHISPER_PER_MIN 56  honest 23: a driver's D pushes 12 (a changed beacon goes to a rider at most once per
--            NETK.BEACON_GAP 5 s), a Q 2 (NETK.Q_GAP 45 s per driver), a flight price F 1 (NETK.FLY_GAP 60 s), an X 1,
--            a K 1 (NETK.GOSSIP_PEER_GAP 600 s), a bounty W 1 (Bounty SENDER_GAP 60 s), an offer
--            to click H 1 (Clickers OFFER_GAP 60 s), the Eats
--            position to the other party O or E 4 (EATS POSITION_EVERY 15 s)
--   channel  K.CHANNEL_PER_MIN 40  honest 20: a beacon D 12 (NETK.BEACON_GAP 5 s, the community copy goes by its own
--            channel), a Q 3 (NETK.PING_GAP 20 s), an X 1, a bounty W 1 (Bounty GAP 60 s), Clickers H 2
--            (GAP 60 s: an ask and a verb), the Eats
--            courier beacon E 1 (BEACON_EVERY 60 s)
-- These honest figures come from the constants in the code, added up as if one client did everything at its fastest
-- at once; none of them was measured in the game.
--   route    K.ROUTE_PER_MIN 6     honest 3: a Q and a K to the guild and to the group, each at most once per
--            NETK.GROUP_SOON_GAP 120 s
--   ride     K.RIDE_PER_MIN 30     honest 15: R and its resends (NETK.RESEND_AFTER 8 s) and C, a driver's A, S stages, P
--   list     K.LIST_PER_MIN 50     honest 25: one lighthouse's M to one rider (Net.RingList): a first answer of
--            K.FIRST_MESSAGES 2 and the rest of a 63-driver list (Net.Rings K.RING_MAX 64, 2.6.5) owed at 6 rows a message
--            (9 more), a second answer a K.LIST_GAP 10 s later (2), and a push of a change at most once per NETK.BEACON_GAP
--            5 s (12) = 25 (it was 21 and 42 with rings of 40). It is inside the whisper limit (56) and counted in it as well;
--            the 6 of the first idea cut off an honest lighthouse for 300 s in the middle of one list sync
-- The whisper limit is 56 (48 before 2.6.5; it keeps room above the list limit), not the 12 of the first idea: a driver
-- who changes her price every 5 seconds sends a rider 12 pushes and a few answers in a minute, which a limit of 12 would cut. The channel limit (40) follows for the same reason.
-- A whole honest client can never send more than NETK.BURST + 60 * NETK.RATE = 64 messages a minute to anybody, so these
-- limits also keep one sender far under what one client can do.
--
-- A new kind (W.NetKind) is a discovery kind by default: limited like a whisper. Add it to RIDE_KINDS only if it carries
-- a ride in progress (messages between the rider and the driver of one ride, in a pace the ride sets), and then work out
-- its honest maximum and keep K.RIDE_PER_MIN at twice the highest honest total.
--
-- Bounds: at most K.SENDERS_MAX senders are tracked, in a list in order of last use; a sender idle for K.IDLE_AFTER
-- seconds is pruned from the old end as part of handling a message (no timer), and when the table is full the one idle
-- longest goes. Each message costs a few table reads and writes whatever the number of senders. A flood from more than
-- SENDERS_MAX names can push a sender's counters out; the ignore list is kept apart for that reason (K.IGNORE_MAX).

local _, W = ...
local Mod = W.Module("Net.RingGuard", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	WINDOW = 60,           -- the rolling window of every limit, seconds
	WHISPER_PER_MIN = 56,  -- discovery whispers from one sender (honest 23; 2.6.5: 56, room above the list limit of 50)
	LIST_PER_MIN = 50,     -- list messages (kind M, and the packed kind Z) by whisper, counted in the whisper limit as well (honest 25 with rings of 64; fewer as Z)
	CHANNEL_PER_MIN = 40,  -- channel messages from one sender, any kind (honest 20)
	ROUTE_PER_MIN = 6,     -- guild, party and raid messages from one sender (honest 3)
	RIDE_PER_MIN = 30,     -- ride messages from one sender (honest 15)
	IGNORE_FOR = 300,      -- seconds a sender is dropped after going over a limit
	SENDERS_MAX = 300,     -- senders tracked at once
	IDLE_AFTER = 600,      -- seconds without a message before a sender's counters are pruned
	MALFORMED_MAX = 3,     -- malformed messages in a minute that put a sender on the ignore list
	IGNORE_MAX = 300,      -- entries of the ignore list, and of the cut-offs kept for senders pushed out of the table
	PROTECTED_FACTOR = 4,  -- a ride's other end may send this many times RIDE_PER_MIN a minute (over it: that minute only)
}
Mod.K = K

-- The kinds of a ride in progress. R request, A accept, N decline, C cancel, S stage, T rating, P queue place, B booked
-- elsewhere; and the kinds added by W.NetKind that belong to a ride: G portal tracker, V no summon here, L landed, Y summon
-- accepted, J scroll hop. Everything else (D X Q K F M, W bounty, H, E, O ...) is a discovery kind.
local RIDE_KINDS = { R = true, A = true, N = true, C = true, S = true, T = true, P = true, B = true,
	G = true, V = true, L = true, Y = true, J = true, U = true }
Mod.RIDE_KINDS = RIDE_KINDS

local CLASS_BY_ROAD = { WHISPER = "whisper", CHANNEL = "channel", GUILD = "route", PARTY = "route", RAID = "route" }
local LIMIT_KEY = { whisper = "WHISPER_PER_MIN", list = "LIST_PER_MIN", channel = "CHANNEL_PER_MIN", route = "ROUTE_PER_MIN",
	ride = "RIDE_PER_MIN" }

-- the state (empty at load)
local S = {}                    -- key -> entry { key, seen, prev, next, rings = { class -> ring }, off = { class -> until }, all }
local head, tail, size = nil, nil, 0 -- the list of entries, newest use first
local ign = {}                  -- key -> { at = until (math.huge: the session), why }
local ignSize = 0
local kept, keptSize = {}, 0     -- key -> { off, all }: the live cut-off of a sender pushed out of S, until it ends
local count = { seen = 0, dropped = 0, whisper = 0, list = 0, channel = 0, route = 0, ride = 0, ignored = 0 }

local function now()
	local base = W.Mod("Net.Base")
	if base and base.now then return base.now() end
	return type(GetTime) == "function" and GetTime() or 0
end

local function unlink(e)
	if e.prev then e.prev.next = e.next else head = e.next end
	if e.next then e.next.prev = e.prev else tail = e.prev end
	e.prev, e.next = nil, nil
end

local function pushFront(e)
	e.next = head
	if head then head.prev = e end
	head = e
	if not tail then tail = e end
end

-- Is any class of this sender cut off now (or all of them)?
local function cutOff(e, t)
	if e.all and t < e.all then return true end
	for _, untilAt in pairs(e.off) do
		if t < untilAt then return true end
	end
	return false
end

-- A sender pushed out of the table keeps a live cut-off in "kept" (bounded; when it is full the newest one is not kept).
local function remove(e, t)
	unlink(e)
	S[e.key] = nil
	size = size - 1
	if t and cutOff(e, t) then
		if keptSize >= K.IGNORE_MAX then -- full: forget the ended ones (rare, and then only a short list)
			for k, v in pairs(kept) do
				if not cutOff(v, t) then
					kept[k], keptSize = nil, keptSize - 1
				end
			end
		end
		if keptSize < K.IGNORE_MAX then
			kept[e.key] = { off = e.off, all = e.all }
			keptSize = keptSize + 1
		end
	end
end

-- The entry of a sender, made if need be, moved to the front; the idle ones at the old end are pruned, and when the table
-- is full the one idle longest goes. A few steps per message.
local function touch(key, t)
	local e = S[key]
	if e then
		if head ~= e then
			unlink(e)
			pushFront(e)
		end
		e.seen = t
	else
		if size >= K.SENDERS_MAX and tail then remove(tail, t) end
		e = { key = key, seen = t, rings = {}, off = {} }
		local k = kept[key]
		if k then
			e.off, e.all = k.off, k.all
			kept[key], keptSize = nil, keptSize - 1
		end
		S[key] = e
		size = size + 1
		pushFront(e)
	end
	while tail and tail ~= e and t - tail.seen >= K.IDLE_AFTER do remove(tail, t) end
	return e
end

-- A ring of the last "limit" message times of one class: whether one more message at t would be the limit + 1st inside
-- the window (read only), and the write of it.
local function full(e, class, limit, t)
	local ring = e.rings[class]
	if not ring or ring.n < limit then return false end
	local old = ring[ring.n % limit + 1]
	return old ~= nil and t - old < K.WINDOW
end

local function mark(e, class, limit, t)
	local ring = e.rings[class]
	if not ring then
		ring = { n = 0 }
		e.rings[class] = ring
	end
	ring[ring.n % limit + 1] = t
	ring.n = ring.n + 1
end

-- Is this sender the other end of a ride in progress: the driver of our ride (W.ride), or a buyer whose request we accepted
-- (W.incoming; at most NETK.MAX_INCOMING plus the few finished ones). A request only held ("new") does not count.
local function protected(key)
	local r = W.ride
	if type(r) == "table" and r.driverKey == key then return true end
	local inc = W.incoming
	if type(inc) == "table" then
		for i = 1, #inc do
			local q = inc[i]
			if type(q) == "table" and q.buyerKey == key and q.state == "accepted" then return true end
		end
	end
	return false
end

local function active(untilAt, t)
	return untilAt ~= nil and t < untilAt
end

local function over(e, class, t)
	e.off[class] = t + K.IGNORE_FOR
end

local function dropped(class)
	count.dropped = count.dropped + 1
	if class then count[class] = count[class] + 1 end
	return true
end

-- True when the message must be ignored completely: no handler, no contact, no answer, no counter but this module's own.
function Mod.drop(key, kind, chan)
	if type(key) ~= "string" or type(kind) ~= "string" then return false end
	local t = now()
	count.seen = count.seen + 1
	if RIDE_KINDS[kind] and chan ~= "CHANNEL" then -- (3.0.0: a ride is spoken of in whispers; a word on the channel counts as every other there)
		local e = touch(key, t)
		if protected(key) then
			local ceiling = K.RIDE_PER_MIN * K.PROTECTED_FACTOR
			if full(e, "kept", ceiling, t) then return dropped("ride") end -- this minute only: no cut-off
			mark(e, "kept", ceiling, t)
			return false
		end
		if active(e.all, t) then return dropped("ride") end
		local limit = K.RIDE_PER_MIN
		if full(e, "ride", limit, t) then
			e.all = t + K.IGNORE_FOR
			return dropped("ride")
		end
		mark(e, "ride", limit, t)
		return false
	end
	local e = touch(key, t)
	if active(e.all, t) then return dropped("ride") end
	local g = ign[key]
	if g then
		if t < g.at then return dropped("ignored") end
		ign[key], ignSize = nil, ignSize - 1
	end
	local class = CLASS_BY_ROAD[chan] or "whisper"
	local isList = (kind == "M" or kind == "Z" or kind == "I") and class == "whisper" -- (Z: the packed list of 2.6.5, I: its code list; counted as a list like an M)
	if active(e.off[class], t) or (isList and active(e.off.list, t)) then return dropped(isList and active(e.off.list, t) and "list" or class) end
	if isList and full(e, "list", K.LIST_PER_MIN, t) then
		over(e, "list", t)
		return dropped("list")
	end
	local limit = K[LIMIT_KEY[class]]
	if full(e, class, limit, t) then
		over(e, class, t)
		return dropped(class)
	end
	if isList then mark(e, "list", K.LIST_PER_MIN, t) end
	mark(e, class, limit, t)
	return false
end

-- Puts a sender on the ignore list for "seconds" (nil: until the session ends). An ignored sender's discovery messages
-- are dropped; a ride message still goes by the ride rules alone.
function Mod.ignore(key, seconds, why)
	if type(key) ~= "string" or key == "" then return false end
	local t = now()
	if seconds ~= nil and not (type(seconds) == "number" and seconds >= 0) then return false end -- only nil is "the session"
	local untilAt = seconds and t + seconds or math.huge
	local prev = ign[key]
	if prev and prev.at >= untilAt then return true end
	if not prev then
		if ignSize >= K.IGNORE_MAX then -- full: the entry that ends soonest goes
			local worstKey, worstAt
			for k, g in pairs(ign) do
				if not worstAt or g.at < worstAt then worstKey, worstAt = k, g.at end
			end
			if worstKey then
				ign[worstKey] = nil
				ignSize = ignSize - 1
			end
		end
		ignSize = ignSize + 1
	end
	ign[key] = { at = untilAt, why = type(why) == "string" and why:sub(1, 40) or nil }
	return true
end

-- Whether a sender is ignored now. True exactly when she is on the ignore list (Mod.ignore, Mod.malformed), or is cut off for
-- discovery messages: in the whisper, list, channel or route class, or in all (the ride limit). Not for a ride message alone:
-- ride messages are judged by the ride limit and the protection. For the classes, see Mod.cutOff.
function Mod.ignored(key)
	if type(key) ~= "string" then return false end
	return next(Mod.cutOff(key)) ~= nil
end

-- The classes cut off for this sender now, as a set: whisper, list, channel, route, all (over the ride limit: everything)
-- and ignore (on the ignore list). An empty table when nothing is. For the trust module and for tests.
function Mod.cutOff(key)
	local out = {}
	if type(key) ~= "string" then return out end
	local t = now()
	local g = ign[key]
	if g then
		if t < g.at then
			out.ignore = true
		else
			ign[key], ignSize = nil, ignSize - 1
		end
	end
	local e = S[key] or kept[key]
	if e then
		if e.all and t < e.all then out.all = true end
		for class, untilAt in pairs(e.off) do
			if t < untilAt then out[class] = true end
		end
	end
	return out
end

-- Another ring module reports a message from "key" that decoded but made no sense. MALFORMED_MAX of them inside a minute
-- put that sender on the ignore list for IGNORE_FOR seconds.
function Mod.malformed(key, kind)
	if type(key) ~= "string" then return false end
	local t = now()
	local e = touch(key, t)
	local list = e.bad
	if not list then
		list = {}
		e.bad = list
	end
	list[#list + 1] = t
	while #list > 0 and t - list[1] >= K.WINDOW do table.remove(list, 1) end
	if #list >= K.MALFORMED_MAX then
		e.bad = nil
		Mod.ignore(key, K.IGNORE_FOR, "malformed " .. tostring(kind))
		return true
	end
	return false
end

-- Plain numbers only: messages seen, dropped (in all and by class), senders tracked, senders ignored now.
function Mod.stats()
	local t, n = now(), 0
	local seenKeys = {}
	for k, g in pairs(ign) do
		if t < g.at then n = n + 1 seenKeys[k] = true end
	end
	for k, e in pairs(S) do
		if not seenKeys[k] and cutOff(e, t) then n = n + 1 end
	end
	for k, e in pairs(kept) do
		if not seenKeys[k] and cutOff(e, t) then n = n + 1 end
	end
	return { seen = count.seen, dropped = count.dropped, droppedWhisper = count.whisper, droppedList = count.list,
		droppedChannel = count.channel, droppedRoute = count.route, droppedRide = count.ride, droppedIgnored = count.ignored,
		senders = size, ignoredNow = n }
end

-- For tests: forget everything.
function Mod.reset()
	S, head, tail, size = {}, nil, nil, 0
	ign, ignSize = {}, 0
	kept, keptSize = {}, 0
	for k in pairs(count) do count[k] = 0 end
end
