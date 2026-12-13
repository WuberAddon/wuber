-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5; the network spec of 13 Dec 2026, v2: rules B4, B5, B8, B9, B14,
--   A12). Every world (region and realm type, or the realm name when the ruleset is not known, and faction) has its own
--   walk, learned live by every client; nothing found in one world is used in another. Each walk starts with WuberNet (old
--   versions sit there; it is tried like any other name), then names of the faction's own. No central list: Mod.Name(i,
--   faction) is computed. Only an open driver tests her name and writes anything down (a rider never writes a dead name,
--   a strike or a pause). Dead signs: a join that did not take (only once a join of ours has taken this session: before
--   that the client tries up to three names further, 4 s apart, and when none joins it stops joining for the session and
--   marks nothing), a send the game refuses, no echo of her own message within CHK.ECHO_WAIT s of a send inside the
--   budget. No sign counts within CHK.LOAD_QUIET s of a loading screen. Never read: the game's disabled flag, the "not
--   permitted in this channel" line. A sign never makes her leave: the name is in doubt and tested in place after 20, 40
--   and 80 s (joined if it is not, her unchanged D, its echo); one echo ends the doubt. The verdict after the third failed
--   test: the control (her D on the next name, which leaves LIVE with one name at a time) came back: the name is dead;
--   it did not: an outage, nothing dead, her channel D rests CHK.REST s (doubling to CHK.REST_MAX), then LIVE and the
--   control are tested again. A name never alive for her (dead on arrival), with a free slot: she speaks on the next name
--   at once and the doubted one is tested beside it. A ban or a password is a lock: the name is skipped this session, no
--   strike; three locks: no channel this session. An outage while two drivers name a place above hers (Net.ChannelSlots,
--   when present) is a step up instead (6 a session). A dead name is never joined again in that world. A strike is a
--   dead name on which her own message came back in the CHK.ALIVE s before the doubt began. The pause: CHK.KILLS_MAX
--   strikes in one world within 24 h: no Wuber channel in that world for CHK.PAUSE s from the third strike, then
--   channels resume by themselves (whispers carry everything meanwhile). Own budget: at most CHK.PER_MIN channel
--   messages in a rolling minute on all her names, tests included; her X (closed) always goes, past the budget and a
--   hold; after a throttle every other channel send is held CHK.HOLD s, doubling up to CHK.HOLD_MAX. A dropped message
--   never waits in front of a whisper and costs the outbox nothing; a dropped D marks her row dirty (Net.Beacons sends
--   her newest D once room comes). Nothing is ever said in chat.
-- API: W.ChannelStatus, W.ChannelStatusLine (diagnostics), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.world, Mod.current, Mod.nextAfter, Mod.off,
--   Mod.mayJoin, Mod.atLimit, Mod.limit, Mod.sync, Mod.tester, Mod.sign, Mod.lock, Mod.kill, Mod.heard, Mod.echoed,
--   Mod.aliveFor, Mod.joined, Mod.joinFailed, Mod.sent, Mod.room, Mod.mayTransmit, Mod.dirty, Mod.dirtySent,
--   Mod.throttled, Mod.status, Mod.reset (tests)
-- Uses: Core.Base, Net.Base (now, fb, resetJoinTry)
-- Later: Net.FindLog (W.FindLog.Channel: find log lines "suspect", "well", "control", "outage", "catchup", "locked",
--   "killed", "paused", "noroom"), Drive.Core (W.Drive.IsOpen, read at run time), Net.Beacons (W.ChannelTestD),
--   Net.Transport (W.SendChannelOn), Net.ChannelSlots (namedAbove, only when that module is in the build)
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
	KILL_WINDOW = 86400,  -- s (24 h, real time)
	PAUSE = 86400,        -- s the pause lasts from the third strike (real time); then channels resume by themselves
	ALIVE = 600,          -- s: a name on which her own message came back this recently was alive for this client
	JOIN_TRIES = 3,       -- names further tried, JOIN_GAP s apart, while no join of ours has taken this session
	JOIN_GAP = 4,         -- s
	RETRIES = { 20, 40, 80 }, -- s from the sign to the first test in place, then between the tests (B8 v2)
	LOAD_QUIET = 30,      -- s after a loading screen in which no dead sign counts
	REST = 300,           -- s an outage rests her channel D...
	REST_MAX = 1800,      -- ...doubling up to this
	LOCKS_MAX = 3,        -- locked names (a ban, a password) in a session after which no name is joined this session
	CATCHUP_MAX = 6,      -- steps up a session while catching up (an outage with two drivers naming a place above hers)
	ROOM_WAIT = 5,        -- s a test waits for room in the budget...
	ROOM_TRIES = 12,      -- ...this many times at most
	ECHO_WAIT = 10,       -- s our own channel message has to come back in
	ECHO_EVERY = 60,      -- s between two echo checks at most
	LIMIT_SPARE = 18,     -- joined channels at which Wuber joins nothing more (the game's limit is 20, measured on EU only)
	-- The game's own "you can only be in N channels" line: its GlobalStrings name(s); the client's format string is
	-- matched (any language), never English words. When seen, N - 2 replaces LIMIT_SPARE.
	LIMIT_GLOBALS = { "ERR_TOO_MANY_CHAT_CHANNELS" },
	PER_MIN = 6,          -- channel messages in any rolling minute at most
	HOLD = 60,            -- s every channel send is held after the game throttled one...
	HOLD_MAX = 900,       -- ...doubling up to this
	HOLD_RESET = 900,     -- s without a throttle that start the hold at HOLD again
}
Mod.CHK = CHK

