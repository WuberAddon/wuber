-- Module: Net.Rings
-- Purpose: Ring upkeep with today's messages. Open drivers at one place keep each other's state first-hand: each driver
--   tells her ring herself (her own D when she opens or changes, her own X when she closes, by whisper), asks ONE
--   ring member a plain Q every 20 seconds, and drops a member only on her own X, on her own whisper bouncing, or after
--   a whole check cycle of silence. Also the names in a K (first-hand only). Part of the rings build: all of it sits
--   behind W.RINGS_ON (Core.Base, off) and does nothing at load but define functions and its constants table.
-- API: Mod.on, Mod.tick, Mod.ttl, Mod.expire, Mod.bounced, Mod.names, Mod.members, Mod.isMember, Mod.place, Mod.size,
--   Mod.firstHand, Mod.stats, Mod.K
-- Internals: K (the constants table), S (the state), order, rows, compute, step, send, qArgs, dArgs, doCheck, closeAll
-- Uses: Core.Base (looked up when called: Net.Base, Net.Beacons, Net.Discovery, Net.Transport, Net.RingBudget)
-- Later: Net.RingList (Mod.members, Mod.place, Mod.firstHand: the rows of a list), Net.RingRider
-- Events: none (the 1 s tick of Net.Beacons drives it; no timer of its own)
-- Standalone: no
-- Test: tests/net/rings_upkeep_test.lua, tests/net/rings_names_test.lua
-- From: new in Wuber 2.6.4
--
-- The hook rule (the one way an existing file may reach this build): a hook is exactly ONE line,
--     if W.RINGS_ON then <one call or statement> end -- rings
--   Nothing else in an existing file changes. The hooks of this part, and why each is where it is:
--   1. Net.Beacons tickBeacon, after the beacon of this second is known:  Mod.tick(b, signature, beaconArgs).
--      One hook is the whole upkeep: it says whether this client is an open driver (b, or nil), hands over the
--      two local helpers Rings must not copy (signature: the notion of "my beacon changed" that tickPush uses;
--      beaconArgs: the fields of a D), and gives the module its once-a-second clock, so it needs no timer of its own.
--   2. Net.Beacons W.ExpireDrivers, first line:  return Mod.expire(). The expiry rule is written inline twice in that
--      function, so no one-line hook can change it from outside; the whole pass is handed over instead. Mod.expire asks
--      Mod.ttl(d) first (a number: that row lives that many seconds since it was last heard; nil: today's rule, which the
--      module carries as a copy that a test pins to the addon's own).
--   3. Net.Rides, the "No player named" handler (the one that marks a player offline):  Mod.bounced(key, mine). My own
--      whisper to her bounced: she is gone, seen with my own eyes. The row itself is dropped by the existing code.
--   4. Net.Discovery gossipNames, first line:  return Mod.names(except). The names of a K come from first-hand word only.
--   No hook is needed in Net.Inbox: a D or an X from the driver herself is handled by the existing code, and the
--   module reads the result (W.drivers) at its next tick. The Q of the check is the same three fields every whispered Q
--   carries (the fields are written inline in three places of Net.Discovery, so they cannot be handed over by a one-line
--   hook; qArgs repeats the choice, and a test pins that a check is byte for byte an ordinary whispered Q).
--
-- The rules as built (the rings design, with today's messages only: D, X, Q, K):
--   1. Who is in my ring: only while I have a beacon. The candidates are the drivers I hold first-hand (a row of
--      W.drivers or of the hidden ones: only a driver's own D makes a row), and a member is a candidate whose version is
--      at least K.MIN_VER. Fewer than K.RING_MAX members known: the ring is all of them ("everybody"). Otherwise the
--      ring is the members at MY place (W.SamePlace on the dest, the rule the rest of the code uses), at most K.RING_MAX.
--      A place with more than K.RING_MAX keeps the ones that sort first by the pair hash (order): a hash of the two
--      names that both sides compute alike. The proper split of a big place into several rings is a later part.
--      A driver of an older version is never a member, but she is told too when she is at my place (every version takes a D
--      and an X by whisper from the driver herself); she counts inside the same K.RING_MAX targets, members first.
--   2. I tell my targets myself: my D when I open, when the signature of my beacon changes, and once to a target who joins
--      later; my X when I close. Through Net.RingBudget.offer (classes push and close). At most one round per
--      NETK.BEACON_GAP. The first minute's allowance is asked for with RingBudget.opened() when I open.
--   3. Every K.CHECK_EVERY seconds (K.CHECK_FAST above K.FAST_ABOVE members), each interval stretched or shrunk by up
--      to K.JITTER, ONE Q to ONE member, the one with the oldest word or check (the longest not heard first-hand, in turns). It books itself like an
--      ordinary whispered Q (fb.qAt, fb.qSent and the per-minute cap), so neither the check nor the ordinary round asks
--      the same driver again inside today's gap (NETK.Q_GAP).
--   4. A member leaves my ring and my list when she says X, when my whisper to her bounced, or when nothing first-hand came
--      from her for K.SILENT_CYCLES (2) worst-case check cycles: the longer of K.SILENT_MIN and
--      K.SILENT_CYCLES x size x interval x (1 + K.JITTER). One worst cycle is the longest a live member can wait for her
--      next check (every interval is stretched by up to a fifth); the second is the margin for one check that was lost.
--      Nobody else's word changes a row. A member who moves or changes version falls back to today's rules.
--   5. Who today's push already tells: every rider in the asker list (fb.riders: a Q within NETK.RIDER_KEEP, not one who has
--      booked) gets my D of a change and my X of a close from today's own push, at the outbox's pace. A ring member who is
--      such an asker is not told twice: the ring leaves her to the push, and remembers that she is waiting for it (the push
--      writes fb.replyAt when it has told her). If she leaves the asker list without having been told (the push is paced
--      by the same 30-a-minute budget, so a driver with many askers can need minutes), the ring tells her then, once.
--   6. The names of a K: an open driver passes on her ring members at her place heard first-hand inside the window, freshest first; any
--      other client passes the drivers it heard first-hand in the last K.NAMES_FRESH seconds. Never hearsay, never the
--      "seen in the last 24 hours" tail.
-- A line that is not here on purpose: nothing is printed, shown or saved.

local _, W = ...
local Mod = W.Module("Net.Rings", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	MIN_VER = "2.6.4",   -- the first release that turns the switch on (the maintainer's number to set)
	RING_MAX = 40,       -- the most targets of one round, and the most members of a ring
	CHECK_EVERY = 20,    -- seconds between two checks (one Q to one member)
	CHECK_FAST = 10,     -- ... in a ring of more than FAST_ABOVE members
	FAST_ABOVE = 30,
	JITTER = 0.2,        -- each interval is stretched or shrunk by up to this fraction
	SILENT_MIN = 150,    -- a member silent for the longer of this and SILENT_CYCLES worst-case check cycles is gone
	SILENT_CYCLES = 2,   -- one cycle is the longest wait for her next check (size x interval x (1 + JITTER)), one for a lost check
	NAMES_FRESH = 150,   -- a rider's K names only drivers heard first-hand this recently
}
Mod.K = K

-- True only when this build carries the rings switch and it is on. The one question every ring hook asks.
function Mod.on()
	return W.RINGS_ON == true
end

local function base() return W.Mod("Net.Base") end

-- What this module remembers (nothing is saved).
local S = {
	online = false,         -- I have a beacon (I am an open driver)
	roundAt = -1000,        -- when my last round of D went out
	sent = {},              -- key -> { sig, addr, cover, since }: the target got my D of this signature (cover: today's push owes it)
	ring = nil,             -- the ring as of the last tick: { members, set, targets, place, size, window, interval, rows }
	ringAt = nil,
	checkAt = nil,          -- when the next check is due
	told = {},              -- key -> the last time today's push or answer told her (fb.replyAt is forgotten after a minute; this is not)
	sig = nil, sigAt = nil, -- my beacon's signature and when I first saw it (the change today's push tells the askers of)
	closing = {},           -- key -> { addr, since }: an asker whom today's push of my X has to tell (the ring tells her if it cannot)
	lastAt = {},            -- key -> her last first-hand word, as of the last tick (for telling silence from an X)
	bounced = {},           -- key -> true: she bounced and has not been counted gone yet
	errors = 0, lastError = nil,
	stats = { pushes = 0, checks = 0, bounces = 0, silent = 0 },
}

local EMPTY = { members = {}, set = {}, targets = {}, place = nil, size = 0, window = K.SILENT_MIN, interval = K.CHECK_EVERY, rows = {} }

---------------------------------------------------------------------------
-- Who is in my ring
---------------------------------------------------------------------------

-- The fixed order of the design's "cut by a number worked out from the names": a hash of the pair of names, the same
-- whichever side computes it. Lua 5.1 doubles hold it exactly.
local function pairHash(a, b)
	if b < a then a, b = b, a end
	local s, h = a .. "|" .. b, 5381
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 4294967296 end
	return h
end

-- Every first-hand row, listed or kept aside, except a player whose whisper bounced and whom the rest of the addon
-- leaves alone until fb.offlineUntil has passed: she is no candidate, so nothing is whispered to her meanwhile.
local function eachRow(fn, t, fb)
	local function visit(key, d)
		local off = fb.offlineUntil[key]
		if not (off and t < off) and not d.told then fn(d) end -- (a told row is hearsay: never a member or a target)
	end
	for key, d in pairs(W.drivers) do visit(key, d) end
	for key, d in pairs(W.hiddenDrivers or {}) do
		if not W.drivers[key] then visit(key, d) end
	end
end

local function byOrder(me)
	return function(a, b)
		local ha, hb = pairHash(me, a.key), pairHash(me, b.key)
		if ha ~= hb then return ha < hb end
		return a.key < b.key
	end
end

local function interval(size)
	return size > K.FAST_ABOVE and K.CHECK_FAST or K.CHECK_EVERY
end

-- The ring and the targets of this second. b: my beacon (nil: not an open driver).
local function compute(b)
	local B = base()
	local t, me = B.now(), B.myKey()
	S.ringAt = t
	local ring = EMPTY
	if b then
		local updated, olds, all = {}, {}, {}
		local mine = b.dest
		eachRow(function(d)
			if d.key and d.key ~= me and d.addr then
				all[d.key] = d
				if d.ver and W.VerAtLeast(d.ver, K.MIN_VER) then
					updated[#updated + 1] = d
				elseif W.SamePlace(d.dest, mine) then
					olds[#olds + 1] = d
				end
			end
		end, t, B.fb)
		local order = byOrder(me)
		local members, place = updated, nil
		if #updated >= K.RING_MAX then
			members = {}
			for _, d in ipairs(updated) do
				if W.SamePlace(d.dest, mine) then members[#members + 1] = d end
			end
			place = mine
		end
		table.sort(members, order)
		while #members > K.RING_MAX do table.remove(members) end
		local set, targets = {}, {}
		for _, d in ipairs(members) do
			set[d.key] = d
			targets[#targets + 1] = d
		end
		table.sort(olds, order)
		for _, d in ipairs(olds) do
			if #targets >= K.RING_MAX then break end
			targets[#targets + 1] = d
		end
		local size = #members
		local iv = interval(size)
		ring = { members = members, set = set, targets = targets, place = place, size = size, interval = iv,
			window = math.max(K.SILENT_MIN, math.ceil(K.SILENT_CYCLES * size * iv * (1 + K.JITTER))), rows = all }
	end
	-- members that went: a bounce is counted at the hook; the rest left by her X or by silence
	for key, at in pairs(S.lastAt) do
		if not ring.set[key] then
			S.lastAt[key] = nil
			local row = W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])
			if not row and not S.bounced[key] and t - at >= (S.ring and S.ring.window or K.SILENT_MIN) - 3 then
				S.stats.silent = S.stats.silent + 1
			end
			S.bounced[key] = nil
		end
	end
	for key, d in pairs(ring.set) do S.lastAt[key] = d.heard or 0 end
	for key in pairs(S.sent) do
		if not ring.rows[key] then S.sent[key] = nil end
	end
	for key in pairs(S.told) do
		if not ring.rows[key] then S.told[key] = nil end
	end
	S.ring = ring
	return ring
end

-- The ring as the last tick left it. Asking never recomputes and never touches S.sent or S.lastAt (the API has no
-- side effects: a call between my beacon going and the next tick must not lose the targets of my X).
local function current()
	if not W.RINGS_ON then return EMPTY end
	return S.ring or EMPTY
end

---------------------------------------------------------------------------
-- Sending (through the outbox budget; direct only while the budget is not there)
---------------------------------------------------------------------------

local function send(class, key, addr, kind, argsFn)
	local rb = W.Mod("Net.RingBudget")
	if rb and type(rb.offer) == "function" then
		return rb.offer(class, key, addr, kind, argsFn) ~= false
	end
	local args = argsFn()
	if args == nil then return false end
	return W.Mod("Net.Transport").whisperKind(addr, kind, unpack(args)) ~= false
end

-- My D as it is when it goes (what the whisper path of today sends: the fields of beaconArgs for the beacon this
-- target may see); nil (nothing goes) when I have closed meanwhile.
local function dArgs(key, beaconArgs)
	return function()
		local nb = W.BeaconFor(key)
		if not nb then return nil end
		return { beaconArgs(nb) }
	end
end

-- My X as it is when it goes: nothing goes when I have opened again meanwhile.
local function xArgs()
	return function()
		if W.BeaconFor(nil) then return nil end
		return {}
	end
end

-- The fields of a whispered Q, as every place in Net.Discovery that sends one writes them.
local function qArgs()
	local chan = W.Mod("Net.Beacons").chanFlag()
	local emblemOff = W.EmblemFlag and W.EmblemFlag()
	local vig = W.VigFlag and W.VigFlag()
	if vig then return { chan, emblemOff or "", vig } end
	if emblemOff then return { chan, emblemOff } end
	return { chan }
end
Mod.qArgs = qArgs

---------------------------------------------------------------------------
-- The upkeep
---------------------------------------------------------------------------

-- The askers today's push of a change will tell: every rider in fb.riders (a Q within NETK.RIDER_KEEP; the check of a member is
-- such a Q; NETK.PUSH_MAX is only the memory cap of the list), but not one who has booked. Telling them again would be a
-- second D.
local function askers(t)
	local B = base()
	local NETK, fb = B.NETK, B.fb
	local list, set = {}, {}
	for key, r in pairs(fb.riders) do
		if t - r.at <= NETK.RIDER_KEEP and not (W.RiderBooked and W.RiderBooked(key)) then list[#list + 1] = r end
	end
	for _, r in ipairs(list) do set[r.key] = true end
	return set
end

-- One Q to the member longest without a word or a check, who has not been asked inside today's gap. True when it went.
local function doCheck(t, ring)
	local B, D = base(), W.Mod("Net.Discovery")
	local NETK, fb = B.NETK, B.fb
	if W.RideActive and W.RideActive() then return false end -- a rider with a ride under way sends no Q (as the ordinary round)
	if W.Mod("Net.RingList").provSlot(t) then return true end -- the slot of a pulled row waiting for my own check
	local best, bestTouch
	for _, d in ipairs(ring.members) do
		local q, off = fb.qAt[d.key], fb.offlineUntil[d.key]
		if (not q or t - q >= NETK.Q_GAP) and not (off and t < off) then
			-- turns: the member whose last word or last check is the oldest goes first, so one who never answers
			-- cannot take every check (she is dropped by the silence window, not by being asked more)
			local touch = math.max(d.heard or 0, q or 0)
			if not best or touch < bestTouch or (touch == bestTouch and d.key < best.key) then best, bestTouch = d, touch end
		end
	end
	if not best then return false end
	if D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	fb.qAt[best.key], fb.qAddr[best.key] = t, best.addr
	fb.qSent[#fb.qSent + 1] = t
	send("check", best.key, best.addr, "Q", function() return W.Mod("Net.RingList").checkQ(qArgs(), best.key) end)
	S.stats.checks = S.stats.checks + 1
	return true
end

-- I closed: my X to everybody who holds my D.
local function closeAll()
	S.online = false
	local now = base().now()
	local covered = askers(now) -- (a recent asker gets my X from today's push of the close)
	S.closing = {}
	for key, s in pairs(S.sent) do
		if covered[key] then
			S.closing[key] = { addr = s.addr, since = now } -- waits for today's push; pendingClose looks again
		elseif send("close", key, s.addr, "X", xArgs()) then
			S.stats.pushes = S.stats.pushes + 1
		end
	end
	S.sent, S.told, S.checkAt, S.sig, S.sigAt = {}, {}, nil, nil, nil
	compute(nil)
end

-- While closed: an asker whom today's push of my X was to tell and did not reach before she left the asker list gets my X
-- from me (today's push drains at the outbox's pace, so a driver with many askers can need minutes). One who was told
-- (the push wrote fb.replyAt) or who has booked meanwhile is left alone.
local function pendingClose(t)
	if not next(S.closing) then return end
	local fb = base().fb
	local set = askers(t)
	for key, c in pairs(S.closing) do
		local told = fb.replyAt[key]
		if told and told >= c.since then
			S.closing[key] = nil
		elseif not set[key] then
			S.closing[key] = nil
			if not (W.RiderBooked and W.RiderBooked(key)) and send("close", key, c.addr, "X", xArgs()) then
				S.stats.pushes = S.stats.pushes + 1
			end
		end
	end
end

-- Targets that today's push of my change was to tell (they are askers): once it has (fb.replyAt) they are done; if she left
-- the asker list without being told, she is told by the round below like any target.
local function verifyCovered(t, ring)
	local fb = base().fb
	for _, d in ipairs(ring.targets) do -- (fb.replyAt is forgotten after a minute: what it says is kept here)
		local at = fb.replyAt[d.key]
		if at and at > (S.told[d.key] or 0) then S.told[d.key] = at end
	end
	local set
	for key, s in pairs(S.sent) do
		if s.cover then
			local told = S.told[key]
			if told and told >= s.since then
				s.cover = nil
			else
				set = set or askers(t)
				if not set[key] then S.sent[key] = nil end
			end
		end
	end
end

local function step(b, signature, beaconArgs)
	local t = base().now()
	if not b then
		if S.online then closeAll() else pendingClose(t) end
		if not S.online and S.ring ~= EMPTY then compute(nil) end
		return
	end
	if not S.online then
		S.online, S.sent, S.closing, S.told = true, {}, {}, {}
		local rb = W.Mod("Net.RingBudget")
		if rb and type(rb.opened) == "function" then rb.opened() end
	end
	local ring = compute(b)
	-- tell the targets who do not yet hold my D of this signature: all of them after a change, the new ones at any time
	local sig = signature(b)
	if sig ~= S.sig then S.sig, S.sigAt = sig, t end
	verifyCovered(t, ring)
	if t - S.roundAt >= base().NETK.BEACON_GAP then
		local sent = false
		local B, covered = base(), nil
		for _, d in ipairs(ring.targets) do
			local s = S.sent[d.key]
			local off = B.fb.offlineUntil[d.key]
			if (not s or s.sig ~= sig) and not (off and t < off) then
				covered = covered or askers(t)
				if covered[d.key] then
					-- she asked me lately: today's push of a change tells her (and her question was answered with my D)
					S.sent[d.key] = { sig = sig, addr = d.addr, cover = true, since = S.sigAt }
				elseif send("push", d.key, d.addr, "D", dArgs(d.key, beaconArgs)) then
					S.sent[d.key] = { sig = sig, addr = d.addr }
					S.stats.pushes = S.stats.pushes + 1
				end
				sent = true
			end
		end
		if sent then S.roundAt = t end
	end
	-- the check
	if ring.size == 0 then
		S.checkAt = nil
	else
		if not S.checkAt then S.checkAt = t + ring.interval * (1 + (math.random() * 2 - 1) * K.JITTER) end
		if t >= S.checkAt and doCheck(t, ring) then
			S.checkAt = t + ring.interval * (1 + (math.random() * 2 - 1) * K.JITTER)
		end
	end
end

-- Hook 1 (Net.Beacons tickBeacon, every second): b is my beacon or nil; signature and beaconArgs are Net.Beacons' own.
function Mod.tick(b, signature, beaconArgs)
	if not W.RINGS_ON then return end
	local ok, err = pcall(step, b, signature, beaconArgs)
	if not ok then S.errors, S.lastError = S.errors + 1, tostring(err) end
end

-- How long the ring lets this row live since it was last heard: a number of seconds for a ring member, nil for anybody else
-- (then today's rule decides). The contract of the parts built on this one: a number replaces today's rule for that row.
function Mod.ttl(d)
	local ring = S.ring
	if not (S.online and ring and type(d) == "table" and d.key and ring.set[d.key]) then return nil end
	return ring.window
end

-- Hook 2 (Net.Beacons W.ExpireDrivers, first line): the whole expiry pass is done here, so the ring's say over a member's row
-- comes first and today's rule decides for everybody else. The rule below is a COPY of the two inline conditions of
-- W.ExpireDrivers (the listed drivers and the kept-aside ones); a test pins it to the addon's own on a grid of rows.
local function lives(d, t, NETK)
	local ttl = Mod.ttl(d)
	if ttl == nil then ttl = W.Mod("Net.RingRider").ttl(d) end -- (a told row's life is the rider's: 0 when nobody tracks it)
	if ttl then return t - (d.heard or 0) <= ttl end
	return not (t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER))
end

function Mod.expire()
	local B = base()
	local t, NETK, gone = B.now(), B.NETK, false
	for key, d in pairs(W.drivers) do
		if not lives(d, t, NETK) then
			W.drivers[key] = nil
			if W.FindLog then W.FindLog.Dropped(key) end
			gone = true
		end
	end
	for key, d in pairs(W.hiddenDrivers) do
		if not lives(d, t, NETK) then W.hiddenDrivers[key] = nil end
	end
	if gone then W.Fire("DRIVERS") end
	return gone
end

-- Hook 3 (Net.Rides, "No player named"): the game said our whisper to her bounced. The existing code drops her row.
function Mod.bounced(key, mine)
	if not W.RINGS_ON or not key then return end
	if mine then S.stats.bounces = S.stats.bounces + 1 end
	S.sent[key] = nil
	if S.ring and S.ring.set[key] then S.bounced[key] = true end
end

---------------------------------------------------------------------------
-- What others may ask
---------------------------------------------------------------------------

-- The rows of my ring members: { key, name, addr, place, state, price, at (her last first-hand word), ver }.
function Mod.members()
	local out = {}
	for i, d in ipairs(current().members) do
		out[i] = { key = d.key, name = d.name, addr = d.addr, place = d.dest, state = d.state, price = d.price, at = d.heard, ver = d.ver }
	end
	return out
end

function Mod.isMember(key)
	return current().set[key] ~= nil
end

-- My ring's place, or nil when the ring is "everybody" (or I am not an open driver).
function Mod.place()
	return current().place
end

function Mod.size()
	return current().size
end

-- The time of her last first-hand word (her own D), or nil: no row of hers.
function Mod.firstHand(key)
	local d = key and (W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key]))
	return d and not d.told and d.heard or nil
end

function Mod.stats()
	local ring = current()
	return { size = ring.size, pushes = S.stats.pushes, checks = S.stats.checks, bounces = S.stats.bounces,
		silent = S.stats.silent, errors = S.errors, window = ring.window }
end

-- Hook 4 (Net.Discovery gossipNames): the names of a K, first-hand only, freshest first, as many as the K allows.
function Mod.names(except)
	local B, D = base(), W.Mod("Net.Discovery")
	local t, me = B.now(), B.myKey()
	local NETK = B.NETK
	local list = {}
	local function add(key, name, at)
		if key ~= except and key ~= me and not W.IsHidden(key) and D.goodName(name) then
			list[#list + 1] = { key = key, name = D.goodName(name), at = at }
		end
	end
	for key, e in pairs(B.fb.direct) do -- the list must not grow all session (the hook skips the prune in gossipNames)
		if t - e.at > NETK.GOSSIP_FRESH then B.fb.direct[key] = nil end
	end
	local b = W.BeaconFor and W.BeaconFor(nil)
	if b then
		local ring = current()
		for _, d in ipairs(ring.members) do
			if W.SamePlace(d.dest, b.dest) and t - (d.heard or 0) <= ring.window then add(d.key, d.name, d.heard or 0) end
		end
	else
		for key, e in pairs(B.fb.direct) do
			if t - e.at <= K.NAMES_FRESH then add(key, e.name, e.at) end
		end
	end
	table.sort(list, function(a, c)
		if a.at ~= c.at then return a.at > c.at end
		return a.key < c.key
	end)
	local names, size = {}, #W.Encode("K")
	for _, e in ipairs(list) do
		if #names >= NETK.GOSSIP_NAMES or size + 1 + #e.name > NETK.MAX_BYTES then break end
		names[#names + 1] = e.name
		size = size + 1 + #e.name
	end
	return names
end
