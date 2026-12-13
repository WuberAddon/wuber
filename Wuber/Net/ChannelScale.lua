-- Module: Net.ChannelScale
-- Purpose: What a driver's D says and does on the LIVE channel from the walk's name 2 on (2.6.5, the network spec of
--   13 Dec 2026: B3, B4, B6's row life, B7, B12). Every member hears every message, so the traffic of a world stays bounded
--   whatever the number of drivers:
--   * B3: "still here" (her unchanged D) every K.EVERY s, moved by up to K.JITTER; a change goes at once (changes close
--     together go as one: the beacon's own NETK.BEACON_GAP); her X (closed) is never held.
--   * B7, the governor: she counts the messages she heard on LIVE in the last K.RATE_WINDOW s (her own echo too) and the
--     drivers she heard on our channels in the last K.DRIVERS_WINDOW s. From K.T a minute her "still here" waits
--     K.STILL_WAIT..2 x K.STILL_WAIT s and a change K.DEFER_MIN..K.DEFER_MAX s, then is looked at again; only the newest
--     D ever goes (the beacon's own wait). Below K.T a D goes with the chance (K.T - rate) x K.SHARE / drivers heard (1
--     while that is 1 or more, so a small world is never held): every driver hears the same count at the same moment, and
--     without it hundreds of waiting drivers would all go in the second the count dips under K.T. Each wait in a row
--     doubles, up to K.WAIT_MAX (the drivers that wait are not heard, so their number is not known: the doubling keeps
--     the ones looking again in any second few). Nothing about it goes on the wire.
--   * B4: while her LIVE is WuberNet none of this applies: she speaks there as 2.6.4 did (a D every NETK.BEACON_EVERY s,
--     a channel question answered the old way), because old clients drop a driver 150 s after her last D.
--   * B12: her D carries the place of her LIVE name in the walk (field 27, a number; empty when she is on no channel or
--     paused). A D heard by whisper names that place for Net.ChannelSlots (a D heard on a channel names that channel).
--   * B6: a row last heard on a channel from name 2 on lives K.TTL s (Mod.lives); on WuberNet today's 150 s rule. An X, a
--     bounce of a whisper to her (the existing code drops the row) or her own newer word end it at once.
-- API: none
-- Internals: K, Mod.decide (pure, for the scale test), Mod.rate, Mod.drivers, Mod.noteHeard, Mod.probe, Mod.active,
--   Mod.lives, Mod.status, Mod.reset; hook slots on Net.Beacons: scaleHold, scaleEvery, scaleWire, scaleHeard
-- Uses: Core.Base, Net.Base, Net.Beacons, Net.ChannelSlots
-- Later: Net.Rings (lives), Net.ChannelSlots (noteHeard, probe)
-- Events: none
-- Standalone: no
-- Test: tests/net/channel_scale_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelScale", { "Core.Base", "Net.Base", "Net.Beacons", "Net.ChannelSlots" })

local K = {
	T = 20,              -- messages a minute heard on LIVE from which "still here" and changes wait
	EVERY = 300,         -- s between two "still here" (name 2 on)
	JITTER = 0.1,        -- ... moved by up to a tenth
	DEFER_MIN = 2,       -- s a held change waits ...
	DEFER_MAX = 15,      -- ... up to this
	STILL_WAIT = 30,     -- s a held "still here" waits at least (plus up to the same again)
	RATE_WINDOW = 60,    -- s of LIVE traffic counted
	DRIVERS_WINDOW = 1800, -- s a driver heard on our channels counts
	SHARE = 3,           -- below K.T: the go chance is (K.T - rate) x SHARE / drivers heard
	WAIT_MAX = 900,      -- s: each wait in a row doubles up to this
	TTL = 660,           -- s a row last heard on a channel lives (name 2 on)
}
Mod.K = K

local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local SlotsMod = W.Mod("Net.ChannelSlots")
local now = BaseMod.now

local S = { heard = {}, drivers = {}, probe = false, held = 0, tries = 0 }

---------------------------------------------------------------------------
-- The pure rule (the scale test plays thousands of drivers with it)
---------------------------------------------------------------------------

-- Whether a D goes now: 0 = now, else the seconds to wait (then it is looked at again). rate: LIVE messages in the last
-- minute; changed: a change (or the first D after opening); r, r2: random numbers in [0, 1); n: drivers heard (herself too);
-- tries: waits in a row before this look.
function Mod.decide(rate, changed, r, n, r2, tries)
	rate, r, r2 = tonumber(rate) or 0, r or math.random(), r2 or math.random()
	if rate < K.T and r < (K.T - rate) * K.SHARE / math.max(1, tonumber(n) or 1) then return 0 end
	local wait = changed and (K.DEFER_MIN + r2 * (K.DEFER_MAX - K.DEFER_MIN)) or (K.STILL_WAIT * (1 + r2))
	return math.min(wait * 2 ^ math.min(tonumber(tries) or 0, 10), K.WAIT_MAX)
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

-- Drivers heard on our channels lately, herself too.
function Mod.drivers()
	prune(now())
	local n = 1
	for _ in pairs(S.drivers) do n = n + 1 end
	return n
end

function Mod.rate()
	prune(now())
	return #S.heard
end

-- The next D goes at once (Net.ChannelSlots: a LIVE test).
function Mod.probe()
	S.probe = true
end

-- Whether the rules of this file apply: the slots on, in a channel of ours that is not WuberNet (B4), not paused.
function Mod.active()
	if not (SlotsMod.on and SlotsMod.on()) or not W.OnNetwork() then return false end
	local C = W.Mod("Net.Channels")
	if C.off and C.off() then return false end
	local i = SlotsMod.placeOf and SlotsMod.placeOf(W.CHANNEL)
	return i ~= nil and i > 1
end
local active = Mod.active

---------------------------------------------------------------------------
-- The hooks in Net.Beacons
---------------------------------------------------------------------------

-- W.SendBeacon, before a D goes on the channel: 0 = go, else hold it that many seconds (the beacon's own wait then
-- sends the newest D).
BeaconsMod.scaleHold = function(changed, first)
	if not active() then return 0 end
	if S.probe then
		S.probe = false
		return 0
	end
	local wait = Mod.decide(Mod.rate(), changed or first, math.random(), Mod.drivers(), math.random(), S.tries)
	if wait > 0 then
		S.held, S.tries = S.held + 1, S.tries + 1
		W.net.chanScaleHeld = (W.net.chanScaleHeld or 0) + 1
	else
		S.tries = 0
	end
	return wait
end

-- W.SendBeacon, after a D: when the next "still here" is due (nil: today's minute, as on WuberNet).
BeaconsMod.scaleEvery = function()
	if not active() then return nil end
	return K.EVERY * (1 + (math.random() * 2 - 1) * K.JITTER)
end

-- beaconArgs: D field 27, the place of LIVE in the walk while this client is in it and not paused (else nil: empty).
BeaconsMod.scaleWire = function()
	local i = SlotsMod.place and SlotsMod.place()
	return i and tostring(i) or nil
end

-- heardBeacon: a D heard on a channel keeps when and where (its row's life); a D heard by whisper names its place.
BeaconsMod.scaleHeard = function(d, f, via)
	if via == "CHANNEL" then
		local l = SlotsMod.lastChan and SlotsMod.lastChan()
		local i = l and SlotsMod.placeOf and SlotsMod.placeOf(l)
		d.chanAt, d.chanPlace = d.heard, i
		return
	end
	local i = (f[27] or ""):match("^%d+$") and tonumber(f[27]) or nil
	if i and SlotsMod.noteNamed then SlotsMod.noteNamed(d.key, i) end
end

-- Net.Rings (the expiry pass): a row last heard on a channel from name 2 on lives K.TTL s since then (false: today's rule).
function Mod.lives(d, t)
	if type(d) ~= "table" or not d.chanAt or not d.chanPlace or d.chanPlace <= 1 then return false end
	if not (SlotsMod.on and SlotsMod.on()) then return false end
	return t - d.chanAt <= K.TTL
end

function Mod.status()
	return { rate = Mod.rate(), drivers = Mod.drivers(), held = S.held, active = active() }
end

function Mod.reset()
	S.heard, S.drivers, S.probe, S.held, S.tries = {}, {}, false, 0, 0
end