local BaseMod = W.Mod("Net.Base")
local now = BaseMod.now -- (Net.Base loads first)

local function clock() -- real time, for the 24 h window across sessions
	if type(time) ~= "function" then return 0 end
	local ok, t = pcall(time)
	return ok and tonumber(t) or 0
end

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

-- The saved state of one world (account-wide): dead = { [lower name] = when }, kills = { when, ... } (strikes, real times),
-- heard = { [lower name] = when anybody's message was last heard on it }, echoed = { [lower name] = when her own came
-- back there } (real times), pausedUntil = real time the pause ends.
local function state(world)
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return { dead = {}, kills = {} } end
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

-- The current name of this world, her LIVE (the first one not dead, nor locked or passed this session) and its place.
local session -- (below)
function Mod.current()
	local s = state()
	for i = 1, 1000 do
		local n = Mod.Name(i)
		local k = n:lower()
		if not (s.dead[k] or session.skip[k] or session.passed[k]) then return n, i end
	end
	return nil
end

-- Whether channels are paused in this world (three strikes in 24 h; for 24 h). Paused means whispers only.
function Mod.off()
	if not W.CHANNEL_CYCLE_ON then return false end
	return pausedNow(state())
end

-- Whether this client tests its name and writes signs, dead names, strikes and pauses: an open driver only. A rider
-- cannot test a name (she never sends), so she never judges one.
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

local limitSeen -- N - 2 once the game's own "you can only be in N channels" line was seen this session

-- How many channels Wuber lets this character be in before it joins nothing more.
function Mod.limit() return limitSeen or CHK.LIMIT_SPARE end

-- Whether this character is at Wuber's own limit of joined channels (no join is tried then; a failed join is no sign).
function Mod.atLimit()
	local _, n = listed()
	return n >= Mod.limit()
end

local stats = { throttled = 0, capped = 0, sent = 0, signs = 0, noroom = 0, doubts = 0, controlsPassed = 0,
	controlsFailed = 0, outages = 0, catchups = 0, locks = 0, dirtySent = 0, rested = 0, tests = 0 }
