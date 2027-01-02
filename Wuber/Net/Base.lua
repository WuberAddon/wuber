-- Module: Net.Base
-- Purpose: Net constants (NETK, kinds, stages, badges, ride ranks), small helpers, names, the
--   wire codec (W.Encode/Decode), the hidden channel (W.ChannelIndex, filters,
--   W.CheckChannel) and the whisper-fallback state table fb (W.fallback).
-- API: W.drivers, W.incoming, W.ride, W.net, W.STAGES, W.DECLINE_REASONS, W.BADGES,
--   W.BADGE_BY_ID, W.ValidBadge, W.RIDE_RANK, W.RIDE_ENDED, W.RIDE_LIMITS, W.CleanName, W.SaidName,
--   W.MacroName, W.Encode, W.Decode, W.NewRideId, W.Faction, W.ChannelIndex, W.OnNetwork,
--   W.HideChannel, W.ChannelFilter, W.NotFoundName, W.NotFoundKey, W.OddSpelling, W.ExpectNotFound, W.OwnNotFound, W.fallback, W.SystemFilter,
--   W.CheckChannel, W.NotListenedYet (3.0.0), W.NetKind, W.VerAtLeast, W.SeenHere, W.DriverUsuallyOn, W.HourLog (Hours, Yesterday, HeardDriver, HeardAsk, HomeEmpty),
--   NETK.{DRIVER_TTL,OFFER_WAIT,RIDE_TIMEOUT,QUEUE_SILENCE,RESEND_AFTER,BEACON_EVERY,BEACON_JITTER,BEACON_GAP,Q_QUIET,PING_GAP,ACCEPT_WINDOW,BURST,RATE,MAX_QUEUE,MAX_BYTES,MAX_INCOMING,INCOMING_MAX_AGE,RESTORE_MAX_AGE,MAX_PRICE,NOT_FOUND_WINDOW,SEEN_MAX,SEEN_KEEP,SEEN_STALE,HOUR_LOG_DAYS,HOUR_LOG_MAX,HOUR_LOG_QUIET,BOOK_MAX,BOOK_STEP}
-- Internals: CHANNEL_KINDS, ENDED, KINDS, NETK, NET_HANDLERS, RANK, REASONS, STAGES, STAGE_ALIAS, STATES,
--   STATE_LIMIT, WHISPER_TOO, addFilters, address, call, clamp, clock, copy, fb,
--   joinReady, gameNumbersFree, holdGameNumbers (2.7.3: /1 and /2 are General's and Trade's for KEEP_FREE_WAIT s; giveBackGameNumbers),
--   nameLetters, hideChannel, isOurChannel, localInt, myKey, netInt, now, pruneSeen,
--   rememberSeen, rideId, seenList, away, backOnline, longGone, whisperedRecently, junkReply, lateHandler, netHandler; hook slot
--   W.NetCount, W.NetSample, NETK.COUNT_MINUTES, W.NetHeard, W.NetHeardCounts, NETK.HEARD_KEEP, NETK.DRIVERS_MAX (this session's figures for /wuber netreport: W.net.{minutes,seen,since,joins,firstDriverAt,drivers,most});
--   onJoined (set by Net.Beacons); accessor resetJoinTry; channelSent (Net.Transport tells every channel send's outcome),
--   joinAsked, joinAnswered, answered, waitingJoin, turnedAway, joinedAt, slowUntil (2.9.17: a join counts once the game has answered it),
--   joinRefused, barred, repairing: a refused channel is given up, NETK.{LOST_AFTER,BAR_WAITS}; counters
--   W.net.chanRefused, W.net.chanBarred; find log "barred"; rejoin (always refused)
--   (W.net.chanNotice, W.net.chanSend: the game's last words on the channel, this session only; Net.Inbox, Net.Transport)
-- Uses: (none)
-- Later: Net.Portal, Net.Requests, Net.Bounty, Drive.Rank, Drive.ScrollHop (their `heard`, for kinds G, V, W, L, J), Net.Outreach,
--   Net.Channels (the name walk: sync, off, kill, isName)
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
--   D ... faction, ver, badge (12), queue (13)   R ... tier (4), rides (5), more: Net.Requests
--   P rideId, position, eta  (whisper, driver -> rider: place in the driver's queue; eta: a minute for each summon before theirs)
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
NETK.OFFER_WAIT = 20      -- after a summon's note, a rider whose game has not asked them says "no summon here"
NETK.PING_GAP = 20       -- a rider sends Q at most once per this, and not after hearing one
NETK.ACCEPT_WINDOW = 30  -- Wuber's own driver mode: unanswered requests get "N busy"
NETK.BURST = 4           -- messages that may go out at once
NETK.RATE = 1            -- messages a second after that
NETK.MAX_QUEUE = 40
NETK.MAX_BYTES = 255
NETK.MAX_INCOMING = 20   -- open requests a driver holds before saying "full"
NETK.INCOMING_MAX_AGE = 1800
NETK.RESTORE_MAX_AGE = 600 -- a saved ride is picked up again after /reload if this fresh
NETK.ASK_MAX_AGE = 60      -- a request nobody accepted yet only if this fresh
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
	rejoined = false }   -- never set now: a silent channel is not left and joined again (Mod.rejoin)

local STATES = { open = true, busy = true, paused = true }
local REASONS = { busy = true, full = true, closed = true, blocked = true, price = true, helper = true, crew = true,
	hold = true, group = true, invite = true }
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
	if not kind or not kind:match("^%u%u?$") then return false end -- (2.9.6: two letters too, every single one is taken)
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
W.NetKind("V", {}, lateHandler("Net.Requests"))       -- "no summon here" (rider -> driver); up to 2.9 the raincheck's words too
W.NetKind("W", { channel = true, whisperToo = true }, lateHandler("Net.Bounty")) -- want-to-go bounty
W.NetKind("L", {}, lateHandler("Drive.Rank"))         -- 2.4: landed, the rider's own arrival report (rider -> driver; an older Wuber drops it)
W.NetKind("Y", {}, lateHandler("Drive.Queue"))        -- summon accepted report (rider -> driver; an older Wuber drops it)
W.NetKind("J", {}, lateHandler("Drive.ScrollHop"))    -- 2.6.1: Scroll of Liminal Passage hop ask/accept/decline (Wuber-to-Wuber only)
W.NetKind("U", { channel = true, whisperToo = true }, function(...)
	local m = W.Mod("Net.Rides")
	if m and type(m.heardBaller) == "function" then return m.heardBaller(...) end
end) -- 2.8.1: BALLER MODE notice & over-head shades (old drivers drop unknown kind U)
-- (VG, a kind of 2.9.6 to 4.2.0, is not one of these: W.Decode drops it. No other kind may have this name)
-- S stages on the wire; "waiting" (an older word for portal) is sent as "portal"
-- ("failed", 2.7.0, is no step of the ride: the summon did not go through; an older rider drops it)
local STAGES = { invited = true, summoning = true, portal = true, arrived = true, paid = true, done = true, failed = true }
local STAGE_ALIAS = { waiting = "portal" }
W.STAGES = { "invited", "summoning", "portal", "arrived", "paid", "done" }
W.DECLINE_REASONS = { "busy", "full", "closed", "blocked", "price", "helper", "crew", "hold", "group", "invite" }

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
	name = W.Clean(name, 120) -- (12 and 12 letters are 49 bytes in Cyrillic, and a realm may follow)
	if name == "" then return nil end
	-- (any realm tail goes, hyphenated first names stay; W.SplitName)
	name = W.SplitName(name) or name
	local first, last = name:match("^(%S+) (.+)$")
	if first then name = first .. W.Sep() .. last end
	return name
end

-- The letters of one word of a name, or nil when it is no such word: letters only (plain, accented, Cyrillic, Korean, Chinese),
-- with ' and - between them. Marks, spaces and signs outside plain ASCII are no letters.
local function nameLetters(word)
	if not word or word:find("^['%-]") then return nil end
	local n, i = 0, 1
	while i <= #word do
		local a, b, c = word:byte(i, i + 2)
		if a < 128 then
			local ch = word:sub(i, i)
			if ch:find("%a") then n = n + 1 elseif ch ~= "'" and ch ~= "-" then return nil end
			i = i + 1
		elseif a >= 195 and a <= 211 and a ~= 204 and b and b >= 128 and b <= 191 and not (a == 205 and b < 176) -- (no lone accents)
			and not (a == 195 and (b == 151 or b == 183)) and not (a == 210 and b >= 130 and b <= 137) then -- (no signs)
			n, i = n + 1, i + 2
		elseif ((a >= 228 and a <= 237) or (a == 227 and b and b >= 144) or (a == 225 and b and b >= 184 and b <= 187)) and b and b >= 128 and b <= (a == 237 and 159 or 191)
			and c and c >= 128 and c <= 191 then
			n, i = n + 1, i + 3
		else
			return nil
		end
	end
	return n > 0 and n or nil
end

-- A character's name that a message SAYS (whom to pay, who casts, who summons), as W.CleanName gives it, or nil when it can be no
-- character's name: one word or "First Surname". The game's own limit is 12 letters a word; 16 pass, so a wrong guess about the
-- game drops nobody. The sender's own name comes from the game and needs no such look.
NETK.NAME_LETTERS = 16
function W.SaidName(text)
	local name = W.CleanName(text)
	if not name then return nil end
	local sep = W.Sep()
	local at = name:find(sep, 1, true)
	local n = nameLetters(at and name:sub(1, at - 1) or name)
	local m = 0
	if at then m = nameLetters(name:sub(at + #sep)) end
	if not (n and m) or n > NETK.NAME_LETTERS or m > NETK.NAME_LETTERS then return nil end
	return name
end

-- /wuber netreport (UI.Bug): this session's addon messages by whole minute since login. Session only, never saved, counts only:
-- W.net.minutes[m] = { s = sent by kind, r = received by kind, b = "No player named" bounces of our whispers }.
NETK.COUNT_MINUTES = 360
W.net.minutes, W.net.seen = {}, {} -- seen: the drivers listed this session, key -> their version ("?": none said)
-- dir: "s" sent, "r" received, "b" a bounce (kind is not used)
function W.NetCount(dir, kind)
	local t = now()
	W.net.since = W.net.since or t
	local m = math.floor((t - W.net.since) / 60)
	local all = W.net.minutes
	local row = all[m]
	if not row then
		local old = all[m - NETK.COUNT_MINUTES]
		if old then
			for k in pairs(old.s) do old.s[k] = nil end
			for k in pairs(old.r) do old.r[k] = nil end
			old.b = 0
			row = old
			all[m - NETK.COUNT_MINUTES] = nil
		else
			row = { s = {}, r = {}, b = 0 }
		end
		all[m] = row
	end
	if dir == "b" then
		row.b = row.b + 1
	else
		kind = kind or "?"
		row[dir][kind] = (row[dir][kind] or 0) + 1
	end
end
-- Busy realms: how many open drivers this client hears. W.net.drivers[route][key] = when last heard ("whisper": her own D by
-- whisper; "table": a row of another's table; "channel": her own D on a channel). The report prints counts, never a key.
NETK.HEARD_KEEP = 3600  -- the report counts the drivers heard this recently
NETK.DRIVERS_MAX = 500  -- names held a route at most (2.9.20: a name of its own. Net.Heard, which loads later, set NETK.HEARD_MAX to its 8 sellers)
W.net.drivers, W.net.most = { whisper = {}, table = {}, channel = {} }, 0
local held = {} -- route -> names held
function W.NetHeard(route, key)
	local list = W.net.drivers[route]
	if not list then return end
	local t = now()
	if not list[key] then
		if (held[route] or 0) >= NETK.DRIVERS_MAX then
			local n = 0
			for k, at in pairs(list) do
				if t - at >= NETK.HEARD_KEEP then list[k] = nil else n = n + 1 end
			end
			held[route] = n
			if n >= NETK.DRIVERS_MAX then return end
		end
		held[route] = (held[route] or 0) + 1
	end
	list[key] = t
end
-- The different drivers heard in the last NETK.HEARD_KEEP s: by any route, then by each.
function W.NetHeardCounts()
	local t, any, out = now(), {}, { all = 0 }
	for route, list in pairs(W.net.drivers) do
		out[route] = 0
		for key, at in pairs(list) do
			if t - at < NETK.HEARD_KEEP then
				out[route] = out[route] + 1
				if not any[key] then any[key], out.all = true, out.all + 1 end
			end
		end
	end
	return out
end
-- Once a second (Net.Inbox's tick): who is listed now, how many open ones together, and when the first one was.
function W.NetSample()
	local seen, n = W.net.seen, 0
	for key, d in pairs(W.drivers) do
		W.net.firstDriverAt = W.net.firstDriverAt or now()
		if d.ver then seen[key] = d.ver elseif not seen[key] then seen[key] = "?" end
		if d.state ~= "paused" then n = n + 1 end
	end
	if n > W.net.most then W.net.most = n end
end
W.OnLogin(function() W.net.since = now() end)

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
local verCache, verCacheN = {}, 0
function W.VerAtLeast(ver, min)
	ver, min = str(ver), str(min)
	if not ver or not min then return false end
	local ck = ver .. "\0" .. min
	local hit = verCache[ck]
	if hit ~= nil then return hit end
	local cv = ver:match("^(%d+[%d%.]*)%-%a[%w%.]*$") or ver
	local cm = min:match("^(%d+[%d%.]*)%-%a[%w%.]*$") or min
	local res = true
	if not cv:match("^%d+[%d%.]*$") or not cm:match("^%d+[%d%.]*$")
		or cv:find("..", 1, true) or cm:find("..", 1, true)
		or cv:sub(-1) == "." or cm:sub(-1) == "." then
		res = false
	else
		local a, b = {}, {}
		for n in cv:gmatch("%d+") do a[#a + 1] = tonumber(n) end
		for n in cm:gmatch("%d+") do b[#b + 1] = tonumber(n) end
		for i = 1, math.max(#a, #b) do
			local x, y = a[i] or 0, b[i] or 0
			if x ~= y then res = x > y break end
		end
	end
	if verCacheN >= 256 then
		verCache, verCacheN = {}, 0
	end
	verCache[ck] = res
	verCacheN = verCacheN + 1
	return res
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

-- (2.9.17) A join of ours counts once the game has answered it. The game lists a name with its number in the moment the join
-- is called, but takes nothing there before its answer: a quarter of a second as a rule, 2.6 s at most (304 joins, December
-- 2026). What went earlier came back refused: the first question of a rider, the first D of a driver. A name the game refused
-- stays in the list with its number and takes nothing either: it counts as not joined until it is joined anew.
-- When a message comes back and the game has not answered the join at all, the join is only slow (a busy evening): the answer is
-- waited for on, and the message goes again.
local ANSWER_MAX = 3 -- s after which a join without an answer counts by the list alone
local ANSWER_LATE = 10 -- s after a join in which a refusal notice still is its answer, when another answer came before it
local ANSWER_LAST = 30 -- s after a join in which a message that came back means that the answer is still to come
local joinAt = {}    -- [lower name] = now() of our last join of it
local waiting = {}   -- [lower name] = until when the answer to that join is waited for
local silent = {}    -- [lower name] = true: that time went by, and no answer came yet
local turned = {}    -- [lower name] = true: the game refused it
local before = {}    -- [lower name] = true: it had refused her when that join was asked (the game may say nothing to a second one)
local function joinName(name)
	name = str(name)
	return name and name:gsub("^%d+%.%s*", ""):lower() or nil
end
-- (2.9.20) A name that refused the player stays in the game's list, through a /reload too, and nothing of the last session says so
-- then: it was taken for joined, and a rider sat there hearing nobody. The list marks it (its third value: false for every name the
-- player is in, 26 of 26 in the logs; true for one refused or left). Read for a name not asked for since the login.
-- (3.0.0) The mark alone is no refusal:
--   in the first MARK_SETTLE s after a login or a /reload (the game marks its own channels then too, before it turns them on): the name
--   is waited for, neither joined nor refused;
--   within LEAVE_SETTLE s of our own leave of a name the player was in: it is marked until it is gone;
--   for a driver, whose working name is never let go for it: from the first message that came back from a marked name (markProof) on it
--   counts, for that name at once, for every other one as for a rider.
local MARK_SETTLE, LEAVE_SETTLE = 6, 5
local marked, markedAt = {}, -1e9
local markFrom, markProven = now() + MARK_SETTLE, false
local cameBack, leftNow = {}, {} -- [lower name] = true: a message came back from it while marked; = now() of our leave of it
local function markRead(n)
	if joinAt[n] or not W.CHANNEL_CYCLE_ON or not markProven and W.Mod("Net.ChannelSlots").tester() then return false end
	if now() - markedAt >= 1 then
		marked, markedAt = {}, now()
		local res = { pcall(GetChannelList) }
		for i = 2, res[1] and table.maxn(res) or 0, 3 do
			local l = W.Plain(res[i + 2]) == true and joinName(W.Plain(res[i + 1]))
			if l then marked[l] = true end
		end
	end
	return marked[n] == true
end
local function markedOff(n)
	return markRead(n) and (cameBack[n] or now() >= markFrom and now() - (leftNow[n] or -1e9) >= LEAVE_SETTLE) and true or false
end
-- Marked, and too early to say what that means.
local function markWaits(n) return markRead(n) and not markedOff(n) end
-- A message came back from name ("not in that channel"): true when the list's mark says the same of it, a refusal of an earlier session.
-- (not in the first MARK_SETTLE s: then a name the player is in may be marked and give a message back too)
local function markProof(name)
	local n = joinName(name)
	if not n or joinAt[n] or not W.CHANNEL_CYCLE_ON or now() < markFrom then return false end
	local was = markProven
	if not was then markProven, markedAt = true, -1e9 end -- (the list is read now)
	if markRead(n) then cameBack[n] = true return true end
	markProven = was
	return false
end
local function unanswered(n)
	if not waiting[n] then return false end
	if now() < waiting[n] - 0.05 then return true end
	waiting[n], silent[n], turned[n] = nil, true, before[n]
	return false
end
local function waitAnswer(n)
	waiting[n], silent[n] = now() + ANSWER_MAX, nil
	W.After(ANSWER_MAX, function() if waiting[n] and not unanswered(n) then W.CheckChannel(false) end end)
end
-- Told by every place that calls a join of ours, just before it.
function Mod.joinAsked(name)
	local n = joinName(name)
	if not n then return end
	before[n] = turned[n] or markedOff(n) or nil
	joinAt[n], turned[n] = now(), nil
	waitAnswer(n)
end
-- A message of ours came back from there ("not in that channel"). Returns whether that only means that the join is not answered yet.
local function tooEarly(name)
	local n = joinName(name)
	if not n then return false end
	if unanswered(n) then return true end
	if not silent[n] or now() - joinAt[n] >= ANSWER_LAST then return false end
	waitAnswer(n)
	if n == W.CHANNEL:lower() then
		Mod.fb.pingLost = true -- (the question goes again once she is in)
		W.After(0, function() W.CheckChannel(false) end)
	end
	return true
end
-- The game's answer (Net.Inbox). refused: it did not let her in; only a notice that comes soon after a join of ours says so
-- (with the walk off there is no other name to go to: there barChannel's waits decide, as before).
function Mod.joinAnswered(name, refused)
	local n = joinName(name)
	if not n or refused and not waiting[n] and not silent[n] and now() - (joinAt[n] or -1e9) > ANSWER_LATE then return end
	if refused and W.CHANNEL_CYCLE_ON and W.Mod("Net.Channels").provenIn(n) then return end -- (she is heard there: a stray notice)
	local late = not refused and (waiting[n] or silent[n]) and joinAt[n] and now() - joinAt[n]
	waiting[n], silent[n], turned[n] = nil, nil, refused and W.CHANNEL_CYCLE_ON and true or nil
	local C = not refused and W.CHANNEL_CYCLE_ON and W.Mod("Net.Channels")
	if C and C.letIn then C.letIn(n) end
	local slots = late and W.Mod("Net.ChannelSlots")
	if slots and slots.lateAnswer then slots.lateAnswer(late) end -- (2.9.20)
end
-- Whether a listed name may count as joined; whether the game refused it; when we last asked to join it (nil: not this session).
function Mod.answered(name)
	local n = joinName(name)
	return n ~= nil and not unanswered(n) and not turned[n] and not markRead(n)
end
function Mod.waitingJoin(name)
	local n = joinName(name) or ""
	return unanswered(n) or markWaits(n)
end
function Mod.turnedAway(name)
	local n = joinName(name) or ""
	return not unanswered(n) and (turned[n] == true or markedOff(n))
end
-- (4.2.1) Whether the game refused one of these names ({ [lower name] = true }). Only a name that refused a join is looked at, so this costs nothing
-- where none did. mayTurn: whether a name can be one of those (the list's mark aside: Net.Slots reads that itself).
function Mod.anyTurned(names)
	for n in pairs(before) do if names[n] and Mod.turnedAway(n) then return true end end -- (before the next line: this may write into turned)
	for n in pairs(turned) do if names[n] and Mod.turnedAway(n) then return true end end
	return false
end
function Mod.mayTurn(name)
	local n = joinName(name) or ""
	return turned[n] or before[n] or false
end
function Mod.joinedAt(name) return joinAt[joinName(name) or ""] end
-- (2.9.20) When we asked for the join of name that the game has not answered to this moment (nil: it has).
function Mod.noAnswerSince(name)
	local n = joinName(name) or ""
	return (waiting[n] or silent[n]) and joinAt[n] or nil
end
-- Mod.slowUntil (Net.Channels turnAway): names refused her one after the other; no join of a name of the walk before it.

-- W.CHANNEL's number in the game's list, else nil; and the same once joined.
local function listNumber()
	if type(GetChannelName) ~= "function" then return nil end
	local ok, id = pcall(GetChannelName, W.CHANNEL)
	id = ok and num(id) or nil
	return id and id > 0 and id or nil
end
function W.ChannelIndex()
	local id = listNumber()
	return id and Mod.answered(W.CHANNEL) and id or nil
end

-- Whether this client is on the network (in the channel).
function W.OnNetwork()
	return W.ChannelIndex() ~= nil
end

-- Takes the channel (or another of our names: name) out of every chat window: it is for addons only.
local function hideChannel(name)
	name = str(name) or W.CHANNEL
	local n = num(NUM_CHAT_WINDOWS) or 10
	for i = 1, n do
		local f = _G["ChatFrame" .. i]
		if f then
			if type(ChatFrame_RemoveChannel) == "function" then
				pcall(ChatFrame_RemoveChannel, f, name)
			elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
				pcall(ChatFrameUtil.RemoveChannel, f, name)
			elseif type(f.RemoveChannel) == "function" then -- (3.0.0: the window's own, should the game take the old names away)
				pcall(f.RemoveChannel, f, name)
			end
		end
	end
end
W.HideChannel = hideChannel

-- The name walk (Net.Channels, 2.6.5): W.CHANNEL is the current name of a list every client computes the same way; a name
-- the game disables is dead for good and the next one is used. W.CHANNEL_CYCLE_ON (on) switches the walk; off: the one name
-- and the waits of "A channel the game refuses" below.
local MAIN_CHANNEL = W.CHANNEL

-- Net.Channels (2.6.5, a new file): after an update with only a /reload the game keeps the old file list and it is not
-- loaded (W.MissingParts asks for a restart); then an empty table, so nothing asks the registry for a module that is not there.
local NO_CHAN = {}
local function chanMod() return W.modules["Net.Channels"] and W.Mod("Net.Channels") or NO_CHAN end
local function stopOf(name) -- (2.9.9: Net.ChannelSpread when name is one of its stops, else nil)
	local sp = W.modules["Net.ChannelSpread"] and W.Mod("Net.ChannelSpread") or nil
	return sp and sp.isName(name) and sp or nil
end

local function isOurChannel(s)
	s = str(s)
	if not s then return false end
	s = s:lower():gsub("^%d+%.%s*", "")
	if s == W.CHANNEL:lower() then return true end
	if s == MAIN_CHANNEL:lower() then return true end -- (the old name, while the walk uses another)
	local chan = chanMod()
	return chan.isName ~= nil and chan.isName(s) == true or stopOf(s) ~= nil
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

-- A spelling no character has ("Ana Smith-", "Ana- Smith", "Ana--Smith"): W.Key folds the hyphen too many away, so it would
-- stand for Ana Smith. No name to pass on or to whisper (Net.Discovery goodName), and no word about her (W.NotFoundKey).
function W.OddSpelling(name)
	name = W.Str(name)
	if not name or not name:find("-", 1, true) then return false end
	if name:find("--", 1, true) then return true end
	local straight = (W.SplitName(name) or name):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return straight ~= W.Key(name)
end

-- Whose name bounced: the key of the player the "No player named" line is about, nil for any other line and for an odd
-- spelling of a name. Everything that takes a player as gone asks this; what only hides the line asks W.NotFoundName.
function W.NotFoundKey(text)
	local who = W.NotFoundName(text)
	if not who or W.OddSpelling(who) then return nil end
	return W.Key(who)
end

-- Whose is the game's "No player named X" line? Each whisper of ours the game may bounce (Drive.Book's window sync, Drive.Team's
-- crew offers) is one claim on one line about X for `window` seconds (W.ExpectNotFound). The chat filter of each of them asks
-- W.OwnNotFound, which hides ONE line for each claim and spends it: two whispers = two lines hidden whoever sent them, and a
-- line after that (the player's own /w) stays. Every chat window asks about the same line: the same answer for all of them.
local NF_CAP = 8
local claims, claimKeys = {}, 0 -- key -> { { at, window } } oldest first
local nfLine = { seen = {} }    -- the line being asked about: its name, the time, the windows that have asked, the answer

local function freshClaims(list, t)
	local keep = {}
	for _, c in ipairs(list) do
		if t - c.at <= c.window then keep[#keep + 1] = c end
	end
	return keep
end

function W.ExpectNotFound(key, window)
	if type(key) ~= "string" or key == "" then return end
	local t = now()
	local list = claims[key]
	if not list then
		claimKeys = claimKeys + 1
		if claimKeys > 64 then -- names that were whispered once and never asked about again
			for k, l in pairs(claims) do
				if #freshClaims(l, t) == 0 then claims[k] = nil end
			end
			claimKeys = 0
			for _ in pairs(claims) do claimKeys = claimKeys + 1 end
		end
	end
	list = freshClaims(list or {}, t)
	if #list >= NF_CAP then table.remove(list, 1) end
	list[#list + 1] = { at = t, window = num(window) or 5 }
	claims[key] = list
end

function W.OwnNotFound(frame, text)
	local k = W.Key(W.NotFoundName(text))
	if not k then return false end
	local t = now()
	frame = frame or 0
	if nfLine.key ~= k or nfLine.at ~= t or nfLine.seen[frame] then
		nfLine.key, nfLine.at, nfLine.seen, nfLine.hide = k, t, {}, false
		local list = claims[k] and freshClaims(claims[k], t)
		if list and #list > 0 then
			table.remove(list, 1)
			nfLine.hide = true
		end
		claims[k] = list and #list > 0 and list or nil
	end
	nfLine.seen[frame] = true
	return nfLine.hide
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
	gone = {},         -- key -> true: a Wuber Helper name that bounced, off the Helper's list until she is heard again
	rejected = {},     -- key -> GetTime() when dropped/rejected (kept for 30 min)
	reachPingAt = {},  -- key -> GetTime() of last 1-per-30m reachability ping whisper for channel drivers nothing vouches for
	reachSent = {},    -- times of those sent inside an opening round's allowance (NETK.OPEN_MAX), beside qSent
	toldSent = {},     -- times of those to drivers I was only told of (NETK.REACH_TOLD)
	bounceAt = {},     -- key -> when a whisper of mine to them last came back "No player named"
	unreached = {},    -- key -> { at, n, ... }: a driver whose name bounced and none of my whispers got to since (Net.Beacons Reach)
}
W.fallback = fb -- read by the tests and /wuber status

-- Whether a player's name bounced ("No player named") and she is still left alone at time t: the 5 minutes (a founder: 30)
-- of fb.offlineUntil, or the longer wait of a name that bounced again (fb.bounced[key].till, set by Net.Rides).
local function away(key, t)
	local off, row = fb.offlineUntil[key], fb.bounced[key]
	local till = row and row.till
	if till and (not off or till > off) then off = till end
	-- (2.9.14) bounced twice and not reached since: a word of theirs on the channel ends the wait above, never this one
	local m = fb.unreached[key]
	if m and m.n > 1 and not m.word and t < m.at + NETK.REACH_AGAIN[math.min(m.n, #NETK.REACH_AGAIN)] then return true end
	return off ~= nil and t < off
end

-- She is on again (a message, a whisper or a public line from her): end the hold-back of a bounced name, the flag and the
-- row together, and take her as a name again if the bounce had set her aside. The one place that clears either.
local function backOnline(key, keepRejected)
	if key then
		fb.gone[key] = nil -- (heard again: back on the Helper's list, also after the hold-back lapsed)
		if W.modules["Net.Transport"] then W.Mod("Net.Transport").hereNow(key) end
	end
	if not (key and (fb.offlineUntil[key] or fb.bounced[key])) then return end
	fb.offlineUntil[key], fb.bounced[key] = nil, nil
	if fb.rejected and not keepRejected then fb.rejected[key] = nil end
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
-- (nor any tagged one while ours is unknown). An entry saved while the ruleset was unknown says which server heard it
-- (.heardOn, 2.7.1): it counts on that server, and elsewhere only once that server is known to be of our ruleset.
-- Untagged old entries without it count everywhere. (2.9.6) One whose tag is not the driver's own word, or that was saved while my
-- type was only a guess, has both, its tag and the server: it counts on that server too, as the tag may be the one that is wrong.
function W.SeenHere(s)
	local on = s.heardOn
	if s.ruleset then return s.ruleset == W.Ruleset() or (on ~= nil and on == W.ServerId()) end
	if not on then return true end
	local id = W.ServerId()
	if not id or id == on then return true end
	local rs = W.Ruleset()
	local known = W.db and type(W.db.serverRuleset) == "table" and W.db.serverRuleset[on] or nil
	return rs ~= nil and known == rs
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
-- second one, as a built-in name's is (Net.Rides). And the rounds of a closed window do not ask her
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

-- A driver was heard (a beacon that passed the faction and fare filters). said: the ruleset is their own word, not mine.
local function rememberSeen(key, name, addr, ruleset, unlisted, place, said)
	local list = seenList()
	local s = list[key]
	local isNew = type(s) ~= "table"
	if isNew then s = {} end
	local stamp = num(call(time)) or 0
	s.name, s.addr, s.at = name, addr, stamp
	-- for tools/build-seeds.js: the driver's ruleset, and whether he opted out of the starter list
	s.ruleset = ruleset or s.ruleset
	s.heardOn = (not said or not W.RulesetSure()) and W.ServerId() or nil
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
	seenList()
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
	for _, event in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL",
		"CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE" }) do -- (2.6.5: the joins and leaves of our names are filtered too)
		pcall(add, event, channelFilter)
	end
	pcall(add, "CHAT_MSG_SYSTEM", W.SystemFilter)
end
addFilters()

local wasOn, lastJoinTry = false, -100
local onName = nil -- (2.6.5) the name wasOn is for: a move to a name already joined (NEXT) is a new channel session too
local LEAVE_WAIT = 3  -- s after leaving a refused channel before looking at the list again
local lost = 0        -- channel sends refused in a row (Mod.channelSent below)
local bar = { on = false, n = 0, untilT = 0, leaving = false } -- a channel the game refuses: given up until untilT (barChannel below)

-- Said instead of the 10-channels line when the join was refused for a password (requests go by whisper,
-- the same as with no channel at all).
local function lockedLine() return W.L["The Wuber channel has a password; requests still work by whisper."] end
local lastClear, clearLater -- when this character last cleared a password, and whether one more clear is waiting (Mod.channelPassword)

-- A notice of a password on our channel (Net.Inbox). refused = false: a password was set; when we own the channel,
-- clear it (SetChannelPassword with an empty word; if that fails, treat the channel as locked), otherwise do nothing.
-- refused = true: our join was refused for a password. Locked means the failed-join line is the password one. Says it at once if the 10-channels line was already printed.
function Mod.channelPassword(refused, name)
	local chan = chanMod()
	if refused and W.CHANNEL_CYCLE_ON and chan.passwordAsked then -- (the walk: a password on a name of ours is a lock and
		-- the game's password dialog for it is closed, B8 v4)
		local n = str(name)
		n = n and n:gsub("^%d+%.%s*", "") or ""
		chan.passwordAsked(n ~= "" and n or W.CHANNEL)
		return
	end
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
		W.Print(lockedLine())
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
-- (2.7.3, the maintainer's main window, 17 Dec 2026) /1 and /2 are General's and Trade's: in game they hold them on every
-- login, Trade kept at /2 (suspended) outside a city, so a free /1 or /2 early in a session means one of them is not in
-- the list yet. For the first KEEP_FREE_WAIT s after a login or /reload a name of ours never takes one of these numbers
-- (a join waits until another channel holds them) and gives one back, once per name, when it finds itself there (left,
-- joined again once they are taken: a join takes the lowest free number). After that wait a free /1 or /2 is a player
-- who left General or Trade on purpose: Wuber joins anyway (no channel = never found as a driver, never hearing one as
-- a rider) and never leaves for those numbers again; a game channel that joins later is moved before ours by
-- keepAfterGame's swap, never by a leave.
local KEEP_FREE = 2
local KEEP_FREE_WAIT = 75 -- s after the session's first look at the list (JOIN_FALLBACK and a little more)
local JOIN_SETTLE = 4    -- s a list of channels none of which is known as the game's stays the same before we join
local SLOT_SWAPS = 40    -- swaps a session at most (another addon could keep moving channels)

-- (ChatGPT review 10) The game's own channels as this client names them (EnumerateServerChannels: in its language), as
-- lower first words; read once. A name of the list whose first word is one of them is the game's too.
local serverNames
local function serverChannel(name)
	if serverNames == nil then
		serverNames = false
		local enum = rawget(_G, "EnumerateServerChannels")
		if type(enum) == "function" then
			local res = { pcall(enum) }
			if res[1] then
				serverNames = {}
				for i = 2, table.maxn(res) do
					local n = str(res[i])
					local first = n and n:lower():match("^(%S+)")
					if first then serverNames[first] = true end
				end
			end
		end
	end
	if not serverNames then return false end
	local first = name:lower():match("^(%S+)")
	return first ~= nil and serverNames[first] == true
end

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
			out[#out + 1] = { index = id, game = GAME_CHANNELS[base or ""] == true or serverChannel(name) }
		end
	end
	return out
end

-- (3.0.2) Whether the game may refuse a leave now: in a dungeon, raid, battleground or arena, and under an addon restriction, it said
-- "blocked" to the player. Who wants to leave waits until they are out.
function Mod.leaveShut()
	return W.InInstance() == true or (type(W.Restricted) == "function" and W.Restricted() == true)
end

-- (2.7.3) The one place Wuber leaves a chat channel: a name of Wuber's own only (WuberNet, or a name of either faction's
-- walk), never one of the game's or the player's (General, Trade, Services, LocalDefense, LookingForGroup, a custom
-- channel of hers). Anything else is refused and counted (W.net.leaveRefused). Returns whether the leave was sent.
function Mod.leaveOurs(name, why)
	local s = str(name)
	if not s or type(LeaveChannelByName) ~= "function" then return false end
	s = s:gsub("^%d+%.%s*", "")
	local low = s:lower()
	local chan = chanMod()
	local ours = low:find("^wuber") ~= nil
		and (low == MAIN_CHANNEL:lower() or (chan.isName ~= nil and chan.isName(low) == true) or stopOf(low) ~= nil)
	if not ours then
		W.net.leaveRefused = (W.net.leaveRefused or 0) + 1
		return false
	end
	if W.FindLog then W.FindLog.NameOut(s) end
	W.Log("channel.leave", why, nil, Mod.ownName(s))
	if not Mod.turnedAway(low) then leftNow[low] = now() end
	pcall(LeaveChannelByName, s)
	return true
end

-- Whether one of the numbers 1..KEEP_FREE is held by no channel but ours (a join of ours would take it).
local keepFreeSince -- (the session's first look; a /reload loads this file again: judgeReload says whether the old one goes on)
local function gameNumbersFree()
	if type(GetChannelList) ~= "function" then return false end
	local res = { pcall(GetChannelList) }
	if not res[1] then return false end
	local used = {}
	for i = 2, #res, 3 do
		local id, name = num(res[i]), str(res[i + 1])
		if id and id > 0 and name and not isOurChannel(name) then used[id] = true end
	end
	for n = 1, KEEP_FREE do
		if not used[n] then return true end
	end
	return false
end

-- Whether this session is still in its KEEP_FREE_WAIT (the clock starts at the first ask).
local function keepFreeWaiting()
	local t = now()
	keepFreeSince = keepFreeSince or t
	return t - keepFreeSince < KEEP_FREE_WAIT
end

-- (2.7.4 second look) A /reload is the same session and the game keeps the channel list through it. The wait's start
-- (GetTime runs on through a /reload) and whether this login gave a number back are kept in WuberDB from PLAYER_LOGOUT to
-- the reload's PLAYER_ENTERING_WORLD; a fresh login starts both again. What a /reload does is decided once its list can be
-- read (judgeReload; until then a join waits and nothing is given back):
--   a name of ours in the list: kept, also on /1 or /2, and the old clock goes on (leaving it put a player who left
--     General and Trade off the network for most of a new wait on every /reload);
--   but a list that lost channels (another channel above a free number, none of the game's: the stream night's 1 and 2
--     ours, 7 and 8 the player's): a new wait and the numbers given back, at most once a login (keepFreeGave);
--   no name of ours: a wait that was over starts again (the list was wiped, General and Trade may still come), one still
--     running goes on.
local entered, keepOurs = false, false
local reloadOf -- (a /reload not judged yet: { at = its PLAYER_ENTERING_WORLD, since = the saved clock, gave })
local gaveBack = false -- (this login gave a number back)
W.On("PLAYER_LOGOUT", function()
	if not W.db then return end
	W.db.keepFreeSince = reloadOf and reloadOf.since or keepFreeSince
	W.db.keepFreeGave = (gaveBack or (reloadOf and reloadOf.gave)) and true or nil
end)
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	if not (isInitialLogin or isReloadingUi) then return end -- (a loading screen inside the session)
	local since, gave = W.db and num(W.db.keepFreeSince) or nil, W.db and W.db.keepFreeGave == true
	if W.db then W.db.keepFreeSince, W.db.keepFreeGave = nil, nil end
	entered = true
	markFrom = now() + MARK_SETTLE
	if isReloadingUi then
		if since and since > now() then since = nil end
		reloadOf = { at = now(), since = since, gave = gave }
	end
end)

local function judgeReload()
	local r = reloadOf
	if not r or type(GetChannelList) ~= "function" then return end
	local res = { pcall(GetChannelList) }
	if not res[1] then return end
	local used, top, mine = {}, 0, false
	for i = 2, #res, 3 do
		local id, name = num(res[i]), str(res[i + 1])
		if id and id > 0 and name then
			used[id] = true
			if isOurChannel(name) then mine = true elseif id > top then top = id end
		end
	end
	if next(used) == nil then return end -- (not readable yet)
	if not mine and now() - r.at < JOIN_SETTLE then return end -- (ours may still show)
	local lost = false
	if mine and not r.gave then
		for n = 1, top do lost = lost or not used[n] end
		for _, c in ipairs(otherChannels()) do if c.game then lost = false end end
	end
	reloadOf, gaveBack, keepOurs = nil, r.gave, mine and not lost
	if r.since and (keepOurs or (not mine and now() - r.since < KEEP_FREE_WAIT)) then keepFreeSince = r.since end
	if lost then W.After(0, function() W.CheckChannel(false) end) end -- (given back now, not at the next 10 s check)
end

-- Whether a join of ours must still wait for /1 or /2: free, and the session's KEEP_FREE_WAIT not over.
local function holdGameNumbers()
	judgeReload()
	return keepFreeWaiting() and gameNumbersFree()
end

-- Whether a join may go now: one of the game's own channels is in (so they keep their numbers),
-- or none has come for a minute (the player may have left them all). No channel list: yes.
-- (ChatGPT review 10) Channels in, none of them known as the game's (a client whose names we do not read, a player who
-- left General and Trade): the list has come, so the game's own are not waiting for a lower number; once it stayed the
-- same for JOIN_SETTLE s we join (a game channel that still comes is moved before ours: keepAfterGame). An empty list
-- keeps the minute's wait (a fresh login's channels may still come and must keep /1 and /2).
local waitSince, listSince, listCount
local function joinReady()
	-- (the game refuses the join inside a battleground, with an error on the player's screen: it goes when the match is left)
	if W.InBattleground and W.InBattleground() then return false end
	if type(GetChannelList) ~= "function" then return true end
	-- (2.7.3) not into /1 or /2 while the session's KEEP_FREE_WAIT runs: General and Trade may still come
	if holdGameNumbers() then
		waitSince = waitSince or now()
		return false
	end
	local others = otherChannels()
	for _, c in ipairs(others) do
		if c.game then waitSince, listSince = nil, nil return true end
	end
	local t = now()
	waitSince = waitSince or t
	if #others > 0 then
		if listCount ~= #others then listSince, listCount = t, #others end
		if t - listSince >= JOIN_SETTLE then return true end
	else
		listSince, listCount = nil, nil
	end
	return t - waitSince >= JOIN_FALLBACK
end

-- When one of the game's channels has a number above ours, moves ours up one place at a time
-- (C_ChatInfo.SwapChatChannelsByChannelIndex with the next channel up) until it is past them:
-- every channel it passes (the game's, and any of the player's sitting between ours and the
-- last of the game's) goes back one place, in its own order, to where it would be without us.
-- Never moves ours past a channel of the player's that sits after the last of the game's.
-- Without the swap nothing is done: leaving and joining again would take the same lowest free
-- number.
local slotSwaps, stopSwaps, moving = 0, 0, false -- (stopSwaps: 2.9.9, those of the stops, so they never use up the first name's)

-- The number of a joined channel by name, else nil.
local function indexOfName(name)
	if type(GetChannelName) ~= "function" then return nil end
	local ok, id = pcall(GetChannelName, name)
	id = ok and num(id) or nil
	return (id and id > 0) and id or nil
end

-- Every channel of ours that is joined (W.CHANNEL and, 2.6.5, the walk's other name she holds: NEXT, a test's), as
-- names, lowest number first.
local function ourJoined()
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out end
	local ids = {}
	for i = 2, #res, 3 do
		local id, name = num(res[i]), str(res[i + 1])
		if id and id > 0 and name and isOurChannel(name) then out[#out + 1] = name; ids[name] = id end
	end
	table.sort(out, function(a, b) return ids[a] < ids[b] end)
	return out
end

local function keepAfterGame()
	if moving then return end
	local CI = C_ChatInfo
	local swap = type(CI) == "table" and CI.SwapChatChannelsByChannelIndex
	if type(swap) ~= "function" then return end
	if type(W.InCombat) == "function" and W.InCombat() then return end -- (the next update or the 10 s check)
	local mine = ourJoined()
	if not W.ChannelIndex() then -- (2.9.9: in stops alone, while the first name does not work: those make way too)
		local stop = false
		for _, name in ipairs(mine) do stop = stop or stopOf(name) ~= nil end
		if not stop then return end
	end
	moving = true
	-- (every name of ours, not only W.CHANNEL: a NEXT left below the city's channels pushes them down a number)
	for _, name in ipairs(mine) do
		local ours, stop = indexOfName(name), stopOf(name) ~= nil
		for _ = 1, 10 do
			if not ours then break end
			local lastGame, nextUp
			for _, c in ipairs(otherChannels()) do
				if c.index > ours then
					if c.game and (not lastGame or c.index > lastGame) then lastGame = c.index end
					if not nextUp or c.index < nextUp then nextUp = c.index end
				end
			end
			if not lastGame or (stop and stopSwaps or slotSwaps) >= SLOT_SWAPS then break end
			if stop then stopSwaps = stopSwaps + 1 else slotSwaps = slotSwaps + 1 end
			pcall(swap, ours, nextUp)
			local moved = indexOfName(name)
			if moved ~= nextUp then break end -- not done yet: look again at the game's next update
			ours = moved
		end
	end
	moving = false
end

-- (2.7.3) Every name of ours found on a number of KEEP_FREE's that keepAfterGame could not move: left (never in a fight),
-- so General and Trade get their numbers back. Only during the session's KEEP_FREE_WAIT and at most once per name a
-- session: a player who left General or Trade keeps /1 free, and a rejoin lands there again, so a repeated leave would
-- loop forever. Net.Channels and Net.ChannelSlots are told first: it is Wuber's own leave, not the game putting her out
-- (counted: W.net.gaveBack). The join that follows waits for those numbers to be taken (joinReady) until the wait ends.
local gaveBackName = {}
local function giveBackGameNumbers()
	if type(LeaveChannelByName) ~= "function" then return end
	judgeReload()
	if not entered or reloadOf or keepOurs then return end
	if not keepFreeWaiting() then return end
	if type(W.InCombat) == "function" and W.InCombat() or Mod.leaveShut() then return end -- (the next update or the 10 s check)
	for _, name in ipairs(ourJoined()) do
		local id = indexOfName(name)
		local l = name:lower()
		if id and id <= KEEP_FREE and not gaveBackName[l] then
			gaveBackName[l], gaveBack = true, true
			W.net.gaveBack = (W.net.gaveBack or 0) + 1
			local chan = chanMod()
			if chan.leaveSent then chan.leaveSent(name) end
			local slots = W.modules["Net.ChannelSlots"] and W.Mod("Net.ChannelSlots") or nil
			if slots and type(slots.noteLeft) == "function" then slots.noteLeft(name) end
			Mod.leaveOurs(name, "gives-general-and-trade-their-numbers")
		end
	end
end

-- (3.0.0) Whether Wuber has not really listened yet, so that "no driver is open" would be more than it knows. For the pages, when they list
-- nobody. The channel is still to come (after a login the join waits for the game's own channels, up to KEEP_FREE_WAIT s where General or
-- Trade is missing), or it came less than HEARD s ago: open drivers answer in that time. It ends by itself after MOST s without a channel;
-- W.ChannelNote has the words for that.
-- (4.2.1) Where the game refuses Wuber's channel names W.ChannelNote gives no words, only the reason "refused". Wuber goes on looking for drivers in other
-- ways then, so it has not listened yet: the page says that it is searching, and not that nobody drives.
local YET = { HEARD = 10, MOST = 90, since = nil } -- (since: when somebody first asked while the channel was missing)
function W.NotListenedYet()
	local t = now()
	if W.OnNetwork() then return not fb.joinedAt or t - fb.joinedAt < YET.HEARD end
	local said, why = nil, nil
	if W.ChannelNote then said, why = W.ChannelNote() end
	if said or why == "refused" then return not said end
	YET.since = YET.since or t
	return t - YET.since < YET.MOST
end

-- Looks at the channel: hides it, notices joining or losing it (fires "NETWORK" with
-- true/false), keeps it after the game's channels, and with tryJoin joins it when not in it
-- (at most every 10 s, and only once the game's channels are in). Returns whether we are in it.
function W.CheckChannel(tryJoin)
	local chan = chanMod() -- (the name walk: dead names left, W.CHANNEL on the current name; off = no join)
	if W.CHANNEL_CYCLE_ON and chan.sync then
		chan.sync()
		if chan.off() or not chan.mayJoin() then tryJoin = false end -- (paused, a dead sign's retry wait, or no room)
	end
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5: no free slot = no join, never past the limit)
	if tryJoin and slots.blockJoin and slots.blockJoin() then tryJoin = false end
	keepAfterGame()
	giveBackGameNumbers()
	if W.OnNetwork() then
		hideChannel()
		keepAfterGame()
		if not wasOn or onName ~= W.CHANNEL then
			-- (2.6.5: a driver who moves to NEXT is already in it; her first D there goes at once, as after a join)
			wasOn, onName = true, W.CHANNEL
			waitSince = nil
			W.net.joined = true
			W.net.joins = (W.net.joins or 0) + 1
			W.net.locked = nil
			fb.joinedAt, fb.echoAt, YET.since = now(), nil, nil
			W.Fire("NETWORK", true)
			Mod.onJoined()
			if W.FindLog then W.FindLog.Channel("joined", W.ChannelIndex()) end
		end
		return true
	end
	if wasOn then
		wasOn, onName = false, nil
		W.net.joined = false
		fb.joinedAt = nil
		W.Fire("NETWORK", false)
		if W.FindLog then W.FindLog.Channel("left") end
	end
	-- after two failed joins (10 channels already?) ask only once a minute: a refused join
	-- may print a line in chat each time
	-- (a channel the game refuses is not asked again until its wait is over: barChannel below)
	if tryJoin and not (bar.on and now() < bar.untilT) and not Mod.waitingJoin(W.CHANNEL) and now() >= (Mod.slowUntil or 0)
		and not (listNumber() and Mod.turnedAway(W.CHANNEL)) and joinReady() -- (2.9.17: in the list, refused: it is to be left, a second join does nothing)
		and now() - lastJoinTry >= (((W.net.joinFails or 0) >= 2) and 60 or 10) then
		lastJoinTry = now()
		bar.on = false -- (the one quiet try after a wait: a refusal of it gives the channel up again, for longer)
		W.Log("channel.join", "asked-the-game", nil, W.CHANNEL)
		local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
			or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
		local tried = W.CHANNEL
		if join then
			Mod.joinAsked(tried)
			pcall(join, tried)
		end
		W.After(3, function()
			if bar.on then return end -- (a refused channel is no failed join)
			if W.CheckChannel(false) then
				W.net.joinFails = 0
				return
			end
			-- (the walk moved on meanwhile: a lock, a control, a refusal; 2.9.17: or the game has not answered yet)
			if W.CHANNEL_CYCLE_ON and (W.CHANNEL ~= tried or Mod.turnedAway(tried) or Mod.waitingJoin(tried)) then return end
			W.net.joinFails = (W.net.joinFails or 0) + 1
			if W.FindLog then W.FindLog.Channel("join_failed", W.net.locked and "password" or "failed") end
			-- (the walk) a join that does not take with room to spare (counted): Net.Channels decides (a dead sign at once
			-- unless the game's limit line just came; the control decides, so a false one costs nothing); said nowhere in chat
			local chan = chanMod()
			if W.CHANNEL_CYCLE_ON and chan.joinFailed then
				if not chan.atLimit() then chan.joinFailed(tried) end
				return
			end
			if W.net.joinFails >= 2 and not W.net.warned then
				W.net.warned = true
				if W.net.locked then
					W.net.lockedSaid = true
					W.Print(lockedLine())
				else
					W.Print(W.L["Couldn't join the Wuber network. You may be in 10 chat channels already. You may see fewer drivers, but requests still work by whisper."])
				end
			end
		end)
	end
	return false
end

-- A channel the game refuses (the maintainer's test, 12 Dec 2026, four accounts, 2.6.5): every join of WuberNet was answered
-- NOT_ALLOWED_IN_CHANNEL and every channel send with 7, on every login, leaving and joining again did not help, and other
-- custom channels joined as usual. The game does not let these characters in, and staying listed only wastes one of the
-- player's ten channels and every channel send. So there is ONE rule, with no repair in between: we join once after login;
-- when the game refuses (the join's own notice, or NETK.LOST_AFTER channel sends refused in a row with "not in that
-- channel"), the channel is given up: left once (never in combat), then one quiet join after NETK.BAR_WAITS (10 min, then
-- 30, then each hour). Meanwhile whispers carry everything, as for a player with ten channels already. No line in chat.
-- A send the game takes again starts the waits over.
-- With the name walk on (W.CHANNEL_CYCLE_ON, the default): the refused name is dead for good instead, and the next name of
-- the walk is joined at once once the retries are over (Net.Channels.sign / kill: never rejoined; three strikes in 24 h
-- pause channels in that world for 24 h).
NETK.LOST_AFTER = 2
NETK.BAR_WAITS = { 600, 1800, 3600 }
-- why: "refused" (the join's notice) or "lost" (refused sends). delay: seconds before the leave (a refused join's own
-- updates come first).
local function barChannel(why, delay, name)
	local chan = chanMod()
	if W.CHANNEL_CYCLE_ON and chan.sign then
		lost = 0
		W.net.chanBarred = (W.net.chanBarred or 0) + 1
		return chan.sign(name or W.CHANNEL, why)
	end
	if bar.on or type(LeaveChannelByName) ~= "function" then return false end
	bar.on, bar.n, bar.leaving, lost = true, bar.n + 1, true, 0
	W.net.chanBarred = (W.net.chanBarred or 0) + 1
	bar.untilT = now() + NETK.BAR_WAITS[math.min(bar.n, #NETK.BAR_WAITS)]
	if W.FindLog then W.FindLog.Channel("barred", why) end
	local function leave()
		if type(W.InCombat) == "function" and W.InCombat() or Mod.leaveShut() then
			W.After(5, leave) -- (the leave waits for the fight to end, 3.0.2: and until they are out of a dungeon)
			return
		end
		Mod.leaveOurs(W.CHANNEL, "the-game-takes-nothing-there")
		if why == "refused" then fb.pingLost = true end -- (the question sent into it was lost: the next join asks again)
		W.After(LEAVE_WAIT, function()
			bar.leaving = false
			W.CheckChannel(false) -- notices it is gone
		end)
	end
	if (delay or 0) > 0 then W.After(delay, leave) else leave() end
	return true
end

-- Net.Transport tells every channel send's outcome here: taken, or refused with "not in that channel" (which the game
-- also answers while its own list still shows the channel: a driver on 11 Dec 2026, 109 in a row).
-- name: the channel it went on (Net.Channels' tests send on a name beside W.CHANNEL); test: one of those tests.
-- kind (2.9.19): the message's kind, for Net.ChannelSlots.
function Mod.channelSent(accepted, name, test, kind)
	local stop = test and stopOf(name)
	if stop then return stop.sent(name, accepted) end
	if accepted and W.Mod("Net.ChannelSlots").sent then W.Mod("Net.ChannelSlots").sent(name, kind) end -- (2.6.5: the echo time)
	if accepted then
		if W.FindLog then W.FindLog.NameSent(name) end
		lost, bar.n = 0, 0
		local chan = chanMod()
		if W.CHANNEL_CYCLE_ON and chan.sent then chan.sent(name, test) end -- (the walk: does it come back?)
		return
	end
	W.net.chanRefused = (W.net.chanRefused or 0) + 1
	local slots = W.Mod("Net.ChannelSlots")
	if slots.returned then slots.returned(name or W.CHANNEL) end
	if bar.on then return end
	-- (3.0.0: a name that refused the player before a /reload: refused, as its notice said then; no test of it again, it stays shut)
	if markProof(name or W.CHANNEL) then return barChannel("refused", nil, name or W.CHANNEL) end
	if tooEarly(name or W.CHANNEL) then return end -- (sent before the join was answered: says nothing about the name)
	lost = lost + 1
	-- (the walk: one refused send is a dead sign of an open driver's name; the retries guard against a passing refusal)
	if lost >= ((W.CHANNEL_CYCLE_ON and 1) or NETK.LOST_AFTER) then barChannel("lost", nil, W.CHANNEL_CYCLE_ON and name or nil) end
end

-- A join the game refuses with a notice (NOT_ALLOWED_IN_CHANNEL or BANNED) instead of YOU_CHANGED: the channel may stay
-- in the list, but nothing sent there arrives. name: the channel the notice is about (a late notice for a name we have
-- already left is not ours to answer).
function Mod.joinRefused(name, kind) -- (Net.Inbox; kind: the notice, NOT_ALLOWED_IN_CHANNEL or BANNED)
	local why = (str(kind) == "BANNED") and "banned" or "refused" -- (the walk: a ban is dead at once)
	local n = str(name)
	local stop = n and stopOf(n)
	if stop then return stop.refused(n) end
	if n and n ~= "" and n:lower():gsub("^%d+%.%s*", "") ~= W.CHANNEL:lower() then
		-- (with the walk, a refusal of any of our names is a dead sign of that name)
		local chan = chanMod()
		if W.CHANNEL_CYCLE_ON and chan.isName and chan.isName(n) then barChannel(why, 1, (n:gsub("^%d+%.%s*", ""))) end
		return
	end
	barChannel(why, 1)
end

-- One of Wuber's own channel names as the log keeps it (a stop's name ends in a number, which goes: one row counts them all); nil for any other.
function Mod.ownName(name)
	local s = str(name)
	s = s and s:gsub("^%d+%.%s*", "") or ""
	if not s:lower():find("^wuber%a*%d*$") then return nil end
	return (s:gsub("%d+$", ""))
end

-- Whether the channel is given up for now (for tests and diagnostics).
function Mod.barred() return bar.on end

-- Whether a refused channel is being left right now.
function Mod.repairing() return bar.leaving end

-- Net.Discovery's "isolated" leave-and-join is refused: a silent channel is not left and joined again.
function Mod.rejoin() return false end

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.CHANNEL_KINDS, Mod.ENDED, Mod.KINDS, Mod.NETK, Mod.RANK, Mod.REASONS = CHANNEL_KINDS, ENDED, KINDS, NETK, RANK, REASONS
Mod.STAGES, Mod.STAGE_ALIAS, Mod.STATES, Mod.STATE_LIMIT, Mod.WHISPER_TOO, Mod.addFilters = STAGES, STAGE_ALIAS, STATES, STATE_LIMIT, WHISPER_TOO, addFilters
Mod.address, Mod.call, Mod.clamp, Mod.clock, Mod.copy, Mod.fb = address, call, clamp, clock, copy, fb
Mod.away, Mod.backOnline, Mod.longGone = away, backOnline, longGone
Mod.gameNumbersFree, Mod.holdGameNumbers = gameNumbersFree, holdGameNumbers
Mod.joinReady, Mod.hideChannel, Mod.isOurChannel, Mod.localInt, Mod.myKey, Mod.netInt = joinReady, hideChannel, isOurChannel, localInt, myKey, netInt
Mod.now, Mod.pruneSeen, Mod.rememberSeen, Mod.rideId, Mod.seenList, Mod.whisperedRecently = now, pruneSeen, rememberSeen, rideId, seenList, whisperedRecently
Mod.junkReply = junkReply
function Mod.resetJoinTry() lastJoinTry = -100 end -- (Net.Discovery: the channel rejoin)
Mod.netHandler = netHandler
