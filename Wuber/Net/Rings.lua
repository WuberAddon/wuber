-- Module: Net.Rings
-- Purpose: Ring upkeep with today's messages. Open drivers at one place keep each other's state first-hand: each driver
--   tells her ring herself (her own D when she opens or changes, her own X when she closes, by whisper), asks ONE
--   ring member a plain Q every 20 seconds, and drops a member only on her own X, on her own whisper bouncing, or after
--   a whole check cycle of silence. Also the names in a K (first-hand only). Part of the rings build: all of it sits
--   behind W.RINGS_ON (Core.Base, off) and does nothing at load but define functions and its constants table.
-- API: Mod.on, Mod.tick, Mod.ttl, Mod.expire, Mod.bounced, Mod.hasRide, Mod.names, Mod.members, Mod.isMember, Mod.place, Mod.size,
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
--   module reads the result (W.drivers) at its next tick. The Q of the check carries the fields every whispered Q carries
--   (2.6.5: one builder for all of them, Net.Beacons qArgs, which qArgs here calls; a test pins that a check is byte for
--   byte an ordinary whispered Q).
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
--   5. Who hears first: today's push tells every rider in fb.riders (a Q within NETK.RIDER_KEEP) my D of a change and my X of a
--      close, newest first at the outbox's own pace (the 30-a-minute budget), so with many riders it can take minutes. A ring
--      member must hear a change first, because everybody else learns it from her. So the ring tells every target at once (a change
--      in the same tick, ahead of today's push) and takes her off fb.riders while the offer is on its way: today's push then has nobody
--      to tell twice. The row goes back (with its own time) a tick after the offer left, at once if she stops being a target or
--      leaves my record of her, and if the offer is lost (the budget tells each offer's maker what became of it: refused by the
--      outbox, cancelled, dropped) it goes back and the ring offers again; a refused offer leaves her on the list from the start.
--      A bounce of mine drops her taken row (she is not put back). A rider with a ride is held back by today's push and is
--      held back here (Mod.hasRide, a copy of that test; a
--      member of my group is NOT held back there, so not here). A target who joins later and was answered or pushed with this
--      signature (fb.replyAt, kept in S.told) is not told again.
--   6. The names of a K: an open driver passes on her ring members at her place heard first-hand inside the window, freshest first; any
--      other client passes the drivers it heard first-hand in the last K.NAMES_FRESH seconds. Never hearsay, never the
--      "seen in the last 24 hours" tail.
-- A line that is not here on purpose: nothing is printed, shown or saved.

local _, W = ...
local Mod = W.Module("Net.Rings", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	MIN_VER = "2.6.4",   -- the first release that turns the switch on (the maintainer's number to set)
	RING_MAX = 64,       -- the most targets of one round, and the most members of a ring (2.6.5: 64, was 40; measured at 30, 48 and 60 drivers)
	CHECK_EVERY = 60,    -- seconds between two checks (one Q to one member; 2.6.5: was 20, each check costs her an answer)
	CHECK_FAST = 30,     -- ... in a ring of more than FAST_ABOVE members (2.6.5: was 10)
	FAST_ABOVE = 30,
	JITTER = 0.2,        -- each interval is stretched or shrunk by up to this fraction
	SILENT_MIN = 150,    -- a member silent for the longer of this and SILENT_CYCLES worst-case check cycles is gone
	SILENT_CYCLES = 2,   -- one cycle is the longest wait for her next check (size x interval x (1 + JITTER)), one for a lost check
	TAKEN_MAX = 600,     -- a row taken off today's push list whose offer was never answered by the budget goes back after this long
	TABLES_VER = "2.6.5", -- (2.9.18) from this version on players read tables (Mod.namesKnown)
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
	sent = {},              -- key -> { sig, addr }: the target got my D of this signature
	ring = nil,             -- the ring as of the last tick: { members, set, targets, place, size, window, interval, rows }
	ringAt = nil,
	checkAt = nil,          -- when the next check is due
	taken = {},             -- key -> { row, at, outcome, token, kind }: her row taken off today's push list while my offer is on its way
	told = {},              -- key -> the last time today's push or answer told her (fb.replyAt is forgotten after a minute; this is not)
	sig = nil, sigAt = nil, -- my beacon's signature and when I first saw it
	lastAt = {},            -- key -> her last first-hand word, as of the last tick (for telling silence from an X)
	bounced = {},           -- key -> true: she bounced and has not been counted gone yet
	errors = 0, lastError = nil,
	stats = { pushes = 0, checks = 0, bounces = 0, silent = 0 },
}

local EMPTY = { members = {}, set = {}, targets = {}, tset = {}, place = nil, size = 0, window = K.SILENT_MIN, interval = K.CHECK_EVERY, rows = {} }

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

local orderMe, orderFn
local function byOrder(me)
	if orderMe ~= me then
		orderMe = me
		orderFn = function(a, b)
			local ha, hb = pairHash(me, a.key), pairHash(me, b.key)
			if ha ~= hb then return ha < hb end
			return a.key < b.key
		end
	end
	return orderFn
end

local function interval(size)
	return size > K.FAST_ABOVE and K.CHECK_FAST or K.CHECK_EVERY
end

local function wipeArr(t)
	for i = #t, 1, -1 do t[i] = nil end
end
local function wipeMap(t)
	for k in pairs(t) do t[k] = nil end
end

local scratchUpdated, scratchOlds, scratchFiltered = {}, {}, {}
local ringBuf = { members = {}, set = {}, targets = {}, tset = {}, place = nil, size = 0, window = K.SILENT_MIN, interval = K.CHECK_EVERY, rows = {} }

-- The ring and the targets of this second. b: my beacon (nil: not an open driver).
local function compute(b)
	local B = base()
	local t, me = B.now(), B.myKey()
	S.ringAt = t
	local prevWindow = S.ring and S.ring.window or K.SILENT_MIN
	local ring = EMPTY
	if b then
		local updated, olds = scratchUpdated, scratchOlds
		local all, set, targets, tset = ringBuf.rows, ringBuf.set, ringBuf.targets, ringBuf.tset
		wipeArr(updated)
		wipeArr(olds)
		wipeMap(all)
		wipeMap(set)
		wipeArr(targets)
		wipeMap(tset)
		local mine = b.dest
		local offlineUntil, chanHeard = B.fb.offlineUntil, B.fb.chanHeard
		for key, d in pairs(W.drivers) do
			local off = offlineUntil[key]
			if not (off and t < off) and not d.told and d.key and d.key ~= me and d.addr then
				all[d.key] = d
				if d.ver and W.VerAtLeast(d.ver, K.MIN_VER) then
					updated[#updated + 1] = d
				elseif W.SamePlace(d.dest, mine) then
					local heardOn = chanHeard[d.key]
					if not (heardOn and t - heardOn < B.NETK.CHANNEL_FRESH) then olds[#olds + 1] = d end
				end
			end
		end
		if W.hiddenDrivers then
			for key, d in pairs(W.hiddenDrivers) do
				if not W.drivers[key] then
					local off = offlineUntil[key]
					if not (off and t < off) and not d.told and d.key and d.key ~= me and d.addr then
						all[d.key] = d
						if d.ver and W.VerAtLeast(d.ver, K.MIN_VER) then
							updated[#updated + 1] = d
						elseif W.SamePlace(d.dest, mine) then
							local heardOn = chanHeard[d.key]
							if not (heardOn and t - heardOn < B.NETK.CHANNEL_FRESH) then olds[#olds + 1] = d end
						end
					end
				end
			end
		end
		local order = byOrder(me)
		local members, place = updated, nil
		if #updated >= K.RING_MAX then
			members = scratchFiltered
			wipeArr(members)
			for i = 1, #updated do
				local d = updated[i]
				if W.SamePlace(d.dest, mine) then members[#members + 1] = d end
			end
			place = mine
		end
		if #members > 1 then table.sort(members, order) end
		while #members > K.RING_MAX do members[#members] = nil end
		local outMembers = ringBuf.members
		wipeArr(outMembers)
		for i = 1, #members do
			local d = members[i]
			outMembers[i] = d
			set[d.key] = d
			targets[#targets + 1] = d
		end
		if #olds > 1 then table.sort(olds, order) end
		for i = 1, #olds do
			if #targets >= K.RING_MAX then break end
			targets[#targets + 1] = olds[i]
		end
		for i = 1, #targets do tset[targets[i].key] = true end
		local size = #outMembers
		local iv = interval(size)
		ringBuf.place = place
		ringBuf.size = size
		ringBuf.interval = iv
		ringBuf.window = math.max(K.SILENT_MIN, math.ceil(K.SILENT_CYCLES * size * iv * (1 + K.JITTER)))
		ring = ringBuf
	end
	-- members that went: a bounce is counted at the hook; the rest left by her X or by silence
	for key, at in pairs(S.lastAt) do
		if not ring.set[key] then
			S.lastAt[key] = nil
			local row = W.drivers[key] or (W.hiddenDrivers and W.hiddenDrivers[key])
			if not row and not S.bounced[key] and t - at >= prevWindow - 3 then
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

-- done(outcome), optional: told what became of the offer ("sent", "refused", "cancelled", "replaced", "dropped"; the budget says it).
local function send(class, key, addr, kind, argsFn, done)
	local rb = W.Mod("Net.RingBudget")
	if rb and type(rb.offer) == "function" then
		return rb.offer(class, key, addr, kind, argsFn, done) ~= false
	end
	local args = argsFn()
	if args == nil then
		if done then done("cancelled") end
		return false
	end
	local sentOk = W.Mod("Net.Transport").whisperKind(addr, kind, unpack(args)) ~= false
	if done then done(sentOk and "sent" or "refused") end
	return sentOk
end

-- My D as it is when it goes (what the whisper path of today sends: the fields of beaconArgs for the beacon this
-- target may see); nil (nothing goes) when I have closed meanwhile.
local function dArgs(key, beaconArgs)
	return function()
		local nb = W.BeaconFor(key)
		if not nb then return nil end
		return { beaconArgs(nb, key) }
	end
end

-- My X as it is when it goes: nothing goes when I have opened again meanwhile.
local function xArgs()
	return function()
		if W.BeaconFor(nil) then return nil end
		return {}
	end
end

-- The fields of a whispered Q: the one builder every question of the addon uses (Net.Beacons qArgs: fields 1 to 3, 4 to 6
-- empty, 7 the version), so a check stays byte for byte an ordinary question.
local function qArgs()
	return W.Mod("Net.Beacons").qArgs()
end
Mod.qArgs = qArgs

---------------------------------------------------------------------------
-- The upkeep
---------------------------------------------------------------------------

-- Whether a rider has a ride with me: the test today's push uses to hold back a rider's D or X (Net.Beacons askerBooked: a ride
-- asked for, paid or done lately, or one I accepted; NOT my group, which W.RiderBooked also counts). It is a copy, because the
-- local function cannot be handed over by a one-line hook; a test pins it to W.RiderBooked for riders outside my group.
local function hasRide(key)
	local B = base()
	local at = B.fb.booked[key]
	if at and B.now() - at < B.NETK.BOOKED_FOR then return true end
	for _, r in ipairs(W.incoming or {}) do
		if r.buyerKey == key and r.state == "accepted" then return true end
	end
	return false
end
Mod.hasRide = hasRide

-- Today's push tells every rider in fb.riders my D of a change (and my X) at its own pace, newest first. A ring member must hear
-- it first, so the ring tells her at once and takes her off that list: the push then has nobody to tell twice. A rider whom
-- today's push holds back (a ride with me) is held back here too. Returns whether the ring may tell her.
local function mayTell(key)
	local e = S.taken[key]
	local row = base().fb.riders[key] or (e and e.row)
	return not (row and hasRide(key))
end

-- Her row goes back on today's push list (with its own time), unless she has asked again meanwhile, it has aged out, or her
-- whisper bounced (the list is for people who can be reached).
local function putBack(key)
	local e = S.taken[key]
	S.taken[key] = nil
	if not e then return end
	local B = base()
	local off, t = B.fb.offlineUntil[key], B.now()
	if off and t < off then return end
	if not B.fb.riders[key] and t - e.row.at <= B.NETK.RIDER_KEEP then B.fb.riders[key] = e.row end
end

-- The offer of my D or X to a target. If she is on today's push list, she is taken off it while my offer is on its way (the
-- push then has nobody to tell twice) and put back by restoreTaken; if the offer is refused she stays on it.
local function sendFirst(class, key, addr, kind, argsFn)
	local B = base()
	local fb = B.fb
	local e, row = S.taken[key], fb.riders[key]
	if row then fb.riders[key] = nil end
	local token = {}
	if row or e then
		e = e or {}
		e.row, e.at, e.outcome, e.token, e.kind = row or e.row, B.now(), nil, token, kind
		S.taken[key] = e
	end
	local lost = false
	local ok = send(class, key, addr, kind, argsFn, function(outcome)
		local c = S.taken[key]
		if c and c.token == token then c.outcome = outcome end -- (an older offer that was replaced says nothing)
		if kind == "D" and outcome ~= "sent" and outcome ~= "replaced" then
			lost = true
			local s = S.sent[key]
			if s and s.token == token then S.sent[key] = nil end
		end
	end)
	if not ok then putBack(key) end
	return ok and not lost, token
end

-- Every tick: the rows taken off today's push list go back once my offer has left (today's push of that change has run by
-- then, so it will not tell her twice, and her later news is today's push's again), or at once when she is no longer in what
-- I told (she left my targets, or my record of her), or when the offer was lost: the budget said "refused", "cancelled" or
-- "dropped" for exactly this offer. A lost D is offered again by the round.
local function restoreTaken(t, ring)
	for key, e in pairs(S.taken) do
		local o = e.outcome
		if o == "sent" then
			putBack(key)
		elseif o then
			putBack(key)
			if e.kind == "D" then S.sent[key] = nil end
		elseif e.kind == "D" and not (S.online and S.sent[key] and ring.tset[key]) then
			putBack(key)
		elseif t - e.at > K.TAKEN_MAX then
			putBack(key)
		end
	end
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
	for key, s in pairs(S.sent) do
		if mayTell(key) and sendFirst("close", key, s.addr, "X", xArgs()) then S.stats.pushes = S.stats.pushes + 1 end
	end
	S.sent, S.told, S.checkAt, S.sig, S.sigAt = {}, {}, nil, nil, nil
	compute(nil)
end

-- fb.replyAt (when today's push or answer last told her) is forgotten after a minute; what it says about my targets is kept here.
local function noteTold(ring)
	local fb = base().fb
	for _, d in ipairs(ring.targets) do
		local at = fb.replyAt[d.key]
		if at and at > (S.told[d.key] or 0) then S.told[d.key] = at end
	end
end

local function step(b, signature, beaconArgs)
	local t = base().now()
	restoreTaken(t, S.ring or EMPTY)
	if not b then
		if S.online then closeAll() end
		if not S.online and S.ring ~= EMPTY then compute(nil) end
		return
	end
	local opening = false
	if not S.online then
		S.online, S.sent, S.told = true, {}, {}
		local rb = W.Mod("Net.RingBudget")
		if rb and type(rb.opened) == "function" then rb.opened() end
		opening = true
	end
	local ring = compute(b)
	if opening and ring.size == 0 and W.WhisperRound then
		-- her ring starts from the drivers she knows: when she opens knowing no ring member first-hand, one round to her
		-- favourites and seen drivers (Net.RingRider.openRound). A closed window asks almost nobody with the switch on, so
		-- without it a new driver would wait for the next 5-minute round to know anybody first-hand.
		local rr = W.Mod("Net.RingRider")
		if rr and type(rr.openRound) == "function" then rr.openRound() end
		pcall(W.WhisperRound, "full")
	end
	-- tell the targets who do not yet hold my D of this signature: all of them after a change, the new ones at any time
	-- (a change of my queue alone is not news to my ring: no member needs it, and every ride request would otherwise cost a D to each of
	-- up to 40 targets. The queue is left out of the signature here only; today's push keeps its own, and my next D carries the queue as it is)
	local queue = b.queue
	b.queue = nil
	local okSig, sig = pcall(signature, b)
	b.queue = queue
	if not okSig then error(sig, 0) end
	local changed = sig ~= S.sig
	if changed then S.sig, S.sigAt = sig, t end
	noteTold(ring)
	-- (a change is told at once, not at the next round: today's push of it runs right after this tick and would otherwise
	-- tell the members who asked before the ring does)
	if changed or t - S.roundAt >= base().NETK.BEACON_GAP then
		local sent = false
		local fb = base().fb
		for _, d in ipairs(ring.targets) do
			local s = S.sent[d.key]
			local off = fb.offlineUntil[d.key]
			if (not s or s.sig ~= sig) and not (off and t < off) then
				local told = S.told[d.key]
				if told and told > S.sigAt then
					-- a question of hers was answered with my D of this signature (or today's push told her) after the change
					S.sent[d.key] = { sig = sig, addr = d.addr }
				elseif mayTell(d.key) then
					local ok, token = sendFirst("push", d.key, d.addr, "D", dArgs(d.key, beaconArgs))
					if ok then
						S.sent[d.key] = { sig = sig, addr = d.addr, token = token }
						S.stats.pushes = S.stats.pushes + 1
					end
					sent = true
				end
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

-- (2.9.18, Net.Discovery maybeGossip) Whether names (K) would tell key nothing: a player of 2.6.5 or newer reads the drivers on
-- the channel and in tables. That is an open driver whose own last D says that they hear others on the channel (field 14), and,
-- while I am an open driver myself, whoever asks me and says so (field 1).
function Mod.namesKnown(key, kind, f)
	local B, ver, hears = W.Mod("Net.Beacons"), nil, nil
	if kind == "Q" then
		if type(f) ~= "table" or B.beaconFor(nil) == nil then return false end
		ver, hears = f[7], f[1]
	else
		local d, last = W.drivers[key], base().fb.lastBeacon[key]
		if not d or d.told or not last then return false end
		ver, hears = d.ver, last.hears
	end
	return hears == "1" and type(ver) == "string" and W.VerAtLeast(W.Clean(ver, 12), K.TABLES_VER) == true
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
	local scale = W.Mod("Net.ChannelScale") -- (2.6.5: a row last heard on a name of the walk lives 11 minutes)
	if scale.lives and scale.lives(d, t) then return true end
	return not (t - (d.heard or 0) > NETK.DRIVER_TTL and (d.whisperAt == nil or t - d.whisperAt > NETK.DRIVER_TTL_WHISPER))
end

-- (2.9.20, Net.Discovery keepAlive) Whether this row is gone at time t when nothing more is heard of the driver until then.
function Mod.lapsed(d, t) return not lives(d, t, base().NETK) end

function Mod.expire()
	local B = base()
	local t, NETK, gone = B.now(), B.NETK, false
	local keepFar = W.Mod("Net.RingTurn").keepFar -- (2.9.20)
	for key, d in pairs(W.drivers) do
		if not lives(d, t, NETK) and not (keepFar and keepFar(d, t)) then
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
	if mine then
		S.stats.bounces = S.stats.bounces + 1
		S.taken[key] = nil -- (the existing code clears her from today's push list: she is not put back)
	end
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
		out[i] = { key = d.key, name = d.name, addr = d.addr, place = d.dest, state = d.saidState or d.state, price = d.price, at = d.heard, ver = d.ver }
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
	local t, me, rs = B.now(), B.myKey(), type(W.RulesetSure) == "function" and W.RulesetSure() or nil -- (never a guess)
	if rs == "" then rs = nil end
	local NETK = B.NETK
	local list = {}
	local function add(key, name, at, drs)
		if key ~= except and key ~= me and not W.IsHidden(key) and D.goodName(name)
			and not (rs and drs and drs ~= "" and drs ~= rs) then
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
			if W.SamePlace(d.dest, b.dest) and t - (d.heard or 0) <= ring.window then add(d.key, d.name, d.heard or 0, d.ruleset) end
		end
	else
		for key, e in pairs(B.fb.direct) do
			if t - e.at <= K.NAMES_FRESH then add(key, e.name, e.at, e.ruleset) end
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
