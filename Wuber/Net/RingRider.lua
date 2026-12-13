-- Module: Net.RingRider
-- Purpose: The rider side of the rings build. Section A (switch W.RINGS_ON alone, today's messages only): who is asked first
--   in a whisper round (seen names in a fresh random order, founders and built-in names last), the back-off after rounds
--   that nobody answers, and the short random wait before the first question when the window opens. Section B (both
--   switches): one lighthouse for the place the rider wants, its list kept by a renewal each minute, a second opinion from
--   another driver, and the rows she is told, which sit in W.drivers and look like any other row. Section C (2.6.5, ask in
--   turn): with the packed list and Net.RingList K.TURN_ON on, the rider asks one open driver for her table at a time instead
--   of keeping a home (its own header, below, has the rules).
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off; section B also W.RINGS_LISTS_ON) and does
--   nothing at load but define functions and its constants table.
-- API: Mod.on, Mod.tier, Mod.hold, Mod.stats, Mod.reset; section C: Mod.turnOn, Mod.turnStats; section B: Mod.listsOn, Mod.want, Mod.home, Mod.told; for the
--   hooks and Net.RingList: Mod.tick, Mod.skip, Mod.ttl, Mod.firstHand, Mod.heardM
-- Internals: K (the constants table), S (section A state), L (section B state), judge, track; section B: pickHome, ask,
--   advanceHome, loseHome, failHome, addTold, applyRows, secondOpinion, expireTold, step
-- Uses: Core.Base; at call time Net.Base (fb, NETK, now), Net.Discovery (round), Net.Rings (qArgs, K.MIN_VER),
--   Net.RingList (the codec), Net.RingBudget (offer), W.After; optional: Net.RingTrust (listsOk, toldRow, audit,
--   goneSaid), UI.Kit (the rider list's place filter, read only)
-- Later: (nothing)
-- Events: none; section A starts one-shot timers only from the two hooks in Net.Discovery while the switch is on; section B
--   runs on the one-second beacon clock (a hook in Net.Beacons) and has no timer of its own
-- Standalone: no
-- Test: tests/net/rings_rider_test.lua
-- From: new in Wuber 2.6.4
--
-- How it reaches the addon: two hook lines in W.WhisperRound (Net/Discovery.lua).
--   1. right after the round's time is recorded:  Mod.hold(scope, force, t)  -> true means "this round must wait"
--      (the function then returns 0). It also defers the first round after the window opens by 0.1 to 1.0 s, and it
--      starts the bookkeeping that judges the round 8 s after its last question.
--   2. right after the local tier function is defined:  tier = Mod.tier(tier, t)  -> the order of who is asked first.
-- A round FAILS when none of the drivers it asked answered with their own D within K.Q_TIMEOUT of its last question and
-- no driver is listed. After K.FAILS failed rounds in a row the next rounds wait 30, 60, then 120 s (each moved by a
-- random fifth) counted from the start of the last failed round; one answer from any driver (or a listed driver heard
-- later) resets it. A forced round ("Ping drivers", the silent-channel round) is never held back or delayed, and
-- neither is a "confirm" round (names a peer passed on in a K).
--
-- Section B, the hooks it adds (one line each, all "-- rings"):
--   3. Net.Discovery, first line of the round's consider step:  Mod.skip(e, scope, force, list)  -> true: this driver is not asked
--      by the open-window round, because the rider has one lighthouse (favourites, names to confirm and older-version drivers
--      are still asked).
--   4. Net.Beacons tickBeacon:  Mod.tick()  -> the one-second clock of section B.
--   5. Net.Beacons driverTTL:  Mod.ttl(d)  -> a told row does not expire by today's time-to-live (this module drops it).
--   6. Net.Beacons heardBeacon, after the old row is found:  Mod.firstHand(old)  -> a driver's own D makes her row first-hand.
-- The wanted place: Mod.want(place) sets it (tests and the many-clients harness). In real play it is read, once a second
--   and only while the window is open, from the place filter of the rider list (the state table of UI.Kit, never written):
--   the place the rider typed. The simple "Where to?" screen asks for every place (""): its tiles show several places at
--   once. No place, no lists: the rounds run as in section A.
-- "Where to?" offers first-hand drivers only (a told row cannot be booked): while it shows a tile with no driver, or no open
--   driver at all, and the home has told her of open drivers, one or two of them get a plain Q (whereAsk); her own D makes
--   her row first-hand. A told driver who does not answer stays hearsay.
-- The wire: Q with fields 4-6 (Net.RingList.qFields) through the outbox budget, M f / c / s read through Mod.heardM, which
--   Net.RingList calls (it has already cleaned them). 2.6.5: a list or second-opinion question may carry field 7, my version
--   (Net.RingList.verFor), and the answer may then be the packed list (kind Z), which Net.RingList reads into the same table. An M is taken only from the driver this module asked (its own record,
--   L.asked) and, for c, only while her subscription runs (150 s after the last renewal).

local _, W = ...
local Mod = W.Module("Net.RingRider", { "Core.Base" })

-- The one table of tunable numbers of this module.
local K = {
	Q_TIMEOUT = 8,                 -- seconds after the last question of a round in which a driver may answer it
	FAILS = 3,                     -- failed rounds in a row before the next ones are held back
	WAITS = { 30, 60, 120 },       -- the wait before the next round after the 3rd, 4th, 5th (and later) failed round
	SPREAD = 0.2,                  -- every wait is moved by up to this fraction, either way
	OPEN_DELAY_MIN = 0.1,          -- the first round after the window opens waits this long ...
	OPEN_DELAY_MAX = 1.0,          -- ... to this
	ANSWERED_FOR = 300,            -- a driver who answered this lately is asked first, as today
	ROUNDS_KEPT = 20,              -- starts of rounds kept for Mod.stats
	-- section B
	HOME_WAIT = 20,                -- seconds a list question waits for the home's answer (2.6.5: was Q_TIMEOUT, 8; a busy driver's answer waits
	                               -- behind her 30 a minute, and a rider who gave up asked the next driver too)
	RETRY_SAME = 300,              -- a driver who refused or timed out is not tried again for this long
	FIRST_CODES = 29,              -- codes in the first question to a home: never a full field (30), or the driver would trust her own record of what she told us
	RENEW = 200,                   -- a renewal of the list question this often (moved by up to a tenth): each one costs the home a whisper
	                               -- (2.6.5: was 100. A 2.6.4 home keeps a subscription 150 s: past it the renewal subscribes again and
	                               -- gets only the rows its codes lack; a 2.6.5 home keeps it 260 s)
	RENEW_SPREAD = 0.1,
	RENEW_SHORT = 100,             -- a home that dropped my subscription (a 2.6.4 lighthouse keeps it 150 s) is renewed this often (a lighthouse that took me anew
	                               -- answers with an f; a renewal of a live subscription is answered with a c or nothing: no new field, only timing)
	RESYNC_WAIT = 12,              -- ... and asked once with no codes this long after (the lighthouse answers one sender once in 10 s)
	RESYNC_JUDGE = 90,             -- ... the rows she gave first-hand before and no answer said again by then lose her vouch
	SECOND_MIN = 20,               -- the second opinion is asked this long ...
	SECOND_WINDOW = 3,             -- the second opinion may come in two M: judged this long after the first
	SECOND_MAX = 30,               -- ... to this after the first list of a new home
	SECOND_FAR = true,             -- 2.6.5: a rider of every place asks a driver at another place than her home's, judged only on what each can know
	FAR_MIN = 2,                   -- ... this soon after the home's first list
	FAR_MAX = 5,                   -- ... to this
	SOLE_KEEP = 20,                -- a row only the home vouches for, and the second driver does not know, lives this long (2.6.5: was 150)
	REHOME_DROP = true,            -- a home the second opinion caught: the rows only she vouches for go at once (not TOLD_KEEP later)
	SELF_AUDIT = true,             -- no second opinion to be had: some of the home's rows are checked by my own plain question (Net.RingTrust.selfAudit)
	SELF_CHECKS = 4,               -- ... at most this many, names this client has not seen first, once a session per driver
	SELF_FRESH = 60,               -- ... only rows she gave as heard this recently (an honest home's older rows may be drivers who just left)
	TOLD_KEEP = 150,               -- rows told by a home or second driver who is gone live this long
	TOLD_TTL = 86400,              -- what the time-to-live hook answers for a told row (this module decides, not the clock)
	TOLD_MAX = 60,                 -- told rows held at most
	OLD_GAP = 30,                  -- an older-version driver is asked by the rounds at most this often
	ASKED_KEEP = 260,              -- an M is taken this long after the question it answers (a c: while the subscription runs; above RENEW)
	SEND_WAIT = 30,                -- a question that the outbox has not sent after this long counts as failed
	TRY_GAP = 1,                   -- seconds between two searches for a home
	OLD_SCAN = 5,                  -- seconds between two looks for older-version drivers in the list
	BURST_WAIT = 30,               -- with lists on the window-opening burst waits this long for a home before it goes (2.6.5: was 12)
	M_WAIT = 20,                   -- a ring-capable driver who answered a first list question with her D alone: her M may still come this long after the question; then she did not take me
	WHERE_MAX = 2,                 -- "Where to?": told open drivers asked with a plain Q at most this many ...
	WHERE_EVERY = 30,              -- ... in this many seconds
	WHERE_GAP = 300,               -- and each of them at most once in this long
	SYNC_RENEW = 12,               -- 2.6.5, the code list: a home whose codes I could not read is asked again this soon (she answers one sender once in 10 s)
	SYNC_TABS = 6,                 -- ... and my tables are kept for this many lighthouses (the one used longest ago goes first)
	-- the closed window (section A and B: the switch alone)
	CLOSED_GAP = 600,              -- with the window closed only favourites and seen drivers last at a watched place are asked, one question in this long
	-- 2.6.5, ask in turn (section C; on while Net.RingList K.TURN_ON and the packed list are, and my questions say a version)
	POLL = 30,                     -- one table question to one open driver this often while the window is open (the one pace constant)
	POLL_SPREAD = 0.1,             -- ... each wait moved by up to this fraction, either way
	OPEN_ASK = 2,                  -- drivers asked at once when the window opens (the freshest she knows) ...
	OPEN_THIRD = 5,                -- ... and a third this long after, when neither has answered
	OPEN_SKIP = 45,                -- the opening never asks a driver asked this recently (drivers answer one question per rider in 45 s)
	FAILOVER = 12,                 -- a table question with no answer this long after it left (or one that bounced): another driver at once
	TURN_KEEP = 60,                -- a table is read this long after the question it answers
	ROW_LIFE = 150,                -- a table row lives this long after the last table that carried it, unless the driver speaks herself
	SOLE_BAN = 600,                -- a row only one driver told, whose owner never answered herself within ROW_LIFE: not taken from that teller again this long
	TABLE_ROWS = 12,               -- rows read from one table
	HINT_FRESH = 600,              -- the name a table question carries: an open driver I heard myself this recently
	BURST_TURN = 12,               -- the old window-opening burst (every known driver) waits this long for a first table
	AUDIT_AFTER = 10,              -- turns: the rider's own checks of a table's rows wait this long after the window opens ...
	AUDIT_GAP = 4,                 -- ... and start one driver's checks per this many seconds (Net.RingTrust's own check pace)
	UNKNOWN_EVERY = 4,             -- turns: every this many-th turn asks a name of unknown version (saved list, to confirm) ...
	UNKNOWN_GAP = 300,             -- ... by a plain question, each at most once in this long (an older driver no table names)
	SOLE_WAIT = 12,                -- turns: the rider's own checks look only at rows one driver alone has given this long
	POLL_EMPTY = 10,               -- turns: while no driver at all is listed, a turn every this many seconds instead of K.POLL
	UNKNOWN_STEP = 15,             -- turns: after a look's first K.UNKNOWN_AFTER s, a name of my saved list seen in the last ...
	UNKNOWN_FRESH = 3600,          -- ... this many seconds and not heard yet is asked every this many (K.UNKNOWN_STEP) seconds ...
	UNKNOWN_AFTER = 10,            -- ... (an older driver no table names is found this way; none left: nothing sent)
	CONFIRM_STEP = 6,              -- turns: ... and a name another player named to me (to confirm) every this many seconds
	UNKNOWN_ROUND = 120,           -- turns: a name of unknown version the rounds asked and that stayed silent waits this long
}
Mod.K = K

