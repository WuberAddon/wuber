-- Module: Net.ChannelSpread
-- Purpose: A second way for riders and drivers to meet when the first channel names do not work (2.9.9): the game asks for a
--   password, takes no join, or brings nothing back. The names of the walk (Net.Channels, Net.ChannelSlots) stay as they are
--   and come first; beside them there are hundreds of "stops" (WuberStopH17):
--   * An open driver holds K.POSTS_OPEN stops, drawn by chance, for her whole shift (3.0.0): a name that works for the driver may
--     not work for a new rider, and only the rider can see that. One whose own walk met a name that is locked, refused or silent
--     holds up to K.POSTS. A /reload keeps them (leftovers).
--   * A rider who lists nobody looks at stops, one after another, up to K.AT_ONCE at a time: join, one question, K.ANSWER s,
--     leave. One who lists drivers and still has no ride after K.ROUND_AFTER s looks at K.ROUND of them, once in
--     K.ROUND_REST s, while her window is open (K.ROUND_ASKED the first time, if she asked for a ride and nobody accepted).
--     Drivers she knows from a table only, or who left her request without a ride, are nobody to her here (listsUseful).
--   * The question on a stop is the cold ask's (a Q with an id, Net.ChannelSlots): a driver there answers by whisper with their
--     own sign and their table, so one meeting brings everybody they know. A driver asks the same question on a new stop: their
--     own message coming back proves the name, and another driver there answers it.
--   * Three rings, each part of the next (K.RINGS: 100, 400 and 1,600 names): on few names two clients meet sooner,
--     of many some always work. A client goes to the next ring when most names it tried itself did not work; a rider who finds
--     nobody takes some looks from the wider rings too (K.MIX), as she cannot see why. The numbers change once a day.
--   Every client judges a name by its own joins and its own echo only (the network spec's rule 7); nothing here moves the name
--   a driver speaks on. The player's own channels come first: K.FREE of the game's 20 places stay free, never /1 or /2, and
--   nothing is joined, asked or left in a fight, in an instance or K.LOAD_QUIET s after a loading screen.
-- API: Mod.on, Mod.Name, Mod.isName, Mod.placeOf, Mod.day, Mod.tick, Mod.heard, Mod.echo, Mod.sent, Mod.locked, Mod.refused,
--   Mod.maySend, Mod.throttled, Mod.match, Mod.asked, Mod.trouble, Mod.status, Mod.reset, Mod.K
-- Internals: S (this session's state), held (the stops this client is in or joining), draw, join, ask, leave, judge, needPosts,
--   lookPace, step
-- Uses: Net.Base (now, fb, NETK, holdGameNumbers, leaveOurs, myKey), Net.Channels, Net.ChannelSlots
-- Later: Net.Beacons (qArgs, heardWhisperPing), Net.Rides (W.LetDown), Net.Transport (W.SendChannelOn, W.SendTo), Net.Discovery (capLeft),
--   Net.Vig (askedAt)
-- Events: On PLAYER_ENTERING_WORLD, Listen RIDE, login; fires (none)
-- Standalone: no
-- Test: tests/v297/spread_test.lua (and spread_mend_test, spread_late_test, spread_share_test, spread_used_test, spread_open_test)
-- From: new in 2.9.9

local _, W = ...
local Mod = W.Module("Net.ChannelSpread", { "Net.Base", "Net.Channels", "Net.ChannelSlots" })
local BaseMod = W.Mod("Net.Base")
local ChanMod = W.Mod("Net.Channels")
local SlotsMod = W.Mod("Net.ChannelSlots")
local now = BaseMod.now

local K = {
	WORD = "WuberStop",  -- + H or A + a number; no word of the walk (Net.Channels), so no older version takes it for one
	RINGS = { 100, 400, 1600 }, -- stops of each ring; each is part of the next
	DAYS = 25,           -- the numbers of this many days differ
	DAY_FROM = 32400,    -- s after midnight UTC at which the day changes (09:00: a quiet hour in Europe and in America)
	POSTS = 6,           -- stops a driver holds while the first names do not work for them
	POSTS_OPEN = 3,      -- stops every other open driver holds, from the start of the shift
	-- { joins of this kind so far, s to the next }: the first line that is not over yet counts; from the start after K.CALM s
	POST_GAP = { { 30, 3 }, { 60, 10 }, { 1e18, 30 } },
	PROVE_FIRST = 45,    -- s after a stop's first echo a driver asks there again ...
	PROVE_MAX = 600,     -- ... then after twice as long each time, up to this, moved by up to a tenth ...
	PROVE_SOON = 90,     -- ... or this, for K.TROUBLE_KEEP s after a stop that worked went silent
	MEET = 2,            -- a driver whose names do not work looks at other stops until they know this many drivers ...
	MEET_GAP = { { 20, 10 }, { 1e18, 120 } }, -- ... { looks so far, s to the next }
	CALM = 1800,         -- s without a join after which the paces start again
	AT_ONCE = 5,         -- stops a rider is in at once
	ANSWER = 5,          -- s a look waits after its question
	ECHO = 6,            -- s in which the own question has to come back
	JOIN_WAIT = 4,       -- s in which a join has to show
	SEND_WAIT = 15,      -- s a question may wait in the outbox; then the look ends without a verdict
	NOBODY_AFTER = 12,   -- s in her first name with nobody listed (the cold ask had both its tries) before a rider looks ...
	BLOCKED_AFTER = 3,   -- ... or this long after her window opened, when her first name is locked, refused or silent
	-- { s of looking so far, s between two looks } (closing the window does not start it again, K.CALM s without a look do)
	PACE_BLOCKED = { { 120, 2 }, { 360, 4 }, { 900, 30 }, { 1e18, 120 } },
	PACE_SILENT = { { 120, 3 }, { 360, 5 }, { 900, 30 }, { 1e18, 120 } },
	-- { looks so far in this ring, how many rings further out the next ones are, in turn }: from the first ring she cannot see
	-- whether the drivers had to go further, from a wider one (she saw names fail herself) she hardly has to
	MIX = { { 15, { 0 } }, { 60, { 0, 1, 1 } }, { 1e18, { 0, 1, 1, 2 } } },
	MIX_WIDE = { { 60, { 0 } }, { 1e18, { 0, 0, 0, 1 } } },
	ROUND = 10,          -- looks of a rider who lists drivers and has no ride ...
	ROUND_AFTER = 90,    -- ... this long after her window opened (and somebody was listed) ...
	ROUND_ASKED = 20,    -- ... this many in the first one since the window opened if she has asked for a ride and nobody accepted ...
	ROUND_GAP = 4,       -- ... one at a time, this many s apart at the least (she has drivers: no hurry) ...
	ROUND_REST = 600,    -- ... and once in this long ...
	ROUND_FEW = 5,       -- ... but with fewer drivers than this, heard by herself, when the last round met one she did not list
	ROUND_BAD = 2,       -- (or her own names do not work, for this many rounds), ...
	ROUND_FOUND = 120,   -- ... the next round comes after this long
	NO_USE = 20,         -- s with nobody listed but drivers of no use to her (listsUseful) after which she looks as if she listed nobody
	NO_NAME = 10,        -- s with her window open and in no channel of ours after which a rider's list is filled by whispers alone
	TROUBLE_KEEP = 600,  -- s trouble counts after its last sign; the stops go after that
	-- (a small ring is the better one as long as some of its names work: both sides are on those then)
	TRY_FEW = 10,        -- names tried with none usable, ...
	TRY_MANY = 25,       -- ... or this many with at most K.GOOD_SHARE of them usable: the next ring
	GOOD_SHARE = 0.08,
	RING_KEEP = 1800,    -- s a client stays in a wider ring before it judges the first again
	BAD_KEEP = 1800,     -- s a name that did not work is left alone
	REST_FAILS = 8,      -- names in a row that did nothing (a password box is an answer), with no own message back anywhere: channels are out ...
	REST = 60,           -- ... nothing is joined for this many s, doubling ...
	REST_MAX = 1800,     -- ... up to this
	NO_JOINS = 2,        -- joins in a row the game does not take: a rest, and slower from then on
	SLOW_MAX = 8,        -- joins the game does not take slow every pace down: twice, four times, this many times at most
	FREE = 4,            -- of the game's places, how many always stay free
	KEEP_NUMBERS = 2,    -- /1 and /2 are General's and Trade's: with one of them free nothing is joined
	STUCK = 45,          -- s before a second leave of a name that stayed in the list
	LOAD_QUIET = 30,     -- s after a loading screen in which nothing is joined, asked, left or judged
	SEND_MAX = 30,       -- questions on stops in K.SEND_WINDOW s at most
	SEND_WINDOW = 60,
	ID_KEEP = 15,        -- s after a question in which an answer with its id is taken ...
	SENDERS = 2,         -- ... from this many drivers
	ANSWERS = 6,         -- answers a driver gives to questions on stops in ANSWERS_IN s; those on the first names have their own
	ANSWERS_IN = 60,     -- count in Net.ChannelSlots: neither takes from the other
	ANSWERS_STOP = 2,    -- ... and at most this many of them on one stop: whoever found one leaves her the others
	SAME_DRIVER = 600,   -- s before a driver answers another driver they heard themselves again
	SAME_RIDER = 60,     -- s before a driver answers the same player on a stop again ...
	KNOWS_ME = 330,      -- ... or a player whose own whispered question came this lately
	PASS_MIN = 2,        -- a rider who met drivers on a stop tells a new rider their names after this many s ...
	PASS_MAX = 6,        -- ... up to this
	PASS_KEEP = 600,     -- s a met driver is passed on
	PASS_WHO = 2,        -- riders of one name who do so, on average
}
Mod.K = K

---------------------------------------------------------------------------
-- State (nothing is saved)
---------------------------------------------------------------------------

local function freshStats()
	return { joins = 0, leaves = 0, asks = 0, locked = 0, refused = 0, nojoin = 0, silent = 0, good = 0, found = 0, rests = 0,
		answers = 0, passed = 0, looks = 0, posts = 0 }
end

local S
local function fresh()
	return {
		held = {},          -- [lower name] = { name, place, day, post, joinAt, inAt, askAt, sentAt, echoAt, id, good, proveAt, leaveAt, tries }
		bad = {},           -- [lower name] = until: it did not work for this client
		tried = {},         -- [lower name] = now(): last look at it
		tries = 0, good = 0, looks = 0, -- names judged and usable in this ring; looks since the rider's search began
		ring = 1, ringAt = 0, -- the ring this client is in, and since when
		postJoins = 0,      -- a driver's joins so far (K.POST_GAP)
		fails = 0,          -- names in a row that did not work
		lostAt = -1e9,      -- a stop that worked went silent
		echoAt = -1e9,      -- an own message last came back on a stop
		restUntil = -1e9, rest = K.REST, slow = 1, noJoins = 0, takes = 0,
		lastJoin = -1e9, loadAt = -1e9, paused = false,
		quietUntil = -1e9,  -- the game held a question back: none on any stop before this
		openAt = nil,       -- a driver: since when open
		troubleAt = -1e9, meets = 0, meetAt = -1e9,
		uiAt = nil,         -- a rider: since when the window is open
		noneAt = nil,       -- ... and lists nobody
		listAt = nil,       -- ... or somebody
		searched = 0,       -- s of looking so far (K.PACE_...)
		roundAt = -1e9, roundLeft = 0, rounds = 0, known = nil, foundAt = -1e9,
		sentAt = {},        -- times of questions on stops
		ids = {},           -- [id] = { at, senders = { [key] = true } }
		answered = {},      -- [player key] = now(): a driver's last answer on a stop
		gave = {},          -- those answers: { at, on = the stop } (K.ANSWERS)
		uselessAt = nil,    -- a rider: since when she lists only drivers of no use to her
		rideAt = -1e9,      -- ... when she last asked for a ride and nobody has accepted
		met = {},           -- [driver key] = now(): met on a stop
		passing = {},       -- [player key] = true: names are on their way
		askers = {}, nAskers = 0, -- [player key] = now(): a rider who asked on the name of the walk I am on
		seed = nil,         -- where its own draws are (chance)
		sweepAt = -1e9,     -- when the game's list is looked through for a stop nobody holds (nil: not again)
		stats = freshStats(),
	}
end
S = fresh()

function Mod.on() return W.CHANNEL_CYCLE_ON == true and SlotsMod.on ~= nil and SlotsMod.on() == true end

local function driving() return SlotsMod.tester ~= nil and SlotsMod.tester() == true end

local function uiShown()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

local function lower(s)
	s = W.Str(s)
	return s and (s:lower():gsub("^%d+%.%s*", "")) or nil
end

---------------------------------------------------------------------------
-- The names
---------------------------------------------------------------------------

function Mod.day()
	return math.floor((ChanMod.clock() - K.DAY_FROM) / 86400)
end

-- The i-th stop of this client's faction on that day (today), or nil before the faction is known.
function Mod.Name(i, day)
	local f = type(W.Faction) == "function" and W.Faction() or nil
	if f ~= "H" and f ~= "A" then return nil end
	return K.WORD .. f .. ((day or Mod.day()) % K.DAYS * K.RINGS[#K.RINGS] + i)
end

-- Whether a name is a stop of either faction and any day; and its place.
function Mod.placeOf(name)
	local n = lower(name)
	local num = n and tonumber(n:match("^wuberstop[ha](%d+)$"))
	local all = K.RINGS[#K.RINGS]
	if not num or num < 1 or num > K.DAYS * all then return nil end
	return (num - 1) % all + 1
end
function Mod.isName(name) return Mod.placeOf(name) ~= nil end

local function channelOf(chanName, localID)
	local n = lower(chanName)
	if n and n ~= "" then return n end
	local id = tonumber(localID)
	if id and id > 0 and type(GetChannelName) == "function" then
		local ok, _, name = pcall(GetChannelName, id)
		if ok then return lower(name) end
	end
	return nil
end

-- The game's list: { [lower name] = its number }, how many, and the numbers taken.
local function listed()
	local out, n, used = {}, 0, {}
	if type(GetChannelList) ~= "function" then return out, 0, used end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out, 0, used end
	for i = 2, table.maxn(res), 3 do
		local name, id = lower(res[i + 1]), tonumber(W.Num(res[i]))
		if name and id then out[name], used[id] = id, true end
		if id then n = n + 1 end
	end
	return out, n, used
end

local function isIn(name)
	if type(GetChannelName) ~= "function" then return false end
	local ok, id = pcall(GetChannelName, name)
	return ok and type(id) == "number" and id > 0 and BaseMod.answered(name) -- (2.9.17: the game has let her in)
end

---------------------------------------------------------------------------
-- What this client sees itself
---------------------------------------------------------------------------

-- One name tried: usable or not (this client's own join and echo). Most of them not usable: the next ring. was: it was
-- counted usable before, and is not any more (one name, so no second try).
local function judge(good, locked, was)
	if was then S.good = math.max(0, S.good - 1) else S.tries = S.tries + 1 end
	if good then
		S.good, S.fails, S.rest = S.good + 1, 0, K.REST
	elseif locked then
		S.fails = 0
	else
		S.fails = S.fails + 1
	end
	if S.ring < #K.RINGS and (S.tries >= K.TRY_FEW and S.good == 0 or S.tries >= K.TRY_MANY and S.good <= S.tries * K.GOOD_SHARE) then
		S.ring, S.ringAt, S.tries, S.good, S.looks = S.ring + 1, now(), 0, 0, 0
	end
	if S.fails >= K.REST_FAILS and now() - math.max(S.echoAt, ChanMod.lastEcho or -1e9) > 60 then
		S.restUntil, S.fails = now() + S.rest, 0
		S.rest = math.min(S.rest * 2, K.REST_MAX)
		S.stats.rests = S.stats.rests + 1
	end
end

-- A name of the walk that is locked, refused or silent for this client, or none that works: its own signs, never another
-- player's word.
local function namesBad(t)
	if ChanMod.lastBad and t - ChanMod.lastBad < K.TROUBLE_KEEP then return true end
	if SlotsMod.silentAt and t - SlotsMod.silentAt < K.TROUBLE_KEEP then return true end
	if (ChanMod.off and ChanMod.off()) or (ChanMod.resting and ChanMod.resting()) then return true end
	return false
end

-- A driver: the first name does not work for them (they speak on a later one, doubt theirs, or have none).
local function driverTrouble(t)
	if namesBad(t) then return true end
	local _, i = ChanMod.current()
	if i and i ~= 1 then return true end
	return ChanMod.doubting ~= nil and ChanMod.doubting() == true
end

-- Whether the first names fail this client now, or did in the last K.TROUBLE_KEEP s (asked by the turns: the list is filled by whisper).
function Mod.trouble()
	local t = now()
	return Mod.on() and (t - S.troubleAt < K.TROUBLE_KEEP or t - S.foundAt < K.TROUBLE_KEEP
		or S.uiAt ~= nil and t - S.uiAt >= K.NO_NAME and not W.OnNetwork())
end

-- How many stops a driver should hold now.
local function needPosts(t)
	if not S.openAt then return 0 end
	if driverTrouble(t) then S.troubleAt = t end
	return t - S.troubleAt < K.TROUBLE_KEEP and K.POSTS or K.POSTS_OPEN
end

local function listsAnyone()
	return type(W.drivers) == "table" and next(W.drivers) ~= nil
end

-- Whether one of them may be of use to her: heard by herself, and not one who leaves her requests without a ride while their
-- sign says "open" (W.LetDown, Net.Rides: her own experience).
local function listsUseful()
	for key, d in pairs(type(W.drivers) == "table" and W.drivers or {}) do
		if type(d) == "table" and not d.told and not (d.state == "open" and W.LetDown and W.LetDown(key)) then return true end
	end
	return false
end

-- Drivers this client heard themselves (a told row proves nobody).
local function firstHand()
	local n = 0
	for _, d in pairs(type(W.drivers) == "table" and W.drivers or {}) do
		if type(d) == "table" and not d.told then n = n + 1 end
	end
	return n
end

---------------------------------------------------------------------------
-- Joining, asking, leaving
---------------------------------------------------------------------------

local function count(post)
	local n = 0
	for _, e in pairs(S.held) do if (e.post == true) == post and not e.leaveAt then n = n + 1 end end
	return n
end

-- A number from 0 to 1. Draws of its own (Park and Miller, begun from her name and clock): what is looked at here never shifts
-- what the rest of Wuber draws by chance. The fine clock goes into every draw.
local function chance()
	if not S.seed then
		local n = math.floor(now() * 1000) % 2147483646
		for c in tostring(BaseMod.myKey and BaseMod.myKey() or ""):gmatch(".") do n = (n * 31 + c:byte()) % 2147483646 end
		S.seed = n + 1
		for _ = 1, 3 do S.seed = S.seed * 16807 % 2147483647 end
	end
	local clock = _G["debugprofilestop"]
	local fine = type(clock) == "function" and tonumber(clock()) or now() * 1000
	S.seed = (S.seed + math.floor(fine * 10000) % 2147483647) % 2147483647 * 16807 % 2147483647
	return S.seed / 2147483647
end

-- A stop not held, not tried lately and not one that failed, from that ring.
local function draw(ring)
	local top, t = K.RINGS[math.min(ring, #K.RINGS)], now()
	for _ = 1, 40 do
		local i = math.floor(chance() * top) + 1
		local name = Mod.Name(i)
		if not name then return nil end
		local l = name:lower()
		if not S.held[l] and (S.bad[l] or -1e9) < t and t - (S.tried[l] or -1e9) >= K.BAD_KEEP then return name, i end
	end
	return nil
end

-- Whether one more channel may be joined now: K.FREE places stay free, /1 and /2 are taken (by the game's own).
local function room()
	if BaseMod.holdGameNumbers and BaseMod.holdGameNumbers() then return false end
	local list, n, used = listed()
	for i = 1, K.KEEP_NUMBERS do if not used[i] then return false end end
	for l in pairs(S.held) do if not list[l] then n = n + 1 end end -- (joined a moment ago, not listed yet)
	return n + 1 <= (ChanMod.limit and ChanMod.limit() or 18) + 2 - K.FREE
end

local function join(post, ring)
	local fn = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
		or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
	if not fn or not room() then return false end
	local name, i = draw(ring)
	if not name and ring < #K.RINGS then name, i = draw(ring + 1) end -- (all of a small ring looked at lately)
	if not name then return false end
	local t, l = now(), name:lower()
	S.held[l] = { name = name, place = i, day = Mod.day(), post = post or nil, joinAt = t }
	S.tried[l], S.lastJoin = t, t
	S.stats.joins = S.stats.joins + 1
	S.stats[post and "posts" or "looks"] = S.stats[post and "posts" or "looks"] + 1
	BaseMod.joinAsked(name)
	pcall(fn, name)
	W.After(0.5, function() if S.held[l] and W.HideChannel then W.HideChannel(name) end end)
	return true
end

-- why: for the log; most are the end of a short look
local function leave(e, l, why)
	local t = now()
	if e.leaveAt and t - e.leaveAt < K.STUCK then return end
	if BaseMod.leaveShut() then S.sweepAt = S.sweepAt or t + 30 return end -- (3.0.2: looked at again until they are out)
	e.leaveAt, S.leftAt = t, t
	S.sweepAt = S.sweepAt or t + 30 -- (a join may still come in, late)
	if BaseMod.leaveOurs(e.name, why or "a-short-look-is-over") then S.stats.leaves = S.stats.leaves + 1 end
	if not (listed())[l] then S.held[l] = nil end
end

-- It did not work: left alone for a while, and left. why: "locked", "refused", "nojoin" or "silent".
local function failed(e, l, why)
	S.bad[l] = now() + K.BAD_KEEP
	S.stats[why] = S.stats[why] + 1
	judge(false, nil, e.good and e.ring == S.ring)
	leave(e, l, why == "silent" and "my-messages-did-not-come-back" or why == "locked" and "somebody-locked-it" or "the-game-does-not-let-me-in")
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function newId()
	local out = {}
	for i = 1, 4 do
		local k = math.floor(chance() * #DIGITS) + 1
		out[i] = DIGITS:sub(k, k)
	end
	return table.concat(out)
end

-- The one question: the cold ask's fields (Net.ChannelSlots), each with an id of its own.
local function ask(e)
	local B = W.Mod("Net.Beacons")
	if type(B.qArgs) ~= "function" or type(W.SendChannelOn) ~= "function" then return false end
	local args = B.qArgs("")
	for i = #args + 1, 7 do args[i] = "" end
	e.id = newId()
	args[8] = e.id
	local askAt, sentAt, echoAt = e.askAt, e.sentAt, e.echoAt
	e.askAt, e.sentAt, e.echoAt = now(), nil, nil -- (before the send: with a free outbox it goes at once, and Mod.sent notes it)
	if W.SendChannelOn(e.name, "Q", unpack(args, 1, math.max(8, #args))) then return true end
	e.askAt, e.sentAt, e.echoAt = askAt, sentAt, echoAt
	return false
end

-- One held stop, looked at once a second.
local function step(e, l, t, list)
	if e.leaveAt then
		if not list[l] then S.held[l] = nil else leave(e, l) end
		return
	end
	if not e.inAt then
		if e.lock then
			S.held[l], S.bad[l], S.noJoins = nil, t + K.BAD_KEEP, 0
			S.stats.locked = S.stats.locked + 1
			judge(false, true)
		elseif e.refuse then
			S.noJoins = S.noJoins + 1
			failed(e, l, "refused")
		elseif isIn(e.name) then
			e.inAt = t
			S.noJoins, S.takes = 0, S.takes + 1
			if S.takes >= 10 and S.slow > 1 then S.slow, S.takes = S.slow / 2, 0 end
		elseif t - e.joinAt >= K.JOIN_WAIT then
			S.noJoins = S.noJoins + 1
			failed(e, l, "nojoin")
		end
		if S.noJoins >= K.NO_JOINS then -- (the game takes no joins just now: slower, and the first names keep their turn)
			S.noJoins, S.takes, S.slow = 0, 0, math.min(S.slow * 2, K.SLOW_MAX)
			S.restUntil = math.max(S.restUntil, t + K.REST)
		end
		if not e.inAt then return end
	end
	if not list[l] then S.held[l] = nil return end -- (gone from the list: a loading screen, or put out)
	if e.refuse then return failed(e, l, "refused") end
	if not e.askAt then
		if t >= S.quietUntil and ask(e) then return end
		if not e.post and (t < S.quietUntil or t - e.inAt >= K.SEND_WAIT) then leave(e, l) end -- (a look with no question to send)
		return
	end
	if not e.sentAt then
		if t - e.askAt >= K.SEND_WAIT then
			if e.post then e.askAt = nil else leave(e, l) end
		end
		return
	end
	if not e.echoAt then
		if t - e.sentAt >= K.ECHO then
			if e.good then S.lostAt = t end
			failed(e, l, "silent")
		end
		return
	end
	if not e.good then
		e.good, e.ring = true, S.ring
		S.stats.good = S.stats.good + 1
		judge(true)
		e.proveIn = K.PROVE_FIRST
		e.proveAt = t + e.proveIn
	end
	if not e.post then
		if t - e.sentAt >= K.ANSWER then leave(e, l) end
	elseif t >= e.proveAt and t >= S.quietUntil then
		e.proveIn = math.min(e.proveIn * 2, t - S.lostAt < K.TROUBLE_KEEP and K.PROVE_SOON or K.PROVE_MAX)
		e.proveAt = t + e.proveIn * (0.9 + chance() * 0.2)
		ask(e)
	end
end

---------------------------------------------------------------------------
-- When (once a second)
---------------------------------------------------------------------------

local function lineOf(list, n)
	for _, p in ipairs(list) do if n < p[1] then return p[2] end end
	return list[#list][2]
end

-- A rider: the seconds between two looks now, or nil for none.
local function lookPace(t)
	if W.RideActive and W.RideActive() then S.noneAt, S.listAt, S.roundLeft = nil, nil, 0 return nil end
	local bad = namesBad(t)
	if bad then S.troubleAt = t end
	local some = listsAnyone()
	S.uselessAt = some and not listsUseful() and (S.uselessAt or t) or nil
	if not some or S.uselessAt and t - S.uselessAt >= K.NO_USE then
		if not S.noneAt then S.noneAt, S.listAt, S.roundLeft, S.known, S.rounds = S.uselessAt or t, nil, 0, nil, 0 end
		local inFor = W.OnNetwork() and BaseMod.fb.joinedAt and t - math.max(BaseMod.fb.joinedAt, S.noneAt) or nil
		if bad and t - S.uiAt >= K.BLOCKED_AFTER or inFor and inFor >= K.NOBODY_AFTER or not inFor and t - S.uiAt >= K.NOBODY_AFTER * 2 then
			S.searched = S.searched + 1
			return lineOf(bad and K.PACE_BLOCKED or K.PACE_SILENT, S.searched)
		end
		return nil
	end
	if S.noneAt or not S.listAt then S.noneAt, S.listAt = nil, t end
	if S.roundLeft > 0 then return K.ROUND_GAP end
	local found = S.foundAt >= S.roundAt
	local rest = firstHand() < K.ROUND_FEW and (found or bad and S.rounds < K.ROUND_BAD) and K.ROUND_FOUND or K.ROUND_REST
	if t - S.listAt >= K.ROUND_AFTER and t - S.roundAt >= rest then
		S.rounds = found and 1 or S.rounds + 1
		S.roundLeft = S.roundAt < S.uiAt and S.rideAt >= S.uiAt and K.ROUND_ASKED or K.ROUND
		S.roundAt, S.known = t, {}
		for key in pairs(W.drivers) do S.known[key] = true end
		return K.ROUND_GAP
	end
	return nil
end

local function dropAll()
	for l, e in pairs(S.held) do if not e.leaveAt then leave(e, l) end end
end

-- The drivers met on a stop: not known before, their own whisper came after a question of ours there, and nobody asked them by
-- whisper. (A D that came for a question for their VIG proof changes neither of these: Net.Beacons heardBeacon.)
local function noteMet(t)
	if next(S.ids) == nil then return end
	local from, asked = t, BaseMod.fb.qAt
	for _, r in pairs(S.ids) do from = math.min(from, r.at) end
	for key, d in pairs(W.drivers) do
		if type(d) == "table" and not d.told and d.via == "WHISPER" and not S.met[key] and not (S.known and S.known[key])
			and (d.whisperAt or 0) >= from and t - (asked[key] or -1e9) > 60 then
			S.met[key], S.foundAt = t, t
			S.stats.found = S.stats.found + 1
		end
	end
end

-- (a /reload, or a client that ended in the middle: a stop still in the game's list that nobody holds is left. 3.0.0: an open
-- driver who is in one of today's keeps it as hers, up to K.POSTS_OPEN: no leave and no new join for a /reload)
local function leftovers(list)
	S.sweepAt = now() - (S.leftAt or -1e9) < 30 and now() + 30 or nil
	for l in pairs(list) do
		if not S.held[l] and Mod.isName(l) then
			local i, t = Mod.placeOf(l), now()
			local hers = driving() and lower(Mod.Name(i)) == l and (S.bad[l] or -1e9) < t and count(true) < K.POSTS_OPEN and isIn(l)
			S.held[l] = { name = l, place = hers and i or 0, day = hers and Mod.day() or -1, post = hers or nil, joinAt = t, inAt = t }
			if not hers then leave(S.held[l], l, "left-over-from-before") end -- (one kept is asked once, as a new stop is)
		end
	end
end

function Mod.tick()
	if not Mod.on() then return end
	local t, drive, ui = now(), driving(), uiShown()
	if drive then
		S.openAt, S.uiAt = S.openAt or t, nil
	else
		S.openAt = nil
		if ui then S.uiAt = S.uiAt or t else S.uiAt, S.noneAt, S.listAt, S.roundLeft = nil, nil, nil, 0 end
	end
	local sweep = S.sweepAt ~= nil and t >= S.sweepAt
	if not drive and not ui and next(S.held) == nil and not sweep then return end
	if W.InCombat() or W.InInstance() or t - S.loadAt < K.LOAD_QUIET then S.paused = true return end
	local mute = W.net.cantSend -- (an account that sends no addon message has nothing to ask or to answer on a stop)
	local want = drive and not mute and needPosts(t) or 0
	local pace = not drive and not mute and ui and lookPace(t) or nil
	if want == 0 and not pace and next(S.held) == nil and not sweep then S.paused = false return end -- (a day with no trouble)
	local list = listed()
	if sweep and next(list) ~= nil then leftovers(list) end
	if S.paused then -- (what a fight or a loading screen did to a question says nothing about the name)
		S.paused = false
		for _, e in pairs(S.held) do
			if not e.leaveAt then
				if e.post then -- (a password asked for meanwhile stays: that is the name's own)
					e.askAt, e.sentAt, e.echoAt, e.refuse = nil, nil, nil, nil
				else
					e.leaveAt = -1e9
				end
			end
		end
	end
	if S.ring > 1 and t - S.ringAt >= K.RING_KEEP then S.ring, S.tries, S.good = 1, 0, 0 end
	if t - S.lastJoin >= K.CALM then S.searched, S.looks, S.postJoins, S.meets = 0, 0, 0, 0 end
	-- the stops held for today's reasons
	local day = Mod.day()
	local posts = 0
	for _, e in pairs(S.held) do if e.post and not e.leaveAt and e.day == day then posts = posts + 1 end end
	for l, e in pairs(S.held) do
		if e.post and not e.leaveAt then
			if e.day ~= day then
				if posts >= want or t - (S.dayAt or t) >= 120 then leave(e, l, "the-names-of-a-new-day") end -- (yesterday's number: once today's are held)
				S.dayAt = S.dayAt or t
			elseif posts > want then
				posts = posts - 1
				leave(e, l, "fewer-names-are-needed")
			end
		end
	end
	if posts >= want then S.dayAt = nil end
	if not drive and not pace and not (S.listAt and S.roundAt >= S.listAt) then dropAll() end -- (a round's last look ends by itself)
	-- (the player joined channels of their own meanwhile: a stop gives its place back)
	local _, n = listed()
	if n > (ChanMod.limit and ChanMod.limit() or 18) + 2 - K.FREE then
		for l, e in pairs(S.held) do if not e.leaveAt then leave(e, l, "the-player-needs-the-room") break end end
	end
	for l, e in pairs(S.held) do step(e, l, t, list) end
	noteMet(t)
	if t < S.restUntil then return end
	local since = (t - S.lastJoin) / S.slow
	if drive then
		if posts < want then
			if since >= lineOf(K.POST_GAP, S.postJoins) and join(true, S.ring) then S.postJoins = S.postJoins + 1 end
		elseif want == K.POSTS and firstHand() < K.MEET then
			if since >= lineOf(K.MEET_GAP, S.meets) and count(false) < 1 and join(false, S.ring) then S.meets = S.meets + 1 end
		end
	elseif pace and since >= pace and (S.roundLeft > 0 and count(false) == 0 or S.roundLeft == 0 and count(false) < K.AT_ONCE) then
		local mix = lineOf(S.ring == 1 and K.MIX or K.MIX_WIDE, S.looks)
		if join(false, S.ring + mix[S.looks % #mix + 1]) then
			S.looks = S.looks + 1
			if S.roundLeft > 0 then S.roundLeft = S.roundLeft - 1 end
		end
	end
end

---------------------------------------------------------------------------
-- Hearing and sending (Net.Inbox, Net.Transport, Net.Base, Net.Channels)
---------------------------------------------------------------------------

-- Net.Inbox: an addon message heard on a channel. True when it came on a stop: a question is answered there by an open driver,
-- by whisper, as a cold ask; anything else is not read.
function Mod.heard(kind, addr, key, f, chanName, localID)
	local l = channelOf(chanName, localID)
	if not l or not Mod.isName(l) then return false end
	if kind ~= "Q" or not Mod.on() or not driving() or type(key) ~= "string" then return true end
	local id = type(f) == "table" and type(f[8]) == "string" and f[8]:match("^(%w%w%w%w)$") or nil
	local ver = id and type(f[7]) == "string" and W.Clean(f[7], 12) or ""
	local B = W.Mod("Net.Beacons")
	if ver == "" or key == BaseMod.myKey() or type(B.heardWhisperPing) ~= "function" then return true end
	if select(2, B.claimType(f[9])) then return true end -- (3.0.0: of another realm type: no whisper gets there)
	local t, last, d = now(), S.answered[key] or -1e9, W.drivers[key]
	if t - last < (type(d) == "table" and not d.told and K.SAME_DRIVER or K.SAME_RIDER) then return true end
	-- (they asked me by whisper lately, after my last answer here, which is on that record too: they know me, and get my word there)
	local asker = BaseMod.fb.riders and BaseMod.fb.riders[key]
	if asker and (asker.at or -1e9) > last and t - (asker.at or -1e9) < K.KNOWS_ME then return true end
	local keep, here = {}, 0
	for _, g in ipairs(S.gave) do
		if t - g.at < K.ANSWERS_IN then
			keep[#keep + 1] = g
			if g.on == l then here = here + 1 end
		end
	end
	S.gave = keep
	if #keep >= K.ANSWERS or here >= K.ANSWERS_STOP then return true end
	keep[#keep + 1] = { at = t, on = l }
	for k, at in pairs(S.answered) do if t - at >= K.SAME_DRIVER then S.answered[k] = nil end end
	S.answered[key] = t
	S.stats.answers = S.stats.answers + 1
	W.Safe("cold answer", B.heardWhisperPing, addr, key, nil, { "", "", "", "", "l", "", ver, cold = id }) -- (as Net.ChannelSlots does)
	return true
end

-- Net.Inbox: the own message came back. True when it was on a stop.
function Mod.echo(chanName, localID)
	local l = channelOf(chanName, localID)
	if not l or not Mod.isName(l) then return false end
	local e = S.held[l]
	S.echoAt = now()
	if e and e.askAt then e.sentAt, e.echoAt = e.sentAt or now(), now() end
	return true
end

-- Net.Base: the game took (or refused) a message on a stop.
function Mod.sent(name, accepted)
	local e = S.held[lower(name) or ""]
	if not e then return end
	if accepted then
		e.sentAt = now()
		S.stats.asks = S.stats.asks + 1
		S.ids[e.id or ""] = { at = now(), senders = {} }
		for id, r in pairs(S.ids) do if now() - r.at > K.ID_KEEP then S.ids[id] = nil end end
	else
		e.refuse = true
	end
end

-- Net.Transport: whether a question may go on this stop now (the walk's own channel budget is not touched).
function Mod.maySend(name)
	local t, keep = now(), {}
	if not S.held[lower(name) or ""] or S.held[lower(name)].leaveAt then return false end
	for _, at in ipairs(S.sentAt) do if t - at < K.SEND_WINDOW then keep[#keep + 1] = at end end
	S.sentAt = keep
	if #keep >= K.SEND_MAX then return false end
	keep[#keep + 1] = t
	return true
end

-- Net.Transport: the game held a question on this stop back: the stops wait (no join and no question), the first names go on.
function Mod.throttled(name)
	local e = S.held[lower(name) or ""]
	if e then e.askAt = nil end -- (it was not sent: asked again after the rest)
	S.slow = math.min(S.slow * 2, K.SLOW_MAX)
	S.quietUntil = now() + K.REST
	S.restUntil = math.max(S.restUntil, S.quietUntil)
end

-- Net.Channels: a password was asked for this stop. Net.Base: the game refused its join.
function Mod.locked(name)
	local e = S.held[lower(name) or ""]
	if e then e.lock = true end
end
function Mod.refused(name)
	local e = S.held[lower(name) or ""]
	if e then e.refuse = true end
end

-- Asked by the turns: whether a table with this id from this driver answers a question of ours on a stop.
function Mod.match(key, id)
	local r, t = S.ids[id or ""], now()
	if type(key) ~= "string" or not r or t - r.at > K.ID_KEEP then return false end
	if not r.senders[key] then
		local n = 0
		for _ in pairs(r.senders) do n = n + 1 end
		if n >= K.SENDERS then return false end
		r.senders[key] = true
	end
	return true
end

-- Net.Inbox: a new rider asked on a name of the walk. A rider who met drivers on a stop, and never heard them on a channel, tells
-- them these names by whisper (a K, inside its own limits: Net.Discovery), so nobody has to search twice. About K.PASS_WHO of the
-- riders on the name do (each asked once when they came, so the questions heard lately say how many there are).
function Mod.asked(addr, key, f)
	if not Mod.on() or driving() or type(key) ~= "string" or S.passing[key] then return end
	if type(f) ~= "table" or type(f[8]) ~= "string" or not f[8]:match("^%w%w%w%w$") or select(2, W.Mod("Net.Beacons").claimType(f[9])) then return end
	local fb, NETK, D, t = BaseMod.fb, BaseMod.NETK, W.Mod("Net.Discovery"), now()
	if not S.askers[key] then S.nAskers = S.nAskers + 1 end
	if S.nAskers > 300 then S.askers, S.nAskers = {}, 1 end
	S.askers[key] = t
	if next(S.met) == nil then return end
	local others = 0
	for k, at in pairs(S.askers) do if t - at >= K.PASS_KEEP then S.askers[k], S.nAskers = nil, S.nAskers - 1 elseif k ~= key then others = others + 1 end end
	if chance() * others >= K.PASS_WHO then return end
	if t - (fb.kSentTo[key] or -1e9) < NETK.GOSSIP_PEER_GAP or not D.capLeft or D.capLeft(fb.kSent, t, NETK.GOSSIP_CAP) <= 0 then return end
	S.passing[key] = true
	W.After(K.PASS_MIN + chance() * (K.PASS_MAX - K.PASS_MIN), function()
		S.passing[key] = nil
		local names, size, t2 = {}, 1 + 1 + #tostring(W.PROTO), now()
		for k, at in pairs(S.met) do
			local d = W.drivers[k]
			if t2 - at < K.PASS_KEEP and k ~= key and type(d) == "table" and not d.told and d.state ~= "paused" and d.via ~= "CHANNEL"
				and not W.IsHidden(k) and #names < NETK.GOSSIP_NAMES and size + 1 + #d.name <= NETK.MAX_BYTES then -- (a name cut short is nobody's)
				names[#names + 1], size = d.name, size + 1 + #d.name
			end
		end
		if #names == 0 or D.capLeft(fb.kSent, t2, NETK.GOSSIP_CAP) <= 0 then return end
		fb.kSentTo[key] = t2
		fb.kSent[#fb.kSent + 1] = t2
		if W.SendTo(addr, "K", unpack(names)) ~= false then S.stats.passed = S.stats.passed + 1 end
	end)
end

function Mod.status()
	local posts, looks = 0, 0
	for _, e in pairs(S.held) do
		if e.post and e.good and not e.leaveAt then posts = posts + 1 elseif not e.post and not e.leaveAt then looks = looks + 1 end
	end
	return { on = Mod.on(), posts = posts, looks = looks, ring = S.ring, trouble = Mod.trouble(), resting = now() < S.restUntil,
		slow = S.slow, stats = S.stats, held = S.held }
end

function Mod.reset() S = fresh() end -- (tests)

W.On("PLAYER_ENTERING_WORLD", function() S.loadAt = now() end)
W.Listen("RIDE", function(r) if type(r) == "table" then S.rideAt = r.acceptedAt and -1e9 or now() end end)
W.OnLogin(function() W.Every(1, function() W.Safe("channel spread", Mod.tick) end) end)
