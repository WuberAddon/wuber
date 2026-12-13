-- Module: Net.ChannelSlots
-- Purpose: The channel slots of 2.6.5 (the network spec v2 of 13 Dec 2026, part B, on top of Net.Channels' name walk).
--   Whispers are the network; one small hidden channel per world sits on top, where only open drivers speak.
--   B1: only those who use it now are in it. An open driver holds LIVE and NEXT from the start of her shift until
--   K.AFTER s after she closes; a rider holds her name(s) while her Wuber window is open and K.AFTER s after it closes.
--   Nobody else is in any Wuber name; nothing is joined at login. At most one join of ours every K.JOIN_GAP s; every
--   name hidden, nothing printed. Leftovers: at the first screen after a login or a /reload, a walk name joined while
--   Wuber is not in use is left.
--   B2: a driver two slots (LIVE and NEXT, the next name of the walk that is not dead), a rider one (a second only while
--   her drivers name two places next to each other), free slots only: never past Net.Channels' limit (18, or N - 2 once
--   the game's own line was seen) joined in all. A channel that is not ours is never left.
--   B3: only open drivers send on a channel, and only D and X (W.SendChannel asks Mod.maySend); an X whose echo does not
--   come back within K.X_ECHO s goes once more K.X_AGAIN s after the first. Riders never send there.
--   B9/B11: a driver's LIVE starts at her saved place, the last name on which her OWN message came back (Mod.echo);
--   nothing another driver says moves it. Another driver's word (D field 27, a table's header, her D heard on a name)
--   only tells riders where to listen (B13), counts for Net.Channels' catching up (Mod.namedAbove) and allows the one
--   move without a kill: an open driver who for K.QUIET s heard nobody else on LIVE while K.NAMED_MIN or more different
--   drivers were heard on NEXT moves to NEXT (LIVE left behind, not dead, no strike; once in K.QUIET s).
--   B8's control (with Net.Channels): Mod.control(name) at the first sign on LIVE: her D goes on NEXT at once; when it
--   comes back within K.CONTROL_WAIT s she speaks on NEXT while LIVE is in doubt (Mod.controlResult); Mod.doubtEnded(name)
--   puts her back on LIVE when an echo there ends the doubt.
--   B10: every open driver listens on LIVE and NEXT, so a driver who moves is heard by every driver: no split.
--   B12: W.ChannelPlaceFlag() for a table's first header field: "0", or the place she speaks on when somebody else was
--   heard there in the last K.FLAG_HEARD s (on WuberNet "1", today's byte).
--   B13: riders never test or walk. A rider holds the place most named by the drivers she heard in the last
--   K.NAMED_WINDOW s (a tie: the lower), and the one next to it while that is named too; none named: the name she last
--   heard a driver on (saved apart, heardLive), else the Helper's hint (one voice), else nothing until a D or a table
--   names one. A join of hers that does not take is tried once more after K.RETRY_SOON s, then not for K.RETRY_LATER s;
--   nothing counts within K.LOAD_QUIET s of a loading screen.
--   Saved per world (WuberDB.chanCycle.worlds[world], beside Net.Channels' dead names; the Helper reads it after logout):
--   live / liveAt (a driver's saved place: her own message came back there) and heardLive / heardAt (a rider's).
--   The channel log for the test addon (W.ChannelLogOn, set by it only; nil for players): the last K.LOG_MAX events.
-- API: W.CHANNEL_SLOTS_ON (the switch, on), W.ChannelSlots (diagnostics), W.ChannelWalkLine (netreport), W.ChannelLog,
--   W.ChannelLogText, W.channelLog, W.ChannelPlaceFlag
-- Internals: K (the constants), Mod.on, Mod.inUse, Mod.role, Mod.tester, Mod.liveFrom, Mod.placeOf, Mod.noteNamed,
--   Mod.named, Mod.namedAbove, Mod.plan, Mod.tick, Mod.heard, Mod.echo, Mod.sent, Mod.maySend, Mod.blockJoin,
--   Mod.signGate, Mod.listed, Mod.provenLive, Mod.place, Mod.lastChan, Mod.leftAt, Mod.control, Mod.controlResult,
--   Mod.doubtEnded, Mod.leftovers, Mod.reset (tests)
-- Uses: Core.Base, Net.Base, Net.Channels; at call time Net.Beacons (beaconFor), Net.ChannelScale (noteHeard)
-- Later: Net.Base (blockJoin, sent), Net.Inbox (heard, echo), Net.Transport (maySend), Net.Channels (liveFrom, signGate;
--   control, controlResult, doubtEnded, namedAbove when its B8 v2 lands), Net.ChannelScale (noteNamed, place, lastChan,
--   leftAt), Net.FindLog (W.ChannelLog), UI.Bug (W.ChannelLogText, W.ChannelWalkLine), Net.RingList (W.ChannelPlaceFlag,
--   noteNamed from a table header, when #819's part lands)
-- Events: login (a 5 s clock), PLAYER_ENTERING_WORLD (leftovers, the loading-screen quiet)
-- Standalone: no
-- Test: tests/net/channel_slots_265_test.lua
-- From: new (2.6.5 channel power)
--
local _, W = ...
local Mod = W.Module("Net.ChannelSlots", { "Core.Base", "Net.Base", "Net.Channels" })

if W.CHANNEL_SLOTS_ON == nil then W.CHANNEL_SLOTS_ON = true end

local K = {
	STANDBY = 1,        -- names an open driver holds after LIVE (NEXT)
	TICK = 5,           -- s between two looks at the plan
	JOIN_GAP = 4,       -- s between two joins of ours
	JOIN_LOOK = 4,      -- s after a join before it is judged (the game takes up to half a second)
	JOIN_WITH = 60,     -- s: a driver's join that did not take is a dead sign only when another of ours took this recently
	AFTER = 120,        -- s a driver (after her close) or a rider (after her window closed) stays in her names
	NAMED_WINDOW = 600, -- s a driver's naming of a place counts
	NAMED_MIN = 2,      -- different drivers heard on NEXT that allow the quiet move
	QUIET = 600,        -- s with nobody else heard on LIVE before the quiet move; and at most one such move in this long
	PLACE_MAX = 400,    -- places of the walk a voice may name (and looked at when a name's place is wanted)
	RETRY_SOON = 60,    -- s: a rider's join that did not take is tried once more after this ...
	RETRY_LATER = 600,  -- ... and after a second failure not for this long
	LOAD_QUIET = 30,    -- s after a loading screen in which a rider's failed join counts for nothing
	CONTROL_WAIT = 10,  -- s her D on NEXT has to come back in for the control to pass
	X_ECHO = 10,        -- s her X has to come back in ...
	X_AGAIN = 20,       -- ... else it goes once more this long after the first
	FLAG_HEARD = 180,   -- s: the table header names her place while somebody else was heard there this recently
	HELPER_KEY = "helper", -- the Helper's hint is one voice under this key (never a driver, never two)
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

local function freshStats()
	return { joins = 0, leaves = 0, failed = 0, held = 0, moves = 0, nextHeard = 0, quietMoves = 0, retries = 0,
		controls = 0, controlsPassed = 0, controlsFailed = 0, xAgain = 0, leftovers = 0, signs = {} }
end

local S = {
	driveAt = nil,     -- the last look at which this client was an open driver (B1: she stays K.AFTER s after her close)
	uiAt = nil,        -- the last look at which her Wuber window was open (B1: a rider stays K.AFTER s after)
	drove = false,     -- this client was an open driver this session (her X may still go)
	pending = {},      -- [lower name] = when our join of it went
	leaving = {},      -- [lower name] = true while we leave it
	retry = {},        -- [lower name] = { fails, nextAt }: a rider's join that did not take
	named = {},        -- [voice key] = { i = place, at = now() }: the place each driver named (her latest), the Helper's
	heardOn = {},      -- [lower name] = { [driver key] = now() }: other drivers' D heard on that name
	othersAt = {},     -- [lower name] = now(): anybody else's message heard on that name
	leftAt = {},       -- [lower name] = now(): when we left it (a channel row's life after that, Net.ChannelScale)
	lastJoin = -1e9,
	lastJoinOk = -1e9,
	lastLive = nil,    -- the name she spoke on at the last look (a change is a move)
	liveSince = -1e9,  -- since when she speaks on lastLive
	quietAt = -1e9,    -- the last quiet move (B11)
	loadAt = -1e9,     -- the last loading screen
	control = nil,     -- { from, to, at, passed }: B8's control while a name is in doubt
	sentAt = nil,      -- our last channel send the game took (for the echo time)
	echoAt = -1e9,     -- our last own message heard back on a channel
	x = nil,           -- { at, again }: her last channel X, for B3's second X
	lastChan = nil,    -- the channel of the message Net.Inbox is reading now
	places = {},       -- [faction .. lower name] = place (cache)
	stats = freshStats(),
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

-- B1: "driver" (an open driver, or one who closed less than K.AFTER s ago), "rider" (her window is open, or closed less
-- than K.AFTER s ago), or nil (not in use: no Wuber name is held).
function Mod.role()
	local t = now()
	if driving() then S.driveAt = t end
	if uiShown() then S.uiAt = t end
	if S.driveAt and t - S.driveAt <= K.AFTER then return "driver" end
	if S.uiAt and t - S.uiAt <= K.AFTER then return "rider" end
	return nil
end

function Mod.inUse()
	return Mod.role() ~= nil
end

local function myKey()
	if W.myKey and W.myKey ~= "?" then return W.myKey end
	return type(W.Key) == "function" and type(W.UnitName) == "function" and W.Key(W.UnitName("player")) or nil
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

-- A voice named a place (a driver's D field 27, her table's header, her D heard on a name; the Helper's hint under
-- K.HELPER_KEY). Not herself; whole places of the walk only (1 to K.PLACE_MAX); one voice a driver, her latest.
function Mod.noteNamed(key, i)
	i = tonumber(i)
	if not Mod.on() or type(key) ~= "string" or key == myKey() or not i or i < 1 or i > K.PLACE_MAX or i ~= math.floor(i) then
		return
	end
	local was = S.named[key]
	S.named[key] = { i = i, at = now() }
	if not was or was.i ~= i then say("named", i) end
end

-- The places named in the last K.NAMED_WINDOW s: { [place] = different voices }.
function Mod.named()
	local t, counts = now(), {}
	for key, e in pairs(S.named) do
		if t - e.at > K.NAMED_WINDOW then S.named[key] = nil
		else counts[e.i] = (counts[e.i] or 0) + 1 end
	end
	return counts
end

-- How many different drivers (the Helper not counted) named a place above i in the last K.NAMED_WINDOW s (Net.Channels'
-- catching up, B8).
function Mod.namedAbove(i)
	i = tonumber(i) or 0
	local t, n = now(), 0
	for key, e in pairs(S.named) do
		if key ~= K.HELPER_KEY and t - e.at <= K.NAMED_WINDOW and e.i > i then n = n + 1 end
	end
	return n
end

-- The Helper's hint (job 5133's reader, when it is there): one voice, refreshed while its file has one.
local function helperVoice()
	if type(W.HelperChannelHint) ~= "function" then return end
	local C = chan()
	local ok, name = pcall(W.HelperChannelHint, C.world and C.world() or nil)
	local i = ok and Mod.placeOf(name) or nil
	if i then
		S.named[K.HELPER_KEY] = { i = i, at = now() }
	end
end

-- A rider's places (B13): the most named first (a tie: the lower), and the one next to it while that is named too.
local function riderPlaces()
	local counts = Mod.named()
	local best, bn
	for i, n in pairs(counts) do
		if not best or n > bn or (n == bn and i < best) then best, bn = i, n end
	end
	if best then
		local up, down = counts[best + 1], counts[best - 1]
		if up and (not down or up >= down) then return best, best + 1 end
		if down then return best, best - 1 end
		return best, nil
	end
	local saved = Mod.placeOf(worldState().heardLive)
	if saved then return saved, nil end
	return nil
end

-- Net.Channels.current starts its walk here: a driver at her saved place (B9: her own echo, nothing else); a rider at the
-- place her drivers name (B13).
function Mod.liveFrom()
	if not Mod.on() then return 1 end
	if Mod.role() == "driver" then return Mod.placeOf(worldState().live) or 1 end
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

-- What this client should hold in its world now: { { role, name }, ... }, cut to the free slots; and the slots Wuber may
-- hold in all (Net.Channels' limit minus the channels that are not ours). Not in use, paused or off: nothing.
function Mod.plan()
	local C, out = chan(), {}
	local role = Mod.on() and Mod.role() or nil
	if not role or not C.current or (C.off and C.off()) then return out, 0 end
	local s = worldState()
	if role == "driver" then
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
			local name = p[2] and C.Name(p[2]) or nil
			if name and not s.dead[name:lower()] then out[#out + 1] = { role = p[1], name = name } end
		end
	end
	local _, total, ours = Mod.listed()
	local spare = (C.limit and C.limit()) or (C.CHK and C.CHK.LIMIT_SPARE) or 18 -- (N - 2 once the game's limit line was seen)
	local room = spare - (total - ours)
	while #out > math.max(0, room) do table.remove(out) end
	return out, room
end

-- A rider's join that did not take waits (K.RETRY_SOON, then K.RETRY_LATER): whether the name may be joined now.
local function retryOk(l)
	local r = l and S.retry[l]
	return not r or now() >= r.nextAt
end

-- Net.Base W.CheckChannel: no join of W.CHANNEL when Wuber is not in use, when there is no free slot for it, or (a rider)
-- while her failed join of it waits.
function Mod.blockJoin()
	if not Mod.on() then return false end
	if not Mod.inUse() then return true end
	local plan = Mod.plan()
	if #plan == 0 then return true end
	return not retryOk(lower(W.CHANNEL))
end

-- A rider's join that did not take (B13 v2): once more after K.RETRY_SOON s, then not for K.RETRY_LATER s. Nothing within
-- K.LOAD_QUIET s of a loading screen.
local function riderFailed(l)
	if not l then return end
	if now() - S.loadAt < K.LOAD_QUIET then return end
	local r = S.retry[l] or { fails = 0, nextAt = 0 }
	r.fails = r.fails + 1
	r.nextAt = now() + ((r.fails % 2 == 1) and K.RETRY_SOON or K.RETRY_LATER)
	S.retry[l] = r
	S.stats.retries = S.stats.retries + 1
	say("rider_retry", l .. " " .. (r.nextAt - now()))
end

-- Net.Channels.sign, first: false = no sign (riders never test: B13; her failed join waits, riderFailed). Counts the
-- signs by kind for the netreport.
function Mod.signGate(name, why)
	if not Mod.on() then return true end
	local k = tostring(why)
	S.stats.signs[k] = (S.stats.signs[k] or 0) + 1
	if Mod.tester() then return true end
	if why == "nojoin" or why == "refused" then -- (a rider sends nothing: "refused" is her join's own notice)
		local l = lower(name)
		riderFailed(l)
		W.After(1, function() Mod.drop(l) end) -- (a refused join stays listed but deaf: out, to be joined again)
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
		S.leftAt[l] = now()
		S.stats.leaves = S.stats.leaves + 1
		say("leave", l)
		if after then after() end
	end
	go()
end

-- When this client last left one of our names (nil: not since login). Net.ChannelScale: a row's life after leaving.
function Mod.leftAt(name)
	local l = lower(name)
	return l and S.leftAt[l] or nil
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
			S.retry[l] = nil
			hide(name)
			say("joined", l .. " " .. id)
			return
		end
		S.stats.failed = S.stats.failed + 1
		say("join_failed", l)
		local C = chan()
		if not Mod.tester() then
			riderFailed(l)
			return
		end
		-- B8: a driver's failed join is a dead sign only while another join of ours took in the same minute (else: no
		-- free slot)
		local fb = BaseMod.fb
		local tookLately = now() - S.lastJoinOk <= K.JOIN_WITH
			or (fb and fb.joinedAt and now() - fb.joinedAt <= K.JOIN_WITH)
		if (C.atLimit and C.atLimit()) or not tookLately then return end
		if C.sign then C.sign(name, "nojoin") end
	end)
end

-- Every walk name listed while Wuber is not in use is left (B1: after the K.AFTER s, and the leftovers of a crash or an
-- older version at the first screen). Returns how many were left.
function Mod.leftovers()
	if not Mod.on() or Mod.inUse() then return 0 end
	local C, n = chan(), 0
	for l in pairs((Mod.listed())) do
		if C.isName and C.isName(l) and not S.pending[l] and not S.leaving[l] then
			leave(l, function() W.After(1, function() W.CheckChannel(false) end) end)
			n = n + 1
		end
	end
	if n > 0 then
		S.stats.leftovers = S.stats.leftovers + n
		say("leftovers", n)
	end
	return n
end

-- B11 v2, the one move without a kill: an open driver who for K.QUIET s heard nobody else on LIVE while K.NAMED_MIN or
-- more different drivers were heard on NEXT moves to NEXT (LIVE left behind, not dead, no strike; once in K.QUIET s).
local function quietMove(plan)
	local live, nxt = plan[1], plan[2]
	if not (live and nxt) or lower(W.CHANNEL) ~= live.name:lower() then return end
	local t = now()
	if t - S.liveSince < K.QUIET or t - S.quietAt < K.QUIET then return end
	if t - (S.othersAt[live.name:lower()] or -1e9) < K.QUIET then return end
	local n = 0
	for _, at in pairs(S.heardOn[nxt.name:lower()] or {}) do
		if t - at <= K.QUIET then n = n + 1 end
	end
	if n < K.NAMED_MIN then return end
	S.quietAt = t
	S.stats.quietMoves = S.stats.quietMoves + 1
	say("quiet_move", live.name:lower() .. " -> " .. nxt.name:lower())
	if W.FindLog then W.FindLog.Channel("quiet_move", nxt.name) end
	W.CHANNEL = nxt.name -- (joined already: Net.Base takes it as a new channel session and her D goes there at once)
	W.CheckChannel(false)
end

-- One look: leave our names the plan does not hold, join the first one it holds that is missing (W.CHANNEL is Net.Base's).
-- A rider's refused name: left (if still listed), W.CheckChannel then joins it again once its retry wait allows.
function Mod.drop(l)
	if not l or not (Mod.listed())[l] or S.leaving[l] then return end
	leave(l, function() W.After(1, function() W.CheckChannel(false) end) end)
end

function Mod.tick()
	if not Mod.on() then return end
	local C = chan()
	if C.off and C.off() then return end -- (Net.Channels' sync leaves every name of ours)
	if not W.loggedIn or (BaseMod.joinReady and not BaseMod.joinReady()) then return end
	if not Mod.inUse() then
		Mod.leftovers()
		return
	end
	helperVoice()
	local live = lower(W.CHANNEL)
	if live ~= S.lastLive then
		if S.lastLive then
			S.stats.moves = S.stats.moves + 1
			say("move", S.lastLive .. " -> " .. tostring(live))
		end
		S.lastLive, S.liveSince = live, now()
	end
	local plan = Mod.plan()
	if Mod.tester() and not S.control then quietMove(plan) end
	live = lower(W.CHANNEL)
	local want = {}
	for _, p in ipairs(plan) do want[p.name:lower()] = p end
	local ctl = S.control
	local list = Mod.listed()
	for l in pairs(list) do
		local keep = want[l] or S.pending[l] or (ctl and (l == ctl.from or l == ctl.to))
		if C.isName and C.isName(l) and not keep then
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
		if l ~= live and not list[l] and not S.pending[l] and not S.leaving[l] and retryOk(l)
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
-- B8's control (Net.Channels calls these when its doubt of a name begins and ends)
---------------------------------------------------------------------------

-- The first sign on name (her LIVE): her D goes on NEXT at once (W.CHANNEL = NEXT while LIVE is in doubt; Net.Base takes
-- it as a new channel session). Its echo within K.CONTROL_WAIT s passes the control; none puts her back on the doubted
-- name. Returns true when a control started.
function Mod.control(name)
	local l = lower(name)
	if not Mod.on() or not Mod.tester() or not l or l ~= lower(W.CHANNEL) or S.control then return false end
	local plan = Mod.plan()
	local nxt = plan[2]
	if not nxt or not Mod.listed()[nxt.name:lower()] then return false end
	local c = { from = l, fromName = W.CHANNEL, to = nxt.name:lower(), at = now(), passed = nil }
	S.control = c
	S.stats.controls = S.stats.controls + 1
	say("control", l .. " -> " .. c.to)
	W.CHANNEL = nxt.name
	W.CheckChannel(false)
	W.After(K.CONTROL_WAIT, function()
		if S.control ~= c or c.passed ~= nil then return end
		c.passed = false
		S.stats.controlsFailed = S.stats.controlsFailed + 1
		say("control_failed", c.to)
		if lower(W.CHANNEL) == c.to then
			W.CHANNEL = c.fromName
			W.CheckChannel(false)
		end
	end)
	return true
end

-- The control's result for name: true (her D came back on NEXT), false (it did not), nil (none ran or it is still out).
function Mod.controlResult(name)
	local c = S.control
	if not c or c.from ~= lower(name) then return nil end
	return c.passed
end

-- The doubt of name ended: by an echo there (back to it, W.CHANNEL = name) or by its verdict (dead: she stays on NEXT,
-- where her echo now saves her place). Either way the control is over.
function Mod.doubtEnded(name, dead)
	local c = S.control
	if not c or c.from ~= lower(name) then return end
	S.control = nil
	if not dead and lower(W.CHANNEL) ~= c.from then
		W.CHANNEL = c.fromName
		W.CheckChannel(false)
	end
	say("doubt_ended", c.from .. (dead and " dead" or " well"))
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

-- A driver's saved place (B9 v2): the name on which her OWN message came back, saved as live / liveAt in the world's table
-- (WuberDB.chanCycle.worlds[world], which the Helper reads after logout). It only moves up; not while a name is in doubt.
local function provenLive(l)
	if W.CHANNEL_CYCLE_ON ~= true or not l or l ~= lower(W.CHANNEL) or S.control then return end
	local C = chan()
	local s = C.state and C.state() or nil
	if type(s) ~= "table" or (type(s.dead) == "table" and s.dead[l]) then return end
	local was = Mod.placeOf(s.live)
	local i = Mod.placeOf(l)
	if was and i and i < was then return end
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
	if not Mod.on() then return nil end
	local C = chan()
	if not l or not (C.isName and C.isName(l)) then return nil end
	local t = now()
	S.othersAt[l] = t
	local live = lower(W.CHANNEL)
	local scale = W.Mod("Net.ChannelScale")
	if scale.noteHeard then scale.noteHeard(l == live, kind, key) end
	if kind == "D" and key then
		local on = S.heardOn[l]
		if not on then on = {}; S.heardOn[l] = on end
		on[key] = t
		Mod.noteNamed(key, Mod.placeOf(l)) -- (a D heard on a channel names that channel)
		if l ~= live then S.stats.nextHeard = S.stats.nextHeard + 1 end
		if not Mod.tester() then -- (a rider saves the last name she heard a driver on, apart from a driver's place)
			local s = C.state and C.state() or nil
			if type(s) == "table" then s.heardLive, s.heardAt = C.Name(Mod.placeOf(l) or 1), clock() end
		end
	end
	return nil
end

-- Net.Inbox: our own message came back over a channel: her saved place (B9), B8's control, B3's X, the echo time.
function Mod.echo(chanName, localID)
	local l = nameOf(chanName, localID)
	S.echoAt = now()
	local c = S.control
	if c and c.passed == nil and l == c.to then
		c.passed = true
		S.stats.controlsPassed = S.stats.controlsPassed + 1
		say("control_passed", c.to)
	end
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

-- B3 v2: her channel X, looked for K.X_ECHO s; none came back: once more, K.X_AGAIN s after the first.
local function xSent()
	local x = { at = now() }
	S.x = x
	W.After(K.X_ECHO, function()
		if S.x ~= x or S.echoAt >= x.at then return end
		W.After(K.X_AGAIN - K.X_ECHO, function()
			if S.x ~= x or S.echoAt >= x.at or driving() then return end
			x.again = true
			S.stats.xAgain = S.stats.xAgain + 1
			say("x_again", lower(W.CHANNEL))
			W.SendChannel("X")
		end)
	end)
end

-- Net.Transport W.SendChannel: whether this kind may go on the channel (B3). Only an open driver sends there, and only D
-- and X (her X also in the K.AFTER s after she closed); anything else stays off the channel.
function Mod.maySend(kind)
	if not Mod.on() then return true end
	if kind == "D" and driving() then return true end
	if kind == "X" and (S.drove or driving()) then
		if not (S.x and S.x.again == true and now() - S.x.at <= K.X_AGAIN + 1) then xSent() end
		return true
	end
	S.stats.held = S.stats.held + 1
	-- (a held Q still counts as asked for the silent-channel whisper round; the rejoin check never judges a channel by it)
	if kind == "Q" and BaseMod.fb then BaseMod.fb.pingHeld = true end
	return false
end

-- B12 v2: the first header field of a 2.6.5 table: "0" when she hears nobody else on a channel, else the place she speaks
-- on (WuberNet: "1", the same byte as 2.6.4's "I hear the channel").
function W.ChannelPlaceFlag()
	if not Mod.on() or not (W.OnNetwork and W.OnNetwork()) then return "0" end
	local l = lower(W.CHANNEL)
	local i = Mod.placeOf(l)
	if not i or now() - (S.othersAt[l] or -1e9) > K.FLAG_HEARD then return "0" end
	local C = chan()
	if C.off and C.off() then return "0" end
	return tostring(i)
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
	return { on = Mod.on(), role = Mod.role(), used = Mod.inUse(), room = room, plan = rows, stats = stats, place = Mod.place(),
		control = S.control and (S.control.from .. ">" .. S.control.to) or nil }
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
	local x = S.stats
	local fmt = "channel walk: place=%s dead=%d strikes24=%d paused=%s sent=%d dropped=%d throttled=%d held=%d signs=%s"
		.. " joinfail=%d controls=%d/%d/%d quietmoves=%d xagain=%d riderretries=%d leftovers=%d"
	return fmt:format(tostring(Mod.placeOf(W.CHANNEL) or "-"), type(st.dead) == "table" and #st.dead or 0,
		tonumber(st.kills24) or 0, st.off and "yes" or "no", tonumber(st.sent) or 0, tonumber(st.capped) or 0,
		tonumber(st.throttled) or 0, x.held, #signs > 0 and table.concat(signs, ",") or "-", x.failed,
		x.controls, x.controlsPassed, x.controlsFailed, x.quietMoves, x.xAgain, x.retries, x.leftovers)
end

-- Tests: forget the session.
function Mod.reset()
	S.driveAt, S.uiAt, S.drove, S.pending, S.leaving, S.retry, S.named = nil, nil, false, {}, {}, {}, {}
	S.heardOn, S.othersAt, S.leftAt, S.control, S.x = {}, {}, {}, nil, nil
	S.lastJoin, S.lastJoinOk, S.lastLive, S.liveSince, S.quietAt, S.loadAt = -1e9, -1e9, nil, -1e9, -1e9, -1e9
	S.sentAt, S.echoAt, S.lastChan, S.places = nil, -1e9, nil, {}
	S.stats = freshStats()
end

W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin, isReloadingUi)
	S.loadAt = now()
	if isInitialLogin or isReloadingUi then
		-- (B1: a walk name left joined by a crash or an older version is left at the first screen, before anything else)
		W.After(1, function() W.Safe("channel leftovers", Mod.leftovers) end)
	end
end)

W.OnLogin(function()
	W.Every(K.TICK, function() W.Safe("channel slots", Mod.tick) end)
end)