-- The state of this session (nothing is saved).
local S = {
	fails = 0,        -- failed rounds in a row
	nextAt = 0,       -- no round before this time (0: none)
	lastFailAt = nil, -- when the last failed round started
	held = 0,         -- rounds held back
	deferred = 0,     -- rounds deferred at the window opening
	rounds = 0,       -- rounds judged
	failed = 0,       -- rounds that failed
	starts = {},      -- when the latest rounds started
	replaying = false,
	silentSeen = nil, autoAt = nil, -- the silent-channel round: which ping it answered, and when it started
}

local function base() return W.Mod("Net.Base") end

local function uiShown()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- True only when this build carries the rings switch and it is on. The one question every ring hook asks.
function Mod.on()
	return W.RINGS_ON == true
end

-- Forgets the back-off (a session starts without one; tests start from a clean slate).
function Mod.reset()
	S.fails, S.nextAt, S.lastFailAt = 0, 0, nil
end

-- What this module has done: failures in a row, the time before which no round goes, rounds held back and deferred.
function Mod.stats()
	local starts = {}
	for i, v in ipairs(S.starts) do starts[i] = v end
	return { fails = S.fails, nextAt = S.nextAt, backingOff = S.nextAt > base().now(), held = S.held, deferred = S.deferred,
		rounds = S.rounds, failed = S.failed, starts = starts, lists = Mod.listStats and Mod.listStats() or nil }
end

---------------------------------------------------------------------------
-- Who is asked first
---------------------------------------------------------------------------

-- Wraps the round's tier function (lower is asked first): favourites 1, then the community's members and drivers who
-- answered lately 2, then seen drivers 3.001 to 3.991 in a fresh random order (one key per name, new each round), then
-- today's order for the rest (names to confirm 4, contacts 5, the Helper file 6, built-in names 7), founders last 8.
function Mod.tier(today, t)
	local fb = base().fb
	local key = {}
	return function(e)
		if e.fav then return 1 end
		if e.founder then return 8 end
		if e.club then return 2 end
		local a = fb.answeredAt[e.key]
		if a and t - a < K.ANSWERED_FOR then return 2 end
		local n = today(e)
		if n == 3 then
			local r = key[e.key]
			if not r then
				r = math.random()
				key[e.key] = r
			end
			return 3.001 + r * 0.99
		end
		return n
	end
end

---------------------------------------------------------------------------
-- Back-off and the delay at the window opening
---------------------------------------------------------------------------

local function spread(seconds)
	return seconds * (1 + (math.random() * 2 - 1) * K.SPREAD)
end

