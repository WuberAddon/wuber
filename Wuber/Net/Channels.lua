-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5; the network spec of 13 Dec 2026, v3: rules B2, B5, B8, B9, B14,
--   B15, A12). Every world (region and realm type, or the realm name when the ruleset is not known, and faction) has its
--   own walk, learned live by every client; nothing found in one world is used in another. Each walk starts with WuberNet
--   (old versions sit there; it is tried like any other name), then names of the faction's own. No central list:
--   Mod.Name(i, faction) is computed. Only an open driver tests her name and writes anything down (a rider never writes a
--   dead name, a strike, a skip or a pause). There is no saved place: LIVE is the lowest usable name (neither dead nor
--   skipped), picked afresh at each start; a skip that runs out never moves her in mid-shift.
--   Skips (memory only, CHK.SKIP s, counted by kind): a lock (a notice that a player did it: a password, a ban, a kick, a
--   mute, by the client's notice types in CHK.LOCK_NOTICES; or being put out of a name twice in CHK.OUT_TWICE s), a
--   silent name (it lets her in and nothing comes back), a name passed in a fast-forward. More than CHK.SKIP_MAX names
--   passed in one go: no channel for CHK.SKIP s (one timer).
--   Dead signs: a join that did not take with room in the list (counted) and no limit line in the last CHK.LIMIT_LINE s;
--   a send the game refuses; no echo of her own message within CHK.ECHO_WAIT s of a send the game took; finding herself
--   outside a name she did not leave. No sign counts within CHK.LOAD_QUIET s of a loading screen. Never read: the game's
--   disabled flag, the "not permitted in this channel" line. A sign never makes her leave: the name is in doubt; with a
--   free slot the control runs at once (her D on the place two open drivers name when that is above NEXT, else on NEXT;
--   with LIVE and NEXT both refusing the join, the three names after NEXT, CHK.JOIN_GAP s apart), she speaks on the first
--   name her own message comes back on and the names between are skipped (passed); the doubted name is tested in place
--   after 20, 40 and 80 s; one echo there ends the doubt and drops its skips. The verdict after the third failed test:
--   no name echoed: an outage (nothing dead or skipped, her channel D rests CHK.REST s doubling to CHK.REST_MAX, cut
--   short when two voices name a place above LIVE). The control passed: the last look: she leaves the name and joins it
--   again; the game refuses the join (room, no lock told): dead (a strike when her own echo came back there in the
--   CHK.ALIVE s before the doubt began); it takes: one more D, an echo ends the doubt, none: silent (skipped). One free
--   slot: the tests first, then the control on the next name alone. Dead names are saved per world with the server's time
--   of death and never joined again (CHK.DEAD_LIFE, nil: for good). The pause: CHK.KILLS_MAX strikes in one world within
--   24 h: no Wuber channel in that world for CHK.PAUSE s from the third strike (server time), then channels resume by
--   themselves (whispers carry everything meanwhile). Own budget: at most CHK.PER_MIN channel messages in a rolling
--   minute on all her names; her X always goes, past the budget and a hold; B8's test sends have their own allowance
--   (CHK.TEST_MAX in CHK.TEST_WINDOW s), outside the minute's budget, still stopped by a hold (a test that could not be
--   sent is never a failed test, and the doubt's clocks wait); after a throttle every other channel send is held CHK.HOLD
--   s, doubling up to CHK.HOLD_MAX. A dropped D marks her row dirty (Net.Beacons sends her newest D once room comes);
--   closing clears the mark. Nothing is ever said in chat.
-- API: W.ChannelStatus, W.ChannelStatusLine (diagnostics), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.world, Mod.current, Mod.nextAfter, Mod.off,
--   Mod.mayJoin, Mod.atLimit, Mod.limit, Mod.sync, Mod.tester, Mod.sign, Mod.lock, Mod.notice, Mod.kill, Mod.heard,
--   Mod.echoed, Mod.aliveFor, Mod.usable, Mod.skipped, Mod.joinFailed, Mod.sent, Mod.room, Mod.mayTransmit, Mod.dirty,
--   Mod.dirtySent, Mod.throttled, Mod.holds, Mod.resting, Mod.status, Mod.reset (tests)
-- Uses: Core.Base, Net.Base (now, fb, resetJoinTry)
-- Later: Net.FindLog (W.FindLog.Channel: find log lines "suspect", "well", "control", "outage", "skipped", "locked",
--   "killed", "silent", "paused", "noroom", "none"), Drive.Core (W.Drive.IsOpen, read at run time), Net.Beacons
--   (W.ChannelTestD), Net.Transport (W.SendChannelOn), Net.Inbox (notice: the lock notices), Net.ChannelSlots
--   (voicePlace, liveFrom for a rider, signGate; only when that module is in the build)
-- Events: listens PLAYER_LOGIN (picks the name before the first join), PLAYER_ENTERING_WORLD (the loading-screen quiet),
--   CHAT_MSG_SYSTEM (the game's own "you can only be in N channels" line, by the client's own format string)
-- Standalone: no
-- Test: tests/net/channel_cycle_265_test.lua
-- From: new (2.6.5 channel cycling; design: the hybrid study's rules with a walk per world)
--
local _, W = ...
local Mod = W.Module("Net.Channels", { "Core.Base", "Net.Base" })

if W.CHANNEL_CYCLE_ON == nil then W.CHANNEL_CYCLE_ON = true end

local CHK = {
	OLD = "WuberNet",     -- the first name of every world's walk (2.6.4 and older clients only know it)
	PREFIX = "Wuber",     -- every name says openly whose it is
	-- The words of the walk after WuberNet. Name(i, f) = PREFIX .. WORDS[k] .. faction letter (.. a round number after
	-- the first round). Past the words the list goes on with numbers, so it never ends.
	WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" },
	KILLS_MAX = 3,        -- strikes in one world within KILL_WINDOW that pause channels in that world
	KILL_WINDOW = 86400,  -- s (24 h, server time)
	PAUSE = 86400,        -- s the pause lasts from the third strike (server time); then channels resume by themselves
	ALIVE = 600,          -- s: a name on which her own message came back this recently was alive for this client
	-- s a dead name stays dead (B9 v3, the maintainer's open question 1): nil = for good, as approved. A dead name's saved
	-- value is the server time of its death, so a number here later also covers names that are already dead.
	DEAD_LIFE = nil,
	JOIN_GAP = 4,         -- s a join is given to take; and between the names a control tries further
	FAST_TRIES = 3,       -- names after NEXT the control tries when LIVE and NEXT both refuse the join
	RETRIES = { 20, 40, 80 }, -- s from the sign to the first test in place, then between the tests (B8)
	LOAD_QUIET = 30,      -- s after a loading screen in which no dead sign counts
	REST = 300,           -- s an outage rests her channel D...
	REST_MAX = 1800,      -- ...doubling up to this
	SKIP = 1800,          -- s a skipped name (a lock, a silent name, a name passed) is left alone; memory only
	SKIP_MAX = 30,        -- names passed in one go past which there is no channel for SKIP s
	OUT_TWICE = 600,      -- s: put out of a name twice in this long is a lock
	LIMIT_LINE = 5,       -- s after the game's limit line in which a failed join is no sign
	TEST_MAX = 8,         -- B8's test sends (the control, the tests in place, the last look)...
	TEST_WINDOW = 300,    -- ...in any this many s at most: their own allowance, outside PER_MIN
	TEST_LOOK = 1,        -- s between two looks for a test's echo
	ECHO_WAIT = 10,       -- s our own channel message has to come back in
	ECHO_EVERY = 60,      -- s between two echo checks at most
	LIMIT_SPARE = 18,     -- joined channels at which Wuber joins nothing more (the game's limit is 20, measured on EU only)
	-- The game's own "you can only be in N channels" line: its GlobalStrings name(s); the client's format string is
	-- matched (any language), never English words. When seen, N - 2 replaces LIMIT_SPARE.
	LIMIT_GLOBALS = { "ERR_TOO_MANY_CHAT_CHANNELS" },
	-- Notices that a player did it (B8 v3, locks): the client's own notice types, never their words. notice: a
	-- CHAT_MSG_CHANNEL_NOTICE kind about this client; user: a CHAT_MSG_CHANNEL_NOTICE_USER kind, a lock only when the
	-- player it names is this character. Which kinds a kick and a mute give is to be confirmed in game (REPORT-5154 s. 5);
	-- a kind the game never sends costs nothing, and without any notice a second put-out is a lock and a silent name is
	-- skipped by B8's own test.
	LOCK_NOTICES = {
		notice = { WRONG_PASSWORD = "password", BANNED = "banned", MUTED = "muted" },
		user = { PLAYER_KICKED = "kicked", PLAYER_BANNED = "banned", PLAYER_MUTED = "muted", SET_MUTE = "muted" },
	},
	PER_MIN = 6,          -- channel messages in any rolling minute at most (tests not counted)
	HOLD = 60,            -- s every channel send is held after the game throttled one...
	HOLD_MAX = 900,       -- ...doubling up to this
	HOLD_RESET = 900,     -- s without a throttle that start the hold at HOLD again
}
Mod.CHK = CHK

local BaseMod = W.Mod("Net.Base")
local now = BaseMod.now -- (Net.Base loads first)

-- The server's time (B9 v3: deaths, strikes and the pause): GetServerTime, time() only when the client lacks it. A PC
-- clock put forward or back changes nothing.
local function clock()
	for _, fn in ipairs({ "GetServerTime", "time" }) do
		local get = rawget(_G, fn)
		if type(get) == "function" then
			local ok, t = pcall(get)
			if ok and tonumber(t) then return tonumber(t) end
		end
	end
	return 0
end
Mod.clock = clock

local function lower(s)
	if type(s) ~= "string" then return nil end
	return (s:lower():gsub("^%d+%.%s*", ""))
end

local function factionLetter(f)
	if f == "H" or f == "A" then return f end
	return "X"
end

-- The realm's name, lower case without spaces, dashes or quotes (nil when the game gives none).
local function realmKey()
	for _, fn in ipairs({ "GetNormalizedRealmName", "GetRealmName" }) do
		local get = _G[fn]
		if type(get) == "function" then
			local ok, r = pcall(get)
			if ok and type(r) == "string" and r ~= "" then
				local k = r:lower():gsub("[%s%-']", "")
				if k ~= "" then return k end
			end
		end
	end
	return nil
end

-- This client's world: "ruleset|faction" (the ruleset names the region and realm type); when the ruleset is not known,
-- the realm's own name stands in ("realm:<name>|faction"), so unknown realms never share one walk.
function Mod.world()
	local rs = type(W.Ruleset) == "function" and W.Ruleset() or nil
	local f = type(W.Faction) == "function" and W.Faction() or ""
	if not rs then
		local r = realmKey()
		rs = r and ("realm:" .. r) or "realm:?"
	end
	return tostring(rs) .. "|" .. factionLetter(f)
end

local function myFaction()
	return factionLetter(type(W.Faction) == "function" and W.Faction() or "")
end

-- The i-th name of a faction's walk (1-based): 1 is WuberNet, then the faction's own names. Every client computes it.
function Mod.Name(i, f)
	i = tonumber(i)
	if not i or i < 1 then return nil end
	if i == 1 then return CHK.OLD end
	local k = i - 2
	local n = #CHK.WORDS
	local round = math.floor(k / n)
	return CHK.PREFIX .. CHK.WORDS[k % n + 1] .. factionLetter(f or myFaction()) .. (round > 0 and tostring(round + 1) or "")
end

function Mod.Names(count, f)
	local out = {}
	for i = 1, count or (#CHK.WORDS + 1) do out[i] = Mod.Name(i, f) end
	return out
end

-- Whether s is one of Wuber's channel names (WuberNet, or a name of either faction's walk).
local WORD = {}
for _, w in ipairs(CHK.WORDS) do WORD[w:lower()] = true end
function Mod.isName(s)
	s = lower(s)
	if not s then return false end
	if s == CHK.OLD:lower() then return true end
	local word, rest = s:match("^" .. CHK.PREFIX:lower() .. "(%a-)([hax]%d*)$")
	return word ~= nil and WORD[word] == true and rest ~= nil
end


-- The saved state of one world (account-wide): dead = { [lower name] = server time of its death }, kills = { server
-- time, ... } (strikes), heard = { [lower name] = when anybody's message was last heard on it }, echoed = { [lower name] =
-- when her own came back there }, live = the last name her own message came back on (a note for the Helper and the
-- netreport only: nothing starts from it), pausedUntil = server time the pause ends.
local function state(world)
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return { dead = {}, kills = {}, heard = {}, echoed = {} } end
	local all = db.chanCycle
	if type(all) ~= "table" then all = {}; db.chanCycle = all end
	if type(all.worlds) ~= "table" then all.worlds = {} end
	world = world or Mod.world()
	local s = all.worlds[world]
	if type(s) ~= "table" then s = {}; all.worlds[world] = s end
	if type(s.dead) ~= "table" then s.dead = {} end
	if type(s.kills) ~= "table" then s.kills = {} end
	if type(s.heard) ~= "table" then s.heard = {} end
	if type(s.echoed) ~= "table" then s.echoed = {} end
	s.breaker = nil -- (an earlier 2.6.5 build switched a world off "until the next version": never any more)
	return s
end
Mod.state = state

local function recentKills(s)
	local t, keep = clock(), {}
	for _, at in ipairs(s.kills) do
		if type(at) == "number" and t - at < CHK.KILL_WINDOW then keep[#keep + 1] = at end
	end
	s.kills = keep
	return #keep
end

local function pausedNow(s)
	local u = tonumber(s.pausedUntil)
	if not u then return false end
	if clock() < u then return true end
	s.pausedUntil = nil -- (over: channels resume by themselves)
	return false
end

-- Whether a name is dead for this world now: written dead, and (with CHK.DEAD_LIFE) not older than that. A value that
-- is no time (an earlier build wrote true) is dead for good.
local function deadNow(s, n)
	local v = s.dead[n]
	if not v then return false end
	if CHK.DEAD_LIFE and type(v) == "number" and clock() - v >= CHK.DEAD_LIFE then return false end
	return true
end

-- The skip set (B8 v3): [lower name] = { untilT (session time), kind = "lock" | "silent" | "passed" }. Memory only,
-- never saved, never a strike; a skip runs out by itself.
local skip = {}
local stats -- (below)
local function skipped(n)
	local e = n and skip[n]
	if not e then return false end
	if now() < e.untilT then return true end
	skip[n] = nil
	return false
end
Mod.skipped = function(name) return skipped(lower(name)) end

local function usable(n, s)
	n = n:lower()
	return not (deadNow(s or state(), n) or skipped(n))
end
Mod.usable = function(name) return type(name) == "string" and usable(name) end

-- Skips a name CHK.SKIP s (kind: "lock", "silent", "passed"). Returns whether it was newly skipped.
local function skipName(n, kind)
	if skipped(n) then return false end
	skip[n] = { untilT = now() + CHK.SKIP, kind = kind }
	stats.skips[kind] = (stats.skips[kind] or 0) + 1
	if W.FindLog then W.FindLog.Channel("skipped", n .. " " .. kind) end
	return true
end

-- Net.ChannelSlots, when it is in this build (the channel power branch), or nil. (The name is held in a variable:
-- tools/check.lua rightly refuses a W.Mod of a module a build's TOC lacks; this one is read only once W.modules has it.)
local SLOTS = "Net.ChannelSlots"
local function slotsMod()
	if type(W.modules) ~= "table" or not W.modules[SLOTS] then return nil end
	return W.Mod(SLOTS)
end

-- Her LIVE in this world: the lowest usable name, and its place. A rider (never a tester) starts where her drivers speak
-- (Net.ChannelSlots.liveFrom, B13); a driver's walk is this alone (B9 v3: no saved place).
function Mod.current()
	local s = state()
	local from = 1
	local CS = not Mod.tester() and slotsMod() or nil
	if CS and type(CS.liveFrom) == "function" then
		local ok, i = pcall(CS.liveFrom)
		from = (ok and tonumber(i) and i >= 1) and math.floor(i) or 1
	end
	for i = from, from + 999 do
		local n = Mod.Name(i)
		if usable(n, s) then return n, i end
	end
	return nil
end

local noneUntil = -1e9 -- more than CHK.SKIP_MAX names passed in one go: no channel until then (session time)

-- Whether channels are off in this world now: paused (three strikes in 24 h; for 24 h), or more than CHK.SKIP_MAX names
-- skipped in a row (for CHK.SKIP s). Off means whispers only.
function Mod.off()
	if not W.CHANNEL_CYCLE_ON then return false end
	if now() < noneUntil then return true end
	return pausedNow(state())
end

-- After a skip: more than CHK.SKIP_MAX names skipped below her LIVE: no channel for CHK.SKIP s (one timer; nothing saved).
local function tooManySkipped()
	local _, i = Mod.current()
	local s, n = state(), 0
	for k = 1, (i or 1001) - 1 do
		if skipped(Mod.Name(k):lower()) and not deadNow(s, Mod.Name(k):lower()) then n = n + 1 end
	end
	if n > CHK.SKIP_MAX and now() >= noneUntil then
		noneUntil = now() + CHK.SKIP
		stats.none = stats.none + 1
		if W.FindLog then W.FindLog.Channel("none", tostring(n)) end
		return true
	end
	return false
end

-- Whether this client tests its name and writes signs, dead names, skips, strikes and pauses: an open driver only. A
-- rider cannot test a name (she never sends), so she never judges one.
function Mod.tester()
	local DR = W.Drive
	if type(DR) ~= "table" or type(DR.IsOpen) ~= "function" then return false end
	local ok, open = pcall(DR.IsOpen)
	return ok and open == true
end

-- The game's channel list: { [lower name] = true }, and how many channels are joined.
local function listed()
	local out, n = {}, 0
	if type(GetChannelList) ~= "function" then return out, 0 end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out, 0 end
	for i = 2, table.maxn(res), 3 do
		local name = res[i + 1]
		if type(name) == "string" then out[lower(name)] = true; n = n + 1 end
	end
	return out, n
end

local limitSeen        -- N - 2 once the game's own "you can only be in N channels" line was seen this session
local limitLineAt = -1e9 -- when that line last came

-- How many channels Wuber lets this character be in before it joins nothing more.
function Mod.limit() return limitSeen or CHK.LIMIT_SPARE end

-- Whether this character is at Wuber's own limit of joined channels (counted: no join is tried then, and a failed join
-- is no sign).
function Mod.atLimit()
	local _, n = listed()
	return n >= Mod.limit()
end

stats = { throttled = 0, capped = 0, sent = 0, signs = 0, noroom = 0, doubts = 0, controlsPassed = 0,
	controlsFailed = 0, outages = 0, locks = 0, dirtySent = 0, rested = 0, tests = 0, testSends = 0, testsUnsent = 0,
	fastForwards = 0, looksRefused = 0, looksTook = 0, silent = 0, none = 0, skips = {} }
local sentAt, holdUntil, hold, lastThrottle = {}, 0, CHK.HOLD, -1e9
local testsAt = {}       -- session times of B8's test sends (their own allowance)
local testSentAt = {}    -- [lower name] = session time a test send there last passed the allowance
local leaving = {}
local leftAt = {}        -- [lower name] = session time this client last left it (its own leave: not a put-out)
local held = {}          -- [lower name] = true: names of ours this client was in at the last look (sync)
local outAt = {}         -- [lower name] = session time she was last found put out of it
local refusedAt = {}     -- [lower name] = session time the game last refused a join or a send there
local lockAt = {}        -- [lower name] = session time a lock notice last named it
-- A name in doubt (B8): { name, step = tests failed so far, firstAt (session time), firstReal (server time: the strike
-- looks at the 10 minutes before it), why, control = the name her control echoed on (false: it failed), seq = one free
-- slot (the control after the tests), passed = { [lower name] = true } skipped by this doubt's fast-forward,
-- refused = the last test's join was refused, testAt, wake = the scheduled test's number }
local doubt = {}
local echoS = {}         -- [lower name] = session time her own message last came back there
local loadAt = -1e9      -- the last loading screen
local echo = { checkAt = -1e9, pending = false }
local speak              -- the name she speaks on while it is not her LIVE (the control's name)
local controlOn = {}     -- [lower name] = true: the control runs there (no sign there counts: its own result decides)
local rest = { untilT = -1e9, wait = CHK.REST } -- an outage: no D on a channel until untilT; the next rest twice as long
Mod.dirty = false        -- a D of hers was dropped (budget, hold, rest): Net.Beacons sends her newest D once room comes

local function leave(name, after)
	local n = lower(name)
	if n then leftAt[n], held[n] = now(), nil end
	if type(LeaveChannelByName) ~= "function" then if after then after() end return end
	local function go()
		if type(W.InCombat) == "function" and W.InCombat() then
			W.After(5, go)
			return
		end
		if n then leftAt[n] = now() end
		pcall(LeaveChannelByName, name)
		if after then after() end
	end
	go()
end

local function rejoinLater(secs)
	W.After(secs, function()
		W.CheckChannel(false)
		if not Mod.off() then
			if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
			W.CheckChannel(true)
		end
	end)
end

-- Whether name is in the game's list with a number (joined, as far as GetChannelName says).
local function isJoined(name)
	if type(GetChannelName) ~= "function" or type(name) ~= "string" then return false end
	local ok, id = pcall(GetChannelName, name)
	return ok and type(id) == "number" and id > 0
end

-- Joins a name that is not W.CHANNEL (the control, a name tested beside the one she speaks on): only with a free slot,
-- after the game's channels, hidden like ours. Returns false when there is no room for it.
local function joinName(name)
	if isJoined(name) then return true end
	local _, n = listed()
	if n >= Mod.limit() then return false end
	local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
		or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
	if not join then return false end
	pcall(join, name)
	W.After(1, function() if W.HideChannel then W.HideChannel(name) end end)
	return true
end

-- The name after name in this faction's walk that is not dead or skipped.
function Mod.nextAfter(name)
	local s, i = state(), (Mod.indexOf(name) or 0) + 1
	for _ = 1, 1000 do
		local m = Mod.Name(i)
		if usable(m, s) then return m end
		i = i + 1
	end
	return nil
end

-- Whether her own message came back on name since session time t.
local function echoedSince(name, t)
	local at = echoS[lower(name) or ""]
	return at ~= nil and at >= t
end

-- Every doubt, control and beside name forgotten (she closed, the world paused): nothing is marked. Closing also clears
-- the dirty mark (B5 v3: after her X nothing of hers goes).
local function cancelAll()
	doubt, speak, controlOn = {}, nil, {}
	if not Mod.tester() then Mod.dirty = false end
end

-- Whether W.CheckChannel may join now: not at the channel limit (counted). (Paused or off: Mod.off.)
function Mod.mayJoin()
	return not Mod.atLimit()
end

-- Net.ChannelSlots, when it is in this build (the channel power branch): the place two or more open drivers this client
-- lists name now (B11 v3, voices), or nil. (The name is held in a variable: tools/check.lua rightly refuses a W.Mod of a
-- module this build's TOC lacks, and this one is only read once W.modules says it loaded.)
local function voicePlace()
	local CS = slotsMod()
	if not CS or type(CS.voicePlace) ~= "function" then return nil end
	local ok, p = pcall(CS.voicePlace)
	p = ok and tonumber(p) or nil
	if not p or p < 1 or p > 400 or p ~= math.floor(p) then return nil end
	return p
end

-- Somebody put her out of a name of ours (B8 v3): a name she was in and did not leave is gone from the list. The first
-- time it is a sign ("out"); twice within CHK.OUT_TWICE s it is a lock.
local function putOut(n)
	local t = now()
	if outAt[n] and t - outAt[n] < CHK.OUT_TWICE then
		outAt[n] = nil
		return Mod.lock(n, "out")
	end
	outAt[n] = t
	return Mod.sign(n, "out")
end

-- Keeps W.CHANNEL on the name she speaks on (her LIVE, or the control's name) and the game's list clean: a dead or
-- skipped name of this world still listed (the game rejoins a character's channels at login) is left; while off, every
-- name of ours is left. Changes W.CHANNEL only while this client is not in it, so a skip that runs out never moves her in
-- mid-shift. Notices a name of ours she was in and did not leave that is gone (put out). Called before every look at the
-- channel (W.CheckChannel) and at login.
function Mod.sync()
	if not W.CHANNEL_CYCLE_ON then return end
	local s = state()
	local list = listed()
	local off = Mod.off()
	if off then cancelAll() end
	for name in pairs(list) do
		if Mod.isName(name) and (deadNow(s, name) or skipped(name) or off) and not leaving[name] then
			leaving[name] = true
			leave(name, function() leaving[name] = nil end)
		end
	end
	local t, gone = now(), {}
	for n in pairs(held) do
		if not list[n] then
			held[n] = nil
			if not leaving[n] and t - (leftAt[n] or -1e9) > CHK.JOIN_GAP + 6 then gone[#gone + 1] = n end
		end
	end
	for n in pairs(list) do
		if Mod.isName(n) and isJoined(n) then held[n] = true end
	end
	for _, n in ipairs(gone) do putOut(n) end
	local cur = speak or Mod.current()
	if cur and W.CHANNEL ~= cur and not list[lower(W.CHANNEL) or ""] then W.CHANNEL = cur end
end

-- Net.Inbox: a message (anybody's, or our own echo) heard on one of our names.
function Mod.heard(name)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	state().heard[n] = clock()
end

-- Net.Inbox: her own message came back on one of our names: the name is alive for her (B14: what a strike looks at).
-- `live` is written as a note only (the Helper, the netreport): nothing starts from it (B9 v3).
function Mod.echoed(name)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	local s = state()
	s.heard[n], s.echoed[n] = clock(), clock()
	s.live, s.liveAt = n, clock()
	echoS[n] = now()
end

-- Whether a name was alive for this client at server time t (default now): her own message came back on it within
-- CHK.ALIVE s before t. Anybody else's message never counts (B14).
function Mod.aliveFor(name, t)
	local n = lower(name)
	local at = n and tonumber(state().echoed[n])
	if not at then return false end
	t = t or clock()
	return at <= t and t - at <= CHK.ALIVE
end

-- Whether a test send may go now: no hold, and room in the tests' own allowance (B5 v3).
local function testRoom()
	local t = now()
	if t < holdUntil then return false, holdUntil - t end
	local keep = {}
	for _, at in ipairs(testsAt) do if t - at < CHK.TEST_WINDOW then keep[#keep + 1] = at end end
	testsAt = keep
	if #keep >= CHK.TEST_MAX then return false, CHK.TEST_WINDOW - (t - keep[1]) end
	return true
end

-- One test of a name: joined if it is not (W.CHANNEL through W.CheckChannel; another name only with a free slot), her
-- unchanged D sent there inside the tests' allowance, and its echo looked for CHK.ECHO_WAIT s. back(true, at) on the
-- echo; back(false, why, at) when none came ("noecho") or the join did not take ("nojoin": not joined CHK.JOIN_GAP s
-- after it was sent, or the game refused it); back(nil, why) when the test could not run: "closed" (she is no longer an
-- open driver, or channels are off), "noslot" (no free slot to join it), "room" (no D to send). A hold or a spent
-- allowance waits (no try is spent; at = when the test really went, so the doubt's clocks move on by the wait).
local function testName(name, back, joinedAt)
	if not Mod.tester() or Mod.off() then return back(nil, "closed") end
	local n = lower(name)
	if not isJoined(name) or (joinedAt and (refusedAt[n] or -1e9) >= joinedAt) then
		if joinedAt then return back(false, "nojoin") end -- (the join did not take, or the game refused it)
		local t = now()
		if lower(name) == lower(W.CHANNEL) then
			if not Mod.mayJoin() then return back(nil, "noslot") end
			if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
			W.CheckChannel(true)
		elseif not joinName(name) then
			return back(nil, "noslot")
		end
		W.After(CHK.JOIN_GAP, function() testName(name, back, t) end)
		return
	end
	local okRoom, wait = testRoom()
	if not okRoom then -- (B5 v3: not a failed test; the clocks stand still meanwhile)
		W.After(math.max(1, wait or 1), function() testName(name, back, joinedAt) end)
		return
	end
	local t = now()
	stats.tests = stats.tests + 1
	if not (type(W.ChannelTestD) == "function" and W.ChannelTestD(name)) then return back(nil, "room") end
	local waited = 0
	local function look()
		if echoedSince(name, t) then return back(true, t) end
		if joinedAt and (refusedAt[n] or -1e9) >= joinedAt then return back(false, "nojoin", t) end
		waited = waited + CHK.TEST_LOOK
		if waited < CHK.ECHO_WAIT then return W.After(CHK.TEST_LOOK, look) end
		-- (the game dropped it, or it never left: no answer either way, run again)
		if lastThrottle >= t or (testSentAt[n] or -1e9) < t then
			stats.testsUnsent = stats.testsUnsent + 1
			return testName(name, back, joinedAt)
		end
		back(false, "noecho", t)
	end
	W.After(CHK.TEST_LOOK, look)
end

local verdict, runStep

-- Schedules the next test of a doubt at session time at (at least a second from now). A newer schedule replaces it.
local function scheduleTest(d, at)
	d.wake = (d.wake or 0) + 1
	local mine = d.wake
	W.After(math.max(1, at - now()), function()
		if d.wake == mine then runStep(d) end
	end)
end

-- Back to her LIVE: the name she spoke on meanwhile is left (when it is not the doubted one), W.CHANNEL is the doubted
-- name again, and the skips this doubt made are dropped.
local function backTo(d)
	local here = W.CHANNEL
	speak = nil
	for k in pairs(d.passed or {}) do
		if skip[k] and skip[k].kind == "passed" then skip[k] = nil end
	end
	d.passed = {}
	W.CHANNEL = d.name
	if here and lower(here) ~= lower(d.name) and Mod.isName(here) and isJoined(here) then leave(here) end
	W.After(1, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- One echo on the doubted name ends the doubt (B8 c): she speaks there again.
local function well(d)
	local n = lower(d.name)
	doubt[n] = nil
	rest.wait = CHK.REST
	if W.FindLog then W.FindLog.Channel("well", n) end
	if speak or lower(W.CHANNEL) ~= n then backTo(d) end
end

-- She speaks on name (the control echoed there): W.CHANNEL is it at once; every name between her LIVE and it is
-- skipped (kind "passed") for this doubt.
local function speakOn(d, name)
	local from, to = Mod.indexOf(d.name) or 0, Mod.indexOf(name) or 0
	local s, passedAny = state(), false
	for i = from + 1, to - 1 do
		local k = Mod.Name(i):lower()
		if not deadNow(s, k) and skipName(k, "passed") then
			d.passed[k] = true
			passedAny = true
		end
	end
	if passedAny then stats.fastForwards = stats.fastForwards + 1 end
	d.control = name
	speak, W.CHANNEL = name, name
	tooManySkipped()
	W.After(0.5, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- The names the control tries, in order (B8 v3 a, b): the place two or more voices name when it is above NEXT, then
-- NEXT; and when LIVE and NEXT both refused the join, the CHK.FAST_TRIES names after NEXT.
local function candidates(d)
	local out = {}
	local nx = Mod.nextAfter(d.name)
	local nxAt = nx and Mod.indexOf(nx) or 0
	local vp = voicePlace()
	if vp and nx and vp > nxAt and usable(Mod.Name(vp)) then out[#out + 1] = Mod.Name(vp) end
	if nx then out[#out + 1] = nx end
	return out, nx
end

-- Runs the control: each candidate in turn (joined beside, her D, its echo; a failed one is left). done(name) on the
-- first echo, done(nil) when none echoed, done(nil, "noslot") when there was no free slot to try one.
local function runControl(d, done)
	local n = lower(d.name)
	local list, nx = candidates(d)
	local i, fanned = 0, false
	local function step()
		if doubt[n] ~= d then return end
		i = i + 1
		local c = list[i]
		if not c and not fanned and nx and d.refused[n] and d.refused[lower(nx)] then
			fanned = true -- (LIVE and NEXT both refused the join: the names after NEXT, CHK.JOIN_GAP s apart)
			local m = nx
			for _ = 1, CHK.FAST_TRIES do
				m = Mod.nextAfter(m)
				if not m then break end
				list[#list + 1] = m
			end
			c = list[i]
		end
		if not c then return done(nil) end
		local k = lower(c)
		controlOn[k] = true
		if W.FindLog then W.FindLog.Channel("control", n .. " " .. c) end
		testName(c, function(ok, why)
			controlOn[k] = nil
			if doubt[n] ~= d then return end
			if ok then return done(c) end
			if ok == nil then
				if why == "closed" then return cancelAll() end
				if why == "noslot" then return done(nil, "noslot") end
				i = i - 1 -- ("room": no D to send yet; the same name again)
				return W.After(CHK.RETRIES[1], step)
			end
			if why == "nojoin" then d.refused[k] = true end
			if k ~= lower(W.CHANNEL) and k ~= n and isJoined(c) then leave(c) end
			step() -- (the next name's own join wait keeps the joins CHK.JOIN_GAP s apart)
		end)
	end
	step()
end

-- An outage (B8 d): the doubted name and the control both failed. Nothing is dead or skipped, no strike; her channel D
-- rests CHK.REST s (doubling up to CHK.REST_MAX), she is back on her LIVE, and after the rest LIVE is tested once more
-- and the control runs again. The rest ends at once when two voices come to name a place above her LIVE.
local function outage(d)
	local n = lower(d.name)
	stats.outages = stats.outages + 1
	stats.controlsFailed = stats.controlsFailed + 1
	rest.untilT = now() + rest.wait
	if W.FindLog then W.FindLog.Channel("outage", n .. " " .. rest.wait) end
	rest.wait = math.min(rest.wait * 2, CHK.REST_MAX)
	d.step, d.control, d.seq = #CHK.RETRIES - 1, nil, nil
	backTo(d)
	d.testAt = rest.untilT - CHK.RETRIES[#CHK.RETRIES]
	scheduleTest(d, rest.untilT)
	local mine = d.wake
	local function watch()
		if doubt[n] ~= d or d.wake ~= mine or now() >= rest.untilT then return end
		local vp = voicePlace()
		if vp and vp > (Mod.indexOf(d.name) or 0) then
			rest.untilT = now()
			return scheduleTest(d, now())
		end
		W.After(15, watch)
	end
	W.After(15, watch)
end

-- A silent name (B8 v3): it lets her in, the game takes her sends, nothing comes back, and the control passed. Skipped
-- CHK.SKIP s and left; nothing saved, no strike. She speaks on the control's name.
local function silent(d)
	local n = lower(d.name)
	doubt[n] = nil
	stats.silent = stats.silent + 1
	skipName(n, "silent")
	if W.FindLog then W.FindLog.Channel("silent", n) end
	if speak and speak == Mod.current() then speak = nil end
	if lower(W.CHANNEL) == n then W.CHANNEL = speak or Mod.current() or W.CHANNEL end
	if isJoined(d.name) then leave(d.name) end
	tooManySkipped()
	rejoinLater(1)
end

-- Whether a lock notice named n since session time t.
local function lockedSince(n, t) return (lockAt[n] or -1e9) >= t end

-- The last look (B8 v3 d): the control passed. She leaves the doubted name and joins it once more: the join does not
-- take (room in the list, no lock told): dead; it takes: one more D; an echo ends the doubt; none: silent.
local function lastLook(d)
	local n = lower(d.name)
	if doubt[n] ~= d then return end
	leaving[n] = true
	leave(d.name, function()
		W.After(1, function()
			leaving[n] = nil
			if doubt[n] ~= d then return end
			if not Mod.tester() or Mod.off() then return cancelAll() end
			if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
			local t = now()
			if not joinName(d.name) then -- (no free slot now: the look waits)
				return W.After(CHK.RETRIES[1], function() lastLook(d) end)
			end
			W.After(CHK.JOIN_GAP, function()
				if doubt[n] ~= d then return end
				if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
				if now() - limitLineAt < CHK.LIMIT_LINE + CHK.JOIN_GAP then -- (the limit, not the name)
					return W.After(CHK.RETRIES[1], function() lastLook(d) end)
				end
				if not isJoined(d.name) or (refusedAt[n] or -1e9) >= t then
					stats.looksRefused = stats.looksRefused + 1
					return Mod.kill(d.name, d.why)
				end
				stats.looksTook = stats.looksTook + 1
				testName(d.name, function(ok, why)
					if doubt[n] ~= d then return end
					if ok then return well(d) end
					if ok == nil then
						if why == "closed" then return cancelAll() end
						return W.After(CHK.RETRIES[1], function() lastLook(d) end)
					end
					if why == "nojoin" then
						stats.looksRefused = stats.looksRefused + 1
						return Mod.kill(d.name, d.why)
					end
					silent(d)
				end, t)
			end)
		end)
	end)
end

-- The control with one name at a time (B8 v3, one free slot): after the tests she leaves her LIVE, joins the next name
-- and sends her D there. Its echo: she stays there (never back to a failed name); the old name is dead when its join
-- was refused at the third test, else silent. None: an outage, back to LIVE.
local function control(d)
	local n = lower(d.name)
	local nx = Mod.nextAfter(d.name)
	if not nx then return outage(d) end
	controlOn[lower(nx)] = true
	if W.FindLog then W.FindLog.Channel("control", n .. " " .. nx) end
	leave(d.name, function()
		speak, W.CHANNEL = nx, nx
		W.After(1, function()
			if doubt[n] ~= d then return end
			W.CheckChannel(false)
			testName(nx, function(ok, why)
				controlOn[lower(nx)] = nil
				if doubt[n] ~= d then return end
				if ok then
					stats.controlsPassed = stats.controlsPassed + 1
					d.control = nx
					if d.lastRefused and not lockedSince(n, d.firstAt) then
						stats.looksRefused = stats.looksRefused + 1
						return Mod.kill(d.name, d.why)
					end
					if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
					return silent(d)
				elseif why == "closed" then
					cancelAll()
				else
					outage(d)
				end
			end)
		end)
	end)
end

-- After the third failed test: the control passed: the last look; with one free slot the control runs now; the control
-- failed (or could not run): it runs once more now, and when it fails again it is an outage.
function verdict(d)
	local n = lower(d.name)
	if not Mod.tester() or Mod.off() then return cancelAll() end -- (she closed: nothing is marked)
	if d.control then return lastLook(d) end
	if d.seq then return control(d) end
	runControl(d, function(c, why)
		if doubt[n] ~= d then return end
		if c then
			stats.controlsPassed = stats.controlsPassed + 1
			speakOn(d, c)
			return lastLook(d)
		end
		if why == "noslot" then return control(d) end
		outage(d)
	end)
end

-- One test in place of a doubted name; one echo ends the doubt (and she speaks there again).
function runStep(d)
	local n = lower(d.name)
	if doubt[n] ~= d then return end
	-- (one free slot: the third test makes its own join, so that its refusal can be seen: B8 v3)
	if d.seq and d.step == #CHK.RETRIES - 1 and isJoined(d.name) and not d.rejoin then
		d.rejoin, d.rejoinAt = true, now()
		return leave(d.name, function() W.After(1, function() runStep(d) end) end)
	end
	d.rejoin = nil
	d.testAt = now()
	testName(d.name, function(ok, why, at)
		if doubt[n] ~= d then return end
		if ok then return well(d) end
		if ok == nil then
			if why == "closed" then return cancelAll() end
			return scheduleTest(d, now() + CHK.RETRIES[1]) -- (the same test again: it never counts as failed)
		end
		d.testAt = at or d.testAt
		-- (the third test's own join: refused, also when the game's rejoin came before the test looked)
		d.lastRefused = (why == "nojoin") or (d.rejoinAt ~= nil and (refusedAt[n] or -1e9) >= d.rejoinAt)
		if d.lastRefused then d.refused[n] = true end
		d.step = d.step + 1
		if d.step >= #CHK.RETRIES then return verdict(d) end
		scheduleTest(d, d.testAt + CHK.RETRIES[d.step + 1])
	end)
end

local LOCK_WHY = { banned = true, password = true, kicked = true, muted = true, out = false }

-- A dead sign for a name of ours (open drivers only). why: "refused" (the game refused a join), "nojoin" (a join that
-- did not take with room), "lost" (a send the game refused), "noecho", "out" (put out of it); "banned", "password",
-- "kicked", "muted" are locks (Mod.lock). A sign within CHK.LOAD_QUIET s of a loading screen is not counted. A sign never
-- makes her leave (B8 v3): the name goes in doubt; with a free slot the control runs at once (she speaks where it
-- echoes), and the name is tested in place after 20, 40 and 80 s. After the third failed test the verdict.
function Mod.sign(name, why)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	if why == "refused" then refusedAt[n] = now() end
	-- (Net.ChannelSlots, when in the build: counts the signs for the netreport; a rider's failed or refused join waits
	-- there, 60 s then 10 minutes, B13: she never tests)
	local CS = slotsMod()
	if CS and type(CS.signGate) == "function" and CS.signGate(name, why) == false then return false end
	if LOCK_WHY[why] then return Mod.lock(name, why) end
	if not W.CHANNEL_CYCLE_ON or not Mod.tester() then return false end
	if deadNow(state(), n) or skipped(n) then return false end
	local t = now()
	if t - loadAt < CHK.LOAD_QUIET then return false end
	if doubt[n] or controlOn[n] then return false end -- (being tested: the same trouble told again)
	stats.signs = stats.signs + 1
	stats.doubts = stats.doubts + 1
	local real = Mod.Name(Mod.indexOf(n)) or name
	local d = { name = real, step = 0, firstAt = t, firstReal = clock(), why = why, testAt = t, passed = {}, refused = {} }
	if why == "nojoin" or why == "refused" or refusedAt[n] then d.refused[n] = true end -- (the game refused it this session)
	doubt[n] = d
	if W.FindLog then W.FindLog.Channel("suspect", n .. " " .. tostring(why)) end
	scheduleTest(d, t + CHK.RETRIES[1])
	local _, count = listed()
	if Mod.limit() - count < 1 then -- (one free slot: the tests first, then the control alone)
		d.seq = true
		return true
	end
	runControl(d, function(c, why2)
		if doubt[n] ~= d then return end
		if c then
			stats.controlsPassed = stats.controlsPassed + 1
			return speakOn(d, c)
		end
		if why2 == "noslot" then d.seq = true return end
		d.control = false -- (the verdict runs it once more)
	end)
	return true
end

-- A lock (B8 v3): anything a player can do to a name (a password, a ban, a kick, a mute, or being put out twice in 10
-- minutes). Skipped CHK.SKIP s at once: left, nothing saved, no test, no strike. She goes to the next usable name, or to
-- the place two voices name when that is above it (the names between are passed). Open drivers only.
function Mod.lock(name, why)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	lockAt[n] = now()
	if not W.CHANNEL_CYCLE_ON or not Mod.tester() then return false end
	if deadNow(state(), n) or skipped(n) then return false end
	skipName(n, "lock")
	stats.locks = stats.locks + 1
	doubt[n] = nil
	controlOn[n] = nil
	if speak and lower(speak) == n then speak = nil end
	if W.FindLog then W.FindLog.Channel("locked", n .. " " .. tostring(why)) end
	local cur, ci = Mod.current()
	local vp = voicePlace()
	if cur and vp and vp > ci and usable(Mod.Name(vp)) then
		for i = ci, vp - 1 do skipName(Mod.Name(i):lower(), "passed") end
		cur = Mod.Name(vp)
	end
	if lower(W.CHANNEL) == n and cur then W.CHANNEL = cur end
	if speak and lower(speak) ~= lower(cur or "") and speak ~= Mod.current() then speak = nil end
	tooManySkipped()
	leaving[n] = true
	leave(name, function()
		leaving[n] = nil
		rejoinLater(3) -- (the next usable name, unless off)
	end)
	return true
end

-- Net.Inbox: a channel notice of ours (B8 v3, locks). kind: the client's notice type; user: true for a
-- CHAT_MSG_CHANNEL_NOTICE_USER notice, which is a lock only when target is this character. Matches kinds, never words.
function Mod.notice(kind, name, user, target)
	if not W.CHANNEL_CYCLE_ON or type(kind) ~= "string" then return false end
	local why = (user and CHK.LOCK_NOTICES.user or CHK.LOCK_NOTICES.notice)[kind]
	if not why then return false end
	if user then
		if type(target) ~= "string" or target == "" or type(W.Key) ~= "function" or type(W.Me) ~= "function" then return false end
		if W.Key(target) ~= W.Key(W.Me()) then return false end
	end
	return Mod.lock(name, why)
end

-- A name of ours is dead for this world (B9 v3): written down with the server's time of its death, left, never joined
-- again; the walk moves on. Reached only from the last look's refused join (or, with one free slot, a third test whose
-- join was refused and a control that passed). A strike only when her own message came back on it in the CHK.ALIVE s
-- before the doubt began; three strikes in 24 h pause channels in this world for 24 h. Open drivers only. Returns true
-- when the name was ours and newly dead.
function Mod.kill(name, why, delay)
	if not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	local s = state()
	if deadNow(s, n) then return false end
	local d = doubt[n]
	local strike = Mod.aliveFor(n, d and d.firstReal or nil)
	s.dead[n] = clock()
	doubt[n] = nil
	controlOn[n] = nil
	if speak and lower(speak) == n then speak = nil end
	if speak and speak == Mod.current() then speak = nil end -- (the name she speaks on is her LIVE now)
	if lower(W.CHANNEL) == n then W.CHANNEL = speak or Mod.current() or W.CHANNEL end
	W.net.chanKills = (W.net.chanKills or 0) + 1
	if W.FindLog then W.FindLog.Channel("killed", n .. " " .. tostring(why) .. (strike and " strike" or " never alive")) end
	if strike then
		s.kills[#s.kills + 1] = clock()
		W.net.chanStrikes = (W.net.chanStrikes or 0) + 1
		if recentKills(s) >= CHK.KILLS_MAX and not pausedNow(s) then
			s.pausedUntil = clock() + CHK.PAUSE
			if W.FindLog then W.FindLog.Channel("paused", tostring(CHK.PAUSE)) end
		end
	end
	if (why == "refused" or why == "nojoin") and BaseMod.fb then BaseMod.fb.pingLost = true end -- (a question sent into it was lost)
	leaving[n] = true
	local function go()
		leave(name, function()
			leaving[n] = nil
			rejoinLater(3) -- (the next name, unless paused)
		end)
	end
	if (delay or 0) > 0 then W.After(delay, go) else go() end
	return true
end

-- The place of a name of this faction's walk (nil: not one of ours).
function Mod.indexOf(name)
	local n = lower(name)
	if not n then return nil end
	for i = 1, 1000 do
		local m = Mod.Name(i)
		if m:lower() == n then return i end
	end
	return nil
end

-- Net.Base: a join of ours did not take CHK.JOIN_GAP-ish s after it was sent. With room in the list (counted) and no
-- limit line from the game in the last CHK.LIMIT_LINE s it is a dead sign at once (B8 v3: the control decides, so a
-- false one costs nothing); at the limit nothing is marked and nothing more is tried.
function Mod.joinFailed(name)
	if not W.CHANNEL_CYCLE_ON then return end
	if Mod.atLimit() or now() - limitLineAt < CHK.LIMIT_LINE then
		stats.noroom = stats.noroom + 1
		if W.FindLog then W.FindLog.Channel("noroom", tostring(name)) end
		return
	end
	Mod.sign(name, "nojoin")
end

-- Net.Base, after every channel send the game took (name: where it went; test: one of B8's tests, which watch their own
-- echo): now and then check that it comes back (a live channel echoes our own message at once; none within
-- CHK.ECHO_WAIT s is a dead sign). Only a send that passed the budget and the game took gets here (a dropped or
-- throttled one never does); open drivers only; never for a name in doubt or under the control.
function Mod.sent(name, test)
	if not W.CHANNEL_CYCLE_ON or test or echo.pending or not Mod.tester() then return end
	name = name or W.CHANNEL
	local n = lower(name)
	if not n or doubt[n] or controlOn[n] then return end
	local t = now()
	if t - echo.checkAt < CHK.ECHO_EVERY then return end
	echo.pending, echo.checkAt = true, t
	W.After(CHK.ECHO_WAIT, function()
		echo.pending = false
		if echoedSince(name, t) or lastThrottle >= t then return end
		if lower(W.CHANNEL) == n and W.OnNetwork() then Mod.sign(name, "noecho") end
	end)
end

local function prune(t)
	local keep = {}
	for _, at in ipairs(sentAt) do
		if t - at < 60 then keep[#keep + 1] = at end
	end
	sentAt = keep
	return #keep
end

-- Whether a D would pass now (Net.Beacons' dirty flag): no hold, no outage rest, room in the minute.
function Mod.room()
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	return t >= holdUntil and t >= rest.untilT and prune(t) < CHK.PER_MIN
end

-- Net.Transport, before every channel send: false = over Wuber's own channel budget, inside a hold or an outage's rest:
-- drop it (whispers never wait for it, and it costs the outbox nothing). kind: the message's kind; an X (closed) always
-- goes, past the budget and past a hold. test: one of B8's tests (name: where it goes): outside the minute's budget, in
-- the tests' own allowance (CHK.TEST_MAX in CHK.TEST_WINDOW s), past an outage's rest, never past a hold (B5 v3). A D
-- dropped here marks her row dirty.
function Mod.mayTransmit(kind, test, name)
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	if kind == "X" then
		prune(t)
		sentAt[#sentAt + 1] = t
		stats.sent = stats.sent + 1
		Mod.dirty = false
		return true
	end
	if test then
		if not testRoom() then
			stats.testsUnsent = stats.testsUnsent + 1
			return false
		end
		testsAt[#testsAt + 1] = t
		stats.testSends = stats.testSends + 1
		local n = lower(name)
		if n then testSentAt[n] = t end
		return true
	end
	local why
	if t < holdUntil then
		why = "capped"
	elseif t < rest.untilT then
		why = "rested"
	elseif prune(t) >= CHK.PER_MIN then
		why = "capped"
	end
	if why then
		stats[why] = stats[why] + 1
		if kind == "D" and Mod.tester() then Mod.dirty = true end
		return false
	end
	sentAt[#sentAt + 1] = t
	stats.sent = stats.sent + 1
	if kind == "D" then Mod.dirty = false end
	return true
end

-- Net.Beacons: her newest D went because the dirty flag asked for it.
function Mod.dirtySent()
	stats.dirtySent = stats.dirtySent + 1
end

-- Net.Transport: the game throttled a channel message (it was dropped): hold every channel send CHK.HOLD s, doubling.
function Mod.throttled()
	local t = now()
	stats.throttled = stats.throttled + 1
	if t - lastThrottle > CHK.HOLD_RESET then hold = CHK.HOLD end
	holdUntil = t + hold
	hold = math.min(hold * 2, CHK.HOLD_MAX)
	lastThrottle = t
end

-- For diagnostics and the netreport (B15 v3): the world, its LIVE and place, the dead names (and the age of the oldest
-- in days), strikes in 24 h, the pause, the budget, and the counters of the test of LIVE. No names of players.
-- Net.ChannelSlots: whether this module holds a name of ours now (in doubt, its control's name, or the name she speaks
-- on meanwhile), so the slots never leave it.
function Mod.holds(name)
	local n = lower(name)
	if not n then return false end
	return doubt[n] ~= nil or controlOn[n] == true or (speak ~= nil and lower(speak) == n)
end

-- Whether her channel D rests after an outage (B8): D field 27 and the table header's place are empty meanwhile (B12).
function Mod.resting()
	return now() < rest.untilT
end

function Mod.status()
	local s = state()
	local cur, i = Mod.current()
	local dead, oldest = {}, nil
	for n, at in pairs(s.dead) do
		dead[#dead + 1] = n
		if type(at) == "number" and (not oldest or at < oldest) then oldest = at end
	end
	table.sort(dead)
	local paused = pausedNow(s)
	local skips = {}
	for _, k in ipairs({ "lock", "silent", "passed" }) do skips[k] = stats.skips[k] or 0 end
	local skippedNow = 0
	for n in pairs(skip) do if skipped(n) then skippedNow = skippedNow + 1 end end
	return {
		on = W.CHANNEL_CYCLE_ON == true, world = Mod.world(),
		name = cur, index = i, joined = W.OnNetwork and W.OnNetwork() or false,
		kills24 = recentKills(s), dead = dead, deadOldestDays = oldest and math.floor((clock() - oldest) / 86400) or nil,
		paused = paused, pausedUntil = paused and s.pausedUntil or nil, off = Mod.off(), none = now() < noneUntil,
		sent = stats.sent, capped = stats.capped, throttled = stats.throttled, signs = stats.signs,
		noroom = stats.noroom, limit = Mod.limit(),
		doubts = stats.doubts, inDoubt = (function() local n = 0 for _ in pairs(doubt) do n = n + 1 end return n end)(),
		controlsPassed = stats.controlsPassed, controlsFailed = stats.controlsFailed, outages = stats.outages,
		locks = stats.locks, dirtySent = stats.dirtySent, rested = stats.rested, tests = stats.tests,
		-- (B15 v3) skips by kind, fast-forwards, last looks, tests that could not be sent, test sends
		skips = skips, skippedNow = skippedNow, fastForwards = stats.fastForwards, looksRefused = stats.looksRefused,
		looksTook = stats.looksTook, silent = stats.silent, testsUnsent = stats.testsUnsent, testSends = stats.testSends,
		live = cur, speaking = W.CHANNEL, resting = now() < rest.untilT, note = s.live,
	}
end
W.ChannelStatus = Mod.status

-- The same as one line: "world=eu-pve|H name=WuberNet #1 joined=yes kills24=0 dead=- paused=no ...".
function Mod.statusLine()
	local st = Mod.status()
	return ("world=%s name=%s #%s joined=%s kills24=%d dead=%s paused=%s capped=%d throttled=%d skipped=%d"):format(
		tostring(st.world), tostring(st.name or "-"), tostring(st.index or "-"), st.joined and "yes" or "no",
		st.kills24, (#st.dead > 0) and table.concat(st.dead, ",") or "-", st.paused and "yes" or "no", st.capped, st.throttled,
		st.skippedNow)
end
W.ChannelStatusLine = Mod.statusLine

-- Tests: forget the session's budget, holds, doubts, skips and joins.
function Mod.reset()
	sentAt, holdUntil, hold, lastThrottle, leaving, doubt, echoS = {}, 0, CHK.HOLD, -1e9, {}, {}, {}
	testsAt, testSentAt, leftAt, held, outAt, refusedAt, lockAt = {}, {}, {}, {}, {}, {}, {}
	loadAt, echo = -1e9, { checkAt = -1e9, pending = false }
	speak, controlOn, rest, Mod.dirty = nil, {}, { untilT = -1e9, wait = CHK.REST }, false
	for k, v in pairs(stats) do stats[k] = type(v) == "table" and {} or 0 end
	skip, noneUntil = {}, -1e9
	limitSeen, limitLineAt = nil, -1e9
end

-- The game's "you can only be in N channels" line, read through the client's own format string (any language): N - 2
-- is Wuber's limit from then on, and a join that fails just after it is no sign. Nothing else in a system line is read.
local function limitPattern(fmt)
	if type(fmt) ~= "string" or not fmt:find("%%d") then return nil end
	local p = fmt:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
	p = p:gsub("%%d", "(%%d+)"):gsub("%%s", ".-")
	return "^" .. p .. "$"
end
W.On("CHAT_MSG_SYSTEM", function(text)
	if not W.CHANNEL_CYCLE_ON or type(text) ~= "string" then return end
	for _, g in ipairs(CHK.LIMIT_GLOBALS) do
		local pat = limitPattern(_G[g])
		local n = pat and tonumber(text:match(pat))
		if n and n > 2 then
			limitSeen, limitLineAt = n - 2, now()
			return
		end
	end
end)
W.On("PLAYER_ENTERING_WORLD", function() loadAt = now() end)
W.On("PLAYER_LOGIN", function() W.Safe("channel name", Mod.sync) end)