local sentAt, holdUntil, hold, lastThrottle = {}, 0, CHK.HOLD, -1e9
local leaving = {}
-- A name in doubt (B8): { name, step = tests failed so far, firstAt (session time), firstReal (real time: the strike
-- looks at the 10 minutes before it), why, beside = she speaks on another name meanwhile, testAt }
local doubt = {}
local echoS = {}         -- [lower name] = session time her own message last came back there
local loadAt = -1e9      -- the last loading screen
local echo = { checkAt = -1e9, pending = false }
local speak              -- the name she speaks on while it is not her LIVE (the control, a name tested beside it)
local controlOn          -- [lower name] the control runs on (no sign there counts: the control's own result decides)
local rest = { untilT = -1e9, wait = CHK.REST } -- an outage: no D on a channel until untilT; the next rest twice as long
-- The session's joins: took = a join of ours has taken (the character has room); tried = names tried further while none
-- has; failed = the first name whose join did not take before any took; stopped = none joined, or three locks: no join
-- this session; skip = locked names (a ban, a password), passed = names passed while catching up (both this session only,
-- never saved); locks, steps: how many of each this session.
session = { took = false, tried = 0, failed = nil, stopped = false, skip = {}, passed = {}, locks = 0, steps = 0 }
Mod.dirty = false        -- a D of hers was dropped (budget, hold, rest): Net.Beacons sends her newest D once room comes

local function leave(name, after)
	if type(LeaveChannelByName) ~= "function" then if after then after() end return end
	local function go()
		if type(W.InCombat) == "function" and W.InCombat() then
			W.After(5, go)
			return
		end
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

-- Joins a name that is not W.CHANNEL (a name tested beside the one she speaks on): only with a free slot, after the
-- game's channels, hidden like ours. Returns false when there is no room for it.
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

-- The name after name in this faction's walk that is not dead, locked or passed.
local function usable(n, s)
	n = n:lower()
	return not (s.dead[n] or session.skip[n] or session.passed[n])
end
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

-- Every doubt, control and beside name forgotten (she closed, the world paused): nothing is marked.
local function cancelAll()
	doubt, speak, controlOn = {}, nil, nil
end

-- Whether W.CheckChannel may join now: not after a session in which no name would join or three names were locked, not
-- at the channel limit.
function Mod.mayJoin()
	if session.stopped then return false end
	return not Mod.atLimit()
end

-- Keeps W.CHANNEL on the name she speaks on (her LIVE, or the control's name) and the game's list clean: a dead,
-- locked or passed name of this world still listed (the game rejoins a character's channels at login) is left; while
-- paused, every name of ours is left. Changes W.CHANNEL only while this client is not in it. Called before every look
-- at the channel (W.CheckChannel) and at login.
function Mod.sync()
	if not W.CHANNEL_CYCLE_ON then return end
	local s = state()
	local list = listed()
	local off = Mod.off()
	if off then cancelAll() end
	for name in pairs(list) do
		if Mod.isName(name) and (s.dead[name] or session.skip[name] or session.passed[name] or off) and not leaving[name] then
			leaving[name] = true
			leave(name, function() leaving[name] = nil end)
		end
	end
	if session.tried > 0 and not session.took then return end -- (trying names further: Mod.joinFailed moves W.CHANNEL)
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
function Mod.echoed(name)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	local s = state()
	s.heard[n], s.echoed[n] = clock(), clock()
	echoS[n] = now()
end

-- Whether a name was alive for this client at real time t (default now): her own message came back on it within
-- CHK.ALIVE s before t. Anybody else's message never counts (B14 v2).
function Mod.aliveFor(name, t)
	local n = lower(name)
	local at = n and tonumber(state().echoed[n])
	if not at then return false end
	t = t or clock()
	return at <= t and t - at <= CHK.ALIVE
end

-- A name of ours is dead for this world: written down, left, never joined again; the walk moves on. A strike only when
-- her own message came back on it in the CHK.ALIVE s before the doubt began; three strikes in 24 h pause channels in
-- this world for 24 h. Open drivers only; from B8's verdict (every test failed and the control passed). Returns true
-- when the name was ours and newly dead.
function Mod.kill(name, why, delay)
	if not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	local s = state()
	if s.dead[n] then return false end
	local d = doubt[n]
	local strike = Mod.aliveFor(n, d and d.firstReal or nil)
	s.dead[n] = clock()
	doubt[n] = nil
	if controlOn == n then controlOn = nil end
	if speak and lower(speak) == n then speak = nil end
	if speak and speak == Mod.current() then speak = nil end -- (the name she speaks on is her LIVE now)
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
	if why == "refused" and BaseMod.fb then BaseMod.fb.pingLost = true end -- (the question sent into it was lost)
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

-- A ban or a password on a name (B8 v2, locks): a player's lock, not a kill. The name is skipped for this session at
-- once (left, nothing written, no strike); after CHK.LOCKS_MAX locked names in a session no name is joined any more this
-- session (whispers carry everything).
function Mod.lock(name, why)
	if not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) or session.skip[n] or state().dead[n] then return false end
	session.skip[n] = true
	session.locks = session.locks + 1
	stats.locks = stats.locks + 1
	doubt[n] = nil
	if controlOn == n then controlOn = nil end
	if speak and lower(speak) == n then speak = nil end
	if session.locks >= CHK.LOCKS_MAX then session.stopped = true end
	if W.FindLog then W.FindLog.Channel("locked", n .. " " .. tostring(why) .. " " .. session.locks) end
	leaving[n] = true
	leave(name, function()
		leaving[n] = nil
		rejoinLater(3) -- (the next name, unless three are locked)
	end)
	return true
end

-- Net.ChannelSlots, when it is in this build (the channel power branch): how many drivers named a place above hers. (The
-- name is held in a variable: tools/check.lua rightly refuses a W.Mod of a module this build's TOC lacks, and this one is
-- only read once W.modules says it loaded.)
local SLOTS = "Net.ChannelSlots"
local function namedAbove(place)
	if type(W.modules) ~= "table" or not W.modules[SLOTS] then return 0 end
	local CS = W.Mod(SLOTS)
	if type(CS.namedAbove) ~= "function" then return 0 end
	local ok, n = pcall(CS.namedAbove, place)
	return ok and tonumber(n) or 0
end

-- One test of a name: joined if it is not (W.CHANNEL through W.CheckChannel; another name only with a free slot), her
-- unchanged D sent there inside the budget, and its echo looked for CHK.ECHO_WAIT s. back(true) on the echo, back(false)
-- when none came (or the join did not take), back(nil, why) when the test could not run: "closed" (she is no longer an
-- open driver, or channels are paused), "noslot" (no free slot to join it), "room" (no room in the budget for a while,
-- no D to send, or the game throttled the test).
local function testName(name, back, tries)
	tries = tries or 0
	if not Mod.tester() or Mod.off() then return back(nil, "closed") end
	if not isJoined(name) then
		if tries > 0 then return back(false) end -- (the join did not take)
		if lower(name) == lower(W.CHANNEL) then
			if not Mod.mayJoin() then return back(nil, "noslot") end
			if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
			W.CheckChannel(true)
		elseif not joinName(name) then
			return back(nil, "noslot")
		end
		W.After(CHK.JOIN_GAP, function() testName(name, back, 1) end)
		return
	end
	if not Mod.room() then
		if tries >= CHK.ROOM_TRIES then return back(nil, "room") end
		W.After(CHK.ROOM_WAIT, function() testName(name, back, math.max(tries, 1) + 1) end)
		return
	end
	local t = now()
	stats.tests = stats.tests + 1
	if not (type(W.ChannelTestD) == "function" and W.ChannelTestD(name)) then return back(nil, "room") end
	W.After(CHK.ECHO_WAIT, function()
		if echoedSince(name, t) then return back(true) end
		if lastThrottle >= t then return back(nil, "room") end -- (the game dropped it: no answer either way)
		back(false)
	end)
end

local verdict, runStep

-- Schedules the next test of a doubt at session time at (at least a second from now).
local function scheduleTest(d, at)
	W.After(math.max(1, at - now()), function() runStep(d) end)
end

-- Back to her LIVE: the name she spoke on meanwhile is left (one name at a time), W.CHANNEL is the doubted name again.
local function backTo(d)
	local here = W.CHANNEL
	speak = nil
	W.CHANNEL = d.name
	if here and lower(here) ~= lower(d.name) and Mod.isName(here) and isJoined(here) then leave(here) end
	W.After(1, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- Catching up (B8 v2): an outage while two or more drivers named a place above hers: the doubted name is passed for this
-- session (never written dead), she steps one name up and tests it; a failed test there is a sign like any other.
local function catchUp(d)
	local n = lower(d.name)
	session.steps = session.steps + 1
	session.passed[n] = true
	stats.catchups = stats.catchups + 1
	doubt[n], speak, controlOn = nil, nil, nil
	if W.FindLog then W.FindLog.Channel("catchup", n .. " " .. session.steps) end
	local up = Mod.current()
	local here = W.CHANNEL
	if isJoined(d.name) then leave(d.name) end
	if up and here ~= up then
		if here and lower(here) ~= n and Mod.isName(here) and isJoined(here) then leave(here) end
		W.CHANNEL = up
	end
	if not up then return end
	W.After(1, function()
		testName(up, function(ok)
			if ok == false then Mod.sign(up, "noecho") end
		end)
	end)
end

-- An outage (B8 v2): the doubted name and the control both failed. Nothing is dead, no strike; her channel D rests
-- CHK.REST s (doubling up to CHK.REST_MAX), she is back on her LIVE, and after the rest LIVE is tested once more and
-- then the control runs again. Two drivers naming a place above hers turn it into a step up (catchUp).
local function outage(d)
	local n = lower(d.name)
	stats.outages = stats.outages + 1
	controlOn = nil
	if session.steps < CHK.CATCHUP_MAX and namedAbove(Mod.indexOf(d.name) or 0) >= 2 then return catchUp(d) end
	rest.untilT = now() + rest.wait
	if W.FindLog then W.FindLog.Channel("outage", n .. " " .. rest.wait) end
	rest.wait = math.min(rest.wait * 2, CHK.REST_MAX)
	d.step, d.beside = #CHK.RETRIES - 1, false
	backTo(d)
	d.testAt = rest.untilT - CHK.RETRIES[#CHK.RETRIES]
	scheduleTest(d, rest.untilT)
end

-- The control with one name at a time (B8 v2, one free slot, and every case in this build): after the retries she leaves
-- her LIVE, joins the next name and sends her D there. Its echo: the old name is dead. None: an outage, back to LIVE.
local function control(d)
	local n = lower(d.name)
	local nx = Mod.nextAfter(d.name)
	if not nx then return outage(d) end
	controlOn = lower(nx)
	if W.FindLog then W.FindLog.Channel("control", n .. " " .. nx) end
	leave(d.name, function()
		speak, W.CHANNEL = nx, nx
		W.After(1, function()
			if doubt[n] ~= d then return end
			W.CheckChannel(false)
			testName(nx, function(ok, why)
				if doubt[n] ~= d then return end
				if ok then
					stats.controlsPassed = stats.controlsPassed + 1
					controlOn = nil
					-- one last look at the old name beside the control's (with a free slot): an outage that ended
					-- between the third test and the control is no kill
					testName(d.name, function(again, why2)
						if doubt[n] ~= d then return end
						if again then
							doubt[n] = nil
							rest.wait = CHK.REST
							if W.FindLog then W.FindLog.Channel("well", n) end
							return backTo(d)
						end
						if again == nil and why2 == "closed" then return cancelAll() end
						Mod.kill(d.name, d.why)
					end)
				elseif why == "closed" then
					cancelAll()
				else
					stats.controlsFailed = stats.controlsFailed + 1
					outage(d)
				end
			end)
		end)
	end)
end

-- After the third failed test: the name dies when the control passed (beside: her own message came back on the name she
-- speaks on since the doubt began), else it is an outage; with one name at a time the control runs now.
function verdict(d)
	local n = lower(d.name)
	if not Mod.tester() or Mod.off() then return cancelAll() end -- (she closed: nothing is marked)
	if d.beside then
		local here = W.CHANNEL
		if here and lower(here) ~= n and echoedSince(here, d.firstAt) then
			stats.controlsPassed = stats.controlsPassed + 1
			Mod.kill(d.name, d.why)
		else
			stats.controlsFailed = stats.controlsFailed + 1
			outage(d)
		end
		return
	end
	control(d)
end

-- One test in place of a doubted name; one echo ends the doubt (and she speaks there again).
function runStep(d)
	local n = lower(d.name)
	if doubt[n] ~= d then return end
	d.testAt = now()
	testName(d.name, function(ok, why)
		if doubt[n] ~= d then return end
		if ok then
			doubt[n] = nil
			rest.wait = CHK.REST
			if W.FindLog then W.FindLog.Channel("well", n) end
			if d.beside or lower(W.CHANNEL) ~= n then backTo(d) end
			return
		end
		if ok == nil then
			if why == "closed" then return cancelAll() end
			if why == "noslot" and d.beside then -- (nothing is marked: the name is tried first at the next login)
				doubt[n] = nil
				return
			end
			return scheduleTest(d, now() + CHK.RETRIES[1]) -- (the same test again)
		end
		d.step = d.step + 1
		if d.step >= #CHK.RETRIES then return verdict(d) end
		scheduleTest(d, d.testAt + CHK.RETRIES[d.step + 1])
	end)
end

-- A dead sign for a name of ours (open drivers only). why: "refused", "nojoin", "lost", "noecho"; "banned" and
-- "password" are locks (Mod.lock). A sign within CHK.LOAD_QUIET s of a loading screen is not counted. A sign never
-- makes her leave (B8 v2): the name goes in doubt and is tested in place after 20, 40 and 80 s (joined if it is not,
-- her unchanged D, its echo); one echo ends the doubt. After the third failed test the verdict: dead only when the
-- control passed. A name that was never alive for her (dead on arrival) with a free slot for a second name: the control
-- runs at once, she speaks on the next name and the doubted one is tested beside it.
function Mod.sign(name, why)
	if not W.CHANNEL_CYCLE_ON or not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	if state().dead[n] or session.skip[n] or session.passed[n] then return false end
	if why == "banned" or why == "password" then return Mod.lock(name, why) end
	local t = now()
	if t - loadAt < CHK.LOAD_QUIET then return false end
	if doubt[n] or controlOn == n then return false end -- (being tested: the same trouble told again)
	stats.signs = stats.signs + 1
	stats.doubts = stats.doubts + 1
	local real = Mod.Name(Mod.indexOf(n)) or name
	local d = { name = real, step = 0, firstAt = t, firstReal = clock(), why = why, testAt = t }
	doubt[n] = d
	if W.FindLog then W.FindLog.Channel("suspect", n .. " " .. tostring(why)) end
	local here = lower(W.CHANNEL) == n
	if here and not Mod.aliveFor(n, d.firstReal) then
		local _, count = listed()
		local need = isJoined(real) and 1 or 2
		local nx = Mod.nextAfter(real)
		if nx and Mod.limit() - count >= need then -- (dead on arrival: no stall)
			d.beside = true
			speak, W.CHANNEL = nx, nx
			W.After(0.5, function()
				W.CheckChannel(false)
				if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
				W.CheckChannel(true)
			end)
		end
	elseif not here then
		d.beside = true
	end
	scheduleTest(d, t + CHK.RETRIES[1])
	return true
end

-- Net.Base: a join of ours took (W.CHANNEL is joined). The first one of the session proves the character has room: a
-- name whose join did not take before it is now in doubt and tested beside the one that joined (B8 v2: she speaks where
-- the join took and never goes back to leave it).
function Mod.joined()
	if not W.CHANNEL_CYCLE_ON or session.took then return end
	session.took = true
	local failed = session.failed
	session.tried, session.failed = 0, nil
	if not failed or failed == lower(W.CHANNEL) or not Mod.tester() then return end
	if state().dead[failed] or doubt[failed] then return end
	local t = now() -- (no loading-screen quiet here: the first test is 20 s away, and the verdict needs three)
	stats.signs = stats.signs + 1
	stats.doubts = stats.doubts + 1
	local d = { name = Mod.Name(Mod.indexOf(failed)) or failed, step = 0, firstAt = t, firstReal = clock(), why = "nojoin",
		beside = true, testAt = t }
	doubt[failed] = d
	speak = W.CHANNEL
	if W.FindLog then W.FindLog.Channel("suspect", failed .. " nojoin beside") end
	scheduleTest(d, t + CHK.RETRIES[1])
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

-- Net.Base: a join of ours did not take CHK.JOIN_GAP-ish s after it was sent. Once a join has taken this session it is a
-- dead sign (open drivers); before that nothing is marked: the next name of the walk is tried after CHK.JOIN_GAP s, up
-- to CHK.JOIN_TRIES names further, and when none joins the client stops joining for the session (a full channel list,
-- or a limit lower than the one counted, reads the same as a dead name: it must kill nothing).
function Mod.joinFailed(name)
	if not W.CHANNEL_CYCLE_ON then return end
	if session.took then
		Mod.sign(name, "nojoin")
		return
	end
	session.failed = session.failed or lower(name)
	stats.noroom = stats.noroom + 1
	if session.tried >= CHK.JOIN_TRIES then
		session.stopped = true
		session.tried = 0
		local first = session.failed
		session.failed = nil
		W.CHANNEL = (first and Mod.Name(Mod.indexOf(first))) or Mod.current() or W.CHANNEL
		if W.FindLog then W.FindLog.Channel("noroom", "stopped") end
		return
	end
	session.tried = session.tried + 1
	local nx = Mod.nextAfter(name)
	if nx then W.CHANNEL = nx end
	if W.FindLog then W.FindLog.Channel("noroom", W.CHANNEL) end
	W.After(CHK.JOIN_GAP, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- Net.Base, after every channel send the game took (name: where it went; test: one of B8's tests, which watch their own
-- echo): now and then check that it comes back (a live channel echoes our own message at once; none within
-- CHK.ECHO_WAIT s is a dead sign). Only a send that passed the budget and the game took gets here (a dropped or
-- throttled one never does); open drivers only; never for a name in doubt or under the control.
function Mod.sent(name, test)
	if not W.CHANNEL_CYCLE_ON or test or echo.pending or not Mod.tester() then return end
	name = name or W.CHANNEL
	local n = lower(name)
	if not n or doubt[n] or controlOn == n then return end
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

-- Whether a D would pass now (Net.Beacons' dirty flag, B8's tests): no hold, no outage rest, room in the minute.
function Mod.room()
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	return t >= holdUntil and t >= rest.untilT and prune(t) < CHK.PER_MIN
end

-- Net.Transport, before every channel send: false = over Wuber's own channel budget, inside a hold or an outage's rest:
-- drop it (whispers never wait for it, and it costs the outbox nothing). kind: the message's kind; an X (closed) always
-- goes, past the budget and past a hold. test: one of B8's tests (it passes an outage's rest, never the budget). Every
-- send on any of her names counts in the minute's budget, tests included. A D dropped here marks her row dirty.
function Mod.mayTransmit(kind, test)
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	if kind == "X" then
		prune(t)
		sentAt[#sentAt + 1] = t
		stats.sent = stats.sent + 1
		Mod.dirty = false
		return true
	end
	local why
	if t < holdUntil then
		why = "capped"
	elseif not test and t < rest.untilT then
		why = "rested"
	elseif prune(t) >= CHK.PER_MIN then
		why = "capped"
	end
	if why then
		stats[why] = stats[why] + 1
		if kind == "D" and not test then Mod.dirty = true end
		return false
	end
	sentAt[#sentAt + 1] = t
	stats.sent = stats.sent + 1
	if kind == "D" and not test then Mod.dirty = false end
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

-- For diagnostics: the world, its current name and place, the dead names, strikes in 24 h, the pause, the budget.
function Mod.status()
	local s = state()
	local cur, i = Mod.current()
	local dead = {}
	for n in pairs(s.dead) do dead[#dead + 1] = n end
	table.sort(dead)
	local paused = pausedNow(s)
	return {
		on = W.CHANNEL_CYCLE_ON == true, world = Mod.world(),
		name = cur, index = i, joined = W.OnNetwork and W.OnNetwork() or false,
		kills24 = recentKills(s), dead = dead,
		paused = paused, pausedUntil = paused and s.pausedUntil or nil, off = Mod.off(),
		sent = stats.sent, capped = stats.capped, throttled = stats.throttled, signs = stats.signs,
		noroom = stats.noroom, stopped = session.stopped, limit = Mod.limit(),
		-- (B8 v2, B15 v2) the test of LIVE and what it found
		doubts = stats.doubts, inDoubt = (function() local n = 0 for _ in pairs(doubt) do n = n + 1 end return n end)(),
		controlsPassed = stats.controlsPassed, controlsFailed = stats.controlsFailed, outages = stats.outages,
		catchups = stats.catchups, locks = stats.locks, dirtySent = stats.dirtySent, rested = stats.rested,
		tests = stats.tests, live = cur, speaking = W.CHANNEL, resting = now() < rest.untilT,
	}
end
W.ChannelStatus = Mod.status

-- The same as one line: "world=eu-pve|H name=WuberNet #1 joined=yes kills24=0 dead=- paused=no ...".
function Mod.statusLine()
	local st = Mod.status()
	return ("world=%s name=%s #%s joined=%s kills24=%d dead=%s paused=%s capped=%d throttled=%d"):format(
		tostring(st.world), tostring(st.name or "-"), tostring(st.index or "-"), st.joined and "yes" or "no",
		st.kills24, (#st.dead > 0) and table.concat(st.dead, ",") or "-", st.paused and "yes" or "no", st.capped, st.throttled)
end
W.ChannelStatusLine = Mod.statusLine

-- Tests: forget the session's budget, holds, doubts, locks and joins.
function Mod.reset()
	sentAt, holdUntil, hold, lastThrottle, leaving, doubt, echoS = {}, 0, CHK.HOLD, -1e9, {}, {}, {}
	loadAt, echo = -1e9, { checkAt = -1e9, pending = false }
	speak, controlOn, rest, Mod.dirty = nil, nil, { untilT = -1e9, wait = CHK.REST }, false
	for k in pairs(stats) do stats[k] = 0 end
	session = { took = false, tried = 0, failed = nil, stopped = false, skip = {}, passed = {}, locks = 0, steps = 0 }
	limitSeen = nil
end

-- The game's "you can only be in N channels" line, read through the client's own format string (any language): N - 2
-- is Wuber's limit from then on. Nothing else in a system line is read.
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
		if n and n > 2 then limitSeen = n - 2 return end
	end
end)
W.On("PLAYER_ENTERING_WORLD", function() loadAt = now() end)
W.On("PLAYER_LOGIN", function() W.Safe("channel name", Mod.sync) end)
