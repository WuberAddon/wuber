-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5, the maintainer's decisions of 13 Dec 2026). Every (region and realm
--   type, faction) is its own channel world with its own walk, learned live by every client; nothing found in one world is
--   copied to another. Each world's list starts with WuberNet (old versions sit there; it is tried like any other name), then
--   names of the faction's own (the faction is part of every new name, so Horde and Alliance never walk the same names).
--   No central list: Mod.Name(i, faction) is computed. A name is dead only when its dead signs hold through three retries
--   of the same name after CHK.RETRIES (20, 40, 80 s), never on a sign within CHK.LOAD_QUIET s of a loading screen (the game
--   refuses for a moment there); a password or a ban is dead at once. Dead signs: the join does not take, the game's
--   refusal notice, our sends refused, no echo of our own channel message, "not permitted in this channel". The game's
--   disabled flag is not trusted (it stays false on a dead channel). A dead name is never joined again in that world and
--   the walk moves on. The circuit breaker: more than two dead names (CHK.KILLS_MAX) in one world within 24 h: channels off
--   in that world are PAUSED for CHK.PAUSE s (24 h), then resume by themselves (whispers carry everything meanwhile). A rider who only listens sees no
--   dead sign until it asks (a look sends a question) or logs in again (the join does not take): it needs the channel only
--   then. Own budget: at most CHK.PER_MIN
--   channel messages in a rolling minute (the game takes a burst of 10, then about 1 a second), inside the outbox's send
--   budget; after a throttle every channel send is held CHK.HOLD s, doubling up to CHK.HOLD_MAX. A throttled message is
--   dropped, never held in front of a whisper. Nothing is ever said in chat.
-- API: W.ChannelStatus, W.ChannelStatusLine (diagnostics), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.world, Mod.current, Mod.off, Mod.mayJoin, Mod.waiting, Mod.recheck (Net.ChannelSlots),
--   Mod.atLimit, Mod.sync, Mod.sign, Mod.kill, Mod.sent, Mod.mayTransmit, Mod.throttled, Mod.status, Mod.reset (tests)
-- Uses: Core.Base, Net.Base (now, fb, resetJoinTry)
-- Later: Net.FindLog (W.FindLog.Channel: find log lines "suspect", "killed", "breaker")
-- Events: listens PLAYER_LOGIN (picks the name before the first join), PLAYER_ENTERING_WORLD (the loading-screen quiet),
--   CHAT_MSG_SYSTEM ("not permitted in this channel")
-- Standalone: no
-- Test: tests/net/channel_cycle_265_test.lua
-- From: new (2.6.5 channel cycling; design: the hybrid study's rules with a walk per world instead of one fixed name)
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
	KILLS_MAX = 3,        -- dead names in one world within KILL_WINDOW that switch that world off ("more than two")
	KILL_WINDOW = 86400,  -- s (24 h, real time)
	RETRIES = { 20, 40, 80 }, -- s before the same name is tried again after a dead sign; a sign after the last = dead
	LOAD_QUIET = 30,      -- s after a loading screen in which no dead sign counts
	CLEAR_AFTER = 300,    -- s after a retry with no new sign: the name is well again
	ECHO_WAIT = 5,        -- s our own channel message has to come back in
	ECHO_EVERY = 60,      -- s between two echo checks at most
	LIMIT_SPARE = 18,     -- joined channels at which Wuber joins nothing more (the game's limit is 20 on Forever)
	PER_MIN = 6,          -- channel messages in any rolling minute at most
	HOLD = 60,            -- s every channel send is held after the game throttled one...
	HOLD_MAX = 900,       -- ...doubling up to this
	HOLD_RESET = 900,     -- s without a throttle that start the hold at HOLD again
	PAUSE = 86400,        -- s the breaker pauses channels for (24 h), then they resume by themselves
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

-- This client's world: "ruleset|faction" (the ruleset names the region and realm type).
function Mod.world()
	local rs = type(W.Ruleset) == "function" and W.Ruleset() or nil
	local f = type(W.Faction) == "function" and W.Faction() or ""
	return tostring(rs or "?") .. "|" .. factionLetter(f)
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

-- The saved state of one world (account-wide): dead = { [lower name] = when }, kills = { when, ... } (real times),
-- breaker = when it tripped (real time; channels pause CHK.PAUSE s from then, then resume by themselves).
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

-- The breaker only PAUSES channels (the maintainer's fixed call, 13 Dec 2026): CHK.PAUSE s after it tripped they resume by
-- themselves, the same version too; Wuber never stops working (whispers run all the time). Only confirmed kills trip it.
local function breakerOn(s)
	if type(s.breaker) ~= "number" then
		s.breaker = nil -- (a version string saved by an unreleased build: no pause)
		return false
	end
	if clock() - s.breaker < (CHK.PAUSE or 86400) then return true end
	s.breaker = nil
	return false
end

-- The current name of this world (the first one not dead) and its place.
function Mod.current()
	local s = state()
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5 slot plan: LIVE starts past WuberNet, a SHARED name is passed by)
	local from = slots.liveFrom and slots.liveFrom() or 1
	for i = from, 1000 do
		local n = Mod.Name(i)
		if not s.dead[n:lower()] and not (slots.isShared and slots.isShared(n, s)) then return n, i end
	end
	return nil
end

-- Whether channels are off in this world (the breaker). Off means whispers only.
function Mod.off()
	if not W.CHANNEL_CYCLE_ON then return false end
	return breakerOn(state())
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

-- Whether this character is at Wuber's own limit of joined channels (a join that fails then is no dead sign).
function Mod.atLimit()
	local _, n = listed()
	return n >= CHK.LIMIT_SPARE
end

local stats = { throttled = 0, capped = 0, sent = 0, signs = 0 }
local sentAt, holdUntil, hold, lastThrottle = {}, 0, CHK.HOLD, -1e9
local leaving = {}
local suspect = {}       -- [lower name] = { step, waitUntil, lastSign }
local loadAt = -1e9      -- the last loading screen
local echo = { checkAt = -1e9, pending = false }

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

-- Whether W.CheckChannel may join now (not while a dead sign's retry wait runs).
function Mod.mayJoin()
	local sp = suspect[lower(W.CHANNEL) or ""]
	return not (sp and now() < sp.waitUntil)
end

-- Whether a name's retry wait runs (Net.ChannelSlots does not join it before).
function Mod.waiting(name)
	local sp = suspect[lower(name) or ""]
	return (sp and now() < sp.waitUntil) and true or false
end

-- The next channel send is checked for its echo at once (Net.ChannelSlots: drivers heard on a standby).
function Mod.recheck()
	echo.checkAt = -1e9
end

-- Keeps W.CHANNEL on this world's current name and the game's list clean: a dead name of this world still listed (the
-- game rejoins a character's channels at login) is left; with the breaker on, every name of ours is left. Changes
-- W.CHANNEL only while this client is not in it. Called before every look at the channel (W.CheckChannel) and at login.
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
	local cur = Mod.current()
	local slots = W.Mod("Net.ChannelSlots") -- (2.6.5 slot plan: WuberNet is listened to, never LIVE)
	local legacy = slots.liveFrom and slots.liveFrom() > 1 and lower(W.CHANNEL) == CHK.OLD:lower()
	if cur and W.CHANNEL ~= cur and (legacy or not list[lower(W.CHANNEL) or ""]) then W.CHANNEL = cur end
end

-- A name of ours is dead for this world: written down, left, never joined again; the breaker counts it; the walk moves on.
-- Returns true when the name was ours and newly dead.
function Mod.kill(name, why, delay)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	local s = state()
	if s.dead[n] then return false end
	s.dead[n] = clock()
	s.kills[#s.kills + 1] = clock()
	suspect[n] = nil
	local k = recentKills(s)
	W.net.chanKills = (W.net.chanKills or 0) + 1
	if W.FindLog then W.FindLog.Channel("killed", n .. " " .. tostring(why)) end
	if k >= CHK.KILLS_MAX and not breakerOn(s) then
		s.breaker = clock()
		if W.FindLog then W.FindLog.Channel("breaker", tostring(k) .. " in 24 h") end
	end
	if why == "refused" and BaseMod.fb then BaseMod.fb.pingLost = true end -- (the question sent into it was lost)
	leaving[n] = true
	local function go()
		leave(name, function()
			leaving[n] = nil
			rejoinLater(3) -- (the next name, unless the breaker is on)
		end)
	end
	if (delay or 0) > 0 then W.After(delay, go) else go() end
	return true
end

-- A dead sign for a name of ours. why: "refused", "nojoin", "lost", "noecho", "notpermitted" (retried first), "banned",
-- "password" (dead at once). A sign within CHK.LOAD_QUIET s of a loading screen is not counted (the game refuses for a
-- moment there; the sign comes again if the name is really dead). Otherwise the name is left and tried again after 20 s,
-- then 40, then 80; a sign after the last retry kills it.
function Mod.sign(name, why)
	if not W.CHANNEL_CYCLE_ON then return false end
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
	suspect[n] = { step = step, wait = wait, waitUntil = t + wait, lastSign = t }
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

-- Net.Base, after every channel send the game took: now and then check that it comes back (a live channel echoes our
-- own message at once; none within CHK.ECHO_WAIT s is a dead sign).
function Mod.sent()
	if not W.CHANNEL_CYCLE_ON or echo.pending then return end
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
-- never wait for it).
function Mod.mayTransmit()
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	if t < holdUntil then
		stats.capped = stats.capped + 1
		return false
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

-- For diagnostics: the world, its current name and place, the dead names, kills in 24 h, the breaker, the budget.
function Mod.status()
	local s = state()
	local cur, i = Mod.current()
	local dead = {}
	for n in pairs(s.dead) do dead[#dead + 1] = n end
	table.sort(dead)
	return {
		on = W.CHANNEL_CYCLE_ON == true, world = Mod.world(),
		name = cur, index = i, joined = W.OnNetwork and W.OnNetwork() or false,
		kills24 = recentKills(s), dead = dead,
		breaker = breakerOn(s), off = Mod.off(),
		sent = stats.sent, capped = stats.capped, throttled = stats.throttled, signs = stats.signs,
	}
end
W.ChannelStatus = Mod.status

-- The same as one line: "world=eu-pve|H name=WuberNet #1 joined=yes kills24=0 dead=- breaker=off ...".
function Mod.statusLine()
	local st = Mod.status()
	return ("world=%s name=%s #%s joined=%s kills24=%d dead=%s breaker=%s capped=%d throttled=%d"):format(
		tostring(st.world), tostring(st.name or "-"), tostring(st.index or "-"), st.joined and "yes" or "no",
		st.kills24, (#st.dead > 0) and table.concat(st.dead, ",") or "-", st.breaker and "ON" or "off", st.capped, st.throttled)
end
W.ChannelStatusLine = Mod.statusLine

-- Tests: forget the session's budget, holds and retries.
function Mod.reset()
	sentAt, holdUntil, hold, lastThrottle, leaving, suspect = {}, 0, CHK.HOLD, -1e9, {}, {}
	loadAt, echo = -1e9, { checkAt = -1e9, pending = false }
	stats = { throttled = 0, capped = 0, sent = 0, signs = 0 }
end

-- "That operation is not permitted in this channel." (the game's answer to a send on a channel it has switched off)
local NOT_PERMITTED = "not permitted in this channel"
W.On("CHAT_MSG_SYSTEM", function(text)
	if type(text) == "string" and text:lower():find(NOT_PERMITTED, 1, true) and W.OnNetwork and W.OnNetwork() then
		Mod.sign(W.CHANNEL, "notpermitted")
	end
end)
W.On("PLAYER_ENTERING_WORLD", function() loadAt = now() end)
W.On("PLAYER_LOGIN", function() W.Safe("channel name", Mod.sync) end)
