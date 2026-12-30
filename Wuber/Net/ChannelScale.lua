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
--   * Both names (2.9.11). One name does not carry everybody: some clients hear nothing on the first name, whatever the reason,
--     and drivers and riders of the same world end up on two. A driver who speaks on the lower one holds the next one too
--     (Net.ChannelSlots NEXT) and hears both, so that driver joins them, with no channel, and so no seat, more than before:
--     - says it on both: while a driver lives on the second name (heard speaking there in the last K.THERE_KEEP s, for
--       K.THERE_SURE s at least) or a rider does (asked there in the last K.ASKED_KEEP s and not on the first name in the
--       K.ASKED_LIVE s before, as one who looks everywhere), my D goes there as well, just before the one on LIVE when the one
--       before that has come back to me, else once this one has (a driver in trouble there sends nothing more than before),
--       and my X.
--       In a world on one name nobody does, and nothing is sent. The second name's own drivers come first: a copy goes only
--       while they would still send at once after it, by their own rule above ((K.T - rate) x K.SHARE / drivers heard there is
--       over 1; over K.THERE_STILL for a "still here"). In a crowd few of us speak there, and pass the others on (below). A
--       copy that waited goes alone; my next D on LIVE is due after it while a 2.9.9 or 2.9.10 driver is there, who takes the
--       name they heard me on last for the one I speak on (BeaconsMod.dSoon; under the rules above, as any "still here").
--     - passes it on: D field 35 names up to K.PASS_ROWS drivers I hear on my one name and nobody hears on the other, as far
--       as the 250 bytes reach: news first (a driver opened, closed, or changed price, place or state), then whoever was named
--       there longest ago. News brings my next D forward: each driver waits a time of their own, longer the more drivers are
--       about (K.PASS_MIN, K.PASS_EACH), and whoever hears it passed on meanwhile says nothing. Only what I heard from the
--       driver myself, never what was passed on to me. What a rider makes of it is the ring layer's (its passed).
-- API: none
-- Internals: K, Mod.second, Mod.passField, Mod.passRead, Mod.hasNews, Mod.heardOn, Mod.noteThere, Mod.shift, Mod.decide and
--   Mod.hold (pure, for the scale test), Mod.rate, Mod.changes, Mod.drivers, Mod.noteHeard, Mod.noteChange, Mod.active,
--   Mod.lives, Mod.echoed, Mod.heardThere (UI.Driver.Reach), Mod.status, Mod.reset; hook slots on Net.Beacons: scaleHold, scaleEvery, scaleWire, scaleHeard, scaleNews,
--   scaleThere, scaleClosed, scalePass, scaleRead
-- Uses: Core.Base, Net.Base, Net.Beacons, Net.ChannelSlots
-- Later: the ring layer's expiry pass (lives), its packed row and its passed, Net.ChannelSlots (noteHeard, noteThere, echoed),
--   Net.Channels (copyTo, echoedSince), Net.Transport (W.SendChannelOn)
-- Events: none
-- Standalone: no
-- Test: tests/net/channel_scale_265_test.lua, tests/net/both_names_2911_test.lua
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
	-- Both names (2.9.11)
	THERE_KEEP = 660,    -- s after the last D of a driver who speaks on my second name in which mine goes there too (a row's life, K.TTL)
	THERE_SURE = 60,     -- ... if they still speak there this many s later: one lost echo takes a driver there for half a minute (Net.Channels)
	TIDY = 60,           -- s between two looks through the riders who asked on my first name
	ASKED_KEEP = 330,    -- ... and s after a rider's question there ...
	ASKED_LIVE = 660,    -- ... who has not asked on LIVE in the s before (a rider asks on their own name first, then on others)
	THERE_SAME = 20,     -- s a driver's D on one name may lag behind the one on the other and still say the same
	THERE_STILL = 2,     -- the copy of a "still here" leaves this much room there: (K.T - rate) x K.SHARE / drivers there
	THERE_MAX = 60,      -- s: a copy's waits double up to this
	THERE_FIRST = 20,    -- s in which the first copies are spread, when a second name comes into use
	PASS_ROWS = 5,       -- drivers named in one D at most
	PASS_FRESH = 330,    -- s since a driver was heard on my one name in which they are passed on (they speak every K.EVERY s)
	PASS_AGAIN = 45,     -- s before a driver with no news is named again on the same name, by anybody (a rider keeps a row 150 s)
	PASS_MIN = 3,        -- s news waits at least before my D is brought forward for it ...
	PASS_EACH = 1.2,     -- ... and up to this many s more for every driver who could pass it on ...
	PASS_MOST = 45,      -- ... up to this
	PASS_T = 8,          -- messages a minute on LIVE from which no D of mine is brought forward: the news rides on one that goes anyway
	PASS_GAP = 30,       -- s between two D of mine that go for others' news alone
	NEWS_KEEP = 90,      -- s news is news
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
function Mod.shift() end -- (a shift begins: "Both names" below)

-- W.SendBeacon, before a D goes on the channel: 0 = go, else hold it that many seconds (the beacon's own wait then
-- sends the newest D).
BeaconsMod.scaleHold = function(changed, first)
	if not active() then return 0 end
	local t = now()
	if first or not S.floorFig then -- (her own floor, drawn once a shift)
		S.floorFig = K.FLOOR_MIN + math.random() * (K.FLOOR_MAX - K.FLOOR_MIN)
	end
	if first then Mod.shift() end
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
		-- (2.9.9, Net.Beacons RidesHere: each name with when, and whether that D told of a ride on the way)
		if l then
			d.chanOn = d.chanOn or {}
			d.chanOn[l] = { at = d.heard, rides = BeaconsMod.Riding(d) }
		end
		-- (2.9.11: the place they name themselves: a D on their second name is a copy, they speak on the other one)
		local own = (f[27] or ""):match("^%d%d?%d?$")
		if i then d.speaksOn = own and tonumber(own) or i end
		if l and type(W.CHANNEL) == "string" and l == W.CHANNEL:lower() then Mod.noteChange(d.key, f) end
		if l and i then W.Safe("both names", Mod.bothHeard, d, f, l) end
		return
	end
	local i = (f[27] or ""):match("^%d+$") and tonumber(f[27]) or nil
	if SlotsMod.on and SlotsMod.on() then d.speaksOn = i or false end -- (2.9.9: false: on none, their own words do not come back)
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
	-- (v2: once this client has left the name the row was heard on, K.AFTER_LEAVE s more at most; 2.9.11: a driver heard on
	-- two names of mine goes by the one I am still in)
	local gone
	for n, e in pairs(d.chanOn or (d.chanName and { [d.chanName] = { at = d.chanAt } }) or {}) do
		local left = t - e.at <= K.TTL and SlotsMod.leftAt and SlotsMod.leftAt(n)
		if left and left >= e.at then gone = math.max(gone or left, left) elseif t - e.at <= K.TTL then return true end
	end
	if gone then return t - gone <= K.AFTER_LEAVE end
	return true
end

---------------------------------------------------------------------------
-- Both names (2.9.11; the rules are in the header)
---------------------------------------------------------------------------

-- O.asked: [lower name] = when a rider who lives there last asked there;
-- O.askedLive: [rider key] = when they last asked on LIVE;
-- O.heard: [lower name] = { times of D, X and my own copies there }; O.who: [name] = { driver key -> when last heard there };
-- O.saidAt: when my last copy was handed over, on O.saidOn;
-- O.owed: a change of mine that is not on the second name yet; O.tries: waits in a row; O.told: [name] = { driver key -> when
-- anybody, I too, last named that driver there }; O.news: [name] = { driver key -> { at, gone } }: not said there yet;
-- O.had: [name] = { driver key -> what that driver last said there }; O.since: when I began to listen;
-- O.read: the driver whose D on LIVE passes somebody on, until that driver is on my list (a rider's);
-- O.lives: [name] = { driver key -> since when I know that they speak there }
-- (a shift's; the counts copies, passed and early are the session's)
local O
local function freshO(was)
	return { since = now(), asked = {}, askedLive = {}, heard = {}, who = {}, saidAt = -1e9, saidOn = nil, owed = false, tries = 0,
		told = {}, news = {}, had = {}, newsDue = {}, lives = {}, earlyAt = -1e9,
		copies = was and was.copies or 0, passed = was and was.passed or 0, early = was and was.early or 0 }
end
O = freshO()
function Mod.shift() O = freshO(O) end
local function sub(t, k) local x = t[k] if not x then x = {} t[k] = x end return x end

local function chan() return W.Mod("Net.Channels") end
local function lower(s) return type(s) == "string" and s:lower() or nil end
local function LIVE() return lower(W.CHANNEL) or "" end

-- My second name (its name, and in lower letters): the next usable one after LIVE, held beside it, while I speak on LIVE and no
-- test runs on either (Net.Channels). nil: none now.
function Mod.second()
	local C = chan()
	if not (active() and C.nextAfter and C.tester and C.tester()) then return nil end
	local live = C.current()
	if not live or lower(live) ~= LIVE() or C.doubting() or C.resting() then return nil end
	local n = C.nextAfter(live)
	local l = lower(n)
	if not l or l == lower(live) or not (SlotsMod.placeOf(l)) then return nil end
	local ok, id = pcall(GetChannelName, n)
	if not (ok and type(id) == "number" and id > 0) then return nil end
	return n, l
end

-- Whether anybody lives on that name (lower letters): a driver whose own word it is that they speak there, or a rider.
-- sure: a driver who has done so for K.THERE_SURE s (before that they may only be there to test it).
local function inUse(l, t, sure)
	if t - (O.asked[l] or -1e9) < K.ASKED_KEEP then return true end
	local i, any, lives = SlotsMod.placeOf(l), false, sub(O.lives, l)
	for key, d in pairs(W.drivers) do
		local e = d.speaksOn == i and d.chanOn and d.chanOn[l]
		if e and t - e.at < K.THERE_KEEP then
			lives[key] = lives[key] or t
			any = any or not sure or t - lives[key] >= K.THERE_SURE
		else
			lives[key] = nil
		end
	end
	return any
end

-- Riders whose last question on LIVE no longer counts are forgotten (Mod.noteThere: once in K.TIDY s).
local function tidyAsked(t)
	O.tidied = t
	for key, at in pairs(O.askedLive) do if t - at > K.ASKED_LIVE then O.askedLive[key] = nil end end
end

-- The room there after one more D of mine: as its own drivers work out their chance to send (over 1: at once).
local function roomThere(l, t)
	local keep, who, n = {}, sub(O.who, l), 1
	for _, at in ipairs(O.heard[l] or {}) do if t - at < K.RATE_WINDOW then keep[#keep + 1] = at end end
	O.heard[l] = keep
	for key, at in pairs(who) do if t - at > K.DRIVERS_WINDOW then who[key] = nil else n = n + 1 end end
	return (K.T - #keep - 1) * K.SHARE / n
end

local sayThere, newsSoon

-- Whether my last D on LIVE has come back to me: one that has not may mean that LIVE takes nothing from me now.
local function proven()
	return S.lastD ~= nil and chan().echoedSince(LIVE(), S.lastD)
end

-- Whether a driver on LIVE takes the name they heard me on last for the one I speak on (2.9.9 and 2.9.10, before copies: whose
-- turn a rider in the trade chat is, AutoReply). After a copy they would leave that rider to the drivers of the other name.
local function byLastName(t)
	local l = LIVE()
	for _, rows in ipairs({ W.drivers, W.hiddenDrivers or {} }) do
		for _, d in pairs(rows) do
			local e = type(d) == "table" and d.chanOn and d.chanOn[l]
			if e and t - e.at < K.THERE_KEEP and W.VerAtLeast(d.ver, "2.9.9") and not W.VerAtLeast(d.ver, "2.9.11") then return true end
		end
	end
	return false
end

-- A copy of my D on the second name, now or after its waits. changed: something in it is new; before: my D on LIVE follows it.
function sayThere(changed, before)
	local name, l = Mod.second()
	local C, t = chan(), now()
	if l then C.copyTo = l end -- (kept: a late echo of a copy is still a copy's)
	if not name or not inUse(l, t, true) then O.owed, O.tries = false, 0 return false end
	if O.saidOn ~= l then O.saidOn, O.saidAt, O.saidFrom = l, -1e9, nil end
	if changed then O.owed = "new" else O.owed = O.owed or t - O.saidAt >= K.EVERY * (1 - 2 * K.JITTER) end
	if not O.owed or not proven() then return false end -- (not proven: my echo on LIVE calls it again, Mod.echoed)
	if math.random() < roomThere(l, t) - (O.owed == "new" and 1 or K.THERE_STILL) then
		if BeaconsMod.dThere(name, l) then
			O.owed, O.tries, O.saidAt, O.copies = false, 0, t, O.copies + 1
			O.saidFrom = O.saidFrom or t
			if not before and byLastName(t) then BeaconsMod.dSoon() end
			O.heard[l][#O.heard[l] + 1] = t
			return true
		end
		return false
	end
	O.tries = O.tries + 1
	if not O.wait then
		O.wait = true
		local first = O.owed == "new" and K.DEFER_MIN * 2 or K.STILL_WAIT
		W.After(math.min(K.THERE_MAX, first * 2 ^ math.min(O.tries - 1, 5)) * (0.5 + math.random() / 2), function()
			O.wait = nil
			if O.owed then W.Safe("second name", sayThere, false) end
		end)
	end
	return false
end
-- (hook, W.SendBeacon: my D goes on LIVE now) The copy goes just before it, so that LIVE is where everybody heard me last; when
-- the D before has not come back, it is due once this one has.
BeaconsMod.scaleThere = function(changed)
	if proven() then sayThere(changed, true) return end
	if changed then O.owed = "new" else O.owed = O.owed or now() - O.saidAt >= K.EVERY * (1 - 2 * K.JITTER) end
end
-- Net.ChannelSlots: my own message has come back on LIVE.
function Mod.echoed()
	if O.owed and not O.wait then sayThere(false) end
end

-- (UI.Driver.Reach) The name beside LIVE where the riders hear me too: my copies go there and came back in the last
-- K.THERE_KEEP s. nil: none.
function Mod.heardThere()
	local l = O.saidOn
	if not l or not O.saidFrom or l == LIVE() then return nil end
	return chan().echoedSince(l, math.max(O.saidFrom, now() - K.THERE_KEEP)) and l or nil
end

-- (hook, W.SendBeacon: I closed) My X where my copies went.
BeaconsMod.scaleClosed = function()
	local l = O.saidOn
	if l and now() - O.saidAt < K.THERE_KEEP and l ~= LIVE() then W.SendChannelOn(l, "X") end
	O = freshO(O)
end

-- (somebody is there now: my first copy, spread over the drivers who hear them; wait: once that is sure)
-- (one of each kind waits at a time, however many beacons of drivers who are not on my list come there; a driver who had not
-- been there long enough when it ended is waited for once more)
local firstThere
function firstThere(wait)
	local due = wait and "sureDue" or "firstDue"
	if O[due] then return end
	local mine = O
	mine[due] = true
	W.After((wait or 0) + math.random() * K.THERE_FIRST, function()
		mine[due] = nil
		if mine ~= O then return end
		W.Safe("second name", sayThere, true)
		local _, l = Mod.second()
		if wait and l and inUse(l, now()) and not inUse(l, now(), true) then firstThere(K.THERE_SURE / 2) end
	end)
end

-- Net.ChannelSlots, for every message heard on one of our names (l, lower letters): who speaks there, who asks there.
function Mod.noteThere(l, kind, key, f)
	local t = now()
	if t - (O.tidied or O.since) >= K.TIDY then tidyAsked(t) end
	if kind == "Q" then
		if not key then return end
		if l == LIVE() then O.askedLive[key] = t return end
		if t - (O.askedLive[key] or -1e9) >= K.ASKED_LIVE then
			local was = inUse(l, t)
			O.asked[l] = t
			if not was then firstThere() end
		end
		return
	end
	if kind ~= "D" and kind ~= "X" then return end
	local h = sub(O.heard, l)
	h[#h + 1] = t
	if #h > 200 then -- (far over K.T already; a flood costs no more than this)
		table.remove(h, 1)
		if t - (O.tidyAt or -1e9) >= 10 then O.tidyAt = t roomThere(l, t) end
	end
	if not key then return end
	if kind == "D" then sub(O.who, l)[key] = t end
	if kind == "D" then
		-- (a copy's sender, and one who only tests the name, names another place in field 27 or none: it proves nobody there)
		if l ~= LIVE() and f[27] == tostring(SlotsMod.placeOf(l)) then
			if not inUse(l, t) then firstThere(K.THERE_SURE + 1) end
			sub(O.lives, l)[key] = O.lives[l][key] or t
		end
		return
	end
	-- an X: news on my other name, unless the driver closed there as well
	local d, had = W.drivers[key], sub(O.had, l)[key]
	O.had[l][key] = nil
	if d and not d.told and had then
		sub(O.news, l)[key] = nil
		newsSoon(l, key, { name = d.name, price = d.price, place = d.dest })
	end
end

-- What a driver said on one of my names (l) is news on the other one, unless they say it there themselves.
function newsSoon(l, key, gone)
	local t = now()
	local name, sl = Mod.second()
	if not name then return end
	local ll = LIVE()
	local to = l == sl and ll or l == ll and sl or nil
	if not to or to ~= ll and not inUse(to, t) then return end
	sub(O.news, to)[key] = { at = t, gone = gone or nil }
	if O.newsDue[to] then return end
	O.newsDue[to] = true
	local function look()
		O.newsDue[to] = nil
		if not Mod.second() or not Mod.hasNews(to) then return end
		if to ~= LIVE() then sayThere(true) return end
		if Mod.rate() < K.PASS_T and now() - O.earlyAt >= K.PASS_GAP then
			O.early, O.earlyAt = O.early + 1, now()
			W.SendBeacon()
			return
		end
		O.newsDue[to] = true
		W.After(K.DEFER_MAX * (0.5 + math.random()), function() W.Safe("pass on", look) end)
	end
	-- (on the second name those who speak there already go first: the fewer of us there, the more room its own drivers have)
	local wait = math.random() * math.min(K.PASS_MOST, Mod.drivers() * K.PASS_EACH)
	if to ~= ll then wait = O.saidOn == to and wait / 2 or K.PASS_MOST / 2 + wait end
	W.After(K.PASS_MIN + wait, function() W.Safe("pass on", look) end)
end

-- Whether I hold news for that name which nobody has said there yet.
function Mod.hasNews(to)
	local t, any = now(), false
	for key, e in pairs(O.news[to] or {}) do
		local d = W.drivers[key]
		if t - e.at >= K.NEWS_KEEP or W.IsHidden(key) or not e.gone and (not d or d.told) or Mod.heardOn(key, to, e.at) then O.news[to][key] = nil else any = true end
	end
	return any
end
BeaconsMod.scaleNews = function() return O.news[LIVE()] ~= nil and Mod.second() ~= nil and Mod.hasNews(LIVE()) end

-- Whether a driver says it on that name themselves: heard there no more than K.THERE_SAME s before at (when I heard them on my
-- other name), or they speak on it. One who went on to another name is not, whatever they said here before.
function Mod.heardOn(key, l, at)
	local d = W.drivers[key]
	local e = d and d.chanOn and d.chanOn[l]
	return e ~= nil and (e.at >= at - K.THERE_SAME or d.speaksOn == SlotsMod.placeOf(l))
end

-- D field 35 for a D that goes on the name l: the drivers I pass on, in at most room bytes; nil: none.
function Mod.passField(l, room)
	local name, sl = Mod.second()
	local ll = LIVE()
	if not name or not (l == ll or l == sl) then return nil end
	local from, t, list = l == ll and sl or ll, now(), {}
	if not inUse(l == ll and sl or l, t) then return nil end
	Mod.hasNews(l)
	local news, told = O.news[l] or {}, sub(O.told, l)
	for key, d in pairs(W.drivers) do
		local e = not d.told and not W.IsHidden(key) and d.chanOn and d.chanOn[from]
		if e and t - e.at < K.PASS_FRESH and not Mod.heardOn(key, l, e.at) and (news[key] or t - (told[key] or -1e9) >= K.PASS_AGAIN) then
			list[#list + 1] = { key = key, name = d.name, state = d.saidState or d.state, price = d.price, place = d.dest, age = t - e.at,
				at = news[key] and 1e9 + news[key].at or -(told[key] or -1e6) }
		end
	end
	for key, e in pairs(news) do
		if e.gone then list[#list + 1] = { key = key, name = e.gone.name, state = "g", price = 0, place = e.gone.place, age = t - e.at, at = 1e9 + e.at } end
	end
	table.sort(list, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
	room = math.min(room, 60) -- (W.Encode cuts a text field there: who does not fit is named in the next one)
	local RL, out, size = nil, {}, 0
	if W.RINGS_ON then RL = W.Mod("Net.RingList") end -- rings
	if not (RL and RL.packRow and RL.placeWire) then return nil end
	for _, r in ipairs(list) do
		r.mark = 1
		local text = RL.packRow(r, 1)
		if text then
			text = text .. "@" .. RL.placeWire(W.Clean(W.PlaceWireText(r.place or ""), 40))
			if #out < K.PASS_ROWS and size + #text + 1 <= room and not text:find("[;~]") then
				out[#out + 1], size = text, size + #text + 1
				told[r.key], news[r.key] = t, nil
				O.passed = O.passed + 1
			end
		end
	end
	return #out > 0 and table.concat(out, ";") or nil
end

BeaconsMod.scalePass = Mod.passField

-- D field 35 read: rows as the packed row gives them ({ name, key, state, price, age, mark, place }); nothing in it is trusted.
function Mod.passRead(text)
	local RL, out = nil, {}
	if W.RINGS_ON then RL = W.Mod("Net.RingList") end -- rings
	if not (RL and RL.unpackRow and RL.placeRead) or type(text) ~= "string" or #text > 200 then return out end
	for seg in text:gmatch("[^;]+") do
		if #out >= K.PASS_ROWS then break end
		local packed, place = seg:match("^([^@]+)@(.*)$")
		local row = packed and RL.unpackRow(packed)
		place = row and RL.placeRead(place)
		if row and place then row.place, row.index = place, nil out[#out + 1] = row end
	end
	return out
end

-- A D heard on a channel (scaleHeard): what it says is news on my other name, and whom it names has been named there.
local function bothHeard(d, f, l)
	if not chan().tester() then
		O.read = f[35] and f[35] ~= "" and l == LIVE() and d.key or nil
		return
	end
	local had, t = sub(O.had, l), now()
	local sig = table.concat({ tostring(f[1]), tostring(f[5]), tostring(f[7]) }, "|")
	if had[d.key] ~= sig then
		-- (one I hear for the first time is news only when I have listened long enough to know the drivers there)
		if had[d.key] or t - O.since >= K.PASS_FRESH then newsSoon(l, d.key) end
		had[d.key] = sig
	end
	local letter
	if W.RINGS_ON then letter = W.Mod("Net.RingList").letter end -- rings
	for _, r in ipairs(letter and f[35] and Mod.passRead(f[35]) or {}) do
		-- (only what I would say as well: wrong news keeps nobody from passing on the right one)
		local news, row = sub(O.news, l), W.drivers[r.key]
		local gone = news[r.key] and news[r.key].gone
		if gone and r.state == "g" or not gone and row and not row.told and row.price == r.price
			and letter(row.saidState or row.state) == r.state then
			sub(O.told, l)[r.key], news[r.key] = t, nil
		end
	end
end
Mod.bothHeard = bothHeard

-- (hook, Net.Beacons heardBeacon: the D's driver is on the list now) A rider reads whom that driver passes on.
BeaconsMod.scaleRead = function(d, f)
	local mine, passed = O.read == d.key, nil
	O.read = nil
	if W.RINGS_ON then passed = W.Mod("Net.RingTurn").passed end -- rings
	if mine and passed then passed(d.key, Mod.passRead(f[35])) end
end

function Mod.status()
	return { rate = Mod.rate(), drivers = Mod.drivers(), held = S.held, floor = S.floor, lone = S.lone, q = S.q or 0,
		changes = Mod.changes(), floorFig = S.floorFig, active = active(), copies = O.copies, passed = O.passed, early = O.early }
end

function Mod.reset()
	S.heard, S.drivers, S.sigs, S.changes, S.held, S.tries, S.lastD, S.floor = {}, {}, {}, {}, 0, 0, nil, 0
	S.lone, S.floorFig, S.change, S.changeAt, S.q, S.from = 0, nil, nil, -1e9, 0, {}
	O = freshO()
end
