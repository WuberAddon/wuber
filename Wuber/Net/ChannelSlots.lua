-- Module: Net.ChannelSlots
-- Purpose: The channel slot plan of 2.6.5 (the maintainer's decisions of 13 Dec 2026, on top of Net.Channels' name walk).
--   Per channel world (region and realm type, faction), free slots only and never past Net.Channels' CHK.LIMIT_SPARE
--   channels joined in all: (1) LIVE, the walk's current name, where only drivers send (their own changes and a rare
--   "still here": Net.ChannelScale); (2) LEGACY, WuberNet while it is not dead or shared in this world: joined and never
--   sent on, so old versions' drivers are still heard; (3)-(5) STANDBY, the next K.STANDBY names of the walk joined
--   silently, so a dead LIVE fails over to an already joined name with no join wait. Fewer free slots: the standbys go
--   first (from the last), then LEGACY; none: whispers only (Net.Base does not join LIVE either).
--   No split brain: every client listens on every Wuber channel it holds (Net.Inbox takes an addon message from any of
--   them), so a driver who moved on early is still heard by everybody holding her new name as a standby; an open driver
--   who hears drivers on a standby checks LIVE at once (its echo). Riders never send on a channel: asks, answers and
--   bookings stay on whispers (W.SendChannel asks Mod.maySend). An old version's Q heard on LEGACY is answered by whisper.
--   Faction guard: a driver row of the other faction heard on one of our channels is dropped and the name is SHARED for
--   this world (saved; not dead, not counted by the breaker): the walk moves past it at once.
--   The channel log for the test addon (W.ChannelLogOn, set by it only; nil for players): the last K.LOG_MAX events.
--   Saved per world (WuberDB.chanCycle.worlds[world], beside Net.Channels' dead names; the Helper reads it after logout):
--   live, the LIVE name last proven live (our own message came back there, or somebody else's arrived), and liveAt (time()).
-- API: W.CHANNEL_SLOTS_ON (the switch, on), W.ChannelSlots (diagnostics), W.ChannelLog, W.ChannelLogText, W.channelLog
-- Internals: K (the constants), Mod.on, Mod.liveFrom, Mod.plan, Mod.tick, Mod.heard, Mod.echo, Mod.sent, Mod.foreign,
--   Mod.maySend, Mod.blockJoin, Mod.isShared, Mod.listed, Mod.reset (tests)
-- Uses: Core.Base, Net.Base, Net.Channels; at call time Net.Beacons (beaconFor), Net.ChannelScale (noteHeard, probe)
-- Later: Net.Base (blockJoin, sent), Net.Inbox (heard, echo), Net.Transport (maySend), Net.Channels (liveFrom, isShared),
--   Net.FindLog (W.ChannelLog), UI.Bug (W.ChannelLogText)
-- Events: login (a 5 s clock)
-- Standalone: no
-- Test: tests/net/channel_slots_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelSlots", { "Core.Base", "Net.Base", "Net.Channels" })

if W.CHANNEL_SLOTS_ON == nil then W.CHANNEL_SLOTS_ON = true end

local K = {
	STANDBY = 3,       -- silent names after LIVE
	LIVE_FROM = 2,     -- LIVE is never WuberNet (the walk's first name): drivers broadcast on their faction's own names
	TICK = 5,          -- s between two looks at the plan
	JOIN_GAP = 4,      -- s between two joins of ours
	JOIN_LOOK = 4,     -- s after a join before it is judged (the game takes up to half a second)
	LIVE_CHECK = 60,   -- s between two LIVE checks started by drivers heard on a standby
	MOVE_WAIT = 1,     -- s after leaving a shared LIVE before the next name is taken
	LOG_MAX = 500,     -- lines of the test addon's channel log
	DRIVER_KINDS = { E = true, H = true, W = true }, -- channel kinds a client sends only while it is an open driver
}
Mod.K = K

local BaseMod = W.Mod("Net.Base")
local now = BaseMod.now
local function chan() return W.Mod("Net.Channels") end

local function lower(s)
	if type(s) ~= "string" then return nil end
	return (s:lower():gsub("^%d+%.%s*", ""))
end

local function clock()
	if type(time) ~= "function" then return 0 end
	local ok, t = pcall(time)
	return ok and tonumber(t) or 0
end

---------------------------------------------------------------------------
-- The channel log (the test addon's only; nothing is kept unless it set W.ChannelLogOn)
---------------------------------------------------------------------------
function W.ChannelLog(kind, text)
	if W.ChannelLogOn ~= true then return end
	local log = W.channelLog
	if type(log) ~= "table" then log = {}; W.channelLog = log end
	log[#log + 1] = string.format("%.1f %s %s", tonumber(now()) or 0, tostring(kind), text ~= nil and tostring(text) or "")
	while #log > K.LOG_MAX do table.remove(log, 1) end
end

-- The log as text for /wuber netreport (nil when it is off or empty).
function W.ChannelLogText()
	local log = W.channelLog
	if W.ChannelLogOn ~= true or type(log) ~= "table" or #log == 0 then return nil end
	return "channel log (" .. #log .. "):\n" .. table.concat(log, "\n")
end
local say = W.ChannelLog

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------

-- Whether the slot plan is on (both switches; Net.Channels' breaker is asked separately).
function Mod.on()
	return W.CHANNEL_SLOTS_ON == true and W.CHANNEL_CYCLE_ON == true
end

-- Net.Channels.current starts its walk here (LIVE is never the old name while the plan is on).
function Mod.liveFrom()
	return Mod.on() and K.LIVE_FROM or 1
end

local function worldState()
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" then return { dead = {}, shared = {} } end
	if type(s.shared) ~= "table" then s.shared = {} end
	if type(s.dead) ~= "table" then s.dead = {} end
	return s
end

function Mod.isShared(name, s)
	local n = lower(name)
	s = s or worldState()
	return n ~= nil and type(s.shared) == "table" and s.shared[n] ~= nil
end

-- The game's channel list: { [lower name] = index }, how many channels are listed (greyed refused ones too: they hold a
-- slot until logout), and how many of them are ours.
function Mod.listed()
	local out, total, ours = {}, 0, 0
	if type(GetChannelList) ~= "function" then return out, 0, 0 end
	local res = { pcall(GetChannelList) }
	if not res[1] then return out, 0, 0 end
	local C = chan()
	for i = 2, table.maxn(res), 3 do
		local name = lower(res[i + 1])
		if name then
			out[name] = tonumber(res[i]) or 0
			total = total + 1
			if C.isName and C.isName(name) then ours = ours + 1 end
		end
	end
	return out, total, ours
end

-- What this client should hold in its world now: { { role, name }, ... } in order of worth, cut to the free slots; and
-- the slots Wuber may hold in all (CHK.LIMIT_SPARE minus the channels that are not ours).
function Mod.plan()
	local C, out = chan(), {}
	if not Mod.on() or not C.current or (C.off and C.off()) then return out, 0 end
	local s = worldState()
	local live, li = C.current()
	if not live then return out, 0 end
	out[1] = { role = "live", name = live }
	local old = C.CHK and C.CHK.OLD or "WuberNet"
	if (li or 1) > 1 and not s.dead[old:lower()] and not Mod.isShared(old, s) then
		out[#out + 1] = { role = "legacy", name = old }
	end
	local n = 0
	for i = (li or 1) + 1, (li or 1) + 60 do
		if n >= K.STANDBY then break end
		local name = C.Name and C.Name(i)
		if not name then break end
		local l = name:lower()
		if not s.dead[l] and not Mod.isShared(l, s) then
			n = n + 1
			out[#out + 1] = { role = "standby", name = name }
		end
	end
	local _, total, ours = Mod.listed()
	local spare = (C.CHK and C.CHK.LIMIT_SPARE) or 18
	local room = spare - (total - ours)
	while #out > math.max(0, room) do table.remove(out) end
	return out, room
end

-- Net.Base W.CheckChannel: no join of LIVE when there is no free slot for it (never past the limit).
function Mod.blockJoin()
	if not Mod.on() then return false end
	local plan = Mod.plan()
	return #plan == 0
end

---------------------------------------------------------------------------
-- Joining, leaving, hiding
---------------------------------------------------------------------------

local S = {
	pending = {},     -- [lower name] = when our join of it went
	leaving = {},     -- [lower name] = true while we leave it
	lastJoin = -1e9,
	lastLive = nil,   -- the LIVE name at the last look (a change is a move)
	liveCheckAt = -1e9,
	sentAt = nil,     -- our last channel send the game took (for the echo time)
	standbyHeard = {}, -- [driver key] = { name, at }: drivers heard on a standby
	stats = { joins = 0, leaves = 0, failed = 0, shared = 0, legacyQ = 0, held = 0, moves = 0, standbyHeard = 0 },
}

local function hide(name)
	local n = tonumber(NUM_CHAT_WINDOWS) or 10
	for i = 1, n do
		local f = _G["ChatFrame" .. i]
		if f then
			if type(ChatFrame_RemoveChannel) == "function" then
				pcall(ChatFrame_RemoveChannel, f, name)
			elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
				pcall(ChatFrameUtil.RemoveChannel, f, name)
			end
		end
	end
end

local function indexOf(name)
	if type(GetChannelName) ~= "function" then return nil end
	local ok, id = pcall(GetChannelName, name)
	id = ok and tonumber(id) or nil
	return (id and id > 0) and id or nil
end

local function leave(name, after)
	local l = lower(name)
	if not l or S.leaving[l] or type(LeaveChannelByName) ~= "function" then return end
	S.leaving[l] = true
	local function go()
		if type(W.InCombat) == "function" and W.InCombat() then
			W.After(5, go)
			return
		end
		pcall(LeaveChannelByName, name)
		S.leaving[l] = nil
		S.stats.leaves = S.stats.leaves + 1
		say("leave", l)
		if after then after() end
	end
	go()
end

local function join(name)
	local l = name:lower()
	local fn = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
		or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
	if not fn then return end
	S.pending[l], S.lastJoin = now(), now()
	pcall(fn, name)
	say("join", l)
	W.After(K.JOIN_LOOK, function()
		S.pending[l] = nil
		local id = indexOf(name)
		if id then
			S.stats.joins = S.stats.joins + 1
			hide(name)
			say("joined", l .. " " .. id)
			return
		end
		-- a join that did not take with room to spare is a dead sign of that name (Net.Channels retries it first, and
		-- never counts one near a loading screen)
		local C = chan()
		S.stats.failed = S.stats.failed + 1
		say("join_failed", l)
		if C.atLimit and C.atLimit() then return end
		if C.sign then C.sign(name, "nojoin") end
	end)
end

-- One look: leave our names the plan does not hold, join the first one it holds that is missing (LIVE is Net.Base's).
function Mod.tick()
	if not Mod.on() then return end
	local C = chan()
	if C.off and C.off() then return end -- (Net.Channels' sync leaves every name of ours)
	if not W.loggedIn or (BaseMod.joinReady and not BaseMod.joinReady()) then return end
	local live = lower(W.CHANNEL)
	if S.lastLive and live ~= S.lastLive then
		S.stats.moves = S.stats.moves + 1
		say("move", S.lastLive .. " -> " .. tostring(live))
	end
	S.lastLive = live
	local plan = Mod.plan()
	local want = {}
	for _, p in ipairs(plan) do want[p.name:lower()] = p end
	local list = Mod.listed()
	for l in pairs(list) do
		if C.isName and C.isName(l) and not want[l] and l ~= live and not S.pending[l] then leave(l) end
	end
	if now() - S.lastJoin < K.JOIN_GAP then return end
	for _, p in ipairs(plan) do
		local l = p.name:lower()
		if p.role ~= "live" and not list[l] and not S.pending[l] and not S.leaving[l]
			and not (C.waiting and C.waiting(p.name)) then
			join(p.name)
			return
		end
	end
	for l in pairs(want) do
		if list[l] then hide(want[l].name) end
	end
end

---------------------------------------------------------------------------
-- Hearing (Net.Inbox) and sending (Net.Transport, Net.Base)
---------------------------------------------------------------------------

local function nameOf(chanName, localID)
	local n = lower(chanName)
	if n and n ~= "" then return n end
	local id = tonumber(localID)
	if id and id > 0 and type(GetChannelName) == "function" then
		local ok, _, name = pcall(GetChannelName, id)
		if ok then return lower(name) end
	end
	return nil
end

local function driving()
	local B = W.Mod("Net.Beacons")
	return B.beaconFor ~= nil and B.beaconFor(nil) ~= nil
end

-- The other faction on one of our channels: the name is SHARED for this world (never joined again by it, never counted
-- by the breaker) and the walk moves past it at once.
function Mod.foreign(name)
	local l = lower(name)
	if not l then return end
	local s = worldState()
	if s.shared[l] then return end
	s.shared[l] = clock()
	S.stats.shared = S.stats.shared + 1
	W.net.chanShared = (W.net.chanShared or 0) + 1
	say("shared", l)
	if W.FindLog then W.FindLog.Channel("shared", l) end
	local wasLive = l == lower(W.CHANNEL)
	leave(l, function()
		if wasLive then W.After(K.MOVE_WAIT, function() W.CheckChannel(true) end) end
	end)
end

-- The world's LIVE name proven live now (a message of ours came back there, or somebody else's arrived): saved as
-- live / liveAt in the world's table (WuberDB.chanCycle.worlds[world]), which the Helper reads after logout.
local function provenLive(l)
	if W.CHANNEL_CYCLE_ON ~= true or not l or l ~= lower(W.CHANNEL) then return end
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" or (type(s.dead) == "table" and s.dead[l]) then return end
	s.live, s.liveAt = W.CHANNEL, clock()
end
Mod.provenLive = provenLive

-- Net.Inbox, for every addon message heard over a channel (not the community's): nil = as always, "drop" = not heard,
-- "whisper" = a Q of an old version on LEGACY, answered by whisper (riders never get an answer on a channel they cannot hear).
function Mod.heard(kind, key, f, chanName, localID)
	local l = nameOf(chanName, localID)
	local fac = kind == "D" and type(f) == "table" and f[10] or nil
	if not ((fac == "H" or fac == "A") and fac ~= W.Faction()) then provenLive(l) end
	if not Mod.on() then return nil end
	local C = chan()
	if not l or not (C.isName and C.isName(l)) then return nil end
	local live = lower(W.CHANNEL)
	local scale = W.Mod("Net.ChannelScale")
	if scale.noteHeard then scale.noteHeard(l == live, kind, key) end
	if kind == "D" and type(f) == "table" then
		local fac, mine = f[10], W.Faction()
		if (fac == "H" or fac == "A") and (mine == "H" or mine == "A") and fac ~= mine then
			Mod.foreign(l)
			return "drop"
		end
		local old = (C.CHK and C.CHK.OLD or "WuberNet"):lower()
		if l ~= live and l ~= old then
			S.standbyHeard[key] = { name = l, at = now() }
			S.stats.standbyHeard = S.stats.standbyHeard + 1
			-- (an open driver checks LIVE at once: does her own message still come back there?)
			if now() - S.liveCheckAt >= K.LIVE_CHECK and driving() then
				S.liveCheckAt = now()
				say("standby_heard", l)
				if C.recheck then C.recheck() end
				if scale.probe then scale.probe() end
				if W.SendBeacon then W.SendBeacon() end
			end
		end
		return nil
	end
	if kind == "Q" then
		local old = (C.CHK and C.CHK.OLD or "WuberNet"):lower()
		if l == old and l ~= live then
			S.stats.legacyQ = S.stats.legacyQ + 1
			return "whisper"
		end
	end
	return nil
end

-- Net.Inbox: our own message came back over a channel (the echo time goes into the log).
function Mod.echo(chanName, localID)
	local l = nameOf(chanName, localID)
	provenLive(l)
	if not Mod.on() then return end
	local scale = W.Mod("Net.ChannelScale")
	if scale.noteHeard and l == lower(W.CHANNEL) then scale.noteHeard(true, "echo", nil) end
	if S.sentAt and W.ChannelLogOn == true then
		say("echo", tostring(l) .. " " .. string.format("%.1f", now() - S.sentAt))
		S.sentAt = nil
	end
end

-- Net.Base, after every channel send the game took.
function Mod.sent()
	S.sentAt = now()
end

-- Net.Transport W.SendChannel: whether this kind may go on the channel. Only drivers send there: D and X, and while
-- this client is an open driver its other channel kinds; a rider's Q (and anything else) stays off the channel.
function Mod.maySend(kind)
	if not Mod.on() then return true end
	if kind == "D" or kind == "X" then return true end
	if K.DRIVER_KINDS[kind] and driving() then return true end
	S.stats.held = S.stats.held + 1
	-- (a held Q still counts as asked for the silent-channel whisper round; the rejoin check never judges a channel by it)
	if kind == "Q" and BaseMod.fb then BaseMod.fb.pingHeld = true end
	return false
end

-- Diagnostics: the plan, what is joined, the counters.
function Mod.status()
	local plan, room = Mod.plan()
	local list = Mod.listed()
	local rows = {}
	for _, p in ipairs(plan) do
		rows[#rows + 1] = { role = p.role, name = p.name, joined = list[p.name:lower()] ~= nil and indexOf(p.name) ~= nil }
	end
	local stats = {}
	for k, v in pairs(S.stats) do stats[k] = v end
	return { on = Mod.on(), room = room, plan = rows, stats = stats }
end
W.ChannelSlots = Mod.status

-- Tests: forget the session.
function Mod.reset()
	S.pending, S.leaving, S.lastJoin, S.lastLive, S.liveCheckAt, S.sentAt = {}, {}, -1e9, nil, -1e9, nil
	S.standbyHeard = {}
	for k in pairs(S.stats) do S.stats[k] = 0 end
end

W.OnLogin(function()
	W.Every(K.TICK, function() W.Safe("channel slots", Mod.tick) end)
end)
