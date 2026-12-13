-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5; the network spec of 13 Dec 2026, rules B4, B5, B8, B9, B14). Every
--   world (region and realm type, or the realm name when the ruleset is not known, and faction) has its own walk, learned
--   live by every client; nothing found in one world is used in another. Each walk starts with WuberNet (old versions sit
--   there; it is tried like any other name), then names of the faction's own. No central list: Mod.Name(i, faction) is
--   computed. Only an open driver tests her name and writes anything down (a rider never writes a dead name, a strike or a
--   pause). Dead signs: a join that did not take (only once a join of ours has taken this session: before that the client
--   tries up to three names further, 4 s apart, and when none joins it stops joining for the session and marks nothing),
--   a send the game refuses, no echo of her own message within CHK.ECHO_WAIT s of a send inside the budget. After a sign
--   the same name is tried again after CHK.RETRIES (20, 40, 80 s); a sign after the last retry makes it dead. No sign
--   counts within CHK.LOAD_QUIET s of a loading screen; a password or a ban is dead at once. Never read: the game's
--   disabled flag, the "not permitted in this channel" line. A dead name is never joined again in that world. A strike is
--   a dead name that was alive for this client (joined, and a message heard on it within CHK.ALIVE s); a name never alive
--   is passed with no strike. The pause: CHK.KILLS_MAX strikes in one world within 24 h: no Wuber channel in that world for
--   CHK.PAUSE s from the third strike, then channels resume by themselves (whispers carry everything meanwhile). Own budget:
--   at most CHK.PER_MIN channel messages in a rolling minute, her X (closed) always let through; after a throttle every
--   channel send is held CHK.HOLD s, doubling up to CHK.HOLD_MAX. A dropped message never waits in front of a whisper.
--   Nothing is ever said in chat.
-- API: W.ChannelStatus, W.ChannelStatusLine (diagnostics), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.world, Mod.current, Mod.off, Mod.mayJoin,
--   Mod.waiting (Net.ChannelSlots, which gives liveFrom and signGate), Mod.atLimit, Mod.sync, Mod.tester, Mod.sign, Mod.kill, Mod.heard, Mod.aliveFor, Mod.joined, Mod.joinFailed, Mod.sent,
--   Mod.mayTransmit, Mod.throttled, Mod.status, Mod.reset (tests)
-- Uses: Core.Base, Net.Base (now, fb, resetJoinTry)
-- Later: Net.FindLog (W.FindLog.Channel: find log lines "suspect", "killed", "paused", "noroom"), Drive.Core (W.Drive.IsOpen, read at run time)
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
	ALIVE = 600,          -- s: a name on which a message was heard this recently was alive for this client
	JOIN_TRIES = 3,       -- names further tried, JOIN_GAP s apart, while no join of ours has taken this session
	JOIN_GAP = 4,         -- s
	RETRIES = { 20, 40, 80 }, -- s before the same name is tried again after a dead sign; a sign after the last = dead
	LOAD_QUIET = 30,      -- s after a loading screen in which no dead sign counts
	CLEAR_AFTER = 300,    -- s after a retry with no new sign: the name is well again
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
-- heard = { [lower name] = when a message was last heard on it } (real times), pausedUntil = real time the pause ends.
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

-- The current name of this world (the first one not dead) and its place.
function Mod.current()
	local s = state()
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5: a driver starts at her saved or two-driver name, a rider at her drivers')
	local from = slots.liveFrom and slots.liveFrom() or 1
	for i = from, 1000 do
		local n = Mod.Name(i)
		if not s.dead[n:lower()] then return n, i end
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

local stats = { throttled = 0, capped = 0, sent = 0, signs = 0, noroom = 0 }
local sentAt, holdUntil, hold, lastThrottle = {}, 0, CHK.HOLD, -1e9
local leaving = {}
local suspect = {}       -- [lower name] = { step, wait, waitUntil, lastSign, firstReal }
local loadAt = -1e9      -- the last loading screen
local echo = { checkAt = -1e9, pending = false }
-- The session's joins: took = a join of ours has taken (the character has room); tried = names tried further while none
-- has; failed = the first name whose join did not take before any took; stopped = none joined: no join this session.
local session = { took = false, tried = 0, failed = nil, stopped = false }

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

