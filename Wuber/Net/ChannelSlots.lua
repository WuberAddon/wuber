-- Module: Net.ChannelSlots
-- Purpose: The channel slots of 2.6.5 (the network spec of 13 Dec 2026, part B, on top of Net.Channels' name walk).
--   Whispers are the network; one small hidden channel per world sits on top, where only open drivers speak.
--   B1: a client joins its world's names the first time in a session that the Wuber window opens or a shift starts, never at
--   login, and stays until logout; at most one join of ours every K.JOIN_GAP s; every name hidden, nothing printed.
--   B2: two slots, LIVE and NEXT (the next name of the walk that is not dead), free slots only: never past Net.Channels'
--   CHK.LIMIT_SPARE joined in all; one free slot: LIVE only; none: whispers only. A channel that is not ours is never left.
--   B3: only open drivers send on a channel, and only D and X (W.SendChannel asks Mod.maySend). Riders never send there.
--   B9/B11: a driver's LIVE starts from the highest of her saved LIVE and a name that two different drivers named (D field
--   27, Net.ChannelScale) or were heard on in the last K.NAMED_WINDOW s; the names she passes are dead for her (no strike).
--   An open driver who hears a driver on NEXT tests LIVE at once (her next D goes now and its echo is looked for).
--   B10: every client listens on LIVE and NEXT, so a driver who moved early is heard by everybody: no split.
--   B13: riders never test or walk. A rider holds the two names most named by the drivers she heard in the last
--   K.NAMED_WINDOW s (a tie: the higher; one name: it and the one after it); none named: her saved name and the one after
--   it; none saved: nothing until a driver's D names one. A join of hers that does not take is not tried again this session.
--   Saved per world (WuberDB.chanCycle.worlds[world], beside Net.Channels' dead names; the Helper reads it after logout):
--   live, the LIVE name last proven live (our own message came back there, or somebody else's arrived), and liveAt (time()).
--   The channel log for the test addon (W.ChannelLogOn, set by it only; nil for players): the last K.LOG_MAX events.
-- API: W.CHANNEL_SLOTS_ON (the switch, on), W.ChannelSlots (diagnostics), W.ChannelWalkLine (netreport), W.ChannelLog,
--   W.ChannelLogText, W.channelLog
-- Internals: K (the constants), Mod.on, Mod.inUse, Mod.tester, Mod.liveFrom, Mod.placeOf, Mod.noteNamed, Mod.named,
--   Mod.plan, Mod.tick, Mod.follow, Mod.heard, Mod.echo, Mod.sent, Mod.maySend, Mod.blockJoin, Mod.signGate, Mod.listed,
--   Mod.provenLive, Mod.place, Mod.lastChan, Mod.reset (tests)
-- Uses: Core.Base, Net.Base, Net.Channels; at call time Net.Beacons (beaconFor), Net.ChannelScale (noteHeard, probe)
-- Later: Net.Base (blockJoin, sent), Net.Inbox (heard, echo), Net.Transport (maySend), Net.Channels (liveFrom, signGate),
--   Net.ChannelScale (noteNamed, place, lastChan), Net.FindLog (W.ChannelLog), UI.Bug (W.ChannelLogText, W.ChannelWalkLine)
-- Events: login (a 5 s clock)
-- Standalone: no
-- Test: tests/net/channel_slots_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelSlots", { "Core.Base", "Net.Base", "Net.Channels" })

if W.CHANNEL_SLOTS_ON == nil then W.CHANNEL_SLOTS_ON = true end

local K = {
	STANDBY = 1,        -- names held after LIVE (NEXT)
	TICK = 5,           -- s between two looks at the plan
	JOIN_GAP = 4,       -- s between two joins of ours
	JOIN_LOOK = 4,      -- s after a join before it is judged (the game takes up to half a second)
	JOIN_WITH = 60,     -- s: a join that did not take is a dead sign only when another of ours took this recently
	LIVE_CHECK = 60,    -- s between two LIVE tests started by drivers heard on NEXT
	NAMED_WINDOW = 600, -- s a driver's naming of a name counts
	NAMED_MIN = 2,      -- different drivers that move a driver to a higher name
	PLACE_MAX = 400,    -- places of the walk looked at when a name's place is wanted
	LOG_MAX = 500,      -- lines of the test addon's channel log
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
-- State
---------------------------------------------------------------------------

local S = {
	used = false,      -- B1: the window opened or a shift started this session
	drove = false,     -- this client was an open driver this session (her X may still go)
	pending = {},      -- [lower name] = when our join of it went
	leaving = {},      -- [lower name] = true while we leave it
	noJoin = {},       -- [lower name] = true: a rider's join of it did not take (not tried again this session)
	named = {},        -- [driver key] = { i = place, at = now() }: the name each driver named or was heard on
	lastJoin = -1e9,
	lastJoinOk = -1e9,
	lastLive = nil,    -- the LIVE name at the last look (a change is a move)
	liveCheckAt = -1e9,
	sentAt = nil,      -- our last channel send the game took (for the echo time)
	lastChan = nil,    -- the channel of the message Net.Inbox is reading now
	places = {},       -- [faction .. lower name] = place (cache)
	stats = { joins = 0, leaves = 0, failed = 0, held = 0, moves = 0, nextHeard = 0, passed = 0, signs = {} },
}

---------------------------------------------------------------------------
-- Who and what
---------------------------------------------------------------------------

-- Whether the slots are on (both switches; Net.Channels' pause is asked separately).
function Mod.on()
	return W.CHANNEL_SLOTS_ON == true and W.CHANNEL_CYCLE_ON == true
end

local function driving()
	local B = W.Mod("Net.Beacons")
	local on = B.beaconFor ~= nil and B.beaconFor(nil) ~= nil
	if on then S.drove = true end
	return on
end

-- Drivers test and walk; riders hold what their drivers name (B13).
function Mod.tester()
	return driving()
end

local function uiShown()
	local UI = W.UI
	if type(UI) ~= "table" or type(UI.IsShown) ~= "function" then return false end
	local ok, shown = pcall(UI.IsShown)
	return ok and shown == true
end

-- B1: the window opened or a shift started this session (then the client stays in until logout).
function Mod.inUse()
	if S.used then return true end
	if uiShown() or driving() then
		S.used = true
		say("use", driving() and "shift" or "window")
	end
	return S.used
end

local function myKey()
	return type(W.Key) == "function" and type(W.PlayerName) == "function" and W.Key(W.PlayerName()) or nil
end

local function worldState()
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" then return { dead = {} } end
	if type(s.dead) ~= "table" then s.dead = {} end
	return s
end

-- The place of one of our names in this client's walk (1 = WuberNet), or nil.
function Mod.placeOf(name)
	local l = lower(name)
	if not l then return nil end
	local C = chan()
	if not (C.Name and C.isName and C.isName(l)) then return nil end
	local f = type(W.Faction) == "function" and tostring(W.Faction() or "") or ""
	local ck = f .. "|" .. l
	if S.places[ck] then return S.places[ck] end
	for i = 1, K.PLACE_MAX do
		local n = C.Name(i)
		if n and n:lower() == l then
			S.places[ck] = i
			return i
		end
	end
	return nil
end

-- The place of W.CHANNEL while this client is in it and channels are not paused (D field 27), else nil.
function Mod.place()
	if not Mod.on() or not (W.OnNetwork and W.OnNetwork()) then return nil end
	local C = chan()
	if C.off and C.off() then return nil end
	return Mod.placeOf(W.CHANNEL)
end

-- A driver named a name (D field 27, or her D was heard on it). Not herself; places of the walk only.
function Mod.noteNamed(key, i)
	i = tonumber(i)
	if not Mod.on() or not key or key == myKey() or not i or i < 1 or i > K.PLACE_MAX or i ~= math.floor(i) then return end
	local was = S.named[key]
	S.named[key] = { i = i, at = now() }
	if not was or was.i ~= i then
		say("named", i)
		W.After(0, function() W.Safe("channel follow", Mod.follow) end)
	end
end

-- The places named in the last K.NAMED_WINDOW s: { [place] = different drivers }.
function Mod.named()
	local t, counts = now(), {}
	for key, e in pairs(S.named) do
		if t - e.at > K.NAMED_WINDOW then S.named[key] = nil
		else counts[e.i] = (counts[e.i] or 0) + 1 end
	end
	return counts
end

local function twoDriverPlace()
	local best
	for i, n in pairs(Mod.named()) do
		if n >= K.NAMED_MIN and (not best or i > best) then best = i end
	end
	return best
end

-- A rider's two places (B13): the most named first (a tie: the higher), or nil.
local function riderPlaces()
	local list = {}
	for i, n in pairs(Mod.named()) do list[#list + 1] = { i = i, n = n } end
	table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.i > b.i end)
	if list[1] then return list[1].i, list[2] and list[2].i or (list[1].i + 1) end
	local saved = Mod.placeOf(worldState().live)
	if saved then return saved, saved + 1 end
	return nil
end

-- Net.Channels.current starts its walk here (B9 for drivers, B13 for riders).
function Mod.liveFrom()
	if not Mod.on() then return 1 end
	if Mod.tester() then
		local from = Mod.placeOf(worldState().live) or 1
		local two = twoDriverPlace()
		if two and two > from then from = two end
		return from
	end
	return (riderPlaces()) or 1
end

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------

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

-- What this client should hold in its world now: { { role, name }, ... } (LIVE, NEXT), cut to the free slots; and the
-- slots Wuber may hold in all (CHK.LIMIT_SPARE minus the channels that are not ours).
function Mod.plan()
	local C, out = chan(), {}
	if not Mod.on() or not C.current or (C.off and C.off()) or not Mod.inUse() then return out, 0 end
	local s = worldState()
	if Mod.tester() then
		local live, li = C.current()
		if not live then return out, 0 end
		out[1] = { role = "live", name = live }
		local n = 0
		for i = (li or 1) + 1, (li or 1) + 60 do
			if n >= K.STANDBY then break end
			local name = C.Name(i)
			if not name then break end
			if not s.dead[name:lower()] then
				n = n + 1
				out[#out + 1] = { role = "next", name = name }
			end
		end
	else
		local a, b = riderPlaces()
		if not a then return out, 0 end
		for _, p in ipairs({ { "live", a }, { "next", b } }) do
			local name = C.Name(p[2])
			if name and not S.noJoin[name:lower()] then out[#out + 1] = { role = p[1], name = name } end
		end
	end
	local _, total, ours = Mod.listed()
	local spare = (C.limit and C.limit()) or (C.CHK and C.CHK.LIMIT_SPARE) or 18 -- (N - 2 once the game's limit line was seen)
	local room = spare - (total - ours)
	while #out > math.max(0, room) do table.remove(out) end
	return out, room
end

-- Net.Base W.CheckChannel: no join of LIVE before the first use, when there is no free slot for it, or (a rider) after
-- her join of it did not take.
function Mod.blockJoin()
	if not Mod.on() then return false end
	if not Mod.inUse() then return true end
	local plan = Mod.plan()
	if #plan == 0 then return true end
	return S.noJoin[lower(W.CHANNEL) or ""] == true
end

-- Net.Channels.sign, first: false = no sign (riders never test: B13; the name is only skipped for the session). Counts
-- the signs by kind for the netreport.
function Mod.signGate(name, why)
	if not Mod.on() then return true end
	local k = tostring(why)
	S.stats.signs[k] = (S.stats.signs[k] or 0) + 1
	if Mod.tester() then return true end
	local l = lower(name)
	if l and not S.noJoin[l] then
		S.noJoin[l] = true
		say("rider_skip", l .. " " .. k)
	end
	return false
end

---------------------------------------------------------------------------
-- Joining, leaving, hiding
---------------------------------------------------------------------------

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
			S.lastJoinOk = now()
			hide(name)
			say("joined", l .. " " .. id)
			return
		end
		S.stats.failed = S.stats.failed + 1
		say("join_failed", l)
		-- B8: a dead sign only while another join of ours took in the same minute (else: no free slot); a rider's goes to
		-- Mod.signGate, which only skips the name for the session
		local C = chan()
		local fb = BaseMod.fb
		local tookLately = now() - S.lastJoinOk <= K.JOIN_WITH
			or (fb and fb.joinedAt and now() - fb.joinedAt <= K.JOIN_WITH)
		if (C.atLimit and C.atLimit()) or not tookLately then
			if not Mod.tester() then S.noJoin[l] = true end
			return
		end
		if C.sign then C.sign(name, "nojoin") end
	end)
end

-- B11: two different drivers named a higher name than this driver's LIVE: she moves there at once; the names she passes
-- are dead for her (saved, no strike).
function Mod.follow()
	if not Mod.on() or not Mod.tester() then return end
	local C = chan()
	if not C.current or (C.off and C.off()) then return end
	local ci = Mod.placeOf(W.CHANNEL)
	local two = twoDriverPlace()
	if not ci or not two or two <= ci then return end
	local s = worldState()
	for i = ci, two - 1 do
		local n = C.Name(i):lower()
		if not s.dead[n] then
			s.dead[n] = clock()
			S.stats.passed = S.stats.passed + 1
		end
	end
	say("follow", ci .. " -> " .. two)
	if W.FindLog then W.FindLog.Channel("follow", ci .. " " .. two) end
	if C.sync then C.sync() end
	W.After(1, function() W.CheckChannel(true) end)
end

-- One look: leave our names the plan does not hold, join the first one it holds that is missing (LIVE is Net.Base's).
function Mod.tick()
	if not Mod.on() then return end
	local C = chan()
	if C.off and C.off() then return end -- (Net.Channels' sync leaves every name of ours)
	if not W.loggedIn or (BaseMod.joinReady and not BaseMod.joinReady()) then return end
	if not Mod.inUse() then return end
	Mod.follow()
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
		if C.isName and C.isName(l) and not want[l] and not S.pending[l] then
			if l ~= live then
				leave(l)
			elseif plan[1] then
				-- (W.CHANNEL is no longer held: leave it; Net.Channels' sync then takes the plan's LIVE)
				leave(l, function() W.After(1, function() W.CheckChannel(true) end) end)
			end
		end
	end
	if now() - S.lastJoin < K.JOIN_GAP then return end
	for _, p in ipairs(plan) do
		local l = p.name:lower()
		if p.role ~= "live" and not list[l] and not S.pending[l] and not S.leaving[l] and not S.noJoin[l]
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

-- The channel of the message Net.Inbox is reading now (Net.ChannelScale: a channel row's life), or nil.
function Mod.lastChan()
	return S.lastChan
end

-- Net.Inbox, for every addon message heard over a channel (not the community's). Returns nil (as always).
function Mod.heard(kind, key, f, chanName, localID)
	local l = nameOf(chanName, localID)
	S.lastChan = l
	provenLive(l)
	if not Mod.on() then return nil end
	local C = chan()
	if not l or not (C.isName and C.isName(l)) then return nil end
	local live = lower(W.CHANNEL)
	local scale = W.Mod("Net.ChannelScale")
	if scale.noteHeard then scale.noteHeard(l == live, kind, key) end
	if kind == "D" then
		Mod.noteNamed(key, Mod.placeOf(l)) -- (a D heard on a channel names that channel)
		if l ~= live then
			S.stats.nextHeard = S.stats.nextHeard + 1
			-- B11: an open driver tests LIVE at once (her next D goes now; Net.Channels looks for its echo)
			if now() - S.liveCheckAt >= K.LIVE_CHECK and driving() then
				S.liveCheckAt = now()
				say("next_heard", l)
				if C.recheck then C.recheck() end
				if scale.probe then scale.probe() end
				if W.SendBeacon then W.SendBeacon() end
			end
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

-- Net.Transport W.SendChannel: whether this kind may go on the channel (B3). Only an open driver sends there, and only D
-- and X (her X also just after she closed); anything else stays off the channel.
function Mod.maySend(kind)
	if not Mod.on() then return true end
	if kind == "D" and driving() then return true end
	if kind == "X" and (S.drove or driving()) then return true end
	S.stats.held = S.stats.held + 1
	-- (a held Q still counts as asked for the silent-channel whisper round; the rejoin check never judges a channel by it)
	if kind == "Q" and BaseMod.fb then BaseMod.fb.pingHeld = true end
	return false
end

---------------------------------------------------------------------------
-- Reports
---------------------------------------------------------------------------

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
	return { on = Mod.on(), used = S.used, room = room, plan = rows, stats = stats, place = Mod.place() }
end
W.ChannelSlots = Mod.status

-- B15, one line of the netreport: numbers only (no channel or player names).
function W.ChannelWalkLine()
	if not Mod.on() then return nil end
	local C = chan()
	local st = C.status and C.status() or {}
	local signs = {}
	for k, v in pairs(S.stats.signs) do signs[#signs + 1] = k .. ":" .. v end
	table.sort(signs)
	local fmt = "channel walk: place=%s passed=%d strikes24=%d paused=%s sent=%d dropped=%d throttled=%d held=%d signs=%s"
		.. " joinfail=%d"
	return fmt:format(tostring(Mod.placeOf(W.CHANNEL) or "-"), S.stats.passed, tonumber(st.kills24) or 0, st.off and "yes" or "no",
			tonumber(st.sent) or 0, tonumber(st.capped) or 0, tonumber(st.throttled) or 0, S.stats.held,
			#signs > 0 and table.concat(signs, ",") or "-", S.stats.failed)
end

-- Tests: forget the session.
function Mod.reset()
	S.used, S.drove, S.pending, S.leaving, S.noJoin, S.named = false, false, {}, {}, {}, {}
	S.lastJoin, S.lastJoinOk, S.lastLive, S.liveCheckAt, S.sentAt, S.lastChan, S.places = -1e9, -1e9, nil, -1e9, nil, nil, {}
	for k in pairs(S.stats) do S.stats[k] = (k == "signs") and {} or 0 end
end

W.OnLogin(function()
	W.Every(K.TICK, function() W.Safe("channel slots", Mod.tick) end)
end)
