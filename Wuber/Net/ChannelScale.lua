-- Module: Net.ChannelScale
-- Purpose: The scale guard of the LIVE channel (2.6.5, the maintainer, 13 Dec 2026: Wuber must scale to a million users):
--   the channel traffic of a world stays bounded whatever the number of drivers. Every member hears every message, so
--   every driver counts the last minute's messages on LIVE (her own echo too) and the drivers she heard on any of our
--   channels, and decides alone:
--   * "still here" (her unchanged D) at most every Mod.every() s: max(K.FLOOR, drivers heard x K.PER_DRIVER,
--     K.FLOOR x heard rate / K.T), up to K.EVERY_MAX, each moved by up to K.JITTER; it waits while the heard rate is
--     K.T a minute or more.
--   * a change (open, closed, place, state, full) goes at once while the heard rate is under K.T, with a falling chance
--     up to K.BUSY (1 message every 2 s), and above it waits K.DEFER_MIN..K.DEFER_MAX s and is coalesced with any
--     newer change (the beacon's own wait: only the newest D ever goes). Her X (closed) is never held.
--   * the D says her interval (field 26) and, open K.LONG_RUN s or more this session, "1" (field 27): a rider who heard
--     her D on a channel keeps her row for K.TTL_TIMES intervals plus K.TTL_PAD (Mod.lives), and weights long-running
--     drivers K.LONG_WEIGHT times in its shuffle of whom to ask (W.AskWeightKey: a per-client weighted shuffle, never
--     "first", so no driver becomes everybody's first).
--   Only while the slot plan is on (Net.ChannelSlots) and this client is on the network; otherwise the beacon keeps
--   today's minute.
-- API: W.AskWeightKey
-- Internals: K, Mod.everyFor, Mod.decide (pure, for the scale test), Mod.every, Mod.rate, Mod.drivers, Mod.noteHeard,
--   Mod.probe, Mod.lives, Mod.reset; hook slots on Net.Beacons: scaleHold, scaleEvery, scaleWire, scaleHeard
-- Uses: Core.Base, Net.Base, Net.Beacons, Net.ChannelSlots
-- Later: Net.Rings (lives), Net.RingRider (W.AskWeightKey)
-- Events: none
-- Standalone: no
-- Test: tests/net/channel_scale_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelScale", { "Core.Base", "Net.Base", "Net.Beacons", "Net.ChannelSlots" })

local K = {
	T = 20,              -- messages a minute on LIVE that every driver aims under
	BUSY = 30,           -- a minute: above it changes wait too (1 message every 2 s)
	FLOOR = 300,         -- s: "still here" never more often than every 5 minutes
	PER_DRIVER = 10,     -- s per driver heard
	EVERY_MAX = 21600,   -- s (6 h)
	JITTER = 0.1,
	DEFER_MIN = 2,       -- s a held change waits ...
	DEFER_MAX = 15,      -- ... up to this
	STILL_WAIT = 30,     -- s a held "still here" waits at least (plus up to the same again)
	RATE_WINDOW = 60,    -- s of LIVE traffic counted
	DRIVERS_WINDOW = 1800, -- s a driver heard on a channel counts
	TTL_TIMES = 2.5,
	TTL_PAD = 60,
	LONG_RUN = 10800,    -- s open this session: a long-running driver (3 h)
	LONG_WEIGHT = 2,
}
Mod.K = K

local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local SlotsMod = W.Mod("Net.ChannelSlots")
local now = BaseMod.now

local S = { heard = {}, drivers = {}, probe = false, openedAt = nil, held = 0 }

---------------------------------------------------------------------------
-- The pure rules (the scale test plays thousands of drivers with them)
---------------------------------------------------------------------------

-- The "still here" interval for this many drivers heard and this LIVE rate (messages a minute).
function Mod.everyFor(drivers, rate)
	local e = math.max(K.FLOOR, (tonumber(drivers) or 0) * K.PER_DRIVER, K.FLOOR * (tonumber(rate) or 0) / K.T)
	return math.min(e, K.EVERY_MAX)
end

-- Whether a D goes now: 0 = now, else the seconds to wait. rate: LIVE messages in the last minute; changed: a change
-- (or the first D after opening); r: a random number in [0, 1).
function Mod.decide(rate, changed, r)
	r = r or math.random()
	if changed then
		if rate < K.T then return 0 end
		if rate < K.BUSY and r < (K.BUSY - rate) / (K.BUSY - K.T) then return 0 end
		return K.DEFER_MIN + r * (K.DEFER_MAX - K.DEFER_MIN)
	end
	if rate < K.T then return 0 end
	return K.STILL_WAIT * (1 + r)
end

---------------------------------------------------------------------------
-- What this client heard
---------------------------------------------------------------------------

local function prune(t)
	local keep = {}
	for _, at in ipairs(S.heard) do
		if t - at < K.RATE_WINDOW then keep[#keep + 1] = at end
	end
	S.heard = keep
	for k, at in pairs(S.drivers) do
		if t - at > K.DRIVERS_WINDOW then S.drivers[k] = nil end
	end
end

-- Net.ChannelSlots: a message heard on one of our channels (live: on LIVE; kind "echo": our own came back there).
function Mod.noteHeard(live, kind, key)
	local t = now()
	if live then S.heard[#S.heard + 1] = t end
	if kind == "D" and key then S.drivers[key] = t end
	if #S.heard > 400 then prune(t) end
end

function Mod.rate()
	prune(now())
	return #S.heard
end

function Mod.drivers()
	prune(now())
	local n = 1 -- (herself)
	for _ in pairs(S.drivers) do n = n + 1 end
	return n
end

function Mod.every()
	return Mod.everyFor(Mod.drivers(), Mod.rate())
end

-- The next D goes at once (Net.ChannelSlots: a LIVE check).
function Mod.probe()
	S.probe = true
end

local function active()
	if not (SlotsMod.on and SlotsMod.on()) or not W.OnNetwork() then return false end
	local C = W.Mod("Net.Channels")
	return not (C.off and C.off())
end

---------------------------------------------------------------------------
-- The hooks in Net.Beacons
---------------------------------------------------------------------------

-- W.SendBeacon, before a D goes on the channel: 0 = go, else hold it that many seconds (the beacon's own wait then
-- sends the newest D).
BeaconsMod.scaleHold = function(changed, first)
	if first then S.openedAt = now() end
	if not active() then return 0 end
	if S.probe then
		S.probe = false
		return 0
	end
	local wait = Mod.decide(Mod.rate(), changed or first, math.random())
	if wait > 0 then
		S.held = S.held + 1
		W.net.chanScaleHeld = (W.net.chanScaleHeld or 0) + 1
	end
	return wait
end

-- W.SendBeacon, after a D: when the next "still here" is due (nil: today's minute).
BeaconsMod.scaleEvery = function()
	if not active() then return nil end
	return Mod.every() * (1 + (math.random() * 2 - 1) * K.JITTER)
end

-- beaconArgs: D fields 26 (the interval, whole seconds) and 27 ("1": open K.LONG_RUN s or more), or nil.
BeaconsMod.scaleWire = function()
	S.openedAt = S.openedAt or now()
	if not active() then return nil end
	local long = (now() - S.openedAt >= K.LONG_RUN) and "1" or nil
	return tostring(math.floor(Mod.every() + 0.5)), long
end

-- heardBeacon: what a heard D says of her interval (kept from her last D that had one).
BeaconsMod.scaleHeard = function(d, f, via)
	local e = (f[26] or ""):match("^%d+$") and tonumber(f[26]) or nil
	d.every = (e and e >= K.FLOOR and e <= K.EVERY_MAX) and e or nil
	d.longRun = f[27] == "1" or nil
	if via == "CHANNEL" then d.chanAt = d.heard end
end

-- Net.Rings (the expiry pass): a row heard on a channel lives K.TTL_TIMES of its interval since then.
function Mod.lives(d, t)
	if type(d) ~= "table" or not d.every or not d.chanAt then return false end
	if not (SlotsMod.on and SlotsMod.on()) or not W.OnNetwork() then return false end
	return t - d.chanAt <= d.every * K.TTL_TIMES + K.TTL_PAD
end

-- Net.RingRider's order of whom to ask (a per-client shuffle): the sort key of a driver, smaller is asked sooner. A
-- long-running driver is weighted K.LONG_WEIGHT (the weighted shuffle's key 1 - (1 - u)^(1/w), which is u itself for
-- weight 1: everybody else is ordered exactly as before); never always first.
function W.AskWeightKey(key)
	local d = key and (W.drivers[key] or W.hiddenDrivers[key]) or nil
	local u = math.random()
	if not (type(d) == "table" and d.longRun) then return u end
	return 1 - (1 - u) ^ (1 / K.LONG_WEIGHT)
end

function Mod.status()
	return { rate = Mod.rate(), drivers = Mod.drivers(), every = Mod.every(), held = S.held, active = active() }
end

function Mod.reset()
	S.heard, S.drivers, S.probe, S.openedAt, S.held = {}, {}, false, nil, 0
end
