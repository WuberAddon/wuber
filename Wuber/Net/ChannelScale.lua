-- Module: Net.ChannelScale
-- Purpose: What a driver's D says and does on the LIVE channel, every name of the walk (2.6.5, the network spec of
--   13 Dec 2026: B3, B4, B6's row life, B7, B12). Every member hears every message, so the traffic of a world stays bounded
--   whatever the number of drivers:
--   * B3: "still here" (her unchanged D) every K.EVERY s, moved by up to K.JITTER; a change goes at once (changes close
--     together go as one: the beacon's own NETK.BEACON_GAP); her X (closed) is never held.
--   * B7, the governor: she counts the drivers' rows (D and X, K.PER_SENDER of one player at most, so no one account can
--     hold the others' rows off the name) she heard on LIVE in the last K.RATE_WINDOW s (her own echo too) and the
--     drivers she heard on our channels in the last K.DRIVERS_WINDOW s. Her first D after opening or joining is never
--     held. From K.T a minute her "still here" waits
--     K.STILL_WAIT..2 x K.STILL_WAIT s and a change K.DEFER_MIN..K.DEFER_MAX s, then is looked at again; only the newest
--     D ever goes (the beacon's own wait). Below K.T a D goes with the chance (K.T - rate) x K.SHARE / drivers heard (1
--     while that is 1 or more, so a small world is never held): every driver hears the same count at the same moment, and
--     without it hundreds of waiting drivers would all go in the second the count dips under K.T. Each wait in a row
--     doubles, up to K.WAIT_MAX (the drivers that wait are not heard, so their number is not known: the doubling keeps
--     the ones looking again in any second few). Nothing about it goes on the wire.
--   * B4: faction first, her LIVE is never WuberNet; on WuberNet, where the bridge (Net.ChannelSlots) holds it, none of
--     this applies: she speaks there as 2.6.4 did (a D every NETK.BEACON_EVERY s, a channel question answered the old
--     way), because old clients drop a driver 150 s after her last D.
--   * B12: her D carries the place of her LIVE name in the walk (field 27, a number; empty when she is on no channel or
--     paused). A D heard by whisper names that place for Net.ChannelSlots (a D heard on a channel names that channel).
--   * B7 v4, the floor: a driver whose last D on LIVE went her own figure ago or more (K.FLOOR_MIN..K.FLOOR_MAX s, drawn
--     once a shift) sends her "still here" at a next look, as long as she hears under K.FLOOR_HARD a minute there; past
--     her figure she looks again every K.FLOOR_LOOK s (moved by half), her chance doubling every K.FLOOR_DOUBLE s, so the
--     ones longest past it go first and a busy world's waiting drivers never all go in one second.
--   * B7 v3, a lone change (no other change of hers in K.LONE_GAP s, after her first D on LIVE): goes within K.LONE_MAX s
--     while she hears under K.LONE_HARD a minute: she looks every K.LONE_LOOK s (moved by half) with the chance K.LONE_P,
--     doubling every K.LONE_DOUBLE s, divided by (1 + changes heard on LIVE in the last K.CHG_WINDOW s) squared, so 300
--     drivers changing in the same seconds spread out (the listener tells a change from a "still here" by the D's own
--     fields, nothing on the wire). After K.LONE_MAX s, or a further change, as built.
--   * B6: a row last heard on a name of the walk lives K.TTL s (Mod.lives); on WuberNet today's 150 s rule; v2: once
--     this client has left that name, K.AFTER_LEAVE s more at most. An X, a bounce of a whisper to her (the existing code
--     drops the row) or her own newer word end it at once.
-- API: none
-- Internals: K, Mod.decide and Mod.hold (pure, for the scale test), Mod.rate, Mod.changes, Mod.drivers, Mod.noteHeard,
--   Mod.noteChange, Mod.active,
--   Mod.lives, Mod.status, Mod.reset; hook slots on Net.Beacons: scaleHold, scaleEvery, scaleWire, scaleHeard
-- Uses: Core.Base, Net.Base, Net.Beacons, Net.ChannelSlots
-- Later: the ring layer's expiry pass (lives), Net.ChannelSlots (noteHeard)
-- Events: none
-- Standalone: no
-- Test: tests/net/channel_scale_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelScale", { "Core.Base", "Net.Base", "Net.Beacons", "Net.ChannelSlots" })

local K = {
	T = 20,              -- messages a minute heard on LIVE from which "still here" and changes wait
	EVERY = 300,         -- s between two "still here" (the walk's names)
	JITTER = 0.1,        -- ... moved by up to a tenth
	DEFER_MIN = 2,       -- s a held change waits ...
	DEFER_MAX = 15,      -- ... up to this
	STILL_WAIT = 30,     -- s a held "still here" waits at least (plus up to the same again)
	RATE_WINDOW = 60,    -- s of LIVE traffic counted
	PER_SENDER = 2,      -- messages of one player counted in that window at most
	DRIVERS_WINDOW = 1800, -- s a driver heard on our channels counts
	SHARE = 3,           -- below K.T: the go chance is (K.T - rate) x SHARE / drivers heard
	WAIT_MAX = 900,      -- s: each wait in a row doubles up to this
	TTL = 660,           -- s a row last heard on a channel lives (the walk's names)
	AFTER_LEAVE = 150,   -- s it lives at most once this client has left the name it was heard on
	FLOOR_MIN = 480,     -- s: her floor (drawn once a shift between these two): after her last D on LIVE this long ...
	FLOOR_MAX = 540,     -- (v4: 560 and 24 left the 200 + 20 test 5 s of room)
	FLOOR_HARD = 27,     -- ... her "still here" goes while she hears under this many a minute there
	FLOOR_LOOK = 4,      -- s (moved by half either way) between two looks of a driver past her floor
	FLOOR_DOUBLE = 10,   -- s past the floor in which her go chance doubles
	LONE_GAP = 120,      -- s: a change with no other change of hers this long before it is a lone change ...
	LONE_HARD = 28,      -- ... it goes while she hears under this many a minute (the spec's 30 less 2 in flight) ...
	LONE_MAX = 15,       -- ... within this many seconds of the change
	LONE_P = 0.15,       -- the lone change's go chance at a look, ...
	LONE_DOUBLE = 3,     -- ... doubling every this many seconds after the first 2 ...
	LONE_LOOK = 1,       -- s (moved by half either way) between its looks
	CHG_WINDOW = 30,     -- s: changes heard on LIVE this recently divide the lone chance (squared; v4: 30, not 10: with
	                     -- 10, 300 drivers' changes held at 27 a minute all went in one second once the window emptied)
}
Mod.K = K

local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local SlotsMod = W.Mod("Net.ChannelSlots")
local now = BaseMod.now

-- heard: times of LIVE messages; from: key -> the times of hers counted there; drivers: key -> last heard; sigs: key -> her last D's fields that make a change;
-- changes: times of changes heard on LIVE; floorFig: this shift's floor; change: { at, lone } her change waiting to go;
-- changeAt: when her last change began
local S = { heard = {}, from = {}, drivers = {}, sigs = {}, changes = {}, held = 0, tries = 0, lastD = nil, floor = 0, lone = 0,
	floorFig = nil, change = nil, changeAt = -1e9 }

---------------------------------------------------------------------------
-- The pure rule (the scale test plays thousands of drivers with it)
---------------------------------------------------------------------------

-- Whether a D goes now: 0 = now, else the seconds to wait (then it is looked at again). rate: LIVE messages in the last
-- minute; changed: a change (or the first D after opening); r, r2: random numbers in [0, 1); n: drivers heard (herself too);
-- tries: waits in a row before this look.
function Mod.decide(rate, changed, r, n, r2, tries)
	rate, r, r2 = tonumber(rate) or 0, r or math.random(), r2 or math.random()
	-- (v4: a driver who has waited already goes with her chance divided by 1 + her waits. Drivers heard undercount the
	-- drivers waiting, who are silent: with every chance whole, waits that ended in the same second took LIVE to 30 in a
	-- minute at 3,000 drivers. A first look keeps it whole: a small world still goes at once)
	if rate < K.T and r < (K.T - rate) * K.SHARE / math.max(1, tonumber(n) or 1) / (1 + (tonumber(tries) or 0)) then return 0 end
	local wait = changed and (K.DEFER_MIN + r2 * (K.DEFER_MAX - K.DEFER_MIN)) or (K.STILL_WAIT * (1 + r2))
	return math.min(wait * 2 ^ math.min(tonumber(tries) or 0, 10), K.WAIT_MAX)
end

-- The same with B7 v3's floor and lone change (pure too). since: seconds since her last D on LIVE (nil: none yet this
-- shift). o (optional): floor = her figure (default K.FLOOR_MAX), lone = this is a lone change, age = seconds since that
-- change, changes = changes heard on LIVE in the last K.CHG_WINDOW s. Returns the wait (0 = go) and whether the floor
-- sent it.
function Mod.hold(rate, changed, r, n, r2, tries, since, o)
	rate, r, r2 = tonumber(rate) or 0, r or math.random(), r2 or math.random()
	o = type(o) == "table" and o or {}
	local n2 = math.max(1, tonumber(n) or 1)
	local floor = tonumber(o.floor) or K.FLOOR_MAX
	local age = tonumber(o.age) or 0
	if changed and o.lone and age <= K.LONE_MAX then
		-- (a small world: at once, as the governor would; else the lone chance, spread by the changes heard just now)
		if (tonumber(tries) or 0) == 0 and rate < K.T and r < (K.T - rate) * K.SHARE / n2 then return 0, false end
		if rate < K.LONE_HARD then
			local p = K.LONE_P * 2 ^ (math.max(0, age - 2) / K.LONE_DOUBLE) / (1 + (tonumber(o.changes) or 0)) ^ 2
			if r2 < p then return 0, false end
		end
		return K.LONE_LOOK * (0.5 + r), false
	end
	if since and since >= floor then
		-- (past her floor: while under K.FLOOR_HARD are heard she goes with a chance that doubles every K.FLOOR_DOUBLE s;
		-- either way she looks again within seconds, so a held change never waits the governor's long waits past it)
		local p = (K.FLOOR_HARD - rate) * K.SHARE / n2 * 2 ^ math.min((since - floor) / K.FLOOR_DOUBLE, 20)
		if rate < K.FLOOR_HARD and r < p then return 0, not changed end
		return K.FLOOR_LOOK * (0.5 + r2), false
	end
	local wait = Mod.decide(rate, changed, r, n, r2, tries)
	if wait > 0 and since then
		local left = floor - since
		if left > 0 then wait = math.min(wait, left + 0.5) end
	end
	return wait, false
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
	for k, at in pairs(S.from) do
		if t - (at[#at] or 0) >= K.RATE_WINDOW then S.from[k] = nil end
	end
	keep = {}
	for _, at in ipairs(S.changes) do
		if t - at < K.CHG_WINDOW then keep[#keep + 1] = at end
	end
	S.changes = keep
	for k, at in pairs(S.drivers) do
		if t - at > K.DRIVERS_WINDOW then S.drivers[k], S.sigs[k] = nil, nil end
	end
end

-- Net.ChannelSlots: a message heard on one of our channels (live: on LIVE; kind "echo": our own came back there).
-- (13 Dec 2026, the cold ask: a channel Q is counted apart, S.q, never in the rate that holds the drivers' D: a wave of
-- riders asking must not keep the answers off the name)
-- (the final sweep: only D, X and her own echo count, and K.PER_SENDER a window from one player: an honest driver sends
-- about one in five minutes, and one account sending every 2 s held every driver's row off the name)
local function counts(kind, key, t)
	if kind == "echo" then return true end
	if (kind ~= "D" and kind ~= "X") or not key then return false end
	local keep = {}
	for _, at in ipairs(S.from[key] or {}) do
		if t - at < K.RATE_WINDOW then keep[#keep + 1] = at end
	end
	S.from[key] = keep
	if #keep >= K.PER_SENDER then return false end
	keep[#keep + 1] = t
	return true
end

function Mod.noteHeard(live, kind, key)
	local t = now()
	if live and kind == "Q" then
		S.q = (S.q or 0) + 1
	elseif live and counts(kind, key, t) then
		S.heard[#S.heard + 1] = t
	end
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

-- Changes heard on LIVE in the last K.CHG_WINDOW s.
function Mod.changes()
	prune(now())
	return #S.changes
end

-- The fields of a D that make a change (Net.Beacons' own signature: place, map, price, service, state, team, seats, badge,
-- queue, unlisted, summoner, danger, pass, note, on call; never her position, number or place in the walk).
local SIG = { 1, 2, 5, 6, 7, 8, 9, 12, 13, 16, 17, 18, 19, 23, 24 }
local function sigOf(f)
	local t = {}
	for i, k in ipairs(SIG) do t[i] = tostring(f[k] or "") end
	return table.concat(t, "|")
end

-- A D heard on LIVE: a change when its fields differ from her last D heard (her first one is no change).
function Mod.noteChange(key, f)
	if type(key) ~= "string" or type(f) ~= "table" then return false end
	local sig, was = sigOf(f), S.sigs[key]
	S.sigs[key] = sig
	if was == nil or was == sig then return false end
	S.changes[#S.changes + 1] = now()
	return true
end

-- Whether the rules of this file apply: the slots on, in a channel of ours that is not WuberNet (B4), not paused.
function Mod.active()
	if not (SlotsMod.on and SlotsMod.on()) or not W.OnNetwork() then return false end
	local C = W.Mod("Net.Channels")
	if C.off and C.off() then return false end
	local i = SlotsMod.placeOf and SlotsMod.placeOf(W.CHANNEL)
	return i ~= nil -- (faction first: every place of the walk; WuberNet has none)
end
local active = Mod.active

---------------------------------------------------------------------------
-- The hooks in Net.Beacons
---------------------------------------------------------------------------

-- W.SendBeacon, before a D goes on the channel: 0 = go, else hold it that many seconds (the beacon's own wait then
-- sends the newest D).
BeaconsMod.scaleHold = function(changed, first)
	if not active() then return 0 end
	local t = now()
	if first or not S.floorFig then -- (her own floor, drawn once a shift)
		S.floorFig = K.FLOOR_MIN + math.random() * (K.FLOOR_MAX - K.FLOOR_MIN)
	end
	if first then -- (her first D after opening or joining is never held: the riders there have no row of hers)
		S.lastD, S.change, S.tries = nil, nil, 0
		return 0
	end
	local ch = S.change
	if changed and not ch then
		-- (a lone change: none of hers in the K.LONE_GAP s before, and a D of hers already went on LIVE this shift)
		ch = { at = t, lone = S.lastD ~= nil and t - S.changeAt >= K.LONE_GAP }
		S.change, S.changeAt = ch, t
	end
	local o = { floor = S.floorFig, lone = ch ~= nil and ch.lone, age = ch and (t - ch.at) or 0, changes = Mod.changes() }
	local wait, floor = Mod.hold(Mod.rate(), changed, math.random(), Mod.drivers(), math.random(), S.tries,
		S.lastD and (t - S.lastD) or nil, o)
	if floor then -- (B7, the floor: nobody goes 10 minutes without a D)
		S.floor = S.floor + 1
		W.net.chanScaleFloor = (W.net.chanScaleFloor or 0) + 1
	end
	if wait > 0 then
		S.held, S.tries = S.held + 1, S.tries + 1
		W.net.chanScaleHeld = (W.net.chanScaleHeld or 0) + 1
	else
		if ch and ch.lone then S.lone = S.lone + 1 end
		S.tries, S.change = 0, nil
	end
	return wait
end

-- W.SendBeacon, after a D: when the next "still here" is due (nil: today's minute, as on WuberNet).
BeaconsMod.scaleEvery = function()
	if not active() then return nil end
	S.lastD = now() -- (her D just went on LIVE: the floor counts from here)
	return K.EVERY * (1 + (math.random() * 2 - 1) * K.JITTER)
end

-- beaconArgs: D field 27, the place of LIVE in the walk while this client is in it and not paused (else nil: empty).
BeaconsMod.scaleWire = function()
	local i = SlotsMod.place and SlotsMod.place()
	return i and tostring(i) or nil
end

-- heardBeacon: a D heard on a channel keeps when and where (its row's life); a D heard by whisper names its place.
BeaconsMod.scaleHeard = function(d, f, via)
	-- (a D over the Wuber community is no walk channel's: Net.Inbox never tells the slots of it, so lastChan would be the
	-- name heard before; it names its place as a whisper does)
	if via == "CHANNEL" and not d.viaComm then
		local l = SlotsMod.lastChan and SlotsMod.lastChan()
		local i = l and SlotsMod.placeOf and SlotsMod.placeOf(l)
		d.chanAt, d.chanPlace, d.chanName = d.heard, i, l
		-- (2.9.7, Net.Beacons RidesHere: each name with when, and whether that D told of a ride on the way)
		if l then
			d.chanOn = d.chanOn or {}
			d.chanOn[l] = { at = d.heard, rides = BeaconsMod.Riding(d) }
		end
		if i then d.speaksOn = i end
		if l and type(W.CHANNEL) == "string" and l == W.CHANNEL:lower() then Mod.noteChange(d.key, f) end
		return
	end
	local i = (f[27] or ""):match("^%d+$") and tonumber(f[27]) or nil
	if SlotsMod.on and SlotsMod.on() then d.speaksOn = i or false end -- (2.9.7: false: on none, their own words do not come back)
	-- (a whispered D names a place only from a driver this client asked this session: a stranger's unasked D, three of
	-- them saying the same empty name, must not outvote her own drivers)
	-- (the community's D comes here too and is not held to that)
	local fb = BaseMod.fb
	if via == "WHISPER" and (type(fb) ~= "table" or type(fb.qAt) ~= "table" or not fb.qAt[d.key]) then return end
	if i and SlotsMod.noteNamed then SlotsMod.noteNamed(d.key, i) end
end

-- The ring layer's expiry pass: a row last heard on a name of the walk lives K.TTL s since then (false: today's rule).
function Mod.lives(d, t)
	if type(d) ~= "table" or not d.chanAt or not d.chanPlace then return false end -- (WuberNet: no place, today's rule)
	if not (SlotsMod.on and SlotsMod.on()) then return false end
	if t - d.chanAt > K.TTL then return false end
	-- (v2: once this client has left the name the row was heard on, K.AFTER_LEAVE s more at most)
	local left = d.chanName and SlotsMod.leftAt and SlotsMod.leftAt(d.chanName)
	if left and left >= d.chanAt then return t - left <= K.AFTER_LEAVE end
	return true
end

function Mod.status()
	return { rate = Mod.rate(), drivers = Mod.drivers(), held = S.held, floor = S.floor, lone = S.lone, q = S.q or 0,
		changes = Mod.changes(), floorFig = S.floorFig, active = active() }
end

function Mod.reset()
	S.heard, S.drivers, S.sigs, S.changes, S.held, S.tries, S.lastD, S.floor = {}, {}, {}, {}, 0, 0, nil, 0
	S.lone, S.floorFig, S.change, S.changeAt, S.q, S.from = 0, nil, nil, -1e9, 0, {}
end