-- Whether W.CheckChannel may join now: not while a dead sign's retry wait runs, not after a session in which no name
-- would join, not at the channel limit.
function Mod.mayJoin()
	if session.stopped then return false end
	local sp = suspect[lower(W.CHANNEL) or ""]
	if sp and now() < sp.waitUntil then return false end
	return not Mod.atLimit()
end

-- Whether a name's retry wait runs (Net.ChannelSlots does not join it before).
function Mod.waiting(name)
	local sp = suspect[lower(name) or ""]
	return (sp and now() < sp.waitUntil) and true or false
end

-- Keeps W.CHANNEL on this world's current name and the game's list clean: a dead name of this world still listed (the
-- game rejoins a character's channels at login) is left; while paused, every name of ours is left. Changes W.CHANNEL
-- only while this client is not in it. Called before every look at the channel (W.CheckChannel) and at login.
function Mod.sync()
	if not W.CHANNEL_CYCLE_ON then return end
	local s = state()
	local list = listed()
	local off = Mod.off()
	for name in pairs(list) do
		if Mod.isName(name) and (s.dead[name] or off) and not leaving[name] then
			leaving[name] = true
			leave(name, function() leaving[name] = nil end)
		end
	end
	if session.tried > 0 and not session.took then return end -- (trying names further: Mod.joinFailed moves W.CHANNEL)
	local cur = Mod.current()
	if cur and W.CHANNEL ~= cur and not list[lower(W.CHANNEL) or ""] then W.CHANNEL = cur end
end

-- Net.Inbox: a message (anybody's, or our own echo) heard on one of our names: the name is alive for this client.
function Mod.heard(name)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	state().heard[n] = clock()
end

-- Whether a name was alive for this client at real time t (default now): a message heard on it within CHK.ALIVE s.
function Mod.aliveFor(name, t)
	local n = lower(name)
	local at = n and tonumber(state().heard[n])
	if not at then return false end
	return (t or clock()) - at <= CHK.ALIVE
end

-- A name of ours is dead for this world: written down, left, never joined again; the walk moves on. A strike only when
-- the name was alive for this client when the trouble began; three strikes in 24 h pause channels in this world for 24 h.
-- Open drivers only. Returns true when the name was ours and newly dead.
function Mod.kill(name, why, delay)
	if not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	local s = state()
	if s.dead[n] then return false end
	local sp = suspect[n]
	local strike = Mod.aliveFor(n, sp and sp.firstReal or nil) or Mod.aliveFor(n)
	s.dead[n] = clock()
	suspect[n] = nil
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

-- A dead sign for a name of ours (open drivers only). why: "refused", "nojoin", "lost", "noecho" (retried first),
-- "banned", "password" (dead at once). A sign within CHK.LOAD_QUIET s of a loading screen is not counted (the game
-- refuses for a moment there; the sign comes again if the name is really dead). Otherwise the name is left and tried
-- again after 20 s, then 40, then 80; a sign after the last retry kills it.
function Mod.sign(name, why)
	if not W.CHANNEL_CYCLE_ON then return false end
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5: counts signs; a rider's failed join only skips the name this session)
	if slots.signGate and not slots.signGate(name, why) then return false end
	if not Mod.tester() then return false end
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	if state().dead[n] then return false end
	stats.signs = stats.signs + 1
	if why == "banned" or why == "password" then return Mod.kill(name, why, 1) end
	local t = now()
	if t - loadAt < CHK.LOAD_QUIET then return false end
	local sp = suspect[n]
	if sp and t < sp.waitUntil then return false end -- (the retry wait is running: the same trouble, told again)
	if sp and t - sp.lastSign > CHK.CLEAR_AFTER + sp.wait then sp = nil end -- (well since the last retry: a fresh start)
	local step = sp and (sp.step + 1) or 1
	if step > #CHK.RETRIES then return Mod.kill(name, why, 1) end
	local wait = CHK.RETRIES[step]
	suspect[n] = { step = step, wait = wait, waitUntil = t + wait, lastSign = t, firstReal = sp and sp.firstReal or clock() }
	if W.FindLog then W.FindLog.Channel("suspect", n .. " " .. tostring(why) .. " " .. step) end
	if not leaving[n] then
		leaving[n] = true
		leave(name, function()
			leaving[n] = nil
			W.After(1, function() W.CheckChannel(false) end) -- (notices it is gone)
			rejoinLater(wait + 0.5)
		end)
	end
	return true
end

-- Net.Base: a join of ours took (W.CHANNEL is joined). The first one of the session proves the character has room: a
-- name whose join did not take before it now counts as a sign (an open driver goes back to it for the retries).
function Mod.joined()
	if not W.CHANNEL_CYCLE_ON or session.took then return end
	session.took = true
	local failed = session.failed
	session.tried, session.failed = 0, nil
	if not failed or failed == lower(W.CHANNEL) or not Mod.tester() then return end
	local here = W.CHANNEL
	leave(here, function()
		W.CHANNEL = Mod.Name(Mod.indexOf(failed)) or W.CHANNEL
		W.After(1, function() W.CheckChannel(false) end)
		Mod.sign(failed, "nojoin")
	end)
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
	if not Mod.tester() then -- (2.6.5 B13: a rider never walks; Net.ChannelSlots decides when her name is tried again)
		local slots = W.Mod("Net.ChannelSlots")
		if slots.signGate then slots.signGate(name, "nojoin") end
		return
	end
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
	local s, i = state(), (Mod.indexOf(name) or 0) + 1
	while s.dead[Mod.Name(i):lower()] do i = i + 1 end
	W.CHANNEL = Mod.Name(i)
	if W.FindLog then W.FindLog.Channel("noroom", W.CHANNEL) end
	W.After(CHK.JOIN_GAP, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- Net.Base, after every channel send the game took: now and then check that it comes back (a live channel echoes our
-- own message at once; none within CHK.ECHO_WAIT s is a dead sign). Only a send that passed the budget and the game took
-- gets here (a dropped or throttled one never does); open drivers only.
function Mod.sent()
	if not W.CHANNEL_CYCLE_ON or echo.pending or not Mod.tester() then return end
	local t = now()
	if t - echo.checkAt < CHK.ECHO_EVERY then return end
	echo.pending, echo.checkAt = true, t
	local name = W.CHANNEL
	W.After(CHK.ECHO_WAIT, function()
		echo.pending = false
		local fb = BaseMod.fb
		local back = fb and fb.echoAt and fb.echoAt >= t
		if back then
			local sp = suspect[lower(name) or ""]
			if sp then suspect[lower(name)] = nil end -- (well again)
		elseif W.CHANNEL == name and W.OnNetwork() then
			Mod.sign(name, "noecho")
		end
	end)
end

-- Net.Transport, before every channel send: false = over Wuber's own channel budget or inside a hold: drop it (whispers
-- never wait for it). kind: the message's kind; an X (closed) is never dropped by the budget.
function Mod.mayTransmit(kind)
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	if t < holdUntil then
		stats.capped = stats.capped + 1
		return false
	end
	if kind == "X" then
		stats.sent = stats.sent + 1
		return true
	end
	local keep = {}
	for _, at in ipairs(sentAt) do
		if t - at < 60 then keep[#keep + 1] = at end
	end
	sentAt = keep
	if #sentAt >= CHK.PER_MIN then
		stats.capped = stats.capped + 1
		return false
	end
	sentAt[#sentAt + 1] = t
	stats.sent = stats.sent + 1
	return true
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

-- Tests: forget the session's budget, holds, retries and joins.
function Mod.reset()
	sentAt, holdUntil, hold, lastThrottle, leaving, suspect = {}, 0, CHK.HOLD, -1e9, {}, {}
	loadAt, echo = -1e9, { checkAt = -1e9, pending = false }
	stats = { throttled = 0, capped = 0, sent = 0, signs = 0, noroom = 0 }
	session = { took = false, tried = 0, failed = nil, stopped = false }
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
