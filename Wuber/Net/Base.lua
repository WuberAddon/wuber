-- Module: Net.Base
-- Purpose: Net constants (NETK, kinds, stages, badges, ride ranks), small helpers, names, the
--   wire codec (W.Encode/Decode), the hidden channel (W.ChannelIndex, filters,
--   W.CheckChannel) and the whisper-fallback state table fb (W.fallback).
-- API: W.drivers, W.incoming, W.ride, W.net, W.STAGES, W.DECLINE_REASONS, W.BADGES,
--   W.BADGE_BY_ID, W.ValidBadge, W.RIDE_RANK, W.RIDE_ENDED, W.RIDE_LIMITS, W.CleanName,
--   W.MacroName, W.Encode, W.Decode, W.NewRideId, W.Faction, W.ChannelIndex, W.OnNetwork,
--   W.HideChannel, W.ChannelFilter, W.NotFoundName, W.fallback, W.SystemFilter,
--   W.CheckChannel, W.NetKind, W.VerAtLeast, W.SeenHere, W.DriverUsuallyOn, W.HourLog (Hours, Yesterday, HeardDriver, HeardAsk, HomeEmpty),
--   NETK.{DRIVER_TTL,RIDE_TIMEOUT,QUEUE_SILENCE,RESEND_AFTER,BEACON_EVERY,BEACON_JITTER,BEACON_GAP,Q_QUIET,PING_GAP,ACCEPT_WINDOW,BURST,RATE,MAX_QUEUE,MAX_BYTES,MAX_INCOMING,INCOMING_MAX_AGE,RESTORE_MAX_AGE,MAX_PRICE,NOT_FOUND_WINDOW,SEEN_MAX,SEEN_KEEP,SEEN_STALE,HOUR_LOG_DAYS,HOUR_LOG_MAX,HOUR_LOG_QUIET,BOOK_MAX,BOOK_STEP}
-- Internals: CHANNEL_KINDS, ENDED, KINDS, NETK, NET_HANDLERS, RANK, REASONS, STAGES, STAGE_ALIAS, STATES,
--   STATE_LIMIT, WHISPER_TOO, addFilters, address, call, clamp, clock, copy, fb,
--   joinReady, hideChannel, isOurChannel, localInt, myKey, netInt, now, pruneSeen,
--   rememberSeen, rideId, seenList, away, backOnline, longGone, whisperedRecently, junkReply, lateHandler, netHandler; hook slot
--   onJoined (set by Net.Beacons); accessor resetJoinTry; channelSent (Net.Transport tells every channel send's outcome:
--   refused sends in a row -> leave and join again, NETK.{LOST_AFTER,LOST_WAITS}; counters W.net.chanRefused, W.net.chanRejoins;
--   find log "rejoin" / "lost"); rejoin, repairing (the one channel repair at a time, every reason, NETK.{REJOIN_MAX,REJOIN_QUIET})
-- Uses: (none)
-- Later: Net.Portal, Net.Raincheck, Net.Bounty, Drive.Rank, Drive.ScrollHop (their `heard`, for kinds G, V, W, L, J), Net.Outreach
--   (W.ChannelBase: the game's channel names in every language)
-- Events: listens (none); fires NETWORK
-- Standalone: no
-- Test: tests/net/base_test.lua
-- From: Net.lua 1-511 (Wuber 2.2.1)
--
-- Net: the Wuber network. Drivers send beacons over a hidden chat channel; riders keep a
-- list of the drivers they hear. A ride is asked for, accepted and followed by addon
-- whispers between the rider and the driver. See SPEC.md, "Protocol" and "Advisor fixes".
--
-- Rider side:  W.drivers, W.ride, W.RequestRide, W.CancelRide, W.Rate, W.ClearRide, W.Ping,
--              W.RequestWhisper / W.CancelWhisper (text for the UI's secure buttons),
--              W.AcceptInvite, W.AcceptSummon, W.LeaveGroup, W.Prominence,
--              favourites (W.ToggleFav, W.IsFav), watch (W.ToggleWatch, W.IsWatched),
--              hiding (W.HideDriver, W.IsHidden, W.ShowAllDrivers), W.Usual
-- Driver side: W.incoming, W.AcceptRequest, W.DeclineRequest, W.SendStage, W.SendQueue,
--              W.SetDriving, W.SetLocalDriver (Driver.lua), W.BADGES, WuberAPI
-- Both:        W.SendChannel, W.SendTo, W.OnNetwork, W.Encode, W.Decode
--
-- Round two, backward compatible (proto stays 1, fields only added at the end):
--   D ... faction, ver, badge (12), queue (13)   R ... tier (4), rides (5)
--   P rideId, position, eta  (whisper, driver -> rider: place in the driver's queue)
-- A round-one peer ignores the extra fields and the P kind; missing fields read as
-- badge "", queue nil, tier 0, rides nil.
--
-- Every outgoing message goes through one queue: about one a second, bursts of 4,
-- ride whispers first, then channel beacons (D, X), then whisper-fallback messages, then
-- other channel messages, and a queued beacon (or a queued stage for the same ride) is
-- replaced by a newer one rather than sent twice.
--
-- Whisper fallback and gossip (Forever's internal realms split the channel; see the
-- sections below), still proto 1: D gains 14 "1" = hears others on the channel and 15 the
-- internal realm (display only); a whispered Q may carry the same flag as field 1; new
-- whisper kind K = up to 8 driver names (suggestions to ask, never shown until confirmed).
-- D/X/Q by whisper count only for the sender itself; old peers drop them, and K.
--
-- Trust: D/X/Q count only from the channel (or by whisper from the sender itself),
-- R/A/N/C/S/T/P/K only by whisper. A/N/S count only
-- from the driver of our ride; C/T only from that ride's buyer. The guild and group route (Net.GroupRoute) is the one
-- other way in: over GUILD, PARTY and RAID only a Q (answered by whisper) and a K (names to ask) are heard, never a D or X.
-- Every field is cleaned on
-- receipt; whispers go to the event's sender, never to a name inside a message.

local _, W = ...
local Mod = W.Module("Net.Base", {})

local plain, str, num = W.Plain, W.Str, W.Num

-- Net's tunable numbers live in one table (NETK): the file's main chunk must stay far under
-- Lua 5.1's 200 locals, or the whole addon fails to load.
local NETK = {}

NETK.DRIVER_TTL = 150    -- a driver is dropped this long after its last beacon
NETK.RIDE_TIMEOUT = 40   -- a request with no answer times out
NETK.QUEUE_SILENCE = 150 -- a rider in line gives up only after this long with nothing heard from the driver
NETK.RESEND_AFTER = 8    -- R is sent once more after this long without A or N
NETK.BEACON_EVERY = 60   -- seconds between beacons (plus or minus BEACON_JITTER)
NETK.BEACON_JITTER = 10
NETK.BEACON_GAP = 5      -- changes are beaconed at most once per this many seconds
NETK.Q_QUIET = 15        -- a driver answers at most one Q in this many seconds
NETK.PING_GAP = 20       -- a rider sends Q at most once per this, and not after hearing one
NETK.ACCEPT_WINDOW = 30  -- Wuber's own driver mode: unanswered requests get "N busy"
NETK.BURST = 4           -- messages that may go out at once
NETK.RATE = 1            -- messages a second after that
NETK.MAX_QUEUE = 40
NETK.MAX_BYTES = 255
NETK.MAX_INCOMING = 20   -- open requests a driver holds before saying "full"
NETK.INCOMING_MAX_AGE = 1800
NETK.RESTORE_MAX_AGE = 600 -- a saved ride is picked up again after /reload if this fresh
NETK.BOOK_MAX = 3          -- a booking asks at most this many drivers one after another
NETK.BOOK_STEP = 20        -- seconds before moving on to the next driver on silence

NETK.MAX_PRICE = 99999999

W.drivers = W.drivers or {}
W.incoming = W.incoming or {}
W.ride = nil
W.net = { sent = 0, failed = 0, heard = 0, dropped = 0, joined = false, warned = false,
	results = { CHANNEL = {}, WHISPER = {} },
	droppedBy = {},      -- kind -> messages given up unsent (their sum is dropped); merged / mergedBy: a repeat of what just left, not sent
	merged = 0, mergedBy = {},
	whisperOnly = false, -- in the channel, but only our own echoes heard there for 3 min while drivers answer by whisper
	byWhisper = 0,       -- drivers listed now whose last beacon came by whisper
	rejoined = false }   -- the channel was left and joined again once this session (see the whisper fallback)

local STATES = { open = true, busy = true, paused = true }
local REASONS = { busy = true, full = true, closed = true, blocked = true, price = true }
-- (B, 2.2: "booked elsewhere" by whisper from a rider; F, 2.2.1: shared flight prices (see
-- "Shared flight prices"); older clients drop both)
local KINDS = { D = true, X = true, Q = true, R = true, A = true, N = true, C = true, S = true, T = true, P = true, K = true, B = true, F = true }
local CHANNEL_KINDS = { D = true, X = true, Q = true }
-- channel kinds that may also come by whisper, from the driver or rider itself (the whisper
-- fallback below); round-one peers drop them, as they drop any channel kind by whisper
local WHISPER_TOO = { D = true, X = true, Q = true }

-- 2.3.0: kinds added by W.NetKind. Each has a handler that Net.Inbox calls
-- with (addr, name, key, fields, chan, viaComm, proto) once the usual trust checks passed
-- (channel kinds over the channel or by whisper from the sender itself, the rest by whisper
-- only). Old clients don't know the kind: W.Decode returns nil there and it is dropped.
local NET_HANDLERS = {}

-- Adds a message kind: opts.channel (heard over the channel), opts.whisperToo (a channel kind
-- that may also come by whisper from its sender). handler: as above (nil keeps the old one).
-- Table writes only. Returns true, or false for a bad kind or one Wuber already had.
function W.NetKind(kind, opts, handler)
	kind = str(kind)
	if not kind or not kind:match("^%u$") then return false end
	if KINDS[kind] and not NET_HANDLERS[kind] then return false end -- one of the built-in kinds
	opts = type(opts) == "table" and opts or {}
	KINDS[kind] = true
	CHANNEL_KINDS[kind] = opts.channel and true or nil
	WHISPER_TOO[kind] = (opts.channel and opts.whisperToo) and true or nil
	if type(handler) == "function" then NET_HANDLERS[kind] = handler end
	NET_HANDLERS[kind] = NET_HANDLERS[kind] or function() end
	return true
end

-- the 2.3.0 kinds: the handler is the owning module's `heard` (it loads after Net.Inbox, so it
-- is looked up when a message comes, never at load)
local function lateHandler(module)
	return function(...)
		local m = W.Mod(module)
		if m and type(m.heard) == "function" then return m.heard(...) end
	end
end
W.NetKind("G", {}, lateHandler("Net.Portal"))         -- portal tracker (driver -> rider)
W.NetKind("V", {}, lateHandler("Net.Raincheck"))      -- raincheck (both ways)
W.NetKind("W", { channel = true, whisperToo = true }, lateHandler("Net.Bounty")) -- want-to-go bounty
W.NetKind("L", {}, lateHandler("Drive.Rank"))         -- 2.4: landed, the rider's own arrival report (rider -> driver; an older Wuber drops it)
W.NetKind("Y", {}, lateHandler("Drive.Queue"))        -- summon accepted report (rider -> driver; an older Wuber drops it)
W.NetKind("J", {}, lateHandler("Drive.ScrollHop"))    -- 2.6.1: Scroll of Liminal Passage hop ask/accept/decline (Wuber-to-Wuber only)
-- S stages on the wire; "waiting" (an older word for portal) is sent as "portal"
local STAGES = { invited = true, summoning = true, portal = true, arrived = true, paid = true, done = true }
local STAGE_ALIAS = { waiting = "portal" }
W.STAGES = { "invited", "summoning", "portal", "arrived", "paid", "done" }
W.DECLINE_REASONS = { "busy", "full", "closed", "blocked", "price" }

-- Driver badges a driver may pick (W.Char().badge) and beacon: id, name, texture (the Media
-- file FX makes for it; FX owns the id -> sheet-cell map). Unknown ids show nothing. The
-- founder's crown is not a badge: it comes from W.CREATOR and can't be claimed.
W.BADGES = {
	{ id = "bolt", name = "Bolt", texture = "badge_bolt" },
	{ id = "star", name = "Star", texture = "badge_star" },
	{ id = "flame", name = "Flame", texture = "badge_flame" },
	{ id = "moon", name = "Moon", texture = "badge_moon" },
	{ id = "crystal", name = "Crystal", texture = "badge_crystal" },
	{ id = "skull", name = "Skull", texture = "badge_skull" },
}
W.BADGE_BY_ID = {}
for _, b in ipairs(W.BADGES) do W.BADGE_BY_ID[b.id] = b end

-- A badge id as sent or shown: a known id, else "".
function W.ValidBadge(id)
	id = str(id)
	id = id and id:lower()
	if id and W.BADGE_BY_ID[id] then return id end
	return ""
end

-- The rider's ride states, in order (never moving back, except a cancelled summon:
-- portal -> ingroup). Ended states have no rank.
local RANK = { requesting = 1, accepted = 2, invited = 3, ingroup = 4, summoning = 5, portal = 6, arrived = 7, paying = 8, done = 9 }
local ENDED = { done = true, declined = true, cancelled = true, timeout = true, failed = true }
W.RIDE_RANK = RANK
W.RIDE_ENDED = ENDED
-- How long a ride may stay in a state, and what it becomes then. (A rider who was told a place
-- in line is not held to "accepted": W.CheckRide waits while the driver is heard, NETK.QUEUE_SILENCE.)
local STATE_LIMIT = {
	requesting = { NETK.RIDE_TIMEOUT, "timeout" },
	accepted = { 120, "failed" },
	invited = { 60, "failed" },
	ingroup = { 600, "failed" },
	summoning = { 300, "failed" },
	portal = { 120, "failed" },
	arrived = { 600, "done" },
	paying = { 300, "done" },
}
W.RIDE_LIMITS = STATE_LIMIT

local function now()
	if type(GetTime) ~= "function" then return 0 end
	local ok, t = pcall(GetTime)
	return ok and num(t) or 0
end

local function clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

-- A network number: W.Int (digits only), clamped; `default` when missing or bad.
local function netInt(s, lo, hi, default)
	local v = W.Int(s)
	if not v then return default end
	return clamp(v, lo, hi)
end

-- A local number (an API return or a provider's value) as a whole number, or nil.
local function localInt(v)
	v = num(v)
	if not v or v == math.huge or v == -math.huge then return nil end
	return math.floor(v + 0.5)
end

local function myKey()
	if W.myKey and W.myKey ~= "?" then return W.myKey end
	return W.Key(W.UnitName("player"))
end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok then return nil end
	return a, b
end

local function clock()
	return num(call(time)) or 0
end

local function copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end

---------------------------------------------------------------------------
-- Names
---------------------------------------------------------------------------

-- A player's name to show: "Anita Lift-Realm" -> "Anita Lift", "Anita-Lift" -> "Anita Lift"
-- (with the game's own separator). nil if there is none.
function W.CleanName(name)
	name = str(name)
	if not name then return nil end
	name = W.Clean(name, 48)
	if name == "" then return nil end
	-- (any realm tail goes, hyphenated first names stay; W.SplitName)
	name = W.SplitName(name) or name
	local first, last = name:match("^(%S+) (.+)$")
	if first then name = first .. W.Sep() .. last end
	return name
end

-- The address to whisper or invite: the sender exactly as the game gave it (cleaned of
-- control codes only). nil if there is none.
local function address(sender)
	sender = str(sender)
	if not sender then return nil end
	sender = W.Clean(sender, 64)
	if sender == "" then return nil end
	return sender
end

-- A name as a whisper macro needs it: "Anita Lift" -> "Anita-Lift" (W.Tell).
function W.MacroName(name)
	name = str(name)
	if not name then return nil end
	return W.Tell(W.Clean(name, 48))
end

---------------------------------------------------------------------------
-- Encoding: "kind~proto~field~field..."
---------------------------------------------------------------------------

local function field(v, limit)
	v = plain(v)
	if v == nil then return "" end
	if type(v) == "number" then
		local n = localInt(v) or 0
		return string.format("%d", clamp(n, 0, 999999999))
	end
	if type(v) == "boolean" then return v and "1" or "0" end
	return W.Clean(tostring(v), limit)
end

-- One message as text, never more than 255 bytes: numbers are sent as whole numbers
-- (0..999999999), text fields are cleaned (W.Clean: no "~", "|" or line breaks) and
-- shortened if need be.
function W.Encode(kind, ...)
	local n = select("#", ...)
	local args = { ... }
	local limit = 60
	while true do
		local parts = { W.Clean(kind, 4), tostring(W.PROTO) }
		for i = 1, n do parts[#parts + 1] = field(args[i], limit) end
		local text = table.concat(parts, "~")
		if #text <= NETK.MAX_BYTES then return text end
		if limit <= 0 then return text:sub(1, NETK.MAX_BYTES) end
		limit = math.max(0, limit - 8) -- shorten the text fields, keep every field
	end
end

-- A message's kind, protocol version and fields (a list of strings, empty ones kept), or
-- nil for anything that is not a Wuber message this version understands.
function W.Decode(text)
	text = str(text)
	if not text or #text > NETK.MAX_BYTES then return nil end
	local p = W.Split(text)
	local kind, proto = p[1], W.Int(p[2])
	if not (kind and KINDS[kind] and proto) then return nil end
	if proto > W.PROTO then return nil end
	local fields = {}
	for i = 3, #p do fields[#fields + 1] = p[i] end
	return kind, proto, fields
end

-- A ride id: six random letters.
function W.NewRideId()
	local letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
	local out = {}
	for i = 1, 6 do
		local k = math.random(1, #letters)
		out[i] = letters:sub(k, k)
	end
	return table.concat(out)
end

local function rideId(v)
	v = str(v)
	if v and #v == 6 and v:match("^%a+$") then return v end
	return nil
end

-- Whether a version string ("2.3.0", as a beacon or R field 6 carries it) is at least `min`.
-- An internal build's "-suffix" ("2.3.2-dev", PLAN-2.3.2 release rule) counts as its number:
-- a pre-release of 2.3.2 passes every 2.3.0 gate. Missing or garbled: false.
function W.VerAtLeast(ver, min)
	ver, min = str(ver), str(min)
	if ver then ver = ver:match("^(%d+[%d%.]*)%-%a[%w%.]*$") or ver end
	if not ver or not min or not ver:match("^%d+[%d%.]*$") then return false end
	local a, b = {}, {}
	for n in ver:gmatch("%d+") do a[#a + 1] = tonumber(n) end
	for n in min:gmatch("%d+") do b[#b + 1] = tonumber(n) end
	for i = 1, math.max(#a, #b) do
		local x, y = a[i] or 0, b[i] or 0
		if x ~= y then return x > y end
	end
	return true
end

-- The handler W.NetKind recorded for a kind, or nil (Net.Inbox: kinds it has no branch for).
local function netHandler(kind)
	return kind and NET_HANDLERS[kind] or nil
end

-- Our faction as the beacon carries it: "H", "A" or "".
function W.Faction()
	if type(UnitFactionGroup) ~= "function" then return "" end
	local f = str(call(UnitFactionGroup, "player"))
	if f == "Horde" then return "H" end
	if f == "Alliance" then return "A" end
	return ""
end

---------------------------------------------------------------------------
-- The channel
---------------------------------------------------------------------------

-- The channel's index once joined, else nil.
function W.ChannelIndex()
	if type(GetChannelName) ~= "function" then return nil end
	local ok, id = pcall(GetChannelName, W.CHANNEL)
	id = ok and num(id) or nil
	if id and id > 0 then return id end
	return nil
end

-- Whether this client is on the network (in the channel).
function W.OnNetwork()
	return W.ChannelIndex() ~= nil
end

-- Takes the channel out of every chat window: it is for addons only.
local function hideChannel()
	local n = num(NUM_CHAT_WINDOWS) or 10
	for i = 1, n do
		local f = _G["ChatFrame" .. i]
		if f then
			if type(ChatFrame_RemoveChannel) == "function" then
				pcall(ChatFrame_RemoveChannel, f, W.CHANNEL)
			elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
				pcall(ChatFrameUtil.RemoveChannel, f, W.CHANNEL)
			end
		end
	end
end
W.HideChannel = hideChannel

-- Spare channel names (2.6.5, a developer switch, off: see "A channel the game refuses" below). The same list, in the
-- same order, on every client, so clients that give up the same name meet again on the next one.
NETK.SPARE_CHANNELS = { "WuberNet2", "WuberNet3" }
if W.SPARE_CHANNEL_ON == nil then W.SPARE_CHANNEL_ON = false end
local MAIN_CHANNEL = W.CHANNEL -- (W.CHANNEL is a spare name only while the switch has moved us there)

local function isOurChannel(s)
	s = str(s)
	if not s then return false end
	s = s:lower():gsub("^%d+%.%s*", "")
	if s == W.CHANNEL:lower() then return true end
	if s == MAIN_CHANNEL:lower() then return true end -- (the first name, while a spare one is in use)
	for _, n in ipairs(NETK.SPARE_CHANNELS) do
		if s == n:lower() then return true end
	end
	return false
end

-- Chat filter (self, event, text, author, language, channelString, target, flags, zoneID,
-- channelIndex, channelBaseName): hides the join notice and anything said in our channel.
local function channelFilter(_, _, _, _, _, chanString, _, _, _, chanIndex, chanBase)
	local ok, ours = pcall(function()
		if isOurChannel(chanString) or isOurChannel(chanBase) then return true end
		local idx = num(chanIndex)
		return idx ~= nil and idx > 0 and idx == W.ChannelIndex()
	end)
	return (ok and ours) and true or false
end
W.ChannelFilter = channelFilter

-- "No player named X is currently playing." (ERR_CHAT_PLAYER_NOT_FOUND_S) -> "X", else nil.
local notFoundPattern
function W.NotFoundName(text)
	text = W.Str(text)
	if not text then return nil end
	if not notFoundPattern then
		local fmt = (type(ERR_CHAT_PLAYER_NOT_FOUND_S) == "string" and ERR_CHAT_PLAYER_NOT_FOUND_S)
			or "No player named '%s' is currently playing."
		local escaped = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
		notFoundPattern = "^" .. escaped:gsub("%%%%s", "(.+)") .. "$"
	end
	local ok, who = pcall(string.match, text, notFoundPattern)
	return ok and who or nil
end

---------------------------------------------------------------------------
-- The whisper fallback's state (its rounds are further down)
---------------------------------------------------------------------------
-- In game (Forever 1.60.1, a cluster of server nodes) a relog can put a client in a copy of
-- the channel of its own: its sends echo back, but nobody else hears it and it hears nobody,
-- while addon whispers between the same characters keep working. So a rider also asks the
-- drivers it knows by whisper (Q), and a driver answers a whispered Q with a whispered D
-- (and whispers its changes to those riders for 5.5 min). Channel kinds by whisper count only
-- for the sender itself, as on the channel.

local fb = {
	chanHeard = {},     -- key -> GetTime() of their last message over the channel
	chanOthersAt = nil, -- our last message from anyone else over the channel
	echoAt = nil,       -- our last echo of our own channel message
	joinedAt = nil,     -- when we joined the channel (this time)
	pingLost = nil,     -- our channel Q went into a refused join (Mod.joinRefused): the next join asks again at once
	whispered = {},     -- key -> when our last addon whisper to them went out
	qAt = {},           -- key -> when we last whispered them a Q (rider)
	qAddr = {},         -- key -> the address that Q went to (rider; for B)
	offlineUntil = {},  -- key -> no Q to them before this: they were offline (rider)
	wasOff = {},        -- key -> the offlineUntil that backOnline last ended
	answeredAt = {},    -- key -> when a whispered D last came from them (rider)
	lastBeacon = {},    -- key -> { state, dest, at } of their last beacon (rider; toasts)
	peerOnChanAt = nil, -- last whispered D from a peer who hears others on the channel
	riders = {},        -- key -> { addr, at }: riders who whispered us a Q (driver)
	replyAt = {},       -- key -> when we last answered their whispered Q (driver)
	replies = {},       -- times of our whispered answers, for a cap (driver)
	qSent = {},         -- times of our whispered Qs, for a cap (rider)
	replyPending = {},  -- key -> true while our staggered answer to them waits (driver)
	booked = {},        -- key -> when they asked us for a ride or it ended paid (driver)
	bounced = {},       -- key -> { n, at, till }: "No player named" answers to our whispers in a row (any sign she is on ends the row: backOnline)
}
W.fallback = fb -- read by the tests and /wuber status

-- Whether a player's name bounced ("No player named") and she is still left alone at time t: the 5 minutes (a founder: 30)
-- of fb.offlineUntil, or the longer wait of a name that bounced again (fb.bounced[key].till, set by Net.Rides).
local function away(key, t)
	local off, row = fb.offlineUntil[key], fb.bounced[key]
	local till = row and row.till
	if till and (not off or till > off) then off = till end
	return off ~= nil and t < off
end

-- She is on again (a message, a whisper or a public line from her): end the hold-back of a bounced name, the flag and the
-- row together, and take her as a name again if the bounce had set her aside. The one place that clears either.
local function backOnline(key)
	if not (key and (fb.offlineUntil[key] or fb.bounced[key])) then return end
	fb.wasOff[key] = fb.offlineUntil[key] or fb.wasOff[key] -- (a message lost to that bounce stays lost: Net.Raincheck)
	fb.offlineUntil[key], fb.bounced[key] = nil, nil
	if fb.rejected then fb.rejected[key] = nil end
end

NETK.NOT_FOUND_WINDOW = 10 -- "No player named" this soon after our whisper to them is ours
NETK.SEEN_MAX = 60          -- drivers kept in W.db.seenDrivers (was 30)
NETK.SEEN_KEEP = 14 * 86400 -- ... for this long after they were last heard (time())
NETK.SEEN_STALE = 86400     -- a saved driver last heard longer ago than this is "long gone" (longGone, below)
NETK.HOUR_LOG_DAYS = 35     -- days kept in W.db.hourLog
NETK.HOUR_LOG_MAX = 35 * 24 -- hard cap on buckets in W.db.hourLog
NETK.HOUR_LOG_QUIET = 600   -- 10 min without an open driver = "found nobody"

-- The rider's saved list of drivers heard lately: W.db.seenDrivers[key] = { name, addr, at = time() }.
local function seenList()
	local d0 = W.db or W.InitDB()
	if type(d0.seenDrivers) ~= "table" then d0.seenDrivers = {} end
	return d0.seenDrivers
end

local function b36Val(b)
	if b >= 48 and b <= 57 then return b - 48 end
	if b >= 97 and b <= 122 then return b - 87 end
	return nil
end

local function b36Char(v)
	if v <= 0 then return "0" end
	if v >= 35 then return "z" end
	if v < 10 then return string.char(48 + v) end
	return string.char(87 + v)
end

local function validHours(h)
	return type(h) == "string" and #h == 24 and h:match("^[0-9a-z]+$") ~= nil
end

local function fadeSteps(fadeDay, todayDay)
	if type(fadeDay) ~= "number" or fadeDay > todayDay + 1 or todayDay - fadeDay < 7 then return 0 end
	return math.floor((todayDay - fadeDay) / 7)
end

local function fadeHours(h, steps)
	if steps <= 0 then return h end
	if steps >= 6 then return string.rep("0", 24) end
	local div = 2 ^ steps
	local out = {}
	for i = 1, 24 do
		local v = b36Val(h:byte(i)) or 0
		out[i] = b36Char(math.floor(v / div))
	end
	return table.concat(out)
end

-- Whether a saved entry about a driver (seenDrivers, peers, rides) may be used on this character:
-- WuberDB is account-wide and whispers don't cross rulesets, so an entry tagged with another ruleset never counts
-- (nor any tagged one while ours is unknown). Untagged old entries count everywhere.
function W.SeenHere(s)
	return not s.ruleset or s.ruleset == W.Ruleset()
end

-- True when seenDrivers[key] has 3+ beacons (after 7-day fading) in t's hour or the next hour.
function W.DriverUsuallyOn(key, t)
	if type(key) ~= "string" then return false end
	local list = W.db and W.db.seenDrivers
	local s = type(list) == "table" and list[key]
	if type(s) ~= "table" or not validHours(s.hours) or not W.SeenHere(s) then return false end
	local stamp = num(t) or clock()
	if type(date) ~= "function" then return false end
	local ok, dt = pcall(date, "*t", stamp)
	if not (ok and type(dt) == "table" and dt.hour and dt.hour >= 0 and dt.hour <= 23) then return false end
	local todayDay = W.DayInfo and W.DayInfo(stamp) or math.floor(stamp / 86400)
	local steps = fadeSteps(s.hoursFade, todayDay)
	if steps >= 6 then return false end
	local div = steps >= 1 and (2 ^ steps) or 1
	local h1 = dt.hour + 1
	local h2 = ((dt.hour + 1) % 24) + 1
	local v1 = math.floor((b36Val(s.hours:byte(h1)) or 0) / div)
	local v2 = math.floor((b36Val(s.hours:byte(h2)) or 0) / div)
	return v1 >= 3 or v2 >= 3
end

-- A saved driver last heard over a day ago (NETK.SEEN_STALE), not a favourite, not last seen at a place the player watches
-- and not one who is usually on at this hour:
-- most likely she is not playing now, and a whisper to her comes back "No player named" (real traffic: 49 of one client's
-- 57 saved drivers were last heard over a day before). Two things go by it. Her first bounce is left alone as long as a
-- second one, as a founder's and a built-in name's are (Net.Rides). And the rounds of a closed window do not ask her
-- (Net.Discovery): she is asked when the player looks, in a "Ping drivers" round, or once somebody says she is on.
local function longGone(key)
	local s = seenList()[key]
	local at = type(s) == "table" and num(s.at) or nil
	if not at or clock() - at < NETK.SEEN_STALE then return false end
	if W.IsFav and W.IsFav(key) then return false end
	if W.IsWatched and type(s.place) == "string" and W.IsWatched(s.place) == true then return false end
	return not W.DriverUsuallyOn(key, clock())
end

-- Forgets drivers not heard for 14 days, and the oldest past 30.
local function pruneSeen()
	local list, stamp, n = seenList(), num(call(time)) or 0, 0
	for key, s in pairs(list) do
		local at = type(s) == "table" and num(s.at) or nil
		if not at or stamp - at > NETK.SEEN_KEEP or at > stamp + 86400 or type(key) ~= "string" then
			list[key] = nil
		else
			n = n + 1
		end
	end
	while n > NETK.SEEN_MAX do
		local oldKey, oldAt = nil, nil
		for key, s in pairs(list) do
			if not oldAt or s.at < oldAt or (s.at == oldAt and key < oldKey) then oldKey, oldAt = key, s.at end
		end
		list[oldKey] = nil
		n = n - 1
	end
end

-- A driver was heard (a beacon that passed the faction and fare filters).
local function rememberSeen(key, name, addr, ruleset, unlisted, place)
	local list = seenList()
	local s = list[key]
	local isNew = type(s) ~= "table"
	if isNew then s = {} end
	local stamp = num(call(time)) or 0
	s.name, s.addr, s.at = name, addr, stamp
	-- for tools/build-seeds.js: the driver's ruleset, and whether he opted out of the starter list
	s.ruleset = ruleset or s.ruleset
	s.unlisted = unlisted and true or nil
	-- driver list: the known place he was last heard at (a place name only; none when he stood somewhere unknown)
	s.place = (type(place) == "string" and place ~= "") and place or nil
	-- Usual hours (2.6.3, 02b): local-only 24-slot base-36 counter, 1 per hour key, halved every 7 days.
	if type(date) == "function" then
		local ok, t = pcall(date, "*t", stamp)
		if ok and type(t) == "table" and t.year and t.hour and t.hour >= 0 and t.hour <= 23 then
			local hk = string.format("%04d%02d%02d%02d", t.year, t.month, t.day, t.hour)
			local todayDay = W.DayInfo and W.DayInfo(stamp) or math.floor(stamp / 86400)
			local h = s.hours
			if not validHours(h) then
				h = string.rep("0", 24)
				s.hoursAt = nil
				s.hoursFade = todayDay
			else
				if type(s.hoursFade) ~= "number" or s.hoursFade > todayDay + 1 then
					s.hoursFade = todayDay
				else
					local steps = fadeSteps(s.hoursFade, todayDay)
					if steps >= 1 then
						h = fadeHours(h, steps)
						s.hoursFade = todayDay
					end
				end
			end
			if s.hoursAt ~= hk then
				local idx = t.hour + 1
				local cur = b36Val(h:byte(idx)) or 0
				if cur < 35 then
					h = h:sub(1, idx - 1) .. b36Char(cur + 1) .. h:sub(idx + 1)
				end
				s.hoursAt = hk
			end
			s.hours = h
		end
	end
	list[key] = s
	if isNew then pruneSeen() end
end

---------------------------------------------------------------------------
-- Hour log (2.6.2, M03): counts only, never names/keys/places, 35 days max
---------------------------------------------------------------------------
local lastOpenDriverAt, seenHourKey, seenInHour = nil, nil, nil

local function keyDayHour(k)
	if type(k) ~= "string" then return nil end
	local y, m, d, h = k:match("^(%d%d%d%d)(%d%d)(%d%d)(%d%d)$")
	if not y then return nil end
	y, m, d, h = tonumber(y), tonumber(m), tonumber(d), tonumber(h)
	if not (y and m and d and h) or h < 0 or h > 23 then return nil end
	local noon = type(time) == "function" and call(time, { year = y, month = m, day = d, hour = 12 }) or nil
	if type(noon) ~= "number" then return nil end
	return math.floor(noon / 86400), h
end

local function pruneHourLog(keepMax)
	local d0 = W.db or W.InitDB()
	if type(d0.hourLog) ~= "table" then d0.hourLog = {} end
	local list = d0.hourLog
	local stamp = num(call(time)) or 0
	local todayDay = W.DayInfo and W.DayInfo(stamp) or math.floor(stamp / 86400)
	local cap, keys = keepMax or NETK.HOUR_LOG_MAX, {}
	for k, v in pairs(list) do
		local dayNum = type(v) == "table" and keyDayHour(k) or nil
		if not dayNum or todayDay - dayNum >= NETK.HOUR_LOG_DAYS or dayNum > todayDay + 1 then
			list[k] = nil
		else
			keys[#keys + 1] = k
		end
	end
	if #keys > cap then
		table.sort(keys)
		for i = 1, #keys - cap do list[keys[i]] = nil end
	end
	return list
end

local function hourBucket()
	local stamp = num(call(time)) or 0
	if type(date) ~= "function" then return nil end
	local ok, t = pcall(date, "*t", stamp)
	if not (ok and type(t) == "table" and t.year) then return nil end
	local hk = string.format("%04d%02d%02d%02d", t.year, t.month, t.day, t.hour)
	local d0 = W.db or W.InitDB()
	if type(d0.hourLog) ~= "table" then d0.hourLog = {} end
	local list = d0.hourLog
	local b = list[hk]
	if type(b) == "table" then return b, hk end
	local n = 0
	for _ in pairs(list) do n = n + 1 end
	if n >= NETK.HOUR_LOG_MAX then pruneHourLog(NETK.HOUR_LOG_MAX - 1) end
	b = { drivers = 0, asks = 0, nobody = 0, empty = 0 }
	list[hk] = b
	return b, hk
end

W.HourLog = {
	HeardDriver = function(driverKey)
		if type(driverKey) ~= "string" or driverKey == "" then return end
		lastOpenDriverAt = now()
		local b, hk = hourBucket()
		if not b then return end
		if seenHourKey ~= hk or not seenInHour then seenHourKey, seenInHour = hk, {} end
		if not seenInHour[driverKey] then
			seenInHour[driverKey] = true
			b.drivers = (num(b.drivers) or 0) + 1
		end
	end,
	HeardAsk = function()
		local b = hourBucket()
		if not b then return end
		b.asks = (num(b.asks) or 0) + 1
		if lastOpenDriverAt == nil or (now() - lastOpenDriverAt > NETK.HOUR_LOG_QUIET) then
			b.nobody = (num(b.nobody) or 0) + 1
		end
	end,
	HomeEmpty = function()
		local b = hourBucket()
		if b then b.empty = 1 end
	end,
	Hours = function(days)
		local n = clamp(num(days) or NETK.HOUR_LOG_DAYS, 0, NETK.HOUR_LOG_DAYS)
		local out = {}
		for h = 0, 23 do out[h] = { drivers = 0, asks = 0, nobody = 0, empty = 0 } end
		local list = W.db and W.db.hourLog
		if n <= 0 or type(list) ~= "table" then return out end
		local stamp = num(call(time)) or 0
		local todayDay = W.DayInfo and W.DayInfo(stamp) or math.floor(stamp / 86400)
		for k, b in pairs(list) do
			local dayNum, h = keyDayHour(k)
			if dayNum and h and type(b) == "table" and todayDay - dayNum >= 0 and todayDay - dayNum < n then
				local o = out[h]
				o.drivers = o.drivers + (num(b.drivers) or 0)
				o.asks = o.asks + (num(b.asks) or 0)
				o.nobody = o.nobody + (num(b.nobody) or 0)
				o.empty = o.empty + (num(b.empty) or 0)
			end
		end
		return out
	end,
	Yesterday = function()
		local out = { drivers = 0, asks = 0, nobody = 0, empty = 0 }
		local list = W.db and W.db.hourLog
		if type(list) ~= "table" then return out end
		local stamp = num(call(time)) or 0
		local yDay = (W.DayInfo and W.DayInfo(stamp) or math.floor(stamp / 86400)) - 1
		for k, b in pairs(list) do
			if keyDayHour(k) == yDay and type(b) == "table" then
				out.drivers = out.drivers + (num(b.drivers) or 0)
				out.asks = out.asks + (num(b.asks) or 0)
				out.nobody = out.nobody + (num(b.nobody) or 0)
				out.empty = out.empty + (num(b.empty) or 0)
			end
		end
		return out
	end,
}

W.OnLogin(function()
	if W.db and type(W.db.hourLog) == "table" then pruneHourLog() end
end)

-- Whether we whispered this key in the last few seconds (an addon whisper of ours).
local function whisperedRecently(key)
	local t = key and fb.whispered[key]
	return t ~= nil and now() - t <= NETK.NOT_FOUND_WINDOW
end

-- Whether one more reply to junk from this key may go out: at most 3 in any 10 s (6 for all keys together). A stranger's burst of
-- requests we cannot honour, or acceptances for rides we never asked for, would otherwise fill the send
-- queue with replies to them, ahead of the real ride whispers (a real rider's A, S or R).
local junkAt = {}
local junkAll = { at = -100, n = 0 } -- every sender together: at most 6 in any 10 s, so a gang of names cannot do it either
local function junkReply(key)
	if not key then return false end
	local t = now()
	if t - junkAll.at >= 10 then junkAll.at, junkAll.n = t, 0 end
	if junkAll.n >= 6 then return false end
	local j = junkAt[key]
	if not j or t - j.at >= 10 then
		if not j then
			local n = 0
			for k, v in pairs(junkAt) do
				if t - v.at >= 10 then junkAt[k] = nil else n = n + 1 end
			end
			if n >= 200 then return false end
		end
		junkAt[key] = { at = t, n = 1 }
		junkAll.n = junkAll.n + 1
		return true
	end
	if j.n >= 3 then return false end
	j.n = j.n + 1
	junkAll.n = junkAll.n + 1
	return true
end

-- Hides "No player named ..." when it is about a Wuber driver or anyone our addon whispered
-- in the last 10 s (our addon whispers to someone offline would otherwise print it).
function W.SystemFilter(_, _, text)
	local ok, hide = pcall(function()
		local key = W.Key(W.NotFoundName(text))
		if not key then return false end
		return W.drivers[key] ~= nil or (W.ride ~= nil and W.ride.driverKey == key) or whisperedRecently(key)
	end)
	return (ok and hide) and true or false
end

local filtersAdded = false
local function addFilters()
	if filtersAdded then return end
	local add = (type(ChatFrame_AddMessageEventFilter) == "function" and ChatFrame_AddMessageEventFilter)
		or (type(ChatFrameUtil) == "table" and type(ChatFrameUtil.AddMessageEventFilter) == "function"
			and function(event, fn) return ChatFrameUtil.AddMessageEventFilter(event, fn) end) or nil
	if not add then return end
	filtersAdded = true
	for _, event in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL" }) do
		pcall(add, event, channelFilter)
	end
	pcall(add, "CHAT_MSG_SYSTEM", W.SystemFilter)
end
addFilters()

local wasOn, lastJoinTry = false, -100
local REPAIR_MAX, REPAIR_WAIT = 2, 3 -- a refused join (Mod.joinRefused below)
local repairs = 0 -- (refused joins mended this session; the repair itself: rejoin below)
local fix = { busy = false, n = 0, quietUntil = 0 } -- the one repair of our channel at a time (rejoin below)
local lost = { n = 0, tries = 0, nextAt = 0 }       -- refused channel sends in a row (Mod.channelSent below)
local bar = { on = false, n = 0, untilT = 0 }      -- a channel the game refuses: given up until untilT (barChannel below)

-- Said instead of the 10-channels line when the join was refused for a password (requests go by whisper,
-- the same as with no channel at all).
local LOCKED_LINE = "The Wuber channel has a password; requests still work by whisper."
local lastClear, clearLater -- when this character last cleared a password, and whether one more clear is waiting (Mod.channelPassword)

-- A notice of a password on our channel (Net.Inbox). refused = false: a password was set; when we own the channel,
-- clear it (SetChannelPassword with an empty word; if that fails, treat the channel as locked), otherwise do nothing.
-- refused = true: our join was refused for a password. Locked means the failed-join line is the password one. Says it at once if the 10-channels line was already printed.
function Mod.channelPassword(refused)
	if not refused then
		local owner = type(IsDisplayChannelOwner) == "function" and select(2, pcall(IsDisplayChannelOwner))
		if owner ~= true then return end -- not ours to clear
		-- at most one clear in 30 s, whatever the notices say (a second player setting it again and again must not
		-- make this character answer each time)
		local t = now()
		if lastClear and t - lastClear < 30 then
			if not clearLater then
				clearLater = true
				W.After(31 - (t - lastClear), function() clearLater = false; Mod.channelPassword(false) end)
			end
			return
		end
		lastClear = t
		if type(SetChannelPassword) == "function" and pcall(SetChannelPassword, W.CHANNEL, "") then return end
	end
	W.net.locked = true
	if W.net.warned and not W.net.lockedSaid then
		W.net.lockedSaid = true
		W.Print(LOCKED_LINE)
	end
end

-- The channel's number. A custom channel takes the lowest free number, and the game's own
-- channels come in late: nothing at all for a few seconds after a fresh login (REC
-- login.channels.fresh), Trade only on entering a city, everything again after a
-- disconnect. A player saw Wuber take /1 and push General and Trade to /2 and /3 (5 Dec 2026),
-- so we join only once one of the game's channels is in (or after a minute without any), and
-- when one of them still ends up above ours we move ours past it.
local GAME_CHANNELS = { general = true, trade = true, services = true, lookingforgroup = true,
	localdefense = true, worlddefense = true, guildrecruitment = true }
local JOIN_FALLBACK = 60 -- s with no game channel at all before we join anyway
local SLOT_SWAPS = 40    -- swaps a session at most (another addon could keep moving channels)

-- The joined channels but ours, by number: { index, game } (game: one of the game's own).
local function otherChannels()
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out end
	for i = 2, #res, 3 do
		local id, name = num(res[i]), str(res[i + 1])
		if id and id > 0 and name and not isOurChannel(name) then
			local base = type(W.ChannelBase) == "function" and W.ChannelBase(name) or name:lower():match("^(%a+)")
			out[#out + 1] = { index = id, game = GAME_CHANNELS[base or ""] == true }
		end
	end
	return out
end

-- Whether a join may go now: one of the game's own channels is in (so they keep their numbers),
-- or none has come for a minute (the player may have left them all). No channel list: yes.
local waitSince
local function joinReady()
	if type(GetChannelList) ~= "function" then return true end
	for _, c in ipairs(otherChannels()) do
		if c.game then waitSince = nil return true end
	end
	local t = now()
	waitSince = waitSince or t
	return t - waitSince >= JOIN_FALLBACK
end

-- When one of the game's channels has a number above ours, moves ours up one place at a time
-- (C_ChatInfo.SwapChatChannelsByChannelIndex with the next channel up) until it is past them:
-- every channel it passes (the game's, and any of the player's sitting between ours and the
-- last of the game's) goes back one place, in its own order, to where it would be without us.
-- Never moves ours past a channel of the player's that sits after the last of the game's.
-- Without the swap nothing is done: leaving and joining again would take the same lowest free
-- number.
local slotSwaps, moving = 0, false
local function keepAfterGame()
	if moving then return end
	local CI = C_ChatInfo
	local swap = type(CI) == "table" and CI.SwapChatChannelsByChannelIndex
	if type(swap) ~= "function" or slotSwaps >= SLOT_SWAPS then return end
	if type(W.InCombat) == "function" and W.InCombat() then return end -- (the next update or the 10 s check)
	local ours = W.ChannelIndex()
	if not ours or ours <= 0 then return end
	moving = true
	for _ = 1, 10 do
		local lastGame, nextUp
		for _, c in ipairs(otherChannels()) do
			if c.index > ours then
				if c.game and (not lastGame or c.index > lastGame) then lastGame = c.index end
				if not nextUp or c.index < nextUp then nextUp = c.index end
			end
		end
		if not lastGame or slotSwaps >= SLOT_SWAPS then break end
		slotSwaps = slotSwaps + 1
		pcall(swap, ours, nextUp)
		local moved = W.ChannelIndex()
		if moved ~= nextUp then break end -- not done yet: look again at the game's next update
		ours = moved
	end
	moving = false
end

-- Looks at the channel: hides it, notices joining or losing it (fires "NETWORK" with
-- true/false), keeps it after the game's channels, and with tryJoin joins it when not in it
-- (at most every 10 s, and only once the game's channels are in). Returns whether we are in it.
function W.CheckChannel(tryJoin)
	if W.OnNetwork() then
		hideChannel()
		keepAfterGame()
		if not wasOn then
			wasOn = true
			waitSince = nil
			W.net.joined = true
			W.net.locked = nil
			fb.joinedAt, fb.echoAt = now(), nil
			W.Fire("NETWORK", true)
			Mod.onJoined()
			if W.FindLog then W.FindLog.Channel("joined", W.ChannelIndex()) end
		end
		return true
	end
	if wasOn then
		wasOn = false
		W.net.joined = false
		fb.joinedAt = nil
		W.Fire("NETWORK", false)
		if W.FindLog then W.FindLog.Channel("left") end
	end
	-- after two failed joins (10 channels already?) ask only once a minute: a refused join
	-- may print a line in chat each time
	-- (a channel the game refuses is not asked again until its wait is over: barChannel below)
	if tryJoin and not (bar.on and now() < bar.untilT) and joinReady()
		and now() - lastJoinTry >= (((W.net.joinFails or 0) >= 2) and 60 or 10) then
		lastJoinTry = now()
		if bar.on then bar.on, fix.joinAt = false, now() end -- (the one quiet try after the wait; its answer is judged as a repair's)
		local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
			or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
		if join then pcall(join, W.CHANNEL) end
		W.After(3, function()
			if fix.busy or bar.on then return end -- (a repair runs: its own join is checked instead; a refused channel is no failed join)
			if W.CheckChannel(false) then
				W.net.joinFails = 0
				return
			end
			W.net.joinFails = (W.net.joinFails or 0) + 1
			if W.FindLog then W.FindLog.Channel("join_failed", W.net.locked and "password" or "failed") end
			if W.net.joinFails >= 2 and not W.net.warned then
				W.net.warned = true
				if W.net.locked then
					W.net.lockedSaid = true
					W.Print(LOCKED_LINE)
				else
					W.Print("Couldn't join the Wuber network. You may be in 10 chat channels already. You may see fewer drivers, but requests still work by whisper.")
				end
			end
		end)
	end
	return false
end

-- ONE repair of our channel at a time (2.6.5): leaving it and joining it again mends a join the game only pretends to
-- have made. Three things ask for it: the game's NOT_ALLOWED_IN_CHANNEL answer to our join (Mod.joinRefused, "refused"),
-- channel sends refused with "not in that channel" (Mod.channelSent, "lost") and the rider's silence check
-- (Net.Discovery maybeRejoin, "isolated"). They all go through rejoin() below, so they never fight: while one repair runs
-- (from its find-log line to the new join) every other ask is dropped; for NETK.REJOIN_QUIET seconds after the new join a
-- refused send still counts as the old join's (its own notice comes 2-3 s after the join and is the one that answers
-- for it), so one broken join is mended once, whichever sign comes first; and all of them together leave the channel at
-- most NETK.REJOIN_MAX times a session (each also keeps its own limit). The new join is the usual one (W.CheckChannel:
-- only once the game's own channels are in, and moved past them, so they keep their numbers). Never in combat: the leave
-- waits for the fight to end. Each repair is one find-log line ("rejoin", why) and one count (W.net.chanRejoins).
NETK.REJOIN_MAX = 8
NETK.REJOIN_QUIET = 10

-- Starts a repair; false (nothing done) while another runs, at the session's cap, or without the game's leave call.
-- delay: seconds before the leave (a refused join's own updates come first). pingLost: our channel Q went nowhere.
local function rejoin(why, delay, pingLost)
	if bar.on or fix.busy or fix.n >= NETK.REJOIN_MAX or type(LeaveChannelByName) ~= "function" then return false end
	fix.busy, fix.n, lost.n = true, fix.n + 1, 0
	W.net.chanRejoins = (W.net.chanRejoins or 0) + 1
	if W.FindLog then W.FindLog.Channel("rejoin", why) end
	local function leave()
		if type(W.InCombat) == "function" and W.InCombat() then
			W.After(5, leave) -- (the leave waits for the fight to end)
			return
		end
		pcall(LeaveChannelByName, W.CHANNEL)
		if pingLost then fb.pingLost = true end -- (the new join asks again at once, Net.Beacons onJoined)
		W.After(REPAIR_WAIT, function()
			fix.busy, lost.n = false, 0
			W.CheckChannel(false) -- notices it is gone
			lastJoinTry = -100
			W.CheckChannel(true)
			fix.quietUntil = now() + NETK.REJOIN_QUIET
			fix.joinAt = now() -- (a refusal of this new join gives the channel up: barChannel below)
		end)
	end
	if (delay or 0) > 0 then W.After(delay, leave) else leave() end
	return true
end

-- The game answers our channel sends with "not in that channel" (result 7) while its own list still shows the channel
-- (seen on a driver in the real game, 11 Dec 2026: every channel send of the session refused, 109 in a row, not one accepted;
-- nothing in Wuber had left the channel, and W.CheckChannel saw nothing wrong because GetChannelName still gave a number). Net.Transport
-- tells every channel send's outcome here. After NETK.LOST_AFTER refused sends in a row (not counting those during a
-- repair or just after its new join) the channel is repaired ("lost"), at most once per NETK.LOST_WAITS step (at once,
-- then 1, 5 and 15 minutes apart) until a send is accepted again. This does not depend on seeing the join's notice: it
-- goes by what the sends are answered, so a channel lost in the middle of a session is found the same way.
NETK.LOST_AFTER = 2
NETK.LOST_WAITS = { 0, 60, 300, 900 }

-- A channel the game refuses (the maintainer's test, 12 Dec 2026, four accounts, 2.6.5): every join of WuberNet was answered
-- NOT_ALLOWED_IN_CHANNEL, the repair's new join too, on every login, and every channel send with 7, while other custom
-- channels joined as usual (a small test channel: YOU_CHANGED) and the big public "world" channel was refused the same way.
-- Nobody had taken the channel over: no owner, moderator, ban or password notice on it in any saved log; the game simply
-- does not let these characters in. Leaving and joining again cannot mend that, and staying listed only wastes one of the
-- player's ten channels, every channel send and the repairs (the driver's 23 refused sends and 4 rejoins that evening).
-- So when the join a repair just made is refused as well (NETK.BAR_WINDOW s after it), or the channel is still refused after
-- a "lost" repair, the channel is given up: left once (never in combat), no join for NETK.BAR_WAITS (10 min, then 30, then
-- each hour), then one quiet join to see whether the game lets us in again. Meanwhile the whisper rounds and the community
-- channel carry everything, as for a player with ten channels already (Net.Beacons CX.isolated: off the channel, the
-- community gets every beacon). No line in chat. A send the game takes again ends it.
-- W.SPARE_CHANNEL_ON (a developer switch, off until the maintainer says yes: it puts a new name in the player's channel
-- list): instead of waiting, move to the next name of NETK.SPARE_CHANNELS at once (every client walks the same list);
-- after the last one, back to the first name and the waits above.
NETK.BAR_WINDOW = 120
NETK.BAR_WAITS = { 600, 1800, 3600 }
local function barChannel(why)
	if bar.on or type(LeaveChannelByName) ~= "function" then return false end
	bar.on, bar.n, lost.n = true, bar.n + 1, 0
	W.net.chanBarred = (W.net.chanBarred or 0) + 1
	local spare
	if W.SPARE_CHANNEL_ON then
		local names = { MAIN_CHANNEL }
		for _, n in ipairs(NETK.SPARE_CHANNELS) do names[#names + 1] = n end
		for i, n in ipairs(names) do
			if n:lower() == W.CHANNEL:lower() then spare = names[i + 1] end
		end
	end
	bar.untilT = now() + (spare and 0 or NETK.BAR_WAITS[math.min(bar.n, #NETK.BAR_WAITS)])
	if W.FindLog then W.FindLog.Channel("barred", spare and (why .. " " .. spare) or why) end
	local function leave()
		if type(W.InCombat) == "function" and W.InCombat() then
			W.After(5, leave) -- (the leave waits for the fight to end)
			return
		end
		pcall(LeaveChannelByName, W.CHANNEL)
		if W.SPARE_CHANNEL_ON then W.CHANNEL = spare or MAIN_CHANNEL end
		W.After(REPAIR_WAIT, function()
			W.CheckChannel(false) -- notices it is gone
			if spare then
				lastJoinTry = -100
				W.CheckChannel(true)
			end
		end)
	end
	leave()
	return true
end

-- Whether the join being answered was made by a repair (or the quiet try after a wait) a moment ago.
local function repairJoinRecent(t)
	return fix.joinAt ~= nil and t - fix.joinAt <= NETK.BAR_WINDOW
end

function Mod.channelSent(accepted)
	if accepted then
		lost.n, lost.tries, lost.nextAt = 0, 0, 0
		bar.n = 0 -- (the game takes our sends again: a later refusal gets a repair first)
		return
	end
	W.net.chanRefused = (W.net.chanRefused or 0) + 1
	local t = now()
	if bar.on or fix.busy or t < fix.quietUntil then return end -- (the repair, or the join it just made, answers for these)
	lost.n = lost.n + 1
	if lost.n < NETK.LOST_AFTER then return end
	if type(W.InCombat) == "function" and W.InCombat() then return end -- (the next refused send asks again)
	-- (a repair already tried and the game still refuses: give the channel up rather than leave and join again)
	if lost.tries >= 1 or bar.n > 0 or repairJoinRecent(t) then
		barChannel("lost")
		return
	end
	if t < lost.nextAt then return end
	if not rejoin("lost", 0) then return end
	lost.tries = lost.tries + 1
	lost.nextAt = t + NETK.LOST_WAITS[math.min(lost.tries + 1, #NETK.LOST_WAITS)]
end

-- A join the game answers with NOT_ALLOWED_IN_CHANNEL instead of YOU_CHANGED (real sessions, 9-11 Dec 2026: 14 such
-- logins on four accounts, every one of them then "isolated" in the find log; never one that got YOU_CHANGED): the
-- channel is in the list, so we look joined, but nothing we send there arrives and nothing comes in. Only leaving and
-- joining again mends it; the rider's silence check (Net.Discovery maybeRejoin) did that only 75 s after its first
-- question, about 85 s after every login. So the notice itself now starts a repair ("refused"), 1 s after it: at most
-- REPAIR_MAX times a session (an answer that keeps coming must not make us leave and join for ever).
-- A refusal of the join a repair just made, or of the quiet try after a wait, or one more after REPAIR_MAX repairs: the
-- game refuses the channel itself (barChannel above). name: the channel the notice is about (a late notice for a name we
-- have already left is not ours to answer).
function Mod.joinRefused(name) -- (Net.Inbox: a NOT_ALLOWED_IN_CHANNEL notice on our channel)
	local n = str(name)
	if n and n ~= "" and n:lower():gsub("^%d+%.%s*", "") ~= W.CHANNEL:lower() then return end
	if bar.on or fix.busy then return end -- (the old join's answer: the repair's own join is judged by its own notice)
	if bar.n > 0 or repairJoinRecent(now()) or repairs >= REPAIR_MAX then
		barChannel("refused")
		return
	end
	if rejoin("refused", 1, true) then repairs = repairs + 1 end
end

-- Whether the channel is given up for now (for tests and diagnostics).
function Mod.barred() return bar.on end

-- Whether a repair runs now (Net.Discovery: its silence check waits for it).
function Mod.repairing() return fix.busy end
Mod.rejoin = rejoin

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.CHANNEL_KINDS, Mod.ENDED, Mod.KINDS, Mod.NETK, Mod.RANK, Mod.REASONS = CHANNEL_KINDS, ENDED, KINDS, NETK, RANK, REASONS
Mod.STAGES, Mod.STAGE_ALIAS, Mod.STATES, Mod.STATE_LIMIT, Mod.WHISPER_TOO, Mod.addFilters = STAGES, STAGE_ALIAS, STATES, STATE_LIMIT, WHISPER_TOO, addFilters
Mod.address, Mod.call, Mod.clamp, Mod.clock, Mod.copy, Mod.fb = address, call, clamp, clock, copy, fb
Mod.away, Mod.backOnline, Mod.longGone = away, backOnline, longGone
Mod.joinReady, Mod.hideChannel, Mod.isOurChannel, Mod.localInt, Mod.myKey, Mod.netInt = joinReady, hideChannel, isOurChannel, localInt, myKey, netInt
Mod.now, Mod.pruneSeen, Mod.rememberSeen, Mod.rideId, Mod.seenList, Mod.whisperedRecently = now, pruneSeen, rememberSeen, rideId, seenList, whisperedRecently
Mod.junkReply = junkReply
function Mod.resetJoinTry() lastJoinTry = -100 end -- (Net.Discovery: the channel rejoin)
Mod.netHandler = netHandler