-- Has a driver answered (or been heard) since the last failed round started? Then the back-off is over.
local function answeredSince(at)
	local fb = base().fb
	for _, a in pairs(fb.answeredAt) do
		if a > at then return true end
	end
	for _, d in pairs(W.drivers) do
		if (d.heard or 0) > at and not d.told then return true end -- (a told row's time is not an answer)
	end
	return false
end

-- The verdict on one round, 8 s after its last question.
local function judge(cur)
	local fb = base().fb
	S.rounds = S.rounds + 1
	local answered = false
	for _, d in pairs(W.drivers) do
		if not d.told then answered = true break end -- (a driver is listed: first-hand rows only; hearsay is no answer)
	end
	for _, key in ipairs(cur.asked) do
		local a = fb.answeredAt[key]
		if a and a >= cur.at then answered = true end
	end
	if answered then
		S.fails, S.nextAt, S.lastFailAt = 0, 0, nil
		return
	end
	S.failed = S.failed + 1
	S.fails = S.fails + 1
	S.lastFailAt = cur.at
	if S.fails >= K.FAILS then
		local wait = K.WAITS[math.min(S.fails - K.FAILS + 1, #K.WAITS)]
		S.nextAt = math.max(cur.at + spread(wait), base().now())
	end
end

-- Notes who the round asked (in the moment after it was planned) and judges it when its last question is 8 s old.
local function track(t)
	S.starts[#S.starts + 1] = t
	while #S.starts > K.ROUNDS_KEPT do table.remove(S.starts, 1) end
	W.After(0.05, function()
		local fb, NETK = base().fb, base().NETK
		local asked = {}
		for key, q in pairs(fb.qAt) do
			if q == t then asked[#asked + 1] = key end
		end
		if #asked == 0 then return end
		local cur = { at = t, asked = asked }
		W.After((#asked - 1) * NETK.ROUND_STEP + 0.3 + K.Q_TIMEOUT, function() judge(cur) end)
	end)
end

-- The hook in W.WhisperRound, after the round's time is recorded. True: this round must wait (the caller returns 0). opening: the
-- other team's window-opening burst; it is delayed like any first round of an opening window and then goes out with opening intact.
function Mod.hold(scope, force, t, opening)
	if not Mod.on() then return false end
	local Disc = W.Mod("Net.Discovery")
	local round = Disc.round
	-- the silent-channel round (once a session, the tick starts it as a forced round) is the rider's own business, not a
	-- "Ping drivers" press: the home's rule applies to it
	S.autoAt = nil
	if force and round and round.silentPingAt ~= nil and round.silentPingAt ~= S.silentSeen then
		S.silentSeen = round.silentPingAt
		S.autoAt = t
	end
	if force then
		-- "Ping drivers" and the silent-channel round always go; they are judged like any round
		track(t)
		return false
	end
	-- the window-opening burst (every known driver at once): with lists on it waits for a home (her last home is asked first);
	-- only if none answers within K.BURST_WAIT does it go (step releases it)
	if opening and not S.burstGo and Mod.listsOn() and uiShown() and not (W.BeaconFor and W.BeaconFor(nil)) and Mod.burstWaits() then
		S.burstAt = t
		return true
	end
	-- the login round of a closed window (the first round of the session that is not forced, the window not open): the
	-- closed-window rule applies to it (Mod.skip); rounds run by hand later are not that round
	if scope == "full" and not S.loginSeen and not uiShown() then
		S.loginSeen, S.loginRound = true, t
	elseif scope == "full" then
		S.loginSeen = true
	end
	if scope == "confirm" then return false end -- names a peer passed on: asked at once, not judged
	if S.fails > 0 and S.lastFailAt and answeredSince(S.lastFailAt) then
		S.fails, S.nextAt, S.lastFailAt = 0, 0, nil
	end
	if t < S.nextAt then
		S.held = S.held + 1
		-- the next try comes at the end of the wait, never sooner than today's cadence would bring it
		local NETK = base().NETK
		if round and scope == "full" then round.lastFull = math.max(t, S.nextAt - NETK.OPEN_EVERY)
		elseif round and scope == "core" then round.lastCore = math.max(t, S.nextAt - NETK.CLOSED_EVERY) end
		return true
	end
	-- the window has just opened (the tick has not noted it yet): a crowd opening together does not fire in one instant
	if scope == "full" and not S.replaying and round and not round.shown and uiShown() then
		S.deferred = S.deferred + 1
		W.After(K.OPEN_DELAY_MIN + math.random() * (K.OPEN_DELAY_MAX - K.OPEN_DELAY_MIN), function()
			if not uiShown() then return end
			S.replaying = true
			pcall(W.WhisperRound, scope, force, opening) -- (the window-opening burst goes out as it is: only its start is delayed)
			S.replaying = false
		end)
		return true
	end
	track(t)
	return false
end

---------------------------------------------------------------------------
-- Section B: one lighthouse, the list, the rows told by somebody (both switches)
---------------------------------------------------------------------------

-- The state of section B (nothing is saved, nothing is shown).
local L = {
	explicit = nil, useExplicit = false, -- Mod.want
	home = nil,       -- { key, name, addr, place, state "asking" | "home", ask = { stagedAt, sentAt, got } or nil, renewAt, secondAt, secondDone, secondKey, firstSeen }
	second = nil,     -- { key, stagedAt, sentAt, done }: the one second opinion of this home
	tried = {},       -- key -> until: refused, timed out or too old in this search
	fails = 0, nextAt = 0, lastTry = -1000,
	asked = {},       -- key -> { what "l" | "s", at, place }: the questions of mine that an M may answer
	told = {},        -- key -> { vouchers = { key -> time }, soleSince }
	lost = {},        -- key -> when that informant stopped being my home or second opinion
	old = {}, oldAsked = {}, oldScan = 0, -- older-version drivers seen this session, and when a round last asked them
	selfAudited = {}, -- key -> true: homes whose rows I checked myself this session
	whereAt = -1000, whereAsked = {}, -- "Where to?": when told drivers were last asked, and when each was
	sync = {},        -- (2.6.5, the code list) key -> { tok, last, tab, at }: my token for a lighthouse, the number of her last I that I read, and the table
	changed = false,
	st = { l = 0, s = 0, failures = 0, rehomed = 0, homes = 0, ignored = 0, refused = 0, replaced = 0, toldTotal = 0,
		lapsed = 0, lists = { f = 0, c = 0, s = 0 }, dropped = { g = 0, sole = 0, keep = 0, hidden = 0, open = 0, rehome = 0 }, errors = 0, notTaken = 0, whereQ = 0, farChecks = 0,
		syncBreaks = 0, syncUnread = 0, syncRead = 0 },
	lastError = nil,
}

local function now() return base().now() end
local function listCodec() return W.Mod("Net.RingList") end
local TT, turnOn, openCandidates, turnAudit, oldDriver, askUnknown -- (section C, ask in turn: below; the functions above it that need them look them up at call time)

local function trust(name, ...)
	local tr = W.Mod("Net.RingTrust")
	if tr and type(tr[name]) == "function" then return tr[name](...) end
	return nil
end

local function minVer()
	local r = W.Mod("Net.Rings")
	return r and r.K and r.K.MIN_VER or "2.6.4"
end

-- Both switches on, and the trust part (when there is one) has not said "no lists this session".
function Mod.listsOn()
	return W.RINGS_ON == true and W.RINGS_LISTS_ON == true and trust("listsOk") ~= false
end

-- A driver's row that shows a version that speaks lists (a told row never counts: its version is unknown).
local function capable(d)
	return type(d) == "table" and not d.told and d.ver ~= nil and W.VerAtLeast(d.ver, minVer())
end

-- Is this client an open driver (a beacon of its own)? Then hearsay has no place here.
local function amOpen()
	return W.BeaconFor ~= nil and W.BeaconFor(nil) ~= nil
end

-- "Am I an open driver?" for one whisper round (round: the round's own list, a new table each round): asked when the
-- round first needs it, and once. A round asks Mod.skip about every driver it knows, and each answer builds the whole beacon.
local openAsked = setmetatable({}, { __mode = "k" }) -- [round] = the answer
local function amOpenIn(round)
	if type(round) ~= "table" then return amOpen() end
	local v = openAsked[round]
	if v == nil then
		v = amOpen()
		openAsked[round] = v
	end
	return v
end

local function active()
	if not Mod.listsOn() or not uiShown() or amOpen() then return false end
	if W.RideActive and W.RideActive() then return false end
	if W.net and W.net.cantSend then return false end
	return true
end

local function spread(seconds, fraction)
	return seconds * (1 + (math.random() * 2 - 1) * fraction)
end

-- The place the rider wants: what Mod.want set, else the place of the rider list's filter (read only), else "" (everything:
-- she has no place picked and looks at all drivers, or the simple "Where to?" screen shows several places at once; her home
-- is asked for every place, so a home narrowed to another place does not turn her away).
local function wantedPlace()
	if L.useExplicit then return L.explicit end
	local ok, place = pcall(function()
		local kit = W.Mod("UI.Kit")
		local ui = kit and kit.ui
		local f = type(ui) == "table" and ui.filter or nil
		return type(f) == "table" and f.place or nil
	end)
	if ok and type(place) == "string" and place ~= "" then return place end
	return ""
end

-- The simple "Where to?" screen when it is up (no place filter, not the driver list, not Advanced, its frame visible): the
-- state table of UI.Kit (read only), where the screen keeps its tiles (whereTiles: { place, served }) and how many first-hand
-- open drivers it counted (whereOpen). nil when it is not up.
local function whereScreen()
	local out
	pcall(function()
		local ui = W.Mod("UI.Kit").ui
		if type(ui) ~= "table" or ui.filter or ui.homeList or type(ui.whereTiles) ~= "table" or (W.Advanced and W.Advanced()) then return end
		local home = W.UI.state.screens.home
		local f = home and home.where
		local shown = f and (f.IsVisible or f.IsShown)
		if shown and shown(f) then out = ui end
	end)
	return out
end

-- Sets the place this rider is looking for ("": everything; nil: go back to reading the rider list's filter).
function Mod.want(place)
	if place == nil then
		L.explicit, L.useExplicit = nil, false
	else
		L.explicit, L.useExplicit = tostring(place), true
	end
end

-- Does the window-opening burst wait for a home? Only when one is likely to answer: her last home, or a ring-capable open
-- driver she holds first-hand. With nobody like that the burst goes at once, as the addon builds it.
function Mod.burstWaits()
	if turnOn() then
		-- (2.6.5: with turns the opening has asked the freshest drivers she knows: the burst waits for a table when one of
		-- them is known to answer tables; else it goes at once, as before, to every name the turns do not cover (Mod.skip))
		for _, e in ipairs(openCandidates(now(), true)) do
			local d = W.drivers[e.key]
			if d and not d.told and d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true then return true end
		end
		return false
	end
	if L.lastHome then return true end
	for _, d in pairs(W.drivers) do
		if not d.told and d.state == "open" and d.ver ~= nil and W.VerAtLeast(d.ver, minVer()) then return true end
	end
	return false
end

-- The key of my home driver once she has answered, else nil.
function Mod.home()
	local h = L.home
	return h and h.state == "home" and h.key or nil
end

---------------------------------------------------------------------------
-- Rows told by somebody
---------------------------------------------------------------------------

local STATE = { o = "open", b = "busy", p = "paused" }

local function toldCount()
	local n = 0
	for _ in pairs(L.told) do n = n + 1 end
	return n
end

-- A row of W.drivers for a driver I was told about: every field the beacon handler sets, with the value an ordinary driver
-- has when that field is unknown, so no screen can tell it from any other row. The internal marks are told, toldBy,
-- toldAt, toldAge. Its place is the M's place.
-- The place of a told row: as a beacon with no map position and this text for a place gives it (empty: no set destination).
local function setPlace(d, place)
	d.toldPlace = type(place) == "string" and place or "" -- (as the home wrote it, an empty place too: the codes and the checks use this, whatever this client makes of the name)
	local wire = W.CleanDest(place or "")
	d.destWire = wire ~= "" and wire or nil
	d.dest, d.destOk = W.ValidDest(wire, nil, nil, nil)
	if not d.destWire then d.destWire = d.dest end
end

local function buildRow(r, place, from, t)
	local d = { key = r.key, name = r.name, addr = r.name }
	setPlace(d, place)
	d.price = r.price
	d.service, d.serviceRefused = W.CleanService("", r.name)
	d.state = STATE[r.state]
	d.team, d.seats = 1, 0
	d.badge = W.ValidBadge("")
	d.creator = W.IsCreator(r.key)
	d.proto = W.PROTO
	d.heard = t - r.age -- (hearsay is as old as the home says it is)
	d.via = "WHISPER" -- (as a driver heard by whisper is)
	d.whisperAt = d.heard
	d.danger = 0
	d.ruleset = W.RulesetOf(nil) or W.Ruleset()
	d.told, d.toldBy, d.toldAt, d.toldAge = true, from, t, r.age
	return d
end

local function dropTold(key, why)
	local d = W.drivers[key]
	if d and d.told then
		W.drivers[key] = nil
		L.changed = true
	end
	L.told[key] = nil
	if why then L.st.dropped[why] = L.st.dropped[why] + 1 end
end

-- Is this informant still my home or second opinion, or lost less than TOLD_KEEP ago?
local function vouching(v, t)
	local h = L.home
	if h and (h.key == v or h.secondKey == v) then return true end
	local at = L.lost[v]
	return at ~= nil and t - at < K.TOLD_KEEP
end

-- One row of an M from informant "from" at place: a row I lack becomes a told row; a told row gets one more voucher; a g
-- row takes away this informant's vouching only; a first-hand row alive is never changed.
local function applyRow(row, from, place, t, me)
	local key = row.key
	if key == me or key == from or W.IsHidden(key) then return false end
	local d = W.drivers[key]
	if row.state == "g" then
		local meta = L.told[key]
		if d and d.told and meta and meta.vouchers[from] then
			meta.vouchers[from] = nil
			if next(meta.vouchers) == nil then dropTold(key, "g") end
		elseif d and not d.told and row.mark == 1 then
			trust("goneSaid", from, key) -- (only her word as heard first-hand is a voice: hearsay is not)
		end
		return false
	end
	if d and not d.told then return false end -- she has spoken herself: her own word stands
	if d and d.told then
		local meta = L.told[key]
		if not meta then return false end
		d.state, d.price = STATE[row.state], row.price
		setPlace(d, place) -- (she may have moved: the place of the M she came in)
		if t - row.age > (d.heard or 0) then d.heard, d.whisperAt = t - row.age, t - row.age end -- only a newer word makes her fresher
		meta.vouchers[from] = t
		if row.mark == 1 then
			meta.firsts = meta.firsts or {}
			meta.firsts[from] = true
		end
		meta.soleSince = nil
		L.changed = true
		return false
	end
	if toldCount() >= K.TOLD_MAX then L.st.refused = L.st.refused + 1 return false end
	if trust("toldRow", from, row) == false then L.st.refused = L.st.refused + 1 return false end
	local nd = buildRow(row, place, from, t)
	W.drivers[key] = nd
	L.told[key] = { vouchers = { [from] = t }, firsts = row.mark == 1 and { [from] = true } or {} } -- (firsts: who gave her as heard first-hand; "told" by an honest driver is her honest hearsay, never a strike)
	L.st.toldTotal = L.st.toldTotal + 1
	L.changed = true
	return true -- (no "is online" toast from hearsay: her own D gives it)
end

-- The place of a row for the codes and the place tests: a told row keeps the place its home wrote (a name this client cannot
-- validate would otherwise turn into "Unknown" and give a code the home does not know); a first-hand row, its own place.
local function placeOf(d)
	if d.told and d.toldPlace ~= nil then return d.toldPlace end
	return d.dest
end

-- The rows I hold at a place, first-hand first and the freshest first: { key, state, price } for the codes.
local function heldRows(place, firstHandOnly)
	local me, out = base().myKey(), {}
	for key, d in pairs(W.drivers) do
		local at = placeOf(d)
		if key ~= me and d.state and d.price and (place == "" or (at and W.SamePlace(at, place))) and not (firstHandOnly and d.told) then
			out[#out + 1] = { key = key, state = d.state, price = d.price, place = at, told = d.told == true, heard = d.heard or 0 }
		end
	end
	table.sort(out, function(a, b)
		if a.told ~= b.told then return not a.told end
		if a.heard ~= b.heard then return a.heard > b.heard end
		return a.key < b.key
	end)
	return out
end

local function codesFor(place, firstHandOnly)
	local out, codec = {}, listCodec()
	for _, r in ipairs(heldRows(place, firstHandOnly)) do out[#out + 1] = codec.code(r.key, r.state, r.price, r.place) end -- (the code carries the row's own place)
	return out
end

-- A first-hand D from the driver herself: her row is hers. The hook in the beacon handler takes what this returns as the old
-- row: nil, so the handler builds a new row and treats her as a driver who appears (the favourite and watch toasts she has
-- not given yet come now).
function Mod.firstHand(d)
	if type(d) == "table" and L.told[d.key] and TT.asked[d.key] and TT.asked[d.key].tellers then
		-- (2.6.5: a told row I asked in turn answered herself: a row checked for each who gave her as heard first-hand)
		for v in pairs(TT.asked[d.key].tellers) do trust("checked", v, d.key, true) end
		TT.asked[d.key].tellers = nil
	end
	if type(d) == "table" and L.told[d.key] then
		L.told[d.key] = nil
		L.st.replaced = L.st.replaced + 1
	end
	return nil
end

-- The watch's "an open driver is already at this place" (hook in Net.Favourites hasOpenAt): the same test as today's loop, but
-- hearsay does not count (a told row is not a driver who is there).
function Mod.hasOpenAt(wk, skipKey, cap)
	local num = W.Num
	for k, d in pairs(W.drivers) do
		if k ~= skipKey and d and not d.told and d.state == "open" and not W.IsHidden(k)
			and W.WatchKey(d.dest) == wk and (num(d.price) or 0) <= cap then
			return true
		end
	end
	return false
end

-- The readers of the driver table that act (hooks in Net.Bounty, Net.DriverList, Net.Provider, Drive.Log, Net.Discovery): a told row
-- is for the rider's own list and nothing else, so each of them takes the same loop without it.
function Mod.isTold(d)
	return type(d) == "table" and d.told == true
end

-- Net.Outreach: the driver's own advert was heard in a public chat line (the game stamps the sender): his word beats the hearsay of the
-- row, so the row goes and the advert is taken as for any driver not listed (he is asked and answers with his own D).
function Mod.heardAdvert(key)
	local d = W.drivers[key]
	if d and d.told then
		dropTold(key)
		W.DriversChanged()
	end
end

-- Bounty: an open driver who serves this place now (the loop of Net.Bounty without hearsay).
function Mod.served(place)
	for _, d in pairs(W.drivers) do
		if not d.told and d.state == "open" and d.dest and W.SamePlace(d.dest, place) then return d end
	end
	return nil
end

-- A list of drivers without the told rows (the list given to another addon).
function Mod.noTold(list)
	local out = {}
	for _, d in ipairs(list) do
		if not Mod.isTold(d) then out[#out + 1] = d end
	end
	return out
end

-- Drive.Log: the drivers other than me and my crew now on Wuber (the loop of Drive.Rivals without hearsay).
function Mod.rivals(isCrewKey)
	local n = 0
	local me = W.Key(W.Me())
	for key, d in pairs(W.drivers or {}) do
		if type(d) == "table" and not d.told and key ~= me and not isCrewKey(key) then n = n + 1 end
	end
	return n
end

-- Net.Discovery health: the told rows come by a whisper too, but not from the driver: they are not "drivers by whisper".
function Mod.whisperTold()
	local n = 0
	for _, d in pairs(W.drivers) do
		if d.told and d.via == "WHISPER" then n = n + 1 end
	end
	return n
end

-- The time-to-live of a told row: today's clock does not drop it (the rules below do); nil for anybody else.
function Mod.ttl(d)
	if type(d) == "table" and d.told then return (Mod.listsOn() and L.told[d.key]) and K.TOLD_TTL or 0 end -- (a told row nobody tracks is dead, and so is every one when the lists are off)
	return nil
end

-- The told rows now: copies, oldest first.
function Mod.told()
	local out = {}
	for key, meta in pairs(L.told) do
		local d = W.drivers[key]
		if d and d.told then
			local n = 0
			for _ in pairs(meta.vouchers) do n = n + 1 end
			out[#out + 1] = { key = key, name = d.name, place = d.dest, state = d.state, price = d.price, toldBy = d.toldBy,
				toldAt = d.toldAt, age = d.toldAge, vouchers = n, soleSince = meta.soleSince }
		end
	end
	table.sort(out, function(a, b)
		if a.toldAt ~= b.toldAt then return a.toldAt < b.toldAt end
		return a.key < b.key
	end)
	return out
end

-- Every second: told rows that nobody vouches for any more, a row that only the home vouches for and the second opinion did
-- not know, a row that was replaced, expired or hidden.
local expireTurn -- (section C's rules: below)
local function expireTold(t, turn)
	-- a told row nobody tracks is dead, wherever it sits (hidden and unhidden, an entry forgotten)
	for key, d in pairs(W.drivers) do
		if d.told and not L.told[key] then W.drivers[key] = nil L.changed = true end
	end
	for key, d in pairs(W.hiddenDrivers or {}) do
		if d.told then W.hiddenDrivers[key] = nil L.told[key] = nil end -- hidden: hearsay is not kept aside
	end
	if turn then return expireTurn(t) end
	for key, meta in pairs(L.told) do
		local d = W.drivers[key]
		if not d or not d.told then
			L.told[key] = nil
		elseif W.IsHidden(key) then
			dropTold(key, "hidden")
		else
			local live = false
			for v, at in pairs(meta.vouchers) do
				-- (a row her informant gave only as hearsay lives while she says it again: her answering renewals do not keep it)
				if vouching(v, t) and ((meta.firsts and meta.firsts[v]) or t - at < K.TOLD_KEEP) then live = true break end
			end
			if not live then dropTold(key, "keep")
			elseif meta.soleSince and t - meta.soleSince >= K.SOLE_KEEP then dropTold(key, "sole") end
		end
	end
	for v, at in pairs(L.lost) do
		if t - at >= K.TOLD_KEEP then L.lost[v] = nil end
	end
end

---------------------------------------------------------------------------
-- One lighthouse
---------------------------------------------------------------------------

local function usable(key, t)
	local B = base()
	if key == B.myKey() or W.IsHidden(key) then return false end
	if trust("marked", key) == true then return false end -- a home the second opinion caught, or a distrusted informant: not this session
	local until_ = L.tried[key]
	if until_ and t < until_ then return false end
	local off = B.fb.offlineUntil[key]
	if off and t < off then return false end
	return true
end

-- Who to ask: ring-capable open drivers I hold first-hand at the place; then drivers seen lately at the place; then other
-- ring-capable drivers; then the order of the whisper rounds (favourites, seen, others, Helper file, built-in, founders).
-- Random inside a tier. Never a hidden driver, never one tried in this search lately.
local function pickCandidate(place, t, except)
	local B = base()
	local t1, t2, t3, have = {}, {}, {}, {}
	for key, d in pairs(W.drivers) do
		have[key] = true
		if not d.told and key ~= except and usable(key, t) and d.state == "open" and capable(d) then
			local e = { key = key, name = d.name, addr = d.addr or d.name }
			if place == "" or (d.dest and W.SamePlace(d.dest, place)) then t1[#t1 + 1] = e else t3[#t3 + 1] = e end
		end
	end
	for key, s in pairs(B.seenList()) do
		if not have[key] and key ~= except and type(s) == "table" and s.name and usable(key, t) and W.SeenHere(s)
			and (place == "" or (s.place and W.SamePlace(s.place, place))) then
			t2[#t2 + 1] = { key = key, name = s.name, addr = s.addr or s.name }
		end
	end
	local pool = (#t1 > 0 and t1) or (#t2 > 0 and t2) or (#t3 > 0 and t3) or nil
	if not pool then
		local best, bestRank = {}, 99
		for _, e in ipairs(W.Mod("Net.Discovery") and W.KnownDrivers() or {}) do
			if not have[e.key] and e.key ~= except and e.addr and usable(e.key, t) then
				local rank = (e.fav and 1) or (e.founder and 6) or (e.seed and 5) or (e.helper and 4) or (e.unconfirmed or e.contact) and 3 or 2
				if rank < bestRank then best, bestRank = {}, rank end
				if rank == bestRank then best[#best + 1] = { key = e.key, name = e.name, addr = e.addr } end
			end
		end
		pool = best
	end
	if #pool == 0 then return nil end
	return pool[math.random(1, #pool)]
end

---------------------------------------------------------------------------
-- The code list (2.6.5, kind I): my side of it. The rules are in the header of Net.RingList: for each lighthouse a token, the
-- number of the last I of hers that I read, and the table of what her I messages said (driver -> code, name, price, place).
---------------------------------------------------------------------------

local Y = { DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz" }

-- A new token: any of the 62 characters but the one before.
function Y.token(old)
	local c
	repeat
		local i = math.random(1, 62)
		c = Y.DIGITS:sub(i, i)
	until c ~= old
	return c
end

-- My token is over: a new one, an empty table, and (when she is my home) a renewal soon, which tells her and gets me in full
-- the rows my codes lack.
function Y.over(key, s, t)
	s.tok, s.last, s.tab = Y.token(s.tok), "0", {}
	L.st.syncBreaks = L.st.syncBreaks + 1
	local h = L.home
	if h and h.key == key then h.syncAt = t + K.SYNC_RENEW end
end

-- Field 8 of a list question to this driver: my token and the number of the last I of hers that I read ("0": none); nil while
-- the code list is off. The first question to a lighthouse makes the token.
function Mod.syncField(key)
	local codec = listCodec()
	if not (codec and type(codec.codesOn) == "function" and codec.codesOn()) or type(key) ~= "string" then return nil end
	local s, t = L.sync[key], now()
	if not s then
		local n, oldest = 0, nil
		for k, e in pairs(L.sync) do
			n = n + 1
			if not oldest or e.at < L.sync[oldest].at or (e.at == L.sync[oldest].at and k < oldest) then oldest = k end
		end
		if n >= K.SYNC_TABS then L.sync[oldest] = nil end
		s = { tok = Y.token(nil), last = "0", tab = {}, at = t }
		L.sync[key] = s
	end
	s.at = t
	return s.tok .. s.last
end

-- An I of this driver with this token and number came: my table for her when its codes may be read (the token is mine and
-- the number is the one after the last I read: after 61 comes 1), else nil. A number out of turn under my token ends the token.
function Mod.syncTab(key, tok, seq)
	local s = L.sync[key]
	if not s or type(tok) ~= "string" or type(seq) ~= "string" or tok ~= s.tok then return nil end
	local t = now()
	s.at = t
	local want = ((Y.DIGITS:find(s.last, 1, true) or 1) - 1) % 61 + 1
	if seq ~= Y.DIGITS:sub(want + 1, want + 1) then
		Y.over(key, s, t)
		return nil
	end
	s.last = seq
	return s.tab
end

-- ... and was read. Under my token: a code I could not read, or a row I could not, ends the token. Under an older token of
-- mine with codes in it: she has not had my new token yet, and I lack those rows: my home is asked again soon.
function Mod.syncNote(key, tok, unread, bad, read)
	local s = L.sync[key]
	if not s then return end
	unread, bad = tonumber(unread) or 0, tonumber(bad) or 0
	L.st.syncUnread, L.st.syncRead = L.st.syncUnread + unread, L.st.syncRead + (tonumber(read) or 0)
	local t = now()
	if tok == s.tok then
		local n, codec = 0, listCodec()
		for _ in pairs(s.tab) do n = n + 1 end
		if unread > 0 or bad > 0 or n > (codec.K.TAB_MAX or 120) then Y.over(key, s, t) end -- (a full table starts anew, on both sides)
	elseif unread > 0 then
		local h = L.home
		if h and h.key == key and not h.syncAt then h.syncAt = t + K.SYNC_RENEW end
	end
end

-- A whispered Q with fields 4-6 to one driver, through the outbox budget, booked like any whispered Q (the per-driver gap and
-- the per-minute cap). rec gets stagedAt, and sentAt when the outbox hands it over. False when it could not be staged now.
-- turn (2.6.5, a table question): { hint = name or nil }: no field 8, and field 9 the name.
local function ask(e, what, place, codes, rec, turn)
	local B, D = base(), W.Mod("Net.Discovery")
	local fb, NETK = B.fb, B.NETK
	local t = now()
	if W.RideActive and W.RideActive() then return false end
	if D.capLeft(fb.qSent, t, NETK.Q_CAP, 70) <= 0 then return false end
	-- (2.6.5: field 7, my version, asks for the packed list; never for a driver whose own D showed an older version)
	-- (2.6.5: field 8 after it on a list question, my token and the last code list of hers I read, asks for the code list)
	local codec = listCodec()
	local ver = type(codec.verFor) == "function" and codec.verFor(e.key) or nil
	local extra = codec.qFields(place, what, codes, ver, not turn and what == "l" and ver and Mod.syncField(e.key) or nil, turn and turn.hint or nil)
	if not extra then return false end
	local function args()
		if not active() then return nil end
		rec.sentAt = now()
		if extra[5] and not turn then extra[5] = Mod.syncField(e.key) or extra[5] end -- (as it stands when the question leaves)
		local out = W.Mod("Net.Rings").qArgs()
		for i = #out, 4, -1 do out[i] = nil end -- (today's fields 1 to 3; the list question writes its own from field 4 on)
		while #out < 3 do out[#out + 1] = "" end
		for _, v in ipairs(extra) do out[#out + 1] = v end
		return out
	end
	local rb = W.Mod("Net.RingBudget")
	local staged
	if rb and type(rb.offer) == "function" then
		staged = rb.offer("check", e.key .. ":q", e.addr, "Q", args) ~= false
	else
		local a = args()
		staged = a ~= nil and W.Mod("Net.Transport").whisperKind(e.addr, "Q", unpack(a)) ~= false
	end
	if not staged then return false end
	rec.stagedAt = t
	fb.qAt[e.key], fb.qAddr[e.key] = t, e.addr
	fb.qSent[#fb.qSent + 1] = t
	L.asked[e.key] = { what = what, at = t, place = place }
	L.st[what] = L.st[what] + 1
	return true
end

local function loseHome(t)
	local h = L.home
	if not h then return end
	if h.state == "home" then L.lastHome = { key = h.key, name = h.name, addr = h.addr } end -- (asked first at the next opening)
	L.lost[h.key] = t
	if h.secondKey then L.lost[h.secondKey] = t end
	L.home, L.second = nil, nil
end

-- A failure: no answer in time, a bounce, a question the outbox never sent. Three in a row: the next try waits 30, 60, 120 s.
local function failHome(t)
	local h = L.home
	if h then L.tried[h.key] = t + K.RETRY_SAME end
	L.st.failures = L.st.failures + 1
	L.fails = L.fails + 1
	if L.fails >= K.FAILS then
		L.nextAt = t + spread(K.WAITS[math.min(L.fails - K.FAILS + 1, #K.WAITS)], K.SPREAD)
	end
	loseHome(t)
end

local function chooseHome(t, place)
	L.lastTry = t
	local last = L.lastHome
	local e = last and usable(last.key, t) and last or pickCandidate(place, t, nil)
	L.lastHome = nil
	if not e then return end
	local rec = {}
	local codes = codesFor(place, true)
	while #codes > K.FIRST_CODES do table.remove(codes) end -- (freshest first: the oldest are left out)
	if not ask(e, "l", place, codes, rec) then return end
	L.home = { key = e.key, name = e.name, addr = e.addr, place = place, state = "asking", ask = rec, renewAt = nil }
	L.lost[e.key] = nil
end

local function refreshVouched(key, t)
	for rk, meta in pairs(L.told) do
		if meta.vouchers[key] and meta.firsts and meta.firsts[key] then
			meta.vouchers[key] = t -- (her word on the rows she gave as heard first-hand is renewed; the rows' own age is not; hearsay is not renewed by an answer)
		end
	end
end

-- When the second opinion is asked: a rider of every place a few seconds after her home's first list (2.6.5), a rider of
-- one place SECOND_MIN to SECOND_MAX after it.
local function secondDelay(h, t)
	if K.SECOND_FAR and h.place == "" then return t + K.FAR_MIN + math.random() * (K.FAR_MAX - K.FAR_MIN) end
	return t + K.SECOND_MIN + math.random() * (K.SECOND_MAX - K.SECOND_MIN)
end

local function advanceHome(t)
	local h, B = L.home, base()
	local a = h.ask
	if not a then
		if t >= h.renewAt or (h.syncAt and t >= h.syncAt and h.state == "home") then -- (syncAt, 2.6.5: codes of hers I could not read)
			local rec = {}
			local resync = h.resync
			-- (a resync asks with no codes: the home sends every row she holds, as f or owed rows, so the rows she no longer holds show)
			if ask(h, "l", h.place, resync and {} or codesFor(h.place, false), rec) then
				h.ask = rec
				h.syncAt = nil
				L.asked[h.key].renew = true
				if resync then
					h.resync, h.judgeAt = nil, t + K.RESYNC_JUDGE
				end
			end
		end
		return
	end
	local off = B.fb.offlineUntil[h.key]
	if off and off > t then failHome(t) return end -- bounced
	local dOnly = not a.got and a.sentAt ~= nil and (B.fb.answeredAt[h.key] or -1) >= a.sentAt
	if dOnly and h.state == "asking" then
		local d = W.drivers[h.key] or (W.hiddenDrivers and W.hiddenDrivers[h.key])
		if capable(d) then
			-- a driver who speaks lists answered with her D and sent no M (yet): home is the driver who sent an M. A full or
			-- wrong-place lighthouse answers her D alone; one who took me with nothing to give sends an empty f. Her M may still
			-- be in the outbox: after K.M_WAIT she did not take me, and the search goes on without a failure.
			if t - a.sentAt > K.M_WAIT then
				L.tried[h.key] = t + K.RETRY_SAME
				L.st.notTaken = L.st.notTaken + 1
				loseHome(t)
			end
			return
		end
	end
	local answered = a.got or dOnly
	if answered then
		h.ask = nil
		if h.state == "asking" then
			local d = W.drivers[h.key] or (W.hiddenDrivers and W.hiddenDrivers[h.key])
			if not (a.got or capable(d)) then
				-- an older version: she stays in the list as any first-hand driver but is not home; the search goes on
				L.tried[h.key] = t + K.RETRY_SAME
				L.old[h.key] = true
				L.home, L.second = nil, nil
				return
			end
			h.state = "home"
			L.fails, L.nextAt = 0, 0
			L.st.homes = L.st.homes + 1
			h.secondAt = secondDelay(h, t)
		end
		if h.widen then
			h.widen = nil
			h.renewAt = t -- the place was cleared: the same home is asked again for everything at once
		else
			h.renewAt = t + spread(h.shortKeep and K.RENEW_SHORT or K.RENEW, K.RENEW_SPREAD)
		end
		if h.skipRefresh then
			-- the home dropped my subscription: her rows are not vouched again by this answer, they are resynced first
			h.skipRefresh = nil
			h.renewAt = t + K.RESYNC_WAIT
		else
			refreshVouched(h.key, t)
		end
	elseif (a.sentAt and t - a.sentAt > K.HOME_WAIT) or (not a.sentAt and t - a.stagedAt > K.SEND_WAIT) then
		failHome(t)
	end
end

-- A home with no second opinion to be had, or (2.6.5) one whose rows the second driver could not judge: a few of her rows are
-- asked by my own whisper (an invented name bounces; Net.RingTrust marks her at K.SELF_DEAD bounced). Names never seen by
-- this client first (an invented one is among them); names seen lately only when those are too few. accept(rk, d, meta), when
-- given, narrows the rows. Once a session per driver. True when checks went.
local function selfCheck(h, t, accept)
	local mine, seen, known = {}, base().seenList(), {}
	for rk, meta in pairs(L.told) do
		local d = W.drivers[rk]
		local fresh = d and d.told and d.heard and t - d.heard <= K.SELF_FRESH
		local wat = L.whereAsked[rk] -- (a told driver "Where to?" asked lately is not asked again: her answer, or none, is on the way)
		if wat and t - wat < K.WHERE_GAP then fresh = false end
		if fresh and meta.vouchers[h.key] and meta.firsts and meta.firsts[h.key] and (not accept or accept(rk, d, meta)) then
			if type(seen[rk]) == "table" then known[#known + 1] = rk else mine[#mine + 1] = rk end
		end
	end
	if #mine < K.SELF_CHECKS then
		for _, rk in ipairs(known) do mine[#mine + 1] = rk end
	end
	if #mine == 0 then return false end
	h.selfAudited = true
	L.selfAudited[h.key] = true -- (once a session per driver: a home asked about again is not checked twice)
	local pick = {}
	for _ = 1, math.min(K.SELF_CHECKS, #mine) do
		local i = math.random(1, #mine)
		pick[mine[i]] = true
		L.whereAsked[mine[i]] = t -- (and "Where to?" does not ask her again for K.WHERE_GAP)
		mine[i] = mine[#mine]
		mine[#mine] = nil
	end
	trust("selfAudit", h.key, pick)
	return true
end

-- The second opinion: one other ring-capable driver of the place, asked once per home with the codes of every row I hold.
-- A rider of every place (2.6.5, K.SECOND_FAR) asks a driver at another place than her home's when there is one, and the
-- answer is judged only on what each of the two can know (Mod.heardM): rec.homeAt, the home's place; rec.secondAt, hers.
local function secondOpinion(h, t)
	local pool, far = {}, {}
	local wide = K.SECOND_FAR and h.place == ""
	local hd = W.drivers[h.key]
	local homeAt = hd and not hd.told and hd.dest or nil
	for key, d in pairs(W.drivers) do
		if key ~= h.key and not d.told and d.state == "open" and capable(d) and usable(key, t) and (h.place == "" or (d.dest and W.SamePlace(d.dest, h.place))) then
			local e = { key = key, name = d.name, addr = d.addr or d.name, dest = d.dest }
			pool[#pool + 1] = e
			if wide and homeAt and d.dest and d.dest ~= "" and not W.SamePlace(d.dest, homeAt) then far[#far + 1] = e end
		end
	end
	if #far > 0 then pool = far end
	if #pool == 0 and K.SELF_AUDIT and not h.selfAudited and not L.selfAudited[h.key] then selfCheck(h, t) end
	if #pool == 0 then
		-- nobody held first-hand at the place: no second opinion yet (a told name is never whispered here); the next renewal tries again
		h.secondAt = t + spread(K.RENEW, K.RENEW_SPREAD)
		return
	end
	local e = pool[math.random(1, #pool)]
	local rec = { key = e.key }
	if wide then rec.scoped, rec.homeAt, rec.secondAt = true, homeAt, e.dest end
	if ask(e, "s", h.place, codesFor(h.place, false), rec) then
		h.secondDone = true
		L.second = rec
	end
end

local function scanOld(t)
	if t - L.oldScan < K.OLD_SCAN then return end
	L.oldScan = t
	for key, d in pairs(W.drivers) do
		if not d.told and d.ver ~= nil and not capable(d) then L.old[key] = true end
	end
end

-- A home the trust part caught (a failed second opinion, or rows of hers that bounced): she is left at once and, with
-- K.REHOME_DROP, what only she vouches for goes now and she vouches for nothing more.
local function caughtHome(t)
	local h = L.home
	if not h then return end
	local caught = h.key
	loseHome(t)
	if K.REHOME_DROP then
		L.lost[caught] = nil
		for rk, meta in pairs(L.told) do
			if meta.vouchers[caught] then
				meta.vouchers[caught] = nil
				if next(meta.vouchers) == nil then dropTold(rk, "rehome") end
			end
		end
	end
end

-- The second opinion's verdict, a moment after its first M (it may come in two): the trust part hears how many rows it added
-- and how many of mine it did not know; "rehome" leaves the home.
local function auditSecond(t)
	local h, s = L.home, L.second
	s.audited = true
	local flagged = 0
	for _ in pairs(s.flagged or {}) do flagged = flagged + 1 end
	local given, mine = 0, {} -- the rows my home gave as heard first-hand; only those she answers for (a row she marked "told" is her honest hearsay)
	for rk, meta in pairs(L.told) do
		if meta.vouchers[h.key] then given = given + 1 end -- (her whole list: a full list must not look short)
		if meta.firsts and meta.firsts[h.key] and s.flagged and s.flagged[rk] then mine[rk] = true end
	end
	if trust("audit", h.key, s.key, s.added or 0, flagged, given, mine) == "rehome" then
		L.tried[h.key] = t + K.RETRY_SAME
		L.st.rehomed = L.st.rehomed + 1
		caughtHome(t)
	elseif s.scoped and K.SELF_AUDIT and not h.selfAudited and not L.selfAudited[h.key] then
		-- 2.6.5, the guard of the place-bound judging: the home's first-hand rows the second driver could not judge (not at her
		-- place, nobody else vouching for them) get my own plain question; two bounced mark the home (step leaves her), so a
		-- lying home is caught as fast as when every row she gave was judged
		local at2 = s.secondAt
		if selfCheck(h, t, function(rk, d, meta)
			if s.flagged and s.flagged[rk] then return false end
			for v in pairs(meta.vouchers) do
				if v ~= h.key then return false end
			end
			local p = placeOf(d)
			return not (at2 and p and W.SamePlace(p, at2))
		end) then
			L.st.farChecks = L.st.farChecks + 1
		end
	end
end

-- Hearsay is for the rider's own list and nothing else: an open driver keeps none.
local function dropAllTold()
	for key in pairs(L.told) do dropTold(key, "open") end
	for key, d in pairs(W.drivers) do
		if d.told then W.drivers[key] = nil L.changed = true end
	end
	for key, d in pairs(W.hiddenDrivers or {}) do
		if d.told then W.hiddenDrivers[key] = nil end
	end
end

-- "Where to?" shows no told row: while one of its tiles has no driver (or it counts no open driver at all) and the home told her
-- of open drivers there (anywhere, when none is open), the cheapest of them (favourites first) get a plain Q, as a round asks;
-- her own D makes her first-hand and bookable. At most K.WHERE_MAX every K.WHERE_EVERY s, each at most once in K.WHERE_GAP,
-- and inside the whispered-Q cap of the minute. Nothing changes on screen until a driver answers herself.
local function whereAsk(t)
	if t - L.whereAt < K.WHERE_EVERY then return end
	local ui = whereScreen()
	if not ui then return end
	local empty, anywhere = {}, (tonumber(ui.whereOpen) or 0) == 0
	for _, tile in ipairs(ui.whereTiles) do
		if type(tile) == "table" and not tile.served then empty[#empty + 1] = tile.place end
	end
	if #empty == 0 and not anywhere then return end
	local fb, me, list = base().fb, W.Key(W.Me()), {}
	for key, d in pairs(W.drivers) do
		local at, off = L.whereAsked[key], fb.offlineUntil and fb.offlineUntil[key]
		if type(d) == "table" and d.told and d.state == "open" and d.addr and key ~= me and not W.IsHidden(key)
			and not (at and t - at < K.WHERE_GAP) and not (off and t < off) then
			local shown = false
			for _, p in ipairs(empty) do
				if d.dest and W.SamePlace(d.dest, p) then shown = true break end
			end
			if shown or anywhere then list[#list + 1] = { d = d, shown = shown, fav = W.IsFav and W.IsFav(key) == true or false } end
		end
	end
	if #list == 0 then return end
	table.sort(list, function(a, b)
		if a.shown ~= b.shown then return a.shown end
		if a.fav ~= b.fav then return a.fav end
		local pa, pb = W.Num(a.d.price) or 0, W.Num(b.d.price) or 0
		if pa ~= pb then return pa < pb end
		return a.d.key < b.d.key
	end)
	local Disc, sent = W.Mod("Net.Discovery"), 0
	for _, e in ipairs(list) do
		if sent >= K.WHERE_MAX or not Disc.sendMentionQ(e.d.key, e.d.addr) then break end -- (false: the whispered-Q cap is full)
		L.whereAsked[e.d.key] = t
		sent = sent + 1
	end
	if sent > 0 then L.whereAt, L.st.whereQ = t, L.st.whereQ + sent end
end

---------------------------------------------------------------------------
-- Section C (2.6.5): ask in turn. All for one, and one for all: a rider with the window open asks ONE open driver for her
-- table every K.POLL seconds, a different one each time, and hears every open driver from it.
---------------------------------------------------------------------------
-- The design, as built here (the driver's side is Net.RingList: tableAnswer, hintAsk):
--   * Who: a rider whose questions say her version (Net.RingList.verFor) while Net.RingList K.TURN_ON is on. Every list
--     question then carries the version in field 7, so the driver answers with her table: every driver she holds first-hand
--     and those who closed in her last minutes, in one packed list, at once, with no subscription and nothing pushed later.
--   * The opening: when the window opens, the two freshest drivers she knows are asked at once (first-hand open drivers of
--     this version first, then her saved list), never one asked in the last K.OPEN_SKIP s; a third K.OPEN_THIRD s later when
--     neither has answered. A rider who knows nobody: the first-driver round of Net.Discovery, as before (held K.BURST_TURN s
--     while a table may still come).
--   * The turn: every K.POLL s one table question to one open driver of this version she lists, at random, not the one asked
--     last and none asked in the last K.OPEN_SKIP s while another is left. A row she holds only from a table (told) may be
--     asked too, but never twice in a row: after a told row the next question goes to a driver she heard herself (a liar's
--     invented rows can waste at most every other question). A question with no answer after K.FAILOVER s, or one that
--     bounced: another driver at once (at most one such in K.FAILOVER s).
--   * One name upward: the question may carry one open driver she heard herself in the last K.HINT_FRESH s that the asked
--     driver's last table lacked (field 9); the driver asks that name once, so two drivers who never met know each other.
--   * Rows: at most K.TABLE_ROWS read from one table. A table row is shown, never booked, until the driver answers herself;
--     it lives K.ROW_LIFE s after the last table that carried it. A newer word replaces an older one (the row's age says how
--     old the teller's word is). A row only one driver ever told, whose owner has not answered herself after K.ROW_LIFE s,
--     goes, and is not taken from that teller again for K.SOLE_BAN s. "Gone" in a table removes only a row she holds
--     second-hand; a driver she heard herself stays until she says so herself or her own clock runs out. A told row she asked
--     whose whisper bounced is a strike against each driver who gave it as heard first-hand (Net.RingTrust.checked: enough of
--     them and that driver's word about others is refused for the session); one who answered is a row checked.
--   * Old drivers are asked the old way: a driver whose own D shows an older version, or who answered a table question in
--     2.6.4's list form (kind M), is asked by the whisper rounds on their own schedule (Mod.skip) and never counts as the
--     driver of a turn. So a realm whose drivers have not updated still fills the list.
--   * The home and the second opinion are the design before this one: with turns there is no home and they are not used (the
--     driver side still serves 2.6.4). The rider's own checks stay (K.SELF_AUDIT): the liars' scenes of the swarm showed
--     that without them a lying driver's table fills about half of a rider's list for its 150 s. Each driver whose table gave
--     rows has up to K.SELF_CHECKS of them asked by my own plain question, once a session, never in a look's first
--     K.AUDIT_AFTER seconds and one driver per K.AUDIT_GAP; a driver the checks mark (Net.RingTrust) loses every row only
--     she gave, they are not taken from her again for K.SOLE_BAN s, and no new row is taken from her.

TT = {
	on = false,       -- the window was open at the last step
	asked = {},       -- key -> { at, rec, told, tellers, why, done, got, alive, rows }: my table questions
	last = nil, lastTold = false, -- who the last question went to, and whether she was a told row
	nextAt = 0,       -- the next turn
	openAt = nil, thirdAt = nil, rest = nil, -- the opening: when, when the third may go, who is left to be the third
	gotAt = nil,      -- when the last table came
	failAt = -1000,   -- the last failover
	said = {},        -- key -> { driver key -> true }: what each driver's last table carried
	ban = {},         -- "teller|key" -> until: a sole row of hers that nobody confirmed, not taken from her again
	audits = {},      -- key -> true: drivers whose table gave rows, their rows not yet checked by my own questions
	auditAt = -1000,  -- the last such check
	caught = {},      -- key -> true: drivers my checks marked, their rows dropped
	st = { asked = 0, opening = 0, third = 0, poll = 0, failover = 0, tables = 0, old = 0, rows = 0, cut = 0, banned = 0,
		toldAsked = 0, bounced = 0, opens = 0, audits = 0, caught = 0, unknown = 0 },
	turns = 0,        -- polls so far (every K.UNKNOWN_EVERY-th asks a name of unknown version)
	unknownAt = -1000, -- the last name of my saved list asked by the step of K.UNKNOWN_STEP
}

local function turnMin()
	local codec = listCodec()
	return codec and codec.K and codec.K.TURN_MIN_VER or "2.6.5"
end

-- Is this rider asking in turn? The list switch of the codec, and my questions say a version (the packed list on).
function turnOn()
	local codec = listCodec()
	if not (codec and type(codec.K) == "table" and codec.K.TURN_ON == true) then return false end
	return type(codec.verFor) == "function" and codec.verFor(nil) ~= nil
end
Mod.turnOn = turnOn

-- A driver I hold first-hand whose own D shows a version that answers with a table (and who has not answered one in the
-- old form).
local function updated(key, d)
	return type(d) == "table" and not d.told and not L.old[key] and d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true
end

-- A driver of an older version: one who answered a table question in 2.6.4's list form, or whose own D shows an older
-- version or none. The rounds ask her on their old schedule while turns run (Mod.skip).
function oldDriver(key)
	if L.old[key] then return true end
	local d = W.drivers[key]
	if type(d) == "table" and not d.told and not (d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true) then
		L.old[key] = true -- (for the session: when her row lapses the rounds still know her as an older driver)
		return true
	end
	return false
end

-- Is there anybody to ask in turn (a driver of this version listed first-hand, or a table lately)? Else the rounds do it all.
local function turnActive(t)
	if TT.gotAt and t - TT.gotAt < K.ROW_LIFE then return true end
	for key, d in pairs(W.drivers) do
		if updated(key, d) and d.state ~= "paused" then return true end
	end
	return false
end

-- Whom the opening asks: first-hand open drivers of this version (the freshest first), then the names of my saved list (the
-- latest seen first). recentToo: also those asked in the last K.OPEN_SKIP s.
function openCandidates(t, recentToo)
	local fb, out, have = base().fb, {}, {}
	for key, d in pairs(W.drivers) do
		have[key] = true
		if updated(key, d) and d.state ~= "paused" and usable(key, t) then
			out[#out + 1] = { key = key, name = d.name, addr = d.addr or d.name, at = d.heard or 0, first = true }
		end
	end
	for key, s in pairs(base().seenList()) do
		if not have[key] and not L.old[key] and type(s) == "table" and s.name and usable(key, t) and W.SeenHere(s) then
			out[#out + 1] = { key = key, name = s.name, addr = s.addr or s.name, at = tonumber(s.at) or 0, first = false }
		end
	end
	local keep = {}
	for _, e in ipairs(out) do
		local q = fb.qAt[e.key]
		if recentToo or not (q and t - q < K.OPEN_SKIP) then keep[#keep + 1] = e end
	end
	table.sort(keep, function(a, b)
		if a.first ~= b.first then return a.first end
		if a.at ~= b.at then return a.at > b.at end
		return a.key < b.key
	end)
	return keep
end

-- The drivers a turn may ask: first-hand ones of this version, and told rows, open or busy, not hidden, not caught, not
-- bounced; without except and without those asked in the last K.OPEN_SKIP s while that leaves somebody.
local function pollPool(t, except, recentToo)
	local fb, first, told = base().fb, {}, {}
	for key, d in pairs(W.drivers) do
		local q = fb.qAt[key]
		if key ~= except and d.state ~= "paused" and usable(key, t) and (recentToo or not (q and t - q < K.OPEN_SKIP)) then
			local e = { key = key, name = d.name, addr = d.addr or d.name }
			if d.told then
				if L.told[key] and not L.old[key] then e.told = true told[#told + 1] = e end
			elseif updated(key, d) then
				first[#first + 1] = e
			end
		end
	end
	local function byKey(a, b) return a.key < b.key end
	table.sort(first, byKey)
	table.sort(told, byKey)
	return first, told
end

-- The next driver of a turn (nil: nobody to ask).
local function pickNext(t, except)
	local first, told = pollPool(t, except, false)
	if #first + #told == 0 then first, told = pollPool(t, except, true) end
	if #first + #told == 0 and except then first, told = pollPool(t, nil, true) end
	local pool
	if #told == 0 or (TT.lastTold and #first > 0) then pool = first
	elseif #first == 0 then pool = told
	else
		pool = {}
		for _, e in ipairs(first) do pool[#pool + 1] = e end
		for _, e in ipairs(told) do pool[#pool + 1] = e end
	end
	if #pool == 0 then
		-- nobody heard yet (her answer lost, or none came): the opening's names again, one a turn, none asked in the last
		-- K.OPEN_SKIP s, so the one driver of a quiet realm is not left unasked after one lost answer
		local again = openCandidates(t, false)
		for _, e in ipairs(again) do
			if e.key ~= except or #again == 1 then return e end
		end
		return nil
	end
	return pool[math.random(1, #pool)]
end

-- The one name a question to target may carry: an open driver I heard myself lately whom her last table lacked.
local function pickHint(target, t)
	local said = TT.said[target] or {}
	local pool = {}
	for key, d in pairs(W.drivers) do
		if key ~= target and not d.told and d.state ~= "paused" and d.heard and t - d.heard <= K.HINT_FRESH and not said[key]
			and not W.IsHidden(key) and type(d.name) == "string" then
			pool[#pool + 1] = d.name
		end
	end
	if #pool == 0 then return nil end
	table.sort(pool)
	return pool[math.random(1, #pool)]
end

-- One table question to e; why is "opening", "third", "poll" or "failover". False when it could not be staged now.
local function askTurn(e, t, why)
	local d = W.drivers[e.key]
	local isTold = type(d) == "table" and d.told == true
	local rec = {}
	if not ask(e, "l", "", {}, rec, { hint = pickHint(e.key, t) }) then return false end
	local tellers
	if isTold and L.told[e.key] then
		tellers = {}
		for v in pairs(L.told[e.key].firsts or {}) do tellers[v] = true end
	end
	TT.asked[e.key] = { at = t, rec = rec, told = isTold, tellers = tellers, why = why }
	TT.last, TT.lastTold = e.key, isTold
	TT.st.asked = TT.st.asked + 1
	TT.st[why] = (TT.st[why] or 0) + 1
	if isTold then TT.st.toldAsked = TT.st.toldAsked + 1 end
	return true
end

-- A turn's plain question to a name whose version I do not know: a name of my saved list I hold no row of, or a name waiting
-- to be confirmed (those first); the one seen or named last (the likeliest to drive now), each at most once in K.UNKNOWN_GAP. Her D, if she drives,
-- says her version: an updated driver joins the turns, an older one the rounds' old schedule. False: nobody to ask now.
function askUnknown(t, freshOnly, confirmOnly)
	local fb = base().fb
	local wall = type(time) == "function" and time() or nil
	local best, bestAt
	local bestPri
	local function consider(key, name, addr, at, pri)
		if type(key) ~= "string" or type(name) ~= "string" or W.drivers[key] or L.old[key] or not usable(key, t) then return end
		local q = fb.qAt[key]
		if q and t - q < K.UNKNOWN_GAP then return end
		at = tonumber(at) or 0
		if best == nil or pri > bestPri or (pri == bestPri and (at > bestAt or (at == bestAt and key < best.key))) then
			best, bestAt, bestPri = { key = key, name = name, addr = addr or name }, at, pri
		end
	end
	-- (the freshest first: a name seen lately is the likeliest to be driving now)
	for key, s in pairs(confirmOnly and {} or base().seenList()) do
		if type(s) == "table" and W.SeenHere(s) and not (freshOnly and not (wall and tonumber(s.at) and wall - tonumber(s.at) <= K.UNKNOWN_FRESH)) then
			consider(key, s.name, s.addr, s.at, 0)
		end
	end
	-- (names to confirm first: a driver named them lately, so they are the likeliest to be driving now)
	for key, u in pairs(fb.unconfirmed or {}) do
		if type(u) == "table" then consider(key, u.name, u.addr, u.at, 1) end
	end
	if not best then return false end
	if W.RideActive and W.RideActive() then return false end
	local B, D = base(), W.Mod("Net.Discovery")
	if D.capLeft(fb.qSent, t, B.NETK.Q_CAP, 70) <= 0 then return false end
	local rb = W.Mod("Net.RingBudget")
	local args = function() return W.Mod("Net.Rings").qArgs() end
	local staged
	if rb and type(rb.offer) == "function" then
		staged = rb.offer("check", best.key .. ":u", best.addr, "Q", args) ~= false
	else
		staged = W.Mod("Net.Transport").whisperKind(best.addr, "Q", unpack(args())) ~= false
	end
	if not staged then return false end
	fb.qAt[best.key], fb.qAddr[best.key] = t, best.addr
	fb.qSent[#fb.qSent + 1] = t
	TT.st.unknown = TT.st.unknown + 1
	return true
end

local function openBurst(t)
	TT.openAt, TT.thirdAt, TT.rest, TT.pollAt = t, nil, nil, t
	TT.st.opens = TT.st.opens + 1
	local list = openCandidates(t, false)
	local n, i = 0, 1
	while n < K.OPEN_ASK and i <= #list do
		if askTurn(list[i], t, "opening") then n = n + 1 end
		i = i + 1
	end
	if n > 0 then
		TT.thirdAt, TT.rest = t + K.OPEN_THIRD, {}
		for j = i, #list do TT.rest[#TT.rest + 1] = list[j] end
	end
	TT.nextAt = t + spread(K.POLL, K.POLL_SPREAD)
end

local function failover(t, failed)
	if t - TT.failAt < K.FAILOVER then return end
	if TT.pollAt and TT.failAt >= TT.pollAt then return end -- (one failover per turn at most: a slow driver starts no storm)
	local e = pickNext(t, failed)
	if e and e.key ~= failed and askTurn(e, t, "failover") then TT.failAt = t end
end

-- Every second while the window is open and turns are on.
local function turnStep(t)
	local fb = base().fb
	if not TT.on then
		TT.on = true
		openBurst(t)
	end
	for key, a in pairs(TT.asked) do
		if not a.done then
			local sent = a.rec.sentAt
			local off = fb.offlineUntil[key]
			if a.got or (sent and (fb.answeredAt[key] or -1) >= sent) then
				a.done, a.alive = true, true
			elseif sent and off and off > t then
				-- her whisper bounced: a told row was a driver who is not there; each who gave her as heard first-hand gets a strike
				a.done = true
				TT.st.bounced = TT.st.bounced + 1
				for v in pairs(a.tellers or {}) do
					trust("checked", v, key, false)
					TT.ban[v .. "|" .. key] = t + K.SOLE_BAN -- (and her row is not taken from that teller again for a while)
				end
				failover(t, key)
			elseif sent and t - sent >= K.FAILOVER then
				a.done = true
				failover(t, key)
			elseif not sent and t - a.at >= K.SEND_WAIT then
				a.done = true
			end
		end
		if t - a.at > K.TURN_KEEP then TT.asked[key] = nil end
	end
	if TT.thirdAt and t >= TT.thirdAt then
		TT.thirdAt = nil
		local answered = false
		for _, a in pairs(TT.asked) do
			if a.why == "opening" and (a.got or a.alive) then answered = true end
		end
		if not answered then
			for _, e in ipairs(TT.rest or {}) do
				local q = fb.qAt[e.key]
				if not (q and t - q < K.OPEN_SKIP) and usable(e.key, t) and askTurn(e, t, "third") then break end
			end
		end
		TT.rest = nil
	end
	if TT.openAt and t - TT.openAt >= K.UNKNOWN_AFTER and t - TT.unknownAt >= K.CONFIRM_STEP then
		-- (a name to confirm every K.CONFIRM_STEP s, a saved name every K.UNKNOWN_STEP s)
		local sent, pri = askUnknown(t, true, t - TT.unknownAt < K.UNKNOWN_STEP)
		if sent then TT.unknownAt = t end
	end
	if t >= TT.nextAt then
		-- every K.UNKNOWN_EVERY-th turn asks a name of unknown version instead (and any turn with nobody else to ask)
		TT.turns = TT.turns + 1
		local sent = TT.turns % K.UNKNOWN_EVERY == 0 and askUnknown(t)
		if not sent then
			local e = pickNext(t, TT.last)
			sent = (e and askTurn(e, t, "poll")) or askUnknown(t)
		end
		if sent then
			TT.pollAt = t
			local empty = true
			for _, d in pairs(W.drivers) do
				if d.state == "open" or d.state == "busy" then empty = false break end
			end
			TT.nextAt = t + spread(empty and K.POLL_EMPTY or K.POLL, K.POLL_SPREAD)
		else TT.nextAt = t + 5 end
	end
	for k, until_ in pairs(TT.ban) do
		if t >= until_ then TT.ban[k] = nil end
	end
	turnAudit(t)
end

-- One row of a table from driver "from" (rules in the header of this section).
local function applyTurnRow(row, from, place, t, me)
	local key = row.key
	if type(key) ~= "string" or key == me or key == from or W.IsHidden(key) then return end
	local d = W.drivers[key]
	if row.state == "g" then
		if d and d.told then
			local meta = L.told[key]
			if meta then meta.vouchers[from] = nil end
			if row.mark == 1 or not meta or next(meta.vouchers) == nil then dropTold(key, "g") end
		elseif d and row.mark == 1 then
			trust("goneSaid", from, key) -- (a voice, never a removal: a driver I heard myself stays)
		end
		return
	end
	if d and not d.told then
		-- she has spoken herself: her own word stands; only a newer first-hand word of her state or price is taken (her clock is
		-- not: only she keeps herself listed), and never "paused" (a table cannot hide her)
		local st = STATE[row.state]
		if row.mark == 1 and st ~= "paused" and t - row.age > (d.heard or 0) and (d.state ~= st or d.price ~= row.price) then
			d.state, d.price = st, row.price
			L.changed = true
		end
		return
	end
	if d and d.told then
		local meta = L.told[key]
		if not meta then return end
		if t - row.age >= (d.heard or 0) then -- (a newer word replaces an older one)
			d.state, d.price = STATE[row.state], row.price
			setPlace(d, place)
			d.heard, d.whisperAt = t - row.age, t - row.age
		end
		meta.vouchers[from] = t
		meta.tellers = meta.tellers or {}
		meta.tellers[from] = true
		if row.mark == 1 then
			meta.firsts = meta.firsts or {}
			meta.firsts[from] = true
		end
		L.changed = true
		return
	end
	local ban = TT.ban[from .. "|" .. key]
	if ban and t < ban then L.st.refused = L.st.refused + 1 return end
	if TT.caught[from] then L.st.refused = L.st.refused + 1 return end -- (my own checks marked her: no new row on her word)
	if base().away(key, t) then L.st.refused = L.st.refused + 1 return end -- (her name bounced lately: no row on anybody's word)
	if toldCount() >= K.TOLD_MAX then L.st.refused = L.st.refused + 1 return end
	if trust("toldRow", from, row) == false then L.st.refused = L.st.refused + 1 return end
	W.drivers[key] = buildRow(row, place, from, t)
	L.told[key] = { vouchers = { [from] = t }, firsts = row.mark == 1 and { [from] = true } or {}, tellers = { [from] = true }, since = t }
	L.st.toldTotal = L.st.toldTotal + 1
	L.changed = true
end

-- A table (an M, Z or I of kind f or c) from a driver I asked in turn.
local function turnHeard(key, m)
	local t, a = now(), TT.asked[key]
	if not a or t - a.at > K.TURN_KEEP or (m.what ~= "f" and m.what ~= "c") then L.st.ignored = L.st.ignored + 1 return end
	if m.form == "M" and not L.old[key] then
		-- a 2.6.4 driver (her list form): her rows are read this once; from now on the rounds ask her the old way
		L.old[key] = true
		TT.st.old = TT.st.old + 1
	end
	if not a.got then TT.said[key] = {} end
	a.got, a.done, a.alive = true, true, true
	a.rows = a.rows or 0
	TT.gotAt = t
	TT.st.tables = TT.st.tables + 1
	L.st.lists[m.what] = L.st.lists[m.what] + 1
	local me, said = base().myKey(), TT.said[key]
	for _, row in ipairs(m.rows) do
		if a.rows >= K.TABLE_ROWS then TT.st.cut = TT.st.cut + 1 break end
		a.rows = a.rows + 1
		TT.st.rows = TT.st.rows + 1
		if row.state ~= "g" and type(row.key) == "string" then said[row.key] = true end
		applyTurnRow(row, key, row.place ~= nil and row.place or m.place, t, me)
	end
	if K.SELF_AUDIT and a.rows > 0 and not L.selfAudited[key] then TT.audits[key] = true end
	if L.changed then
		L.changed = false
		W.DriversChanged()
	end
end

-- The rider's own checks under turns (header of this section): one driver's rows at a time, and the rows of a driver they marked.
function turnAudit(t)
	for key in pairs(TT.audits) do
		if L.selfAudited[key] then TT.audits[key] = nil end
	end
	if t - (TT.openAt or -1000) >= K.AUDIT_AFTER and t - TT.auditAt >= K.AUDIT_GAP then
		-- only rows she alone has given for K.SOLE_WAIT s (an honest driver's rows are soon given by another table too, or
		-- the driver answers herself), and only when two at least are such
		for key in pairs(TT.audits) do
			local function sole(_, _, meta)
				if not meta.vouchers[key] or t - (meta.since or t) < K.SOLE_WAIT then return false end
				for v in pairs(meta.vouchers) do if v ~= key then return false end end
				return true
			end
			local n, any = 0, false
			for rk, meta in pairs(L.told) do
				if meta.vouchers[key] then
					any = true
					if sole(rk, nil, meta) then n = n + 1 end
				end
			end
			if not any then
				TT.audits[key] = nil
			elseif n >= 2 then
				TT.audits[key] = nil
				if selfCheck({ key = key }, t, sole) then
					TT.auditAt = t
					TT.st.audits = TT.st.audits + 1
					break
				end
			end
		end
	end
	for key in pairs(L.selfAudited) do
		if not TT.caught[key] and trust("marked", key) == true then
			TT.caught[key] = true
			TT.st.caught = TT.st.caught + 1
			for rk, meta in pairs(L.told) do
				if meta.vouchers[key] then
					meta.vouchers[key] = nil
					if meta.tellers then meta.tellers[key] = nil end
					TT.ban[key .. "|" .. rk] = t + K.SOLE_BAN
					if next(meta.vouchers) == nil then dropTold(rk, "rehome") end
				end
			end
		end
	end
end

-- The told rows under section C's rules: a row lives K.ROW_LIFE s after the last table that carried it; a row one teller
-- alone gave, whose owner did not answer herself in K.ROW_LIFE s, goes and is not taken from that teller for K.SOLE_BAN s.
function expireTurn(t)
	for key, meta in pairs(L.told) do
		local d = W.drivers[key]
		if not d or not d.told then
			L.told[key] = nil
		elseif W.IsHidden(key) then
			dropTold(key, "hidden")
		else
			local live = false
			for _, at in pairs(meta.vouchers) do
				if t - at < K.ROW_LIFE then live = true break end
			end
			local n, only = 0, nil
			for v in pairs(meta.tellers or meta.vouchers) do n, only = n + 1, v end
			if not live then
				dropTold(key, "keep")
			elseif n == 1 and only and t - (meta.since or t) >= K.ROW_LIFE then
				TT.ban[only .. "|" .. key] = t + K.SOLE_BAN
				TT.st.banned = TT.st.banned + 1
				dropTold(key, "sole")
			end
		end
	end
end

local function step()
	local t = now()
	if S.burstAt then
		local turn = turnOn()
		if Mod.home() or (turn and TT.gotAt and TT.gotAt >= S.burstAt and next(L.old) == nil) or not uiShown() then
			S.burstAt = nil -- a home answered, or a table came and no older driver is about (or the window closed): no burst
		elseif t - S.burstAt >= (turn and K.BURST_TURN or K.BURST_WAIT) then
			S.burstAt, S.burstGo = nil, true
			pcall(W.WhisperRound, "full", false, true)
			S.burstGo = false
		end
	end
	if amOpen() then
		if next(L.told) ~= nil then dropAllTold() end
		L.lost = {}
	end
	local on = active()
	local place = on and wantedPlace() or nil -- "" is everything
	local h = L.home
	if h and (not on or not place) then
		loseHome(t) h = nil
	elseif h and h.place ~= "" and place ~= h.place and not W.SamePlace(place, h.place) then
		if place == "" then
			-- from a place to none: the same home, asked for everything at once
			h.place = ""
			if h.state == "home" and not h.ask then h.renewAt = t else h.widen = true end
		else
			loseHome(t) h = nil
		end
	end
	-- (a home made for everything keeps its home when a place is picked: its list covers every place)
	local turn = turnOn()
	if turn then
		if L.home then loseHome(t) end -- (no home with turns: a switch flipped while one was held)
		expireTold(t, true)
	else
		expireTold(t)
	end
	if not on then TT.on, TT.thirdAt, TT.rest = false, nil, nil end
	if on then scanOld(t) whereAsk(t) end
	if on and turn then
		turnStep(t)
	elseif on and place then
		if L.home then
			advanceHome(t)
			h = L.home
			if h and h.state == "home" and K.SELF_AUDIT and h.selfAudited and trust("marked", h.key) == true then
				L.tried[h.key] = t + K.RETRY_SAME
				L.st.rehomed = L.st.rehomed + 1
				caughtHome(t)
				h = nil
			end
			if h and h.judgeAt and t >= h.judgeAt then
				-- the resync is over: a row she gave first-hand that neither the lapse answer nor the resync said again is a driver who left
				h.judgeAt = nil
				local seen = h.resyncSeen or {}
				h.resyncSeen = nil
				for rk, meta in pairs(L.told) do
					if meta.vouchers[h.key] and meta.firsts and meta.firsts[h.key] and not seen[rk] then
						meta.vouchers[h.key], meta.firsts[h.key] = nil, nil
					end
				end
			end
			if h and h.state == "home" and not h.secondDone and t >= h.secondAt then secondOpinion(h, t) end
			if L.second and L.second.gotAt and not L.second.audited and t - L.second.gotAt >= K.SECOND_WINDOW then auditSecond(t) end
		elseif t >= L.nextAt and t - L.lastTry >= K.TRY_GAP then
			chooseHome(t, place)
		end
	end
	for key, until_ in pairs(L.tried) do
		if t >= until_ then L.tried[key] = nil end
	end
	for key, a in pairs(L.asked) do
		if t - a.at > K.ASKED_KEEP then L.asked[key] = nil end
	end
	if L.changed then
		L.changed = false
		W.DriversChanged()
	end
end

-- The clock (hook in Net.Beacons tickBeacon, once a second): section B's upkeep. Nothing while a switch is off.
function Mod.tick()
	if W.RINGS_ON ~= true or W.RINGS_LISTS_ON ~= true then return end -- (a trust part that says "no lists" ends the home in step)
	local ok, err = pcall(step)
	if not ok then L.st.errors, L.lastError = L.st.errors + 1, tostring(err) end
end

---------------------------------------------------------------------------
-- What comes back: an M from my home or my second opinion (Net.RingList hands over f, c and s)
---------------------------------------------------------------------------

function Mod.heardM(addr, name, key, m)
	if not Mod.listsOn() or amOpen() or type(m) ~= "table" then L.st.ignored = L.st.ignored + 1 return end
	local ok, err = pcall(function()
		if turnOn() then return turnHeard(key, m) end -- (2.6.5: a table from a driver I asked in turn)
		local t, a, h = now(), L.asked[key], L.home
		local good = false
		if a and h and t - a.at <= K.ASKED_KEEP then
			if m.what == "s" then
				good = a.what == "s" and L.second ~= nil and L.second.key == key and not L.second.audited
					and (L.second.gotAt == nil or t - L.second.gotAt <= K.SECOND_WINDOW)
			elseif m.what == "f" or m.what == "c" then
				good = a.what == "l" and h.key == key
			end
		end
		if not good then L.st.ignored = L.st.ignored + 1 return end
		local place = m.place -- (the place of a row is f3 of the M it came in; empty: a driver with no set destination)
		local me, added = base().myKey(), 0
		if m.what == "s" then
			L.second.got = true
			L.second.gotAt = L.second.gotAt or t
			h.secondKey = key
			L.lost[key] = nil
		else
			if h.ask then h.ask.got = true end
			if m.what == "f" and a.renew and h.state == "home" and not h.shortKeep then
				-- a lighthouse that took me anew answers a renewal with an f: my subscription lapsed (a 2.6.4 home keeps it 150 s)
				h.shortKeep, h.resync, h.skipRefresh, h.resyncSeen = true, true, true, {}
				L.st.lapsed = L.st.lapsed + 1
				if not h.ask then
					-- her D came first and a tick already took it as the answer (and vouched her rows again): the resync is
					-- pulled in now, and the judge after it still drops what she no longer says
					h.skipRefresh, h.renewAt = nil, t + K.RESYNC_WAIT
				end
			end
			if not h.firstSeen then
				h.firstSeen = true
				if not h.secondDone then h.secondAt = secondDelay(h, t) end
			end
		end
		L.st.lists[m.what] = L.st.lists[m.what] + 1
		-- (2.6.5, a rider of every place: an open driver the second gives counts against the home only when the second holds her
		-- first-hand and she is at the home's place, the one place the home's answer always covers)
		local scoped = m.what == "s" and L.second.scoped and L.second or nil
		for _, row in ipairs(m.rows) do
			if h.resyncSeen and m.what ~= "s" and row.state ~= "g" then h.resyncSeen[row.key] = true end
			local rp = row.place ~= nil and row.place or place -- (a row's own place when parseM gives one)
			if applyRow(row, key, rp, t, me) and (not scoped or (row.mark == 1 and scoped.homeAt and rp and W.SamePlace(rp, scoped.homeAt))) then
				added = added + 1
			end
		end
		if m.what == "s" then
			-- her "not known to me": my rows that only my home vouches for lose their standing and die after SOLE_KEEP
			local sec = L.second
			sec.added = (sec.added or 0) + added
			sec.unknown, sec.flagged = sec.unknown or {}, sec.flagged or {}
			local unknown = sec.unknown
			for _, c in ipairs(m.unknown) do unknown[c] = true end
			local codec = listCodec()
			for rk, meta in pairs(L.told) do
				local d = W.drivers[rk]
				local only = meta.vouchers[h.key] ~= nil
				for v in pairs(meta.vouchers) do
					if v ~= h.key then only = false end
				end
				if d and d.told and only and (a.place == "" or (placeOf(d) and W.SamePlace(placeOf(d), a.place)))
					and (not scoped or (scoped.secondAt and placeOf(d) and W.SamePlace(placeOf(d), scoped.secondAt))) -- (2.6.5: only at her own place does "not known to me" say anything)
					and unknown[codec.code(rk, d.state, d.price, placeOf(d))] then
					if not meta.soleSince then meta.soleSince = t end
					sec.flagged[rk] = true
				end
			end
		end
		if L.changed then
			L.changed = false
			W.DriversChanged()
		end
	end)
	if not ok then L.st.errors, L.lastError = L.st.errors + 1, tostring(err) end
end

---------------------------------------------------------------------------
-- What the open-window rounds may still ask (hook in the round's consider step)
---------------------------------------------------------------------------

-- A driver who opens knowing no ring member: the round Net.Rings starts at this second asks only her favourites and the
-- drivers she has seen (no founders, no starter names, no names passed on).
function Mod.openRound()
	S.openRoundAt = base().now()
end

-- The closed window (the switch alone): presence goes only to those who are looking. A player whose window is closed and who
-- is not an open driver asks nobody but her favourites (the "favourite online" toast) and seen drivers last seen at a place
-- she watches (the watch toast), each at most once per K.CLOSED_GAP. Everything else she would have asked (the rounds every
-- 5 minutes, the login round, names passed on in a K) waits until she opens the window. A press of "Ping drivers" is never held,
-- and the sender of a "[Wuber]" advert just seen in chat is asked once (Mod.skip).
-- The closed window's one question goes to the favourite or watched-place driver asked longest ago (never asked: first). A
-- pick that the round could not ask (not in its list) does not hold the next round up.
local function closedPick(t)
	if S.closedPickT == t then return S.closedPick end
	local fb = base().fb
	local prev = S.closedPick
	S.closedMissed = (prev and S.closedPickT and (fb.qAt[prev] or -1) < S.closedPickT) and prev or nil
	local best, bestAt
	local seen, favs = base().seenList(), (W.db and W.db.favs) or {}
	local function consider(key)
		if type(key) ~= "string" or W.IsHidden(key) then return end
		local q = fb.qAt[key] or -1
		if best == nil or q < bestAt or (q == bestAt and key < best) then best, bestAt = key, q end
	end
	for key in pairs(favs) do consider(key) end
	if W.IsWatched then
		for key, s in pairs(seen) do
			local d = W.drivers[key]
			local place = (d and not d.told and d.dest) or (type(s) == "table" and s.place) or nil
			if not favs[key] and place ~= nil and W.IsWatched(place) == true then consider(key) end
		end
	end
	S.closedPickT, S.closedPick = t, best
	return best
end

local function closedSkip(e)
	local fits = e.fav == true
	if not fits and W.IsWatched then
		local s = base().seenList()[e.key]
		local d = W.drivers[e.key]
		local place = (d and not d.told and d.dest) or (type(s) == "table" and s.place) or nil
		fits = place ~= nil and W.IsWatched(place) == true
	end
	if not fits then return true end
	local q = base().fb.qAt[e.key]
	if q ~= nil and now() - q < K.CLOSED_GAP then return true end
	-- (2.6.5) one question in K.CLOSED_GAP in all, to one of them, while the window is closed: the one asked longest ago
	local t = now()
	if S.closedAt and t - S.closedAt < K.CLOSED_GAP and S.closedAt ~= t then return true end
	if S.closedAt == t and S.closedKey ~= e.key then return true end
	local pick = closedPick(t)
	if pick and pick ~= e.key and S.closedMissed ~= pick then return true end
	S.closedAt, S.closedKey = t, e.key
	return false
end

-- True: this driver is not asked by this round. With a home, an open-window round asks only favourites, names waiting to be
-- confirmed and older-version drivers (each at most once per OLD_GAP); everybody else is the lighthouse's business. Forced
-- rounds ("Ping drivers") and the closed window's rounds are as in section A.
-- round: the round's own list (see amOpenIn); without it "am I an open driver?" is asked every time, as before.
function Mod.skip(e, scope, force, round)
	local function amOpen() return amOpenIn(round) end
	-- (2.6.5) with turns running and the window open, the turn is the one asker: the rounds (the window's opening round, the
	-- minute rounds, the confirm rounds) ask only drivers of an older version, each at most once per K.OLD_GAP; the names of
	-- my saved list and names to confirm wait for the turn (askUnknown), unless an older driver is about: then the rounds ask
	-- every name not known to be updated, on the same K.OLD_GAP. A rider who knows nobody (no driver heard, no saved name to
	-- ask) has the rounds as before.
	if not force and Mod.listsOn() and turnOn() and (uiShown() or S.openRoundAt == base().now()) and not amOpen() and (turnActive(now()) or #openCandidates(now(), true) > 0) then
		if not oldDriver(e.key) then
			-- (older drivers are about: a name of unknown version may be one, and no table names her: the round asks her too)
			local d = W.drivers[e.key]
			local known = type(d) == "table" and (d.told or (d.ver ~= nil and W.VerAtLeast(d.ver, turnMin()) == true)) -- (a table's row: the turn has her)
			-- (the round as the window opens asks all such names, as before: older drivers answer no table)
			local opening = not TT.on or S.burstGo or (TT.openAt ~= nil and now() - TT.openAt <= K.OPEN_THIRD)
			if known then return true end
			if scope == "confirm" then return false end -- (a name passed on in a K: asked at once, as before; no table has her)
			if next(L.old) == nil and not opening then return true end
			-- (asked before and silent: not driving now; such a name waits K.UNKNOWN_ROUND)
			local t, at = now(), L.oldAsked[e.key]
			if at and t - at < K.UNKNOWN_ROUND and not W.drivers[e.key] then return true end
		end
		local t, at = now(), L.oldAsked[e.key]
		if at and t - at < K.OLD_GAP then return true end
		L.oldAsked[e.key] = t
		return false
	end
	if S.openRoundAt == base().now() and scope == "full" and not force then return not (e.fav or e.seen) end
	local own = not force or S.autoAt == base().now() -- (the silent-channel round is the client's own; "Ping drivers" is a press)
	if Mod.on() and own and not amOpen() and not uiShown() and (scope ~= "full" or force or S.loginRound == base().now()) then
		-- a "[Wuber]" advert just seen in chat and not asked about yet: ask its sender, as without the build (the [Book] link)
		local fb = base().fb
		local adv, q = fb.advertHeard[e.key], fb.qAt[e.key]
		if adv and now() - adv.at < base().NETK.ADVERT_FRESH and (not q or adv.at > q) then return false end
		return closedSkip(e)
	end
	if force and S.autoAt ~= base().now() then return false end
	if scope == "full" and Mod.on() and amOpen() then
		-- an open driver whose ring has members is told about them by the ring: the open-window round asks only favourites and names to confirm
		local rings = W.Mod("Net.Rings")
		if rings and type(rings.size) == "function" and rings.size() > 0 then return not (e.fav or e.unconfirmed) end
	end
	if scope ~= "full" or not Mod.listsOn() then return false end
	if turnOn() and turnActive(now()) then return false end -- (turns on, window not shown: the rounds as before)
	local h = L.home
	if not h or h.state ~= "home" then return false end
	if e.fav or e.unconfirmed then return false end
	if L.old[e.key] then
		local t, at = now(), L.oldAsked[e.key]
		if at and t - at < K.OLD_GAP then return true end
		L.oldAsked[e.key] = t
		return false
	end
	return true
end

-- Plain numbers: questions sent by kind, failures, the back-off of the search, rows told, rows dropped by rule.
function Mod.listStats()
	local s = L.st
	return { questions = { l = s.l, s = s.s }, failures = s.failures, fails = L.fails, nextAt = L.nextAt,
		backingOff = L.nextAt > now(), homes = s.homes, rehomed = s.rehomed, told = toldCount(), toldTotal = s.toldTotal,
		dropped = { g = s.dropped.g, sole = s.dropped.sole, keep = s.dropped.keep, hidden = s.dropped.hidden, open = s.dropped.open, rehome = s.dropped.rehome },
		lists = { f = s.lists.f, c = s.lists.c, s = s.lists.s }, ignored = s.ignored, refused = s.refused,
		replaced = s.replaced, errors = s.errors, notTaken = s.notTaken, lapsed = s.lapsed, whereQ = s.whereQ, farChecks = s.farChecks, seconds = s.lists.s, home = Mod.home(),
		sync = { breaks = s.syncBreaks, unread = s.syncUnread, read = s.syncRead }, turn = Mod.turnStats() }
end

-- Section C's numbers (copies): questions by why, tables read, rows read and cut, told rows asked, bounces, sole rows banned.
function Mod.turnStats()
	local out = {}
	for k, v in pairs(TT.st) do out[k] = v end
	out.on = turnOn()
	return out
end
