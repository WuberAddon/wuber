-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5, the maintainer's decision of 13 Dec 2026). Every client works out
--   the same list of names by itself (no central list): Mod.Name(i). The current name is the first one this account has not
--   seen the game disable. A name the game disables (its join refused, the channel shown disabled in the game's list, or
--   our sends refused) is dead for good: left at once, written down, never joined again, and the walk moves to the next
--   name. The circuit breaker: when CHK.KILLS_MAX of our names die within CHK.KILL_WINDOW, channels are off until the next
--   version (whispers only, which is the whole network anyway). Own rate budget: at most CHK.PER_MIN channel messages in
--   any rolling minute, inside the send budget of Net.Transport; a message the game throttles is dropped (never held in
--   front of a whisper) and the budget halves for CHK.SLOW seconds. Nothing is ever said in chat.
-- API: W.ChannelStatus (the Lab row), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.current, Mod.off, Mod.sync, Mod.kill,
--   Mod.mayTransmit, Mod.throttled, Mod.status, Mod.reset (tests)
-- Uses: Net.Base (resetJoinTry, fb), Net.FindLog (find log lines "killed", "breaker")
-- Later: (none)
-- Events: listens PLAYER_LOGIN (picks the name before the first join)
-- Standalone: no
-- Test: tests/net/channel_cycle_265_test.lua
-- From: new (2.6.5 channel cycling; design: the hybrid study's five rules with the name walk instead of one fixed name)
--
local _, W = ...
local Mod = W.Module("Net.Channels", { "Core.Base", "Net.Base" })

if W.CHANNEL_CYCLE_ON == nil then W.CHANNEL_CYCLE_ON = true end

local CHK = {
	OLD = "WuberNet",     -- the name of 2.6.4 and before: disabled by the game in Nov/Dec 2026, never joined by this version
	PREFIX = "Wuber",     -- every name says openly whose it is
	-- The words of the walk, in order. Name(i) = PREFIX .. WORDS[i]. Each name is a different word, never a near copy of
	-- a dead one. Past the last word: no channel (whispers only).
	WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" },
	KILLS_MAX = 2,        -- names disabled within KILL_WINDOW that switch channels off until the next version
	KILL_WINDOW = 86400,  -- s (24 h, real time)
	PER_MIN = 6,          -- channel messages in any rolling minute at most (a driver needs about 3, a rider 3)
	SLOW_PER_MIN = 3,     -- the same after the game throttled one, for SLOW seconds
	SLOW = 600,
	LEAVE_WAIT = 3,       -- s after leaving a dead name before the next name is joined
}
Mod.CHK = CHK

local function now()
	if type(GetTime) ~= "function" then return 0 end
	local ok, t = pcall(GetTime)
	return ok and tonumber(t) or 0
end

local function clock() -- real time, for the 24 h window across sessions
	if type(time) ~= "function" then return 0 end
	local ok, t = pcall(time)
	return ok and tonumber(t) or 0
end

local function lower(s)
	if type(s) ~= "string" then return nil end
	return (s:lower():gsub("^%d+%.%s*", ""))
end

-- The i-th name of the walk (1-based), nil past the end. Every client computes the same list.
function Mod.Name(i)
	local w = CHK.WORDS[i]
	return w and (CHK.PREFIX .. w) or nil
end

function Mod.Names()
	local out = {}
	for i = 1, #CHK.WORDS do out[i] = Mod.Name(i) end
	return out
end

-- Whether s is one of Wuber's channel names (any of the walk, or the old one).
function Mod.isName(s)
	s = lower(s)
	if not s then return false end
	if s == CHK.OLD:lower() then return true end
	for i = 1, #CHK.WORDS do
		if s == Mod.Name(i):lower() then return true end
	end
	return false
end

-- The saved state (account-wide): dead = { [lower name] = when }, kills = { when, ... } (real times), breaker = the version
-- that tripped it. The old name is dead from the start (it was switched off before this version; it is not a kill).
local function state()
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return { dead = {}, kills = {} } end
	local s = db.chanCycle
	if type(s) ~= "table" then
		s = {}
		db.chanCycle = s
	end
	if type(s.dead) ~= "table" then s.dead = {} end
	if type(s.kills) ~= "table" then s.kills = {} end
	if not s.dead[CHK.OLD:lower()] then s.dead[CHK.OLD:lower()] = 0 end
	return s
end

local function recentKills(s)
	local t, n, keep = clock(), 0, {}
	for _, at in ipairs(s.kills) do
		if type(at) == "number" and t - at < CHK.KILL_WINDOW then
			n = n + 1
			keep[#keep + 1] = at
		end
	end
	s.kills = keep
	return n
end

-- Whether the breaker is on (this version only: the next version tries again).
local function breakerOn(s)
	return s.breaker ~= nil and s.breaker == W.VERSION
end

-- The index and name of the current name (the first one not dead), nil when every name is dead.
function Mod.current()
	local s = state()
	for i = 1, #CHK.WORDS do
		local n = Mod.Name(i)
		if not s.dead[n:lower()] then return n, i end
	end
	return nil
end

-- Whether channels are off: the switch, the breaker, or no name left. Off means whispers only.
function Mod.off()
	if not W.CHANNEL_CYCLE_ON then return false end -- (the 2.6.5 rules of Net.Base then)
	local s = state()
	if breakerOn(s) then return true end
	return Mod.current() == nil
end

-- Leaves a channel by name (never in a fight: it waits for the fight to end).
local function leave(name, after)
	if type(LeaveChannelByName) ~= "function" then return end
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

-- The game's channel list: { [lower name] = disabled }.
local function listed()
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out end
	for i = 2, table.maxn(res), 3 do
		local name = res[i + 1]
		if type(name) == "string" then out[lower(name)] = res[i + 2] == true end
	end
	return out
end

local stats = { throttled = 0, capped = 0, sent = 0 }
local sentAt, slowUntil = {}, 0
local leaving = {}

-- Keeps W.CHANNEL on the current name and the game's list clean: a dead name of ours still listed (the game rejoins the
-- channels a character was in at its last logout) is left; a name the game shows disabled is killed. Changes W.CHANNEL
-- only while this client is not in it. Called before every look at the channel (W.CheckChannel) and at login.
function Mod.sync()
	if not W.CHANNEL_CYCLE_ON then return end
	local s = state()
	local list = listed()
	for name, disabled in pairs(list) do
		if Mod.isName(name) then
			if disabled and not s.dead[name] then
				Mod.kill(name, "disabled")
			elseif (s.dead[name] or Mod.off()) and not leaving[name] then
				leaving[name] = true
				leave(name, function() leaving[name] = nil end)
			end
		end
	end
	local cur = Mod.current()
	if cur and W.CHANNEL ~= cur and list[lower(W.CHANNEL) or ""] == nil then W.CHANNEL = cur end
end

-- A name of ours the game has disabled: dead for good. why: "refused" (the join's notice), "lost" (sends refused),
-- "disabled" (the game's list). Leaves it at once, counts the kill, trips the breaker at KILLS_MAX within 24 h, then joins
-- the next name (unless off). Returns true when the name was ours and newly dead.
function Mod.kill(name, why, delay)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	local s = state()
	if s.dead[n] then return false end
	s.dead[n] = clock()
	s.kills[#s.kills + 1] = clock()
	local k = recentKills(s)
	W.net.chanKills = (W.net.chanKills or 0) + 1
	if W.FindLog then W.FindLog.Channel("killed", n .. " " .. tostring(why)) end
	if k >= CHK.KILLS_MAX and not breakerOn(s) then
		s.breaker = W.VERSION
		if W.FindLog then W.FindLog.Channel("breaker", tostring(k) .. " in 24 h") end
	end
	local base = W.Mod("Net.Base")
	if why == "refused" and base.fb then base.fb.pingLost = true end -- (the question sent into it was lost)
	local function next_()
		leaving[n] = nil
		W.After(CHK.LEAVE_WAIT, function()
			W.CheckChannel(false) -- notices it is gone (and moves W.CHANNEL on)
			if not Mod.off() then
				if base.resetJoinTry then base.resetJoinTry() end
				W.CheckChannel(true)
			end
		end)
	end
	leaving[n] = true
	local function go() leave(name, next_) end
	if type(LeaveChannelByName) ~= "function" then
		next_()
	elseif (delay or 0) > 0 then
		W.After(delay, go)
	else
		go()
	end
	return true
end

-- Net.Transport, before every channel send: false = over Wuber's own channel budget, drop it (whispers never wait for it).
function Mod.mayTransmit()
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	local keep = {}
	for _, at in ipairs(sentAt) do
		if t - at < 60 then keep[#keep + 1] = at end
	end
	sentAt = keep
	local cap = (t < slowUntil) and CHK.SLOW_PER_MIN or CHK.PER_MIN
	if #sentAt >= cap then
		stats.capped = stats.capped + 1
		return false
	end
	sentAt[#sentAt + 1] = t
	stats.sent = stats.sent + 1
	return true
end

-- Net.Transport: the game throttled a channel message (it was dropped): slow down for CHK.SLOW seconds.
function Mod.throttled()
	stats.throttled = stats.throttled + 1
	slowUntil = now() + CHK.SLOW
end

-- For the Lab row and diagnostics: the current name and its place, members heard, kills, breaker.
function Mod.status()
	local s = state()
	local cur, i = Mod.current()
	local dead = {}
	for n, at in pairs(s.dead) do if n ~= CHK.OLD:lower() then dead[#dead + 1] = n end end
	table.sort(dead)
	local members
	if type(GetChannelName) == "function" and type(GetNumChannelMembers) == "function" then
		local ok, id = pcall(GetChannelName, W.CHANNEL)
		if ok and tonumber(id) and tonumber(id) > 0 then
			local ok2, m = pcall(GetNumChannelMembers, tonumber(id))
			if ok2 then members = tonumber(m) end
		end
	end
	return {
		on = W.CHANNEL_CYCLE_ON == true,
		name = cur, index = i, joined = W.OnNetwork and W.OnNetwork() or false,
		members = members,
		kills24 = recentKills(s), dead = dead,
		breaker = breakerOn(s), off = Mod.off(),
		sent = stats.sent, capped = stats.capped, throttled = stats.throttled,
	}
end
W.ChannelStatus = Mod.status

-- One line for the Lab's Auto check: "name=WuberRide #1 joined=yes members=? kills24=0 dead=- breaker=off ...".
function Mod.statusLine()
	local st = Mod.status()
	return ("name=%s #%s joined=%s members=%s kills24=%d dead=%s breaker=%s capped=%d throttled=%d"):format(
		tostring(st.name or "-"), tostring(st.index or "-"), st.joined and "yes" or "no", tostring(st.members or "?"),
		st.kills24, (#st.dead > 0) and table.concat(st.dead, ",") or "-", st.breaker and "ON" or "off", st.capped, st.throttled)
end
W.ChannelStatusLine = Mod.statusLine

-- Tests: forget the session's budget.
function Mod.reset()
	sentAt, slowUntil, leaving = {}, 0, {}
	stats = { throttled = 0, capped = 0, sent = 0 }
end

W.On("PLAYER_LOGIN", function() W.Safe("channel name", Mod.sync) end)
