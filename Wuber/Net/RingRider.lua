-- Module: Net.RingRider
-- Purpose: The rider side of the rings build, today's messages only: who is asked first in a whisper round (seen names in a
--   fresh random order, founders and built-in names last), the back-off after rounds that nobody answers, and the short
--   random wait before the first question when the window opens.
--   Part of the rings build: all of it sits behind W.RINGS_ON (Core.Base, off) and does nothing at load but define
--   functions and its constants table.
-- API: Mod.on, Mod.tier, Mod.hold, Mod.stats, Mod.reset
-- Internals: K (the constants table), S (the state of this session), judge, track
-- Uses: Core.Base; at call time Net.Base (fb, NETK, now), Net.Discovery (round), W.After
-- Later: the lists half (Mod.want, Mod.home, Mod.told) comes in a later part of the same file
-- Events: none; its one-shot timers are started only from the two hooks in Net.Discovery while the switch is on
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
-- later) resets it. A forced round ("Ping drivers", the silent-channel round) is never held back or delayed.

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
	return { fails = S.fails, nextAt = S.nextAt, backingOff = S.nextAt > 0, held = S.held, deferred = S.deferred,
		rounds = S.rounds, failed = S.failed, starts = starts }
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
		if (d.heard or 0) > at then return true end
	end
	return false
end

-- The verdict on one round, 8 s after its last question.
local function judge(cur)
	local fb = base().fb
	S.rounds = S.rounds + 1
	local answered = next(W.drivers) ~= nil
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
	if force then
		-- "Ping drivers" and the silent-channel round always go; they are judged like any round
		track(t)
		return false
	end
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
