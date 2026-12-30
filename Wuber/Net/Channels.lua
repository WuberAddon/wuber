-- Module: Net.Channels
-- Purpose: The small hidden channel's name walk (2.6.5; the network spec of 13 Dec 2026, v4: rules B2, B5, B8, B9, B14,
--   B15, A12). Every world (region and realm type, or the realm name when the ruleset is not known, and faction) has its
--   own walk, learned live by every client; nothing found in one world is used in another. Faction first (the maintainer's
--   question of 13 Dec 2026, Claude's pick): every name of the walk is the faction's own, place 1 too; WuberNet (where
--   2.6.4 and older clients sit) is no place of a 2.6.5 walk. An open driver who heard a 2.6.4 client in the last 30
--   minutes holds it beside LIVE as the bridge (Net.ChannelSlots), in NEXT's slot; it is skipped by the ladder when it
--   refuses her or stays silent, never tested, dead or a strike. Unknown faction: no name at all. No central list:
--   Mod.Name(i, faction) is computed. Only an open driver tests her name and writes anything down (a rider never writes a
--   dead name, a strike, a skip or a pause). There is no saved place. LIVE is the name she speaks on: picked at a start
--   (a login, a new shift, channels back on) as the lowest usable name (neither dead nor skipped); after that it stays
--   where her own echo last put it until that name gives a sign, a look down moves it, or she starts again. No driver
--   ever goes anywhere on another driver's word (v4: no fast-forward by voices).
--   Skips (memory only, counted by kind): a name that failed her itself: a lock (a notice that a player did it: a
--   password, a ban, a kick, by the client's notice types in CHK.LOCK_NOTICES; the game's password dialog for a
--   name of ours; being put out of a name twice in CHK.OUT_TWICE s), a refused join, a silent name (it lets her in and
--   nothing comes back). The ladder: a name skipped again in the same session is skipped longer (CHK.SKIP: 30 min, 2 h,
--   8 h; the walk's first name always 30 min). More than CHK.SKIP_MAX names stepped over in one go (since her last own echo): no channel for CHK.SKIP[1] s.
--   Dead signs: a join that did not take with room in the list (counted) and no limit line in the last CHK.LIMIT_LINE s;
--   a send the game refuses; no echo of her own message within CHK.ECHO_WAIT s of a send the game took; finding herself
--   outside a name she did not leave. No sign counts within CHK.LOAD_QUIET s of a loading screen. Never read: the game's
--   disabled flag, the "not permitted in this channel" line. A sign never makes her leave: the name is in doubt; with a
--   free slot the control runs at once and steps on by itself: NEXT, then the names after it; a name that refuses the
--   join or gives a lock notice is skipped at once and the next one joined (CHK.JOIN_GAP s apart, nothing sent there); a
--   name that takes the join and gives no echo is left (at most CHK.SILENT_RUN in a row; skipped as silent only when a
--   later name echoes). She speaks on the first name her own message comes back on. The doubted name is tested in place
--   after 20, 40 and 80 s; one echo there ends the doubt. The verdict after the third failed test: no name echoed: an
--   outage (nothing dead or skipped, her channel D rests CHK.REST s and up to half as long again; after it the control asks
--   the names she heard others on again, then NEXT where she sits (retryNames; 2.9.6), and only then goes on from the name
--   after the last one it tried). The control passed: the last look (never within CHK.LOAD_QUIET s of a
--   loading screen): (3.0.0) while she hears others on the name (CHK.HEARS s) she is in it: one more D there, where she is, and no
--   leaving, which could cost her the place in a full name. Else she leaves the name and, once the game no
--   longer lists it (CHK.LEAVE_WAIT s at most), joins it again, and one test D goes on the name she speaks on; the look is
--   judged when that D comes back: the rejoin did not take (room, no lock told): refused: skipped; dead (a strike when
--   alive for her) only when the game's own refusal notice came for that join and CHK.DEAD_ON is set; it took: one more D, an echo ends the doubt, none: silent (skipped). The look down:
--   an open driver who speaks above a name usable for her tests one such (CHK.LOOK_BACK, then every CHK.LOOK_DOWN s; of
--   several the one tested longest ago, the lowest first; a silent one too, whatever is left of its skip) in NEXT's slot,
--   without leaving LIVE, and moves down only on her own echo there. One free
--   slot: the tests first, then the control on the next name alone. Dead names (CHK.DEAD_ON) are saved per world with the
--   server's time of death and never joined again (CHK.DEAD_LIFE, nil: for good; set: an older one is tried by a look down
--   only, never as a start). The walk has CHK.PLACES names. The pause: CHK.KILLS_MAX strikes in one world within
--   24 h: no Wuber channel in that world for CHK.PAUSE s from the third strike (server time), then channels resume by
--   themselves (whispers carry everything meanwhile). Own budget: at most CHK.PER_MIN channel messages in a rolling
--   minute on all her names; her X always goes, past the budget and a hold; B8's test sends have their own allowance
--   (CHK.TEST_MAX in CHK.TEST_WINDOW s), outside the minute's budget, still stopped by a hold (a test that could not be
--   sent is never a failed test, and the doubt's clocks wait); after a throttle every other channel send is held CHK.HOLD
--   s, doubling up to CHK.HOLD_MAX. A dropped D marks her row dirty (Net.Beacons sends her newest D once room comes);
--   closing clears the mark. Nothing is ever said in chat.
--   Turned away (2.9.17): a name the game refuses at the join (its own notice, Net.Base joinAnswered) is left at once by drivers
--   and riders alike, with no doubt, control or test: the next name is joined CHK.AWAY_NEXT s later, from the third refusal in a
--   row CHK.JOIN_GAP s. Once another name works the refusal is written down for this world (CHK.REFUSED_KEEP, server time): a
--   login, a /reload and a new shift start past it. It ends when the game lets her in there: a driver looks CHK.START_LOOK s after
--   the start and by the steps above, a rider tries again after CHK.SKIP[1]. A refused driver says the D once more (sayAgain).
-- API: W.ChannelStatus, W.ChannelStatusLine (diagnostics), W.CHANNEL_CYCLE_ON (the switch, on)
-- Internals: CHK (the constants), Mod.Name, Mod.Names, Mod.isName, Mod.world, Mod.current, Mod.nextAfter, Mod.off,
--   Mod.holds, Mod.waiting, Mod.lockedSince, Mod.lockWait, Mod.passwordAsked, Mod.lookDown, Mod.mayLeaveAgain,
--   Mod.leaveSent, Mod.forgetLeave,
--   Mod.mayJoin, Mod.atLimit, Mod.limit, Mod.sync, Mod.tester, Mod.sign, Mod.lock, Mod.notice, Mod.kill, Mod.heard,
--   Mod.echoed, Mod.aliveFor, Mod.usable, Mod.skipped, Mod.joinFailed, Mod.sent, Mod.room, Mod.mayTransmit, Mod.dirty,
--   Mod.dirtySent, Mod.throttled, Mod.resting, Mod.status, Mod.refuses, Mod.lookDue, Mod.letIn, Mod.provenIn,
--   Mod.startLook (2.9.17), Mod.reset (tests); hook slot Mod.proofFirst (set by Net.Vig, 2.9.19: until when the minute's last
--   place is kept for a driver's VIG proof)
-- Uses: Core.Base, Net.Base (now, fb, resetJoinTry, joinAsked, joinAnswered, answered, turnedAway, joinedAt, slowUntil)
-- Later: Net.FindLog (W.FindLog.Channel: find log lines "suspect", "well", "control", "outage", "skipped", "locked",
--   "killed", "silent", "paused", "noroom", "none"), Net.Beacons (W.BeaconFor: who is an open driver, read at run time;
--   W.ChannelTestD), Net.Transport (W.SendChannelOn), Net.Inbox (notice: the lock notices), Net.ChannelSlots (liveFrom:
--   where a rider starts; signGate; only when that module is in the build)
-- Events: listens PLAYER_LOGIN (picks the name before the first join), PLAYER_ENTERING_WORLD (the loading-screen quiet),
--   CHAT_MSG_SYSTEM (the game's own "you can only be in N channels" line, by the client's own format string),
--   CHK.PASSWORD.event (the game asks for a channel's password: closed for a name of ours)
-- Standalone: no
-- Test: tests/net/channel_cycle_265_test.lua, tests/net/channel_refused_2917_test.lua
-- From: new (2.6.5 channel cycling; design: the hybrid study's rules with a walk per world)
--
local _, W = ...
local Mod = W.Module("Net.Channels", { "Core.Base", "Net.Base" })

if W.CHANNEL_CYCLE_ON == nil then W.CHANNEL_CYCLE_ON = true end

local CHK = {
	OLD = "WuberNet",     -- 2.6.4 and older clients only know it: no place in the walk, only the bridge's name (Net.ChannelSlots)
	PREFIX = "Wuber",     -- every name says openly whose it is
	-- The words of the walk, place 1 on. Name(i, f) = PREFIX .. WORDS[k] .. faction letter (.. a round number after
	-- the first round). Past the words the list goes on with numbers, so it never ends.
	WORDS = { "Ride", "Lift", "Road", "Trip", "Fare", "Route", "Wheel", "Lane", "Mile", "Path", "Hop", "Way" },
	KILLS_MAX = 3,        -- strikes in one world within KILL_WINDOW that pause channels in that world
	KILL_WINDOW = 86400,  -- s (24 h, server time)
	PAUSE = 86400,        -- s the pause lasts from the third strike (server time); then channels resume by themselves
	ALIVE = 600,          -- s: a name on which her own message came back this recently was alive for this client
	-- s a dead name stays dead (B9 v3, the maintainer's open question 1): nil = for good, as approved. A dead name's saved
	-- value is the server time of its death, so a number here later also covers names that are already dead.
	DEAD_LIFE = nil,
	-- (B8 v4) a name whose rejoin the game refuses at the last look is dead (saved, maybe a strike) only while this is
	-- true; false: it is skipped like any other name, nothing saved, no strike. OFF, by the in-game check of 13 Dec 2026
	-- (two accounts, three Auto check runs): a kicked or banned player's client gets NO notice and no event of any kind
	-- (only the owner sees PLAYER_KICKED / PLAYER_BANNED), so no game notice can ever tell a ban or a kick from anything
	-- else and "dead only on the game's word" gains nothing from them. Dead is never written; the code it alone reaches
	-- (Mod.kill from refusedName, the strikes, the pause) stays, parked behind this switch.
	DEAD_ON = false,
	JOIN_GAP = 4,         -- s a join is given to take; and between the names a control tries further
	-- (2.9.17) A name the game refuses her (its own notice for her own join): she goes on to the next name at once.
	AWAY_AGAIN = 9,       -- s (to 12) after a refusal an open driver says her D once more (sayAgain)
	AWAY_FAST = 2,        -- refused names in a row she goes on from at once; from then on JOIN_GAP s later
	AWAY_NEXT = 0.5,      -- s from such a refusal to the next name's join
	-- A name that refused her is passed over for this many s of server time, over a /reload and a login too, once another name
	-- works for her. Refusals were met in the busy hours only (noon to 11 in the evening; none of 18 joins from 23:00 to 06:00,
	-- 4 to 12 Dec 2026), and the same player was let in again within minutes to hours: so, one evening. Every new shift looks at
	-- the name again anyway (START_LOOK).
	REFUSED_KEEP = 21600,
	START_LOOK = 3,       -- s after the start of a shift that passed over such a name: the look at it, beside the one she speaks on
	SILENT_RUN = 3,       -- names in a row the control may find silent (joined, no echo) before it gives up: an outage
	HEARD_MAX = 2,        -- (2.9.6) names she heard others on that a later control asks again, before any new name...
	HEARD_KEEP = 2400,    -- ...heard in the last this many s (the longest rest, REST_MAX, and the tests around it)
	CURSOR_MAX = 30,      -- names the control tries over its runs before it starts from NEXT again
	LOOK_DOWN = 300,      -- s between two looks down (B8 e), from when she took her present name... (2.9.17: 1800 before; a refused look sends nothing)
	LOOK_JITTER = 0.1,    -- ...moved by up to this part of it (her own draw)
	LOOK_TICK = 15,       -- s between two looks at whether a look down is due
	-- s until the walk's first name is looked at again after it went silent for her, or after a shift that opened above it:
	-- the first look back, the second... then every LOOK_DOWN s. Her own echo there is the only thing that moves her (B11).
	LOOK_BACK = { 90, 180 },
	BACK_KEEP = 1800,     -- s she has to have spoken on the first name again before the steps above start over
	PLACES = 400,         -- names in a walk: nothing past this is ever used (with nothing usable above, the walk wraps)
	-- The game's own password request for a channel and its dialog (B8 v4): for a name of this faction's walk it is a
	-- lock, and the dialog for that name is closed. Measured in game 13 Dec 2026: a join of a passworded channel (by
	-- JoinTemporaryChannel and JoinChannelByName alike) gives CHANNEL_PASSWORD_REQUEST(name) and the notice
	-- WRONG_PASSWORD, the id stays 0 and StaticPopup "CHAT_CHANNEL_PASSWORD" opens; StaticPopup_Hide of it at once closed
	-- it (0 s shown). dialog = nil switches the closing off; the lock stays.
	PASSWORD = { event = "CHANNEL_PASSWORD_REQUEST", dialog = "CHAT_CHANNEL_PASSWORD" },
	RETRIES = { 20, 40, 80 }, -- s from the sign to the first test in place, then between the tests (B8)
	LOAD_QUIET = 30,      -- s after a loading screen in which no dead sign counts
	REST = 120,            -- s an outage rests her channel D... (3.0.0: 300 before, and up to 1800: a driver whom every name failed stood unseen for half an hour)
	REST_MAX = 120,       -- ...and never longer
	REST_JITTER = 0.5,    -- ...each longer by up to this part of it (her own draw): drivers who failed together do not all try again together (2.9.6)
	-- s a skipped name (a lock, a refused join, a silent name) is left alone, by the ladder: the first skip of a name in a
	-- session, the second, the third and later (memory only, gone with a /reload)
	SKIP = { 1800, 7200, 28800 },
	SKIP_MAX = 30,        -- names stepped over in one go (since her last own echo) past which there is no channel for SKIP[1] s
	OUT_TWICE = 600,      -- s: put out of a name twice in this long is a lock
	-- (in game, 13 Dec 2026) a kicked or banned client keeps the name listed and its leave can do nothing for minutes
	-- (a quiet client got out 31-68 s after a kick; one that tried every 10 s stayed in 4.5 minutes). A name of ours that
	-- Wuber no longer holds (skipped, dead, off, out of the plan) is left again at most once, this many s after the last
	-- leave, then not again in its skip time (at least SKIP[1]); it keeps its slot in the list meanwhile.
	STUCK_RETRY = 120,
	LIMIT_LINE = 5,       -- s after the game's limit line in which a failed join is no sign
	-- s a sign waits at most for an older doubt's name it gave up to leave the game's list (the game's leave is
	-- asynchronous, and waits out a fight), before it counts the free slots for its control
	-- (3.0.0) and s a rejoin waits at most for the name to leave the list: a join sent while it is listed does nothing
	LEAVE_WAIT = 10,
	HEARS = 30,           -- (3.0.0) s: another player heard on a name this lately: she is in it, whatever her own message does
	COPY_MAX = 4,         -- her D a second time, on the name she holds beside her LIVE (Net.ChannelScale): at most this many ...
	COPY_WINDOW = 60,     -- ... in this many s, an allowance of its own: they never take room from her D on LIVE
	TEST_MAX = 12,        -- B8's test sends (the control, the tests in place, the last look, the look down)...
	TEST_WINDOW = 300,    -- ...in any this many s at most: their own allowance, outside PER_MIN
	TEST_LOOK = 1,        -- s between two looks for a test's echo
	ECHO_WAIT = 10,       -- s our own channel message has to come back in
	LIMIT_SPARE = 18,     -- joined channels at which Wuber joins nothing more (the game's limit is 20, measured on EU only)
	-- The game's own "you can only be in N channels" line: its GlobalStrings name(s); the client's format string is
	-- matched (any language), never English words. When seen, N - 2 replaces LIMIT_SPARE.
	LIMIT_GLOBALS = { "ERR_TOO_MANY_CHAT_CHANNELS" },
	-- Notices that a player did it (B8 v3, locks): the client's own notice types, never their words. notice: a
	-- CHAT_MSG_CHANNEL_NOTICE kind about this client; user: a CHAT_MSG_CHANNEL_NOTICE_USER kind, a lock only when the
	-- player it names is this character. In game (13 Dec 2026): a password gives WRONG_PASSWORD to the joiner; a kick and a
	-- ban give the victim NOTHING (PLAYER_KICKED / PLAYER_BANNED reach the owner only: kept, they cost nothing), so the
	-- missing echo of her own sends is the only sign of either (B8's own test). This client has no ChannelMute at all:
	-- no mute kind is read.
	LOCK_NOTICES = {
		notice = { WRONG_PASSWORD = "password", BANNED = "banned" },
		user = { PLAYER_KICKED = "kicked", PLAYER_BANNED = "banned" },
		-- (B8 v4) a CHAT_MSG_CHANNEL_NOTICE_USER kind that is a lock whoever it names, on a name she is in, unless she did
		-- it herself (a password set while she is inside)
		userAny = { PASSWORD_CHANGED = "password" },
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
	if type(s) ~= "string" or W.Plain(s) == nil then return nil end -- (a string the client keeps secret: nothing)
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

-- The i-th name of a faction's walk (1-based): the faction's own names from place 1 on (faction first: WuberNet is no
-- place of the walk). Every client computes it.
function Mod.Name(i, f)
	i = tonumber(i)
	if not i or i < 1 or i ~= math.floor(i) then return nil end
	local k = i - 1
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
-- netreport only: nothing starts from it), pausedUntil = server time the pause ends, refused = { [lower name] = when it last
-- refused her } (CHK.REFUSED_KEEP).
local function state(world)
	local db = W.db or (W.InitDB and W.InitDB())
	if type(db) ~= "table" then return { dead = {}, kills = {}, heard = {}, echoed = {}, refused = {} } end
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
	if type(s.refused) ~= "table" then s.refused = {} end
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
-- look: for a look down, which alone may try a dead name older than CHK.DEAD_LIFE (never as a start).
local function deadNow(s, n, look)
	local v = s.dead[n]
	if not v then return false end
	if CHK.DEAD_LIFE and type(v) == "number" and clock() - v >= CHK.DEAD_LIFE then return not look end
	return true
end

-- The skip set (B8 v4): [lower name] = { untilT (session time), kind = "lock" | "refused" | "silent", look }. Memory only,
-- never saved, never a strike; a skip runs out by itself. look (2.9.11, a silent name, as one lost message is enough for that):
-- from then on a look down may test it while everything else, a new shift above all, still passes it over.
local skip = {}
local skipLevel = {} -- [lower name] = times it was skipped this session (the ladder)
local stats -- (below)
local function skipped(n)
	local e = n and skip[n]
	if not e then return false end
	-- (2.9.20) a refusal of another session says nothing about the first name now: it is full for a while, and lets a rider in again
	-- minutes later. She asks it anew (a no takes a third of a second); a driver goes by the note, and looks again (Mod.startLook).
	if e.noted and n == lower(Mod.Name(1)) and not Mod.tester() then return false end
	if now() < e.untilT then return true end
	skip[n] = nil
	return false
end
local function mayLook(n) return skip[n] ~= nil and skip[n].look ~= nil and now() >= skip[n].look end
Mod.skipped = function(name) return skipped(lower(name)) end
-- Seconds a name stays skipped (0: not skipped); for the tests and the netreport.
Mod.skipLeft = function(name)
	local n = lower(name)
	return (n and skipped(n)) and (skip[n].untilT - now()) or 0
end

-- (ChatGPT's review, item 11) A name of the walk built while this client's faction is not known yet ("X" for both
-- factions: they would meet there) is never usable: such a client waits for its faction (faction first: it has no name
-- at all until then).
local function xName(n)
	return n ~= CHK.OLD:lower() and Mod.isName(n) and n:match("x%d*$") ~= nil
end
Mod.xName = function(name) return type(name) == "string" and xName(name:lower()) end

local function usable(n, s, look)
	n = n:lower()
	if xName(n) then return false end
	return not (deadNow(s or state(), n, look) or skipped(n) and not (look and mayLook(n)))
end
Mod.usable = function(name) return type(name) == "string" and usable(name) end

-- (2.9.17) Whether the game refused her this name, and it is still passed over for that; whether it may be looked at again.
function Mod.refuses(name)
	local n = lower(name)
	return n ~= nil and skipped(n) and skip[n].kind == "refused"
end
function Mod.lookDue(name) return Mod.refuses(name) and mayLook(lower(name)) end

-- The ladder's wait for the level-th skip of a name. The first name of the walk never waits longer than the first step (2.9.9):
-- everybody comes back to it once it works again, whoever met it locked how often (one look down, CHK.LOOK_DOWN, finds it).
local function ladder(n, level)
	if n == (Mod.Name(1) or ""):lower() then level = 1 end
	return CHK.SKIP[math.min(level, #CHK.SKIP)]
end

local lookedAt = {} -- [lower name] = session time of her last look down at it
local backs, firstSince = 0, nil -- looks back made since the steps last started over; since when she speaks on the first name
local function isFirst(n) return n ~= nil and n == lower(Mod.Name(1)) end
-- s to the next look at the first name (CHK.LOOK_BACK, then CHK.LOOK_DOWN), before her own draw
local function lookWait() return CHK.LOOK_BACK[backs + 1] or CHK.LOOK_DOWN end
-- Skips a name by the ladder (kind: "lock", "refused", "silent"): CHK.SKIP[1] s the first time this session, then
-- the next step each time. Returns whether it was newly skipped.
local function skipName(n, kind)
	if skipped(n) and not mayLook(n) then return false end
	local level = (skipLevel[n] or 0) + 1
	skipLevel[n] = level
	-- (a silent or refused name's next look back does not wait for the ladder; a lock keeps the ladder's time)
	local at = kind ~= "lock" and n ~= CHK.OLD:lower() and now() + lookWait() * (1 - CHK.LOOK_JITTER) or nil
	local e = { untilT = now() + ladder(n, level), kind = kind, look = at, at = clock() }
	if kind == "refused" and (state().refused[n] or skip[n] and skip[n].keep) then e.keep = true end -- (keepRefused writes the newer time down)
	skip[n] = e
	stats.skips[kind] = (stats.skips[kind] or 0) + 1
	if n ~= CHK.OLD:lower() then Mod.lastBad = now() end -- (2.9.9, Net.ChannelSpread: a name of the walk did not work for me)
	if W.FindLog then W.FindLog.Channel("skipped", n .. " " .. kind) end
	return true
end

-- (2.9.17) The names that refused her, kept over a /reload and a login (CHK.REFUSED_KEEP). A skipped name is written down when
-- her own message comes back on a later one (m): then it is that name, not her, and she has a name that works.
local recalled
local function keepRefused(m)
	local s, i
	for n, e in pairs(skip) do
		if e.keep and n ~= m then
			i = i or Mod.indexOf(m)
			local k = Mod.indexOf(n)
			if i and k and k < i then
				s = s or state()
				s.refused[n], e.keep, e.kept = e.at, nil, true
			end
		end
	end
end
-- (2.9.20, Net.ChannelSlots) The game refused a rider the name she asked for from her second seat: it is passed over from now on as one
-- that refused her on her first (turnAway), so no voice takes her there; it is asked again at Net.ChannelSlots' own times.
function Mod.refusedSecond(name)
	local n = lower(name)
	if Mod.tester() or not Mod.indexOf(n) or n == lower(W.CHANNEL) or not BaseMod.turnedAway(n) or skipped(n) then return end
	if skipName(n, "refused") then skip[n].keep = true end
end
-- (Net.Base) The game let her in: the name refuses her no longer, so her next login starts there again.
function Mod.letIn(n)
	if recalled then state().refused[n] = nil end
end
-- Read once a world: she starts past the names written down, for one step of the ladder at most: then a rider tries them again
-- (a driver looks at them sooner, Mod.startLook), or she would stay beside a name that lets everybody in by now.
local function recall()
	local w = Mod.world()
	if recalled == w or myFaction() == "X" then return end
	recalled = w
	local s, t = state(), clock()
	for n, at in pairs(s.refused) do
		local left = type(at) == "number" and at - t + CHK.REFUSED_KEEP or 0
		if left <= 0 or left > CHK.REFUSED_KEEP + 60 or not Mod.indexOf(n) then
			s.refused[n] = nil
		elseif not skipped(n) then
			skip[n] = { untilT = now() + math.min(left, CHK.SKIP[1]), kind = "refused", look = now(), at = at, kept = true, noted = true }
		end
	end
end

-- (faction first, Net.ChannelSlots) The bridge's WuberNet gave her nothing (kind "silent"): skipped by the ladder, like a
-- name of the walk, never a sign, a death or a strike. Returns whether it was newly skipped.
Mod.skipBridge = function(kind) return skipName(CHK.OLD:lower(), kind or "silent") end

-- The lowest usable name of this world and its place (look: as a look down sees it).
local function lowest(s, look)
	for i = 1, CHK.PLACES do
		local n = Mod.Name(i)
		if usable(n, s, look) then return n, i end
	end
	return nil
end

-- LIVE (B8 v4): the name she speaks on, set at a start and moved only by her own echo (the control, a look down) or a
-- sign; nil: not picked yet (a rider, or before a start). The look down is due lookWait() s (her own draw) after she
-- took it; a start above the first name never puts a look off that was due sooner.
local live
local lookDueAt = 1e18
local function lookAgain(sooner)
	local at = now() + lookWait() * (1 + (math.random() * 2 - 1) * CHK.LOOK_JITTER)
	lookDueAt = sooner and math.min(lookDueAt, at) or at
end
local function setLive(name)
	live = name
	if isFirst(lower(name)) then
		firstSince = firstSince or now()
		return lookAgain() -- (none is due there; the next name she takes sets it anew)
	end
	if firstSince and now() - firstSince >= CHK.BACK_KEEP then backs = 0 end
	local left = firstSince ~= nil
	firstSince = nil
	lookAgain(not left)
end

-- Net.ChannelSlots, when it is in this build (the channel power branch), or nil. (The name is held in a variable:
-- tools/check.lua rightly refuses a W.Mod of a module a build's TOC lacks; this one is read only once W.modules has it.)
local SLOTS = "Net.ChannelSlots"
local function slotsMod()
	if type(W.modules) ~= "table" or not W.modules[SLOTS] then return nil end
	return W.Mod(SLOTS)
end

-- Her LIVE in this world and its place: the name she speaks on while it is usable, else the lowest usable name. A rider
-- (never a tester) listens where her drivers speak (Net.ChannelSlots.liveFrom, B13): the first usable name from there.
function Mod.current()
	local s = state()
	local i = live and Mod.indexOf(live)
	if i and usable(live, s) then return Mod.Name(i), i end
	local CS = not Mod.tester() and slotsMod() or nil
	if CS and type(CS.liveFrom) == "function" then
		local ok, from = pcall(CS.liveFrom)
		from = (ok and tonumber(from)) and math.max(1, math.floor(from)) or 1
		if from > 1 then
			for j = from, CHK.PLACES do
				local n = Mod.Name(j)
				if usable(n, s) then return n, j end
			end
		end
	end
	return lowest(s)
end

local noneUntil = -1e9 -- more than CHK.SKIP_MAX names stepped over in one go: no channel until then (session time)

-- Whether channels are off in this world now: paused (three strikes in 24 h; for 24 h), or more than CHK.SKIP_MAX names
-- stepped over in one go (for CHK.SKIP[1] s). Off means whispers only.
function Mod.off()
	if not W.CHANNEL_CYCLE_ON then return false end
	if now() < noneUntil then return true end
	return pausedNow(state())
end

-- Skips a name she steps over (a lock, a refused join, a silent name) and counts it: more than CHK.SKIP_MAX names
-- stepped over since her last own echo: no channel for CHK.SKIP[1] s (one timer; nothing saved). Returns true then.
local stepped = 0
local OLD_L = CHK.OLD:lower()
local function stepOver(n, kind)
	-- (faction first: the bridge's WuberNet is no name of her walk: skipped by the ladder, never counted as stepped over)
	if n == OLD_L then skipName(n, kind) return false end
	if not skipName(n, kind) then return false end
	stepped = stepped + 1
	if stepped > CHK.SKIP_MAX and now() >= noneUntil then
		noneUntil = now() + CHK.SKIP[1]
		stats.none = stats.none + 1
		if W.FindLog then W.FindLog.Channel("none", tostring(stepped)) end
		stepped = 0
		return true
	end
	return false
end

-- Whether this client tests its name and writes signs, dead names, skips, strikes and pauses: an open driver only. A
-- rider cannot test a name (she never sends), so she never judges one. (Fable's sweep, M1) An open driver is one with a
-- public beacon (W.BeaconFor), the same question Net.ChannelSlots asks: a driver whose beacon comes from another addon
-- (WuberAPI.SetDriver) or from Net's plain driver walks too, and a Warlock open in the engine with no beacon yet (crew not
-- complete) is a rider for both modules, never a driver for one and a rider for the other.
function Mod.tester()
	local bf = W.BeaconFor
	if type(bf) ~= "function" then return false end
	local ok, b = pcall(bf, nil)
	return ok and b ~= nil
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
-- (counted straight from the game's answer: the driver's Reach row asks every 5 seconds)
local function countNames(ok, ...)
	local n = 0
	if ok then
		for i = 2, select("#", ...), 3 do
			if type((select(i, ...))) == "string" then n = n + 1 end
		end
	end
	return n
end
function Mod.atLimit()
	if type(GetChannelList) ~= "function" then return 0 >= Mod.limit() end
	return countNames(pcall(GetChannelList)) >= Mod.limit()
end

stats = { throttled = 0, capped = 0, sent = 0, signs = 0, noroom = 0, doubts = 0, controlsPassed = 0,
	controlsFailed = 0, outages = 0, locks = 0, dirtySent = 0, rested = 0, tests = 0, testSends = 0, testsUnsent = 0,
	away = 0, copies = 0, copiesHeld = 0, looksRefused = 0, looksTook = 0, looksStuck = 0, looksInside = 0, silent = 0, none = 0, lookDowns = 0, lookDownsMoved = 0, skips = {} }
local sentAt, holdUntil, hold, lastThrottle = {}, 0, CHK.HOLD, -1e9
local testsAt = {}       -- session times of B8's test sends (their own allowance)
local copiesAt = {}      -- session times of her D's copies on the name beside her LIVE (Mod.copyTo; CHK.COPY_MAX)
local testSentAt = {}    -- [lower name] = session time a test send there last passed the allowance
local leaving = {}
local leftAt = {}        -- [lower name] = session time this client last left it (its own leave: not a put-out)
local held = {}          -- [lower name] = true: names of ours this client was in at the last look (sync)
local outAt = {}         -- [lower name] = session time she was last found put out of it
local refusedAt = {}     -- [lower name] = session time the game last refused a join there
local lockAt = {}        -- [lower name] = session time a lock notice last named it
-- A name in doubt (B8): { name, step = tests failed so far, firstAt (session time), firstReal (server time: the strike
-- looks at the 10 minutes before it), why, control = the name her control echoed on (false: it failed), seq = one free
-- slot (the control after the tests), cursor = the last name the control tried (tried: how many over its runs),
-- refused = the last test's join was refused, testAt, wake = the scheduled test's number }
local doubt = {}
local echoS = {}         -- [lower name] = session time her own message last came back there
local othersAt = {}      -- [lower name] = session time another player's message was last heard there
local loadAt = -1e9      -- the last loading screen
local echo = { pending = false } -- (Mod.sent) a check running; next: the newest send since, checked once it ends
local speak              -- the name she speaks on while it is not her LIVE (the control's name)
local controlOn = {}     -- [lower name] = true (or the control's run): the control or a look down runs there (no sign there counts)
local look               -- the look down running now: { name, from }
local wasOpen, wasOff = false, false -- (sync) an open driver, channels off: a change is a new start
local riderLocks = {}    -- [lower name] = locks told to this client this session (Mod.lockWait, the ladder)
local owned = {}         -- [lower name] = true: the game named this character that name's owner (OWNER_CHANGED) this session
local rest = { untilT = -1e9, wait = CHK.REST } -- an outage: no D on a channel until untilT; the next rest twice as long
Mod.dirty = false        -- a D of hers was dropped (budget, hold, rest): Net.Beacons sends her newest D once room comes

-- (for the log: why a name is left, by the word the walk has for it)
local LEFT = { silent = "my-messages-did-not-come-back", refused = "the-game-does-not-let-me-in", nojoin = "the-game-does-not-let-me-in",
	lost = "the-game-took-no-message-there", lock = "somebody-locked-it" }
local function leave(name, after, why)
	local n = lower(name)
	if n then leftAt[n], held[n] = now(), nil end
	if type(LeaveChannelByName) ~= "function" then if after then after() end return end
	local was, waited = n ~= nil and n == lower(W.CHANNEL), false
	local function go()
		if type(W.InCombat) == "function" and W.InCombat() or BaseMod.leaveShut() then
			waited = true
			W.After(5, go)
			return
		end
		-- (a leave that waited out a fight looks again: the name she speaks on now, which it was not then, stays)
		if waited and not was and n and n == lower(W.CHANNEL) then
			if after then after() end
			return
		end
		if n then leftAt[n] = now() end
		Mod.leaveSent(n)
		BaseMod.leaveOurs(name, why) -- (2.7.3: never a name of the game's or the player's)
		local CS = slotsMod() -- (the row life after leaving counts from her own leaves too: Net.ChannelSlots.leftAt)
		if CS and type(CS.noteLeft) == "function" then CS.noteLeft(name) end
		if after then after() end
	end
	go()
end

-- Whether name is in the game's list with a number (isListed), and the game has let her in too (isJoined: Net.Base.answered).
local function isListed(name)
	if type(GetChannelName) ~= "function" or type(name) ~= "string" then return false end
	local ok, id = pcall(GetChannelName, name)
	return ok and type(id) == "number" and id > 0
end
local function isJoined(name) return isListed(name) and BaseMod.answered(name) end

-- Leaves name and calls back once the game no longer lists it, looked at every second, CHK.LEAVE_WAIT s at most: a join sent
-- before that does nothing, and the leave then puts her outside. It is asked once only (leaving again and again kept a
-- kicked client stuck in game).
local function leaveFirst(name, back)
	leave(name, function()
		local waited = 0
		local function look()
			waited = waited + 1
			if isListed(name) and waited < CHK.LEAVE_WAIT then return W.After(1, look) end
			back()
		end
		W.After(1, look)
	end, "to-join-it-anew")
end

-- Whether she hears others on name (lower case) now: then she is in it, and leaving it to join it again proves nothing.
local function hears(n) return n ~= nil and isJoined(n) and now() - (othersAt[n] or -1e9) <= CHK.HEARS end

-- (CHK.STUCK_RETRY) Whether a name of ours that Wuber no longer holds may be left now: a kicked or banned client keeps
-- it listed and the leave does nothing for minutes, and leaving it again and again kept it stuck in game. The first
-- leave goes (a leave of it in the last CHK.STUCK_RETRY s counts as that one), one more CHK.STUCK_RETRY s after the last,
-- then none until its skip runs out (at least CHK.SKIP[1] s). Forgotten once the name is out of the list, joined again
-- or echoes. Net.ChannelSlots asks it too.
local unheld = {} -- [lower name] = { tries, last, untilT }
function Mod.mayLeaveAgain(name)
	local n = lower(name)
	if not n then return true end
	local t = now()
	local e = unheld[n]
	if e and t >= e.untilT then e = nil end
	if not e then
		local recent = leftAt[n] ~= nil and t - leftAt[n] < CHK.STUCK_RETRY
		e = { tries = recent and 1 or 0, last = recent and leftAt[n] or -1e9,
			untilT = t + math.max(CHK.SKIP[1], Mod.skipLeft(n)) }
		unheld[n] = e
	end
	if e.tries >= 2 or t - e.last < CHK.STUCK_RETRY then return false end
	e.tries, e.last = e.tries + 1, t
	return true
end
-- A leave of name has gone out (one can wait out a fight): the retry's CHK.STUCK_RETRY s count from now.
function Mod.leaveSent(name)
	local n = lower(name)
	-- (Net.ChannelSlots left it: Wuber's own leave, so its loss from the list is nobody putting her out)
	if n then leftAt[n], held[n] = now(), nil end
	local e = unheld[n or ""]
	if e then e.last = now() end
end
-- anew (3.0.0): the name was gone from her list since that leave and is back, so the leave did work.
function Mod.forgetLeave(name, anew)
	local n = lower(name)
	if n then unheld[n] = nil end
	-- (2.9.20: WuberNet, joined for a second question soon after the first, Net.ChannelSlots oldVisit: she is in it anew, and leaves
	-- it when that one is over, not CHK.STUCK_RETRY s after the leave before)
	if n and (anew or n == CHK.OLD:lower()) then leftAt[n] = nil end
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

-- Joins a name that is not W.CHANNEL (the control, a name tested beside the one she speaks on): only with a free slot,
-- after the game's channels, hidden like ours. Returns false when there is no room for it.
local function joinName(name)
	if isListed(name) then return true end
	if W.InBattleground and W.InBattleground() then return false end -- (the game refuses it there)
	if Mod.xName(name) then return false end -- (no faction yet: never an X name)
	-- (2.7.3) not into /1 or /2 while General or Trade may still come (Net.Base.holdGameNumbers: bounded wait)
	if BaseMod.holdGameNumbers and BaseMod.holdGameNumbers() then return false end
	local list, n = listed()
	if n >= Mod.limit() then return false end
	-- (B2 v4: never a third name of ours, whoever holds the other two: a look down still in its name when a doubt's
	-- control starts waits for it; the control then runs as with one free slot)
	local mine, k = 0, lower(name)
	for m in pairs(list) do if m ~= k and Mod.isName(m) then mine = mine + 1 end end
	-- (faction first: the bridge's WuberNet holds NEXT's slot; the control, a look down or a last look takes that slot
	-- briefly: WuberNet is left now, and Net.ChannelSlots joins it again once nothing is held there)
	if mine >= 2 and k ~= OLD_L and list[OLD_L] and not (type(W.InCombat) == "function" and W.InCombat()) then
		leave(CHK.OLD, nil, "makes-room-for-a-test")
		mine = mine - 1
	end
	if mine >= 2 then return false end
	local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel)
		or (type(JoinChannelByName) == "function" and JoinChannelByName) or nil
	if not join then return false end
	unheld[k] = nil
	BaseMod.joinAsked(name)
	pcall(join, name)
	W.After(1, function() if W.HideChannel then W.HideChannel(name) end end)
	return true
end

-- The name after name in this faction's walk that is not dead or skipped; with none up to CHK.PLACES, the lowest usable
-- name (the walk wraps; never a name past CHK.PLACES).
function Mod.nextAfter(name)
	local s = state()
	for i = (Mod.indexOf(name) or 0) + 1, CHK.PLACES do
		local m = Mod.Name(i)
		if usable(m, s) then return m end
	end
	return (lowest(s))
end

-- Whether she is unsure of a name just now: a doubt of hers is open, or a control runs (Net.ChannelSpread).
function Mod.doubting() return next(doubt) ~= nil or next(controlOn) ~= nil end

-- (2.9.11) Whether a send of hers on name is her D's copy on the name she holds beside her LIVE, not a test of that name.
-- kind (3.0.0): what was sent. A question of one who is no open driver (any more) is never a copy.
function Mod.isCopy(name, kind)
	if kind == "Q" and not Mod.tester() then return false end
	local n = lower(name)
	return n ~= nil and n == Mod.copyTo and n ~= lower(W.CHANNEL) and not doubt[n] and not controlOn[n]
end

-- Whether her own message came back on name since session time t.
local function echoedSince(name, t)
	local at = echoS[lower(name) or ""]
	return at ~= nil and at >= t
end

Mod.echoedSince = echoedSince

-- Every doubt, control and beside name forgotten (she closed, the world paused): nothing is marked. Closing also clears
-- the dirty mark (B5 v3: after her X nothing of hers goes).
local function cancelAll()
	doubt, speak, controlOn, look = {}, nil, {}, nil
	if not Mod.tester() then Mod.dirty = false end
end

-- Whether W.CheckChannel may join now: not at the channel limit (counted). (Paused or off: Mod.off.) A rider's one name may
-- take any free slot of the game's limit (Mod.limit() + 2), as 2.6.4's did (Net.ChannelSlots.plan: the never-worse grid,
-- a new rider with one or two slots free never joined); a driver keeps the two spare for NEXT and her tests.
function Mod.mayJoin()
	if Mod.tester() or W.CHANNEL_SLOTS_ON ~= true then return not Mod.atLimit() end
	local _, n = listed()
	return n < Mod.limit() + 2
end

-- Somebody put her out of a name of ours (B8 v3): a name she was in and did not leave is gone from the list. The first
-- time it is a sign ("out"); twice within CHK.OUT_TWICE s it is a lock.
local function putOut(n)
	local t = now()
	if t - loadAt < CHK.LOAD_QUIET then return false end -- (a loading screen lost it: nobody put her out)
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
local retoldAt = -1e9
function Mod.sync()
	if not W.CHANNEL_CYCLE_ON then return end
	-- (2.9.17) still on a name the game refused her, and nobody sees to it: told again. Nothing is sent there any more, so no
	-- message coming back would tell it.
	local c = lower(W.CHANNEL)
	if BaseMod.turnedAway(c) and not doubt[c] and not controlOn[c] and not leaving[c] and now() - retoldAt >= CHK.JOIN_GAP then
		retoldAt = now()
		W.After(0.1, function() if BaseMod.turnedAway(c) and c == lower(W.CHANNEL) then Mod.sign(W.CHANNEL, "refused") end end)
	end
	recall()
	local s = state()
	local list = listed()
	local off = Mod.off()
	local CS = slotsMod()
	if off then cancelAll() end
	local open = Mod.tester()
	if open ~= wasOpen or off ~= wasOff then live = nil end -- (a new shift, a close, channels back on: she starts again)
	wasOpen, wasOff = open, off
	for n in pairs(unheld) do if not list[n] then unheld[n] = nil end end -- (out of the list: the leave worked)
	for name in pairs(list) do
		if Mod.isName(name) and (deadNow(s, name) or skipped(name) or off) and not leaving[name] and not controlOn[name]
			and not (not off and CS and CS.lookingAt and CS.lookingAt(name)) and Mod.mayLeaveAgain(name) then
			leaving[name] = true
			leave(name, function() leaving[name] = nil end, off and "all-names-rest-now" or "passed-over-before")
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
		if Mod.isName(n) and isListed(n) then held[n] = true end
	end
	-- (judged CHK.JOIN_GAP + 2 s later: a loading screen that lost the name has sent PLAYER_ENTERING_WORLD by then,
	-- recorded 2.4 to 4 s after it, and then nobody put her out)
	-- (only a loss seen while she is an open driver counts; a rider's or a closed driver's is nobody's business)
	if open then for _, n in ipairs(gone) do W.After(CHK.JOIN_GAP + 2, function() putOut(n) end) end end
	if open and not live and not off then -- (a start: the lowest usable name, or the usable name of ours she is in now)
		local here = lower(W.CHANNEL)
		-- (ChatGPT's review, item 7: only a name her own message came back on in the last CHK.ALIVE s; a rider's name,
		-- which her drivers' voices chose, is no start)
		-- (nor one her empty-name walk as a rider took her to, past names she set aside: Net.ChannelSlots.walkedTo)
		if here and list[here] and Mod.isName(here) and usable(here, s) and Mod.indexOf(here) and Mod.aliveFor(here)
			and not (CS and CS.walkedTo and CS.walkedTo(here)) then
			setLive(Mod.Name(Mod.indexOf(here)))
		else
			local first = lowest(s)
			if first then
				setLive(first)
				-- (a start is no mid-shift move: the name she was in, unproven, is not where she speaks)
				if here and W.CHANNEL ~= first then W.CHANNEL = first end
			end
		end
		Mod.startLook()
	end
	local cur = speak or Mod.current()
	local here = lower(W.CHANNEL) or ""
	-- (a rider's old name the game keeps listed after a kick, which Wuber has let go (mayLeaveAgain was asked): not
	-- hers any more, W.CHANNEL moves on as if it were gone)
	local stale = list[here] and not open and unheld[here] ~= nil
	-- (2.7.3, the maintainer's window, 17 Dec 2026) a W.CHANNEL that is no name of her faction's walk is never where she
	-- speaks, listed or not: after a /reload Core starts it as WuberNet, the 2.6.4 name, and the game keeps the bridge's
	-- WuberNet in the list (Net.ChannelSlots), so it stayed on WuberNet beside a joined WuberRideH
	if cur and W.CHANNEL ~= cur and (not list[here] or stale or not Mod.indexOf(here)) then W.CHANNEL = cur end
end

-- Net.Inbox: a message (anybody's, or our own echo) heard on one of our names.
function Mod.heard(name)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	state().heard[n] = clock()
	othersAt[n] = now()
	BaseMod.joinAnswered(n) -- (2.9.17: she hears others there: she is in it)
end

-- Net.Inbox: her own message came back on one of our names: the name is alive for her (B14: what a strike looks at).
-- `live` is written as a note only (the Helper, the netreport): nothing starts from it (B9 v3).
function Mod.echoed(name, kind)
	if not W.CHANNEL_CYCLE_ON then return end
	local n = lower(name)
	if not n or not Mod.isName(n) then return end
	local s = state()
	s.heard[n], s.echoed[n] = clock(), clock()
	if Mod.isCopy(n, kind) then echoS[n] = now() return end -- (a copy's: she does not speak there, and it proves nothing about LIVE)
	if n ~= OLD_L then s.live, s.liveAt = n, clock() end -- (the bridge's WuberNet is no place of her walk)
	echoS[n], Mod.lastEcho = now(), now()
	W.LogState("channel.echo", "mine-came-back", nil, n, "echo" .. n)
	BaseMod.joinAnswered(n)
	unheld[n] = nil
	if s.refused[n] or skip[n] and skip[n].kind == "refused" then s.refused[n], skip[n] = nil, nil end -- (it lets her in again)
	if next(skip) then keepRefused(n) end
	stepped = 0 -- (the cap counts the names stepped over since her last own echo)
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
		if isListed(name) and BaseMod.turnedAway(name) then return back(false, "noecho", now()) end -- (2.9.17: nothing sent there can come back)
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
		-- (the CHK.ECHO_WAIT s run from the moment it left the outbox (Mod.mayTransmit): behind a ride's whispers it can wait
		-- there, and one that left in the ninth second had one second for its echo)
		local sentS = testSentAt[n]
		if sentS and sentS < t then sentS = nil end
		if (sentS and now() - sentS or waited) < CHK.ECHO_WAIT then return W.After(CHK.TEST_LOOK, look) end
		-- (the game dropped it, or it never left: no answer either way, run again)
		if lastThrottle >= t or not sentS then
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
	W.CHANNEL = d.name
	if here and lower(here) ~= lower(d.name) and Mod.isName(here) and isListed(here) then leave(here, nil, "the-name-before-works-after-all") end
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

-- She speaks on name (the control echoed there): W.CHANNEL is it at once. Nothing is skipped for it (B8 v4).
local function speakOn(d, name)
	d.control = name
	speak, W.CHANNEL = name, name
	W.After(0.5, function()
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end)
end

-- Whether a lock notice named n since session time t.
local function lockedSince(n, t) return (lockAt[n] or -1e9) >= t end

-- The first name the control tries (B8 v4): NEXT; after an outage's rest the name after the last one it tried (the
-- cursor), and NEXT again once CHK.CURSOR_MAX names were tried over its runs.
local function firstCandidate(d)
	if d.cursor and (d.tried or 0) < CHK.CURSOR_MAX then
		local c = Mod.nextAfter(d.cursor)
		if c and lower(c) ~= lower(d.name) then return c end
	end
	d.cursor, d.tried = nil, 0
	return Mod.nextAfter(d.name)
end

-- The names a later control of the same doubt asks again before any new one (2.9.6: a driver whose messages came back
-- after a rest settled on an empty name while others spoke on NEXT, for up to an hour): the names of the walk she heard
-- others on herself in the last CHK.HEARD_KEEP s (one she is in first, then the freshest; CHK.HEARD_MAX of them), then NEXT
-- while she is in it. Only the order is new: her own echo decides on each, so nobody can lead her anywhere (B11).
local function retryNames(d)
	local out = {}
	if not d.cursor then return out end -- (her first control starts at NEXT anyway)
	local n, s, t = lower(d.name), state(), now()
	for k, at in pairs(othersAt) do
		local i = k ~= n and t - at <= CHK.HEARD_KEEP and Mod.indexOf(k)
		if i and usable(k, s) then out[#out + 1] = { name = Mod.Name(i), at = at, here = isJoined(k) } end
	end
	table.sort(out, function(a, b)
		if a.here ~= b.here then return a.here end
		if a.at ~= b.at then return a.at > b.at end
		return a.name < b.name
	end)
	for i = #out, 1, -1 do out[i] = i <= CHK.HEARD_MAX and out[i].name or nil end
	local nx = Mod.nextAfter(d.name)
	if nx and lower(nx) ~= n and isJoined(nx) then
		for _, name in ipairs(out) do if name == nx then return out end end
		out[#out + 1] = nx
	end
	return out
end

-- Runs the control (B8 v4): it steps on by itself. A candidate is joined beside (in NEXT's slot), her D sent there and
-- its echo looked for. A join refused (not joined CHK.JOIN_GAP s after, room, no limit line) or a lock notice: the name
-- is skipped at once and the next one joined (nothing was sent there). A join that takes with no echo: left, the next
-- one tried; CHK.SILENT_RUN new ones such in a row (the names asked again, retryNames, come first and are not counted):
-- done(nil); they are skipped (silent) only when a later name echoes. done(name)
-- on the first echo, done(nil) when none echoed (or the cap switched channels off), done(nil, "noslot") when there was
-- no free slot to try one.
local function runControl(d, done)
	local n = lower(d.name)
	local again = retryNames(d) -- (before firstCandidate, which may forget the cursor)
	local fresh = firstCandidate(d)
	local seen, quiet, run, gave = {}, {}, 0, {}
	local c, new
	local mine = {} -- (this run's own mark, in controlOn too)
	d.run = mine
	-- the next name: one to ask again, else the next new one (past those asked already)
	local function pick()
		new = #again == 0
		if not new then return table.remove(again, 1) end
		local tries = 0
		while fresh and seen[lower(fresh)] and tries <= CHK.HEARD_MAX + 1 do
			fresh, tries = Mod.nextAfter(fresh), tries + 1
		end
		return fresh
	end
	local function step()
		local k = lower(c)
		if doubt[n] ~= d or d.run ~= mine then -- (a newer run took over while this one waited)
			if k and controlOn[k] == mine then controlOn[k] = nil end
			return
		end
		if not c or seen[k] or k == n then return done(nil) end
		-- (2.9.6) NEXT, joined again since the last control, gives way: it held the slot, and the control ended as "noslot".
		-- Asked once a run: a name the game keeps listed after a kick is not hammered.
		if not isListed(c) then
			for m in pairs(listed()) do
				if m ~= k and m ~= n and m ~= OLD_L and m ~= lower(W.CHANNEL) and Mod.isName(m) and not gave[m]
					and not doubt[m] and not controlOn[m] then
					gave[m], controlOn[k] = true, mine
					return leave(m, function() W.After(1, step) end, "makes-room-for-a-test")
				end
			end
		end
		seen[k] = true
		controlOn[k] = mine
		if W.FindLog then W.FindLog.Channel("control", n .. " " .. c) end
		local from = now()
		testName(c, function(ok, why)
			controlOn[k] = nil
			if doubt[n] ~= d then return end
			if ok == nil then
				if why == "closed" then return cancelAll() end
				if why == "noslot" then return done(nil, "noslot") end
				seen[k] = nil -- ("room": no D to send yet; the same name again)
				return W.After(CHK.RETRIES[1], step)
			end
			if not ok and why == "nojoin" and now() - limitLineAt < CHK.LIMIT_LINE + CHK.JOIN_GAP then
				return done(nil, "noslot") -- (the game's limit, not the name)
			end
			if new then d.cursor, d.tried = c, (d.tried or 0) + 1 end
			if ok then
				for _, q in ipairs(quiet) do stepOver(q, "silent") end
				return done(c)
			end
			local gone = k ~= lower(W.CHANNEL) and k ~= n and listed()[k] and c or nil
			local over
			if why == "nojoin" or lockedSince(k, from) then
				run = 0
				over = stepOver(k, lockedSince(k, from) and "lock" or "refused") -- (the cap)
			else
				quiet[#quiet + 1] = k
				if new then run = run + 1 end
				over = run >= CHK.SILENT_RUN
			end
			if over then
				if gone then leave(gone, nil, "its-test-is-over") end
				return done(nil)
			end
			if new then fresh = Mod.nextAfter(c) end
			c = pick()
			-- (the slot is the control's until its next name is in: Net.ChannelSlots joins no NEXT meanwhile)
			if c and not seen[lower(c)] and lower(c) ~= n then controlOn[lower(c)] = mine end
			-- (the next join only after the leave, which waits out a fight: else no slot, or a third name of ours; after
			-- CHK.AWAY_FAST names that let her in nowhere the joins are CHK.JOIN_GAP s apart)
			local pause = stepped > CHK.AWAY_FAST and from + CHK.JOIN_GAP - now() or 0
			if gone then return leave(gone, function() W.After(math.max(1, pause), step) end, "its-test-is-over") end
			if pause > 0 then W.After(pause, step) else step() end
		end)
	end
	c = pick()
	step()
end

-- An outage (B8 d): the doubted name and the control both failed. Nothing is dead or skipped, no strike; her channel D
-- rests CHK.REST s (doubling up to CHK.REST_MAX), she is back on her LIVE, and after the rest LIVE is tested once more
-- and the control runs again: retryNames first, then from the name after the last one it tried (the cursor).
local function outage(d)
	local n = lower(d.name)
	stats.outages = stats.outages + 1
	stats.controlsFailed = stats.controlsFailed + 1
	rest.untilT = now() + math.floor(rest.wait * (1 + math.random() * CHK.REST_JITTER))
	if W.FindLog then W.FindLog.Channel("outage", n .. " " .. rest.wait) end
	rest.wait = math.min(rest.wait * 2, CHK.REST_MAX)
	d.step, d.control, d.seq = #CHK.RETRIES - 1, nil, nil
	backTo(d)
	d.testAt = rest.untilT - CHK.RETRIES[#CHK.RETRIES]
	scheduleTest(d, rest.untilT)
end

-- She leaves name n (lower case) as the name she speaks on (B8 v4): LIVE moves to the name her control echoed on, else
-- to the next usable name; W.CHANNEL follows.
local function moveOff(n)
	if speak and lower(speak) == n then -- (the control's name, while a doubt runs: she speaks on the next usable name)
		local to = Mod.nextAfter(n)
		speak = (to and lower(to) ~= n and not doubt[lower(to)]) and to or nil
		for _, dd in pairs(doubt) do
			if type(dd.control) == "string" and lower(dd.control) == n then dd.control = speak or false end
		end
		if speak and live and lower(speak) == lower(live) then speak = nil end
	end
	if live and lower(live) == n then
		local to = speak or Mod.nextAfter(n)
		speak = nil
		if to and lower(to) ~= n then setLive(to) else live = nil end
	elseif speak and live and lower(speak) == lower(live) then
		speak = nil
	end
	if lower(W.CHANNEL) == n then W.CHANNEL = speak or Mod.current() or W.CHANNEL end
end

-- A name the doubt gives up without a death (B8 v4): kind "silent" (it lets her in, nothing comes back, the control
-- passed) or "refused" (the last look's rejoin did not take while CHK.DEAD_ON is false). Skipped by the ladder and
-- left; nothing saved, no strike. She speaks on the control's name.
local function giveUp(d, kind)
	local n = lower(d.name)
	doubt[n] = nil
	if kind == "silent" then stats.silent = stats.silent + 1 end
	stepOver(n, kind)
	if skip[n] and kind == "refused" then
		skip[n].keep = true
		if speak and Mod.aliveFor(lower(speak)) then keepRefused(lower(speak)) end -- (she speaks on a later name that works already)
	end
	if W.FindLog then W.FindLog.Channel(kind == "silent" and "silent" or "skipped", n .. " " .. kind) end
	moveOff(n)
	if isListed(d.name) or listed()[n] then leave(d.name, nil, LEFT[kind]) end
	rejoinLater(1)
end
local function silent(d) return giveUp(d, "silent") end

-- The last look's refusal (and the one-free-slot verdict's). game: the game's own refusal notice came for that join
-- (refusedAt, which only Net.Inbox's NOT_ALLOWED_IN_CHANNEL notice for the name sets; a refused send never counts):
-- dead only then and only while CHK.DEAD_ON is set. Without the notice (the join merely did not take), or with
-- CHK.DEAD_ON off: skipped (kind "refused"), never dead.
local function refusedName(d, game)
	stats.looksRefused = stats.looksRefused + 1
	if game and CHK.DEAD_ON then return Mod.kill(d.name, d.why) end
	return giveUp(d, "refused")
end

-- The last look (B8 v4 d): the control passed. Never within CHK.LOAD_QUIET s of a loading screen (it waits). (3.0.0) While she
-- hears others on the name, one more D there and no leaving; an echo ends the doubt, none: silent. Else she leaves
-- the doubted name and joins it once more (leaveFirst); one test D goes on the name she speaks on, and the look is judged when that D
-- comes back (no sooner than CHK.JOIN_GAP s after the rejoin; no echo in CHK.ECHO_WAIT s: nothing decided, the look runs
-- again after CHK.RETRIES[1] s). The rejoin did not take (room in the list, no lock told): refused (refusedName); it
-- took: one more D; an echo ends the doubt; none: silent.
local function lastLook(d)
	local n = lower(d.name)
	if doubt[n] ~= d then return end
	local quiet = now() - loadAt
	if quiet < CHK.LOAD_QUIET then return W.After(CHK.LOAD_QUIET - quiet + 1, function() lastLook(d) end) end
	local function again() W.After(CHK.RETRIES[1], function() lastLook(d) end) end
	-- one more D on the doubted name (t: when it was joined again, nil: she never left it), and the verdict
	local function lastTest(t)
		testName(d.name, function(ok, why)
			if doubt[n] ~= d then return end
			if ok then return well(d) end
			if ok == nil then
				if why == "closed" then return cancelAll() end
				return again()
			end
			if why == "nojoin" then return refusedName(d, t ~= nil and (refusedAt[n] or -1e9) >= t) end
			silent(d)
		end, t)
	end
	if hears(n) then
		stats.looksInside = stats.looksInside + 1
		return lastTest()
	end
	leaving[n] = true
	leaveFirst(d.name, function()
		leaving[n] = nil
		if doubt[n] ~= d then return end
		if not Mod.tester() or Mod.off() then return cancelAll() end
		if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
		-- (still listed: the leave did nothing, so what follows is no new join; counted, to tell the two apart)
		if isListed(d.name) then stats.looksStuck = stats.looksStuck + 1 end
		local t = now()
		if not joinName(d.name) then return again() end -- (no free slot now: the look waits)
		local function judge()
			if doubt[n] ~= d then return end
			if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
			if now() - limitLineAt < CHK.LIMIT_LINE + CHK.JOIN_GAP then return again() end -- (the limit, not the name)
			if now() - loadAt < CHK.LOAD_QUIET then return again() end -- (a loading screen came meanwhile)
			local game = (refusedAt[n] or -1e9) >= t -- (the game's own refusal notice for this join)
			if game or not isJoined(d.name) then return refusedName(d, game) end
			stats.looksTook = stats.looksTook + 1
			lastTest(t)
		end
		-- (B8 v4 b) the control's D after the rejoin: the game answers in order, so its echo means the rejoin was answered
		local ctl = speak or (type(d.control) == "string" and d.control) or nil
		if not ctl or lower(ctl) == n then return W.After(CHK.JOIN_GAP, judge) end
		testName(ctl, function(ok, why)
			if doubt[n] ~= d then return end
			if ok == nil and why == "closed" then return cancelAll() end
			if not ok then return again() end -- (no echo: nothing is decided)
			local wait = t + CHK.JOIN_GAP - now()
			if wait > 0 then W.After(wait, judge) else judge() end
		end)
	end)
end

-- The control with one name at a time (B8 v3, one free slot): after the tests she leaves her LIVE, joins the next name
-- and sends her D there. Its echo: she stays there (never back to a failed name); the old name is dead when its join
-- was refused at the third test, else silent. None: an outage, back to LIVE. (2.9.6) After an outage one known name goes
-- before the new one: the first of retryNames, else NEXT (with one slot she hears nobody there while she rests).
local function control(d)
	local n = lower(d.name)
	local again = d.cursor and (retryNames(d)[1] or Mod.nextAfter(d.name)) or nil -- (before firstCandidate, which may forget the cursor)
	-- (from the cursor, as the control with a free slot: after an outage the name after the last one tried, never NEXT
	-- again and again while NEXT is one that failed too)
	local fresh = firstCandidate(d)
	if again and (again == fresh or lower(again) == n) then again = nil end
	if not fresh or lower(fresh) == n then fresh = nil end
	if not (again or fresh) then return outage(d) end
	local function ask(nx, from)
		controlOn[lower(nx)] = true
		if W.FindLog then W.FindLog.Channel("control", n .. " " .. nx) end
		local function dropped() -- (a lock or a close ended the doubt first: nx is not under the control any more)
			if doubt[n] == d then return false end
			controlOn[lower(nx)] = nil
			return true
		end
		leave(from, function()
			if dropped() then return rejoinLater(1) end -- (the leave waited out a fight)
			speak, W.CHANNEL = nx, nx
			W.After(1, function()
				if dropped() then return end
				W.CheckChannel(false)
				testName(nx, function(ok, why)
					controlOn[lower(nx)] = nil
					if doubt[n] ~= d then return end
					if ok ~= nil and nx == fresh then d.cursor, d.tried = nx, (d.tried or 0) + 1 end -- (the next control goes on after it)
					if ok then
						stats.controlsPassed = stats.controlsPassed + 1
						d.control = nx
						if d.lastRefused and not lockedSince(n, d.firstAt) then return refusedName(d, d.gameRefused) end
						if lockedSince(n, d.firstAt) then return Mod.lock(d.name, "notice") end
						return silent(d)
					elseif why == "closed" then
						cancelAll()
					elseif ok == false and nx ~= fresh and fresh then
						ask(fresh, nx)
					else
						outage(d)
					end
				end)
			end)
		end, "tests-another-name")
	end
	ask(again or fresh, d.name)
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
	-- (one free slot: the third test makes its own join, so that its refusal can be seen: B8 v3; not while she hears others there)
	if d.seq and d.step == #CHK.RETRIES - 1 and isListed(d.name) and not d.rejoin and not hears(n) then
		d.rejoin, d.rejoinAt = true, now()
		return leaveFirst(d.name, function() runStep(d) end)
	end
	d.rejoin = nil
	d.testAt = now()
	local from = d.rejoinAt or d.testAt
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
		d.gameRefused = d.lastRefused and (refusedAt[n] or -1e9) >= from -- (the game's own notice for that join)
		if d.lastRefused then d.refused[n] = true end
		d.step = d.step + 1
		if d.step >= #CHK.RETRIES then return verdict(d) end
		scheduleTest(d, d.testAt + CHK.RETRIES[d.step + 1])
	end)
end

-- (B8 v4) A sign inside the loading screen's quiet counts for nothing, but it is not forgotten: once the quiet is over the
-- name she speaks on is looked at again, and only what happens then is a sign. Not joined: joined again. Joined: her D is
-- tested there once (B8's test allowance), so a name that still takes no send, or echoes nothing, goes in doubt. Without
-- this an open driver whose shift opened within CHK.LOAD_QUIET s of her login waited for Net.Base's next join or echo
-- check a minute later (81 s on a Horde WuberNet the game kills silently, 13 Dec 2026), while the spec wants about 15 s.
local quietLook = {} -- [lower name] = the look after the quiet that is due (a reset forgets it)
local function lookAfterQuiet(n)
	if quietLook[n] then return end
	local function look()
		if quietLook[n] ~= look then return end
		local wait = loadAt + CHK.LOAD_QUIET + 1 - now()
		if wait > 0 then return W.After(wait, look) end -- (another loading screen came meanwhile)
		quietLook[n] = nil
		if not Mod.tester() or Mod.off() or lower(W.CHANNEL) ~= n then return end
		if doubt[n] or controlOn[n] or skipped(n) or deadNow(state(), n) then return end
		if isJoined(W.CHANNEL) then
			return testName(W.CHANNEL, function(ok, why)
				if ok == false then Mod.sign(n, why) end
			end)
		end
		if BaseMod.resetJoinTry then BaseMod.resetJoinTry() end
		W.CheckChannel(true)
	end
	quietLook[n] = look
	look()
end

local LOCK_WHY = { banned = true, password = true, kicked = true, out = false }

-- (2.9.17) Whether her own message came back on that name, or others were heard there, since she joined it (Net.Base joinAnswered).
function Mod.provenIn(n) return math.max(echoS[n] or -1e9, othersAt[n] or -1e9) > (BaseMod.joinedAt(n) or -1e9) end

-- (2.9.17) The game does not let her into the name she was to be in: its own notice for our own join says so, and nothing else
-- does. A message that came back does not: a slow or busy chat returns messages on a name that works. Nothing can come of a refused
-- name now, so she goes on to the next usable one at once, driver and rider alike, also just after a login or a /reload. (With
-- CHK.DEAD_ON a refused name is tested first, as before: Mod.kill needs those tests.) Returns whether she went on.
-- (2.9.17) Whoever is refused at login is on the next name seconds before the drivers of the refused one, who take it as their
-- second name a few seconds after their first: they have missed the D that was said there, and the next one is minutes away.
-- So a refused driver's next D is brought forward, once; one timer, whatever the number of refusals.
local againOn = false
local function sayAgain()
	againOn = false
	local B = W.Mod("Net.Beacons")
	if W.CHANNEL_CYCLE_ON and W.OnNetwork() and Mod.tester() and B.dSoon then B.dSoon() end
end
local function turnAway(n, name)
	if CHK.DEAD_ON or n == OLD_L or n ~= lower(W.CHANNEL) or doubt[n] or controlOn[n] or deadNow(state(), n) or skipped(n) then return false end
	if not BaseMod.turnedAway(n) then return false end
	stats.away = stats.away + 1
	if not againOn then againOn = true W.After(CHK.AWAY_AGAIN * (1 + math.random() / 3), function() W.Safe("say again", sayAgain) end) end
	stepOver(n, "refused")
	if skip[n] then skip[n].keep = true end
	if W.FindLog then W.FindLog.Channel("skipped", n .. " refused") end
	if BaseMod.fb then BaseMod.fb.pingLost = true end -- (the question she had for it was lost)
	moveOff(n)
	leave(name, nil, LEFT.refused)
	local wait = stepped > CHK.AWAY_FAST and CHK.JOIN_GAP or CHK.AWAY_NEXT
	if stepped > CHK.AWAY_FAST then BaseMod.slowUntil = now() + wait - 0.05 end -- (W.CheckChannel and Net.ChannelSlots join nothing before)
	rejoinLater(wait)
	return true
end

-- A dead sign for a name of ours (open drivers only). why: "refused" (the game refused a join), "nojoin" (a join that
-- did not take with room), "lost" (a send the game refused), "noecho", "out" (put out of it); "banned", "password",
-- "kicked" are locks (Mod.lock). A sign within CHK.LOAD_QUIET s of a loading screen is not counted (her name is
-- looked at again once the quiet ends: lookAfterQuiet). A sign never
-- makes her leave (B8 v3): the name goes in doubt; with a free slot the control runs at once (she speaks where it
-- echoes), and the name is tested in place after 20, 40 and 80 s. After the third failed test the verdict.
function Mod.sign(name, why)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	if why == "refused" then refusedAt[n] = now() end
	-- (Net.ChannelSlots, when in the build: counts the signs for the netreport; a rider's failed or refused join waits
	-- there, B13: she never tests)
	local CS = slotsMod()
	local gate = not (CS and type(CS.signGate) == "function" and CS.signGate(name, why) == false)
	-- (a lock is written down for every role, a rider's too: Net.ChannelSlots' lock wait reads it; Mod.lock does nothing
	-- more for her)
	if LOCK_WHY[why] then return Mod.lock(name, why) end
	if W.CHANNEL_CYCLE_ON and why == "refused" and turnAway(n, name) then return true end
	if why == "refused" and not Mod.tester() and Mod.lookDue(n) then skipName(n, "refused") end -- (a rider's look: refused again)
	if not gate then return false end
	if not W.CHANNEL_CYCLE_ON or not Mod.tester() then return false end
	if deadNow(state(), n) or skipped(n) then return false end
	local t = now()
	if t - loadAt < CHK.LOAD_QUIET then
		if why ~= "out" then lookAfterQuiet(n) end -- (looked at again when the quiet ends)
		return false
	end
	if doubt[n] or controlOn[n] then return false end -- (being tested: the same trouble told again)
	-- (Fable's sweep, M4) a sign about a name she does not speak on (NEXT, a name Net.ChannelSlots holds or has left) is
	-- no doubt about her voice: a join of it that was refused or did not take steps over that name (NEXT is then the next
	-- usable name by itself); any other sign there is not hers to judge.
	if n ~= lower(W.CHANNEL) and n ~= lower(live) and n ~= lower(speak) then
		if why == "nojoin" or why == "refused" then stepOver(n, "refused") end
		return false
	end
	if n == OLD_L then return false end -- (faction first: never her LIVE; the bridge's own failures are Net.ChannelSlots')
	-- (job 5202's finding) she speaks on the name an older doubt's control echoed on, and that name gives a sign too: the
	-- older doubt's name (which failed its tests and is held only for them) is given up now, so its slot is free and this
	-- control runs at once, not after three tests in place (about 155 s)
	local gone = {}
	for _, old in pairs(doubt) do
		if type(old.control) == "string" and lower(old.control) == n then
			gone[#gone + 1] = lower(old.name)
			giveUp(old, old.lastRefused and "refused" or "silent")
		end
	end
	stats.signs = stats.signs + 1
	stats.doubts = stats.doubts + 1
	local real = Mod.Name(Mod.indexOf(n)) or name
	local d = { name = real, step = 0, firstAt = t, firstReal = clock(), why = why, testAt = t, refused = {} }
	if why == "nojoin" or why == "refused" or refusedAt[n] then d.refused[n] = true end -- (the game refused it this session)
	doubt[n] = d
	if W.FindLog then W.FindLog.Channel("suspect", n .. " " .. tostring(why)) end
	scheduleTest(d, t + CHK.RETRIES[1])
	-- (the given-up name's leave goes out now, but the game lists it until its answer comes, a fight later: counted now
	-- it took the control's slot and she waited for the three tests in place, about 155 s)
	local waited = 0
	local function start()
		if doubt[n] ~= d then return end
		local list, count = listed()
		for _, g in ipairs(gone) do
			if list[g] and waited < CHK.LEAVE_WAIT then
				waited = waited + 1
				return W.After(1, start)
			end
		end
		-- (her tests need a slot of their own for a name she is not in; one free slot: the tests first, then the control alone)
		if Mod.limit() - count - (list[n] and 0 or 1) < 1 then
			d.seq = true
			return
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
	end
	start()
	return true
end

-- A lock (B8 v3): anything a player can do to a name (a password, a ban, a kick, or being put out twice in 10
-- minutes; the game's password dialog for a name of ours). Skipped by the ladder at once: left, nothing saved, no test,
-- no strike. She goes to the next usable name, nothing else (B8 v4). Open drivers only (a rider's lock: Mod.lockWait).
function Mod.lock(name, why)
	local n = lower(name)
	if not n or not Mod.isName(n) then return false end
	lockAt[n] = now()
	if n ~= OLD_L then Mod.lastBad = now() end
	if not W.CHANNEL_CYCLE_ON or not Mod.tester() then return false end
	if deadNow(state(), n) or skipped(n) then return false end
	stepOver(n, "lock")
	stats.locks = stats.locks + 1
	doubt[n] = nil
	controlOn[n] = nil
	if W.FindLog then W.FindLog.Channel("locked", n .. " " .. tostring(why)) end
	moveOff(n)
	leaving[n] = true
	leave(name, function()
		leaving[n] = nil
		rejoinLater(3) -- (the next usable name, unless off)
	end, LEFT.lock)
	return true
end

local function isMe(who)
	return type(who) == "string" and who ~= "" and type(W.Key) == "function" and type(W.Me) == "function"
		and W.Key(who) == W.Key(W.Me())
end

-- Net.Inbox: a channel notice of ours (B8 v3, locks). kind: the client's notice type; user: true for a
-- CHAT_MSG_CHANNEL_NOTICE_USER notice, which is a lock only when target is this character (or, for a kind in
-- CHK.LOCK_NOTICES.userAny, a password set on a name she is in by anybody but herself; on WuberNet she owns, Net.Base
-- clears it instead, as released). Matches kinds, never words.
function Mod.notice(kind, name, user, target, who)
	if not W.CHANNEL_CYCLE_ON or type(kind) ~= "string" then return false end
	if user and kind == "OWNER_CHANGED" then -- (who owns a name of ours: the game's own notice, the new owner named)
		local n = lower(name)
		if n and Mod.isName(n) then
			local named = (type(target) == "string" and target ~= "") and target or who
			owned[n] = isMe(named) or nil
		end
		return false
	end
	local any = user and CHK.LOCK_NOTICES.userAny[kind]
	if any then
		local n = lower(name)
		if not n or not Mod.isName(n) or not listed()[n] or isMe(who) then return false end
		-- (on WuberNet she owns, Net.Base clears it, as released: owner by the game's OWNER_CHANGED for that name, and
		-- able to clear (IsDisplayChannelOwner alone speaks of the channel shown in the channel pane, any channel))
		-- (faction first: only where WuberNet is still the name she speaks on, the old path; the bridge's WuberNet is a
		-- lock like any name of ours, so it is skipped and NEXT held again)
		if n == CHK.OLD:lower() and lower(W.CHANNEL) == n and owned[n] and type(IsDisplayChannelOwner) == "function"
			and select(2, pcall(IsDisplayChannelOwner)) == true then
			return false
		end
		return Mod.lock(name, any)
	end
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
	moveOff(n) -- (the name she speaks on is her LIVE now)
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
		end, LEFT[why] or "it-stayed-silent")
	end
	if (delay or 0) > 0 then W.After(delay, go) else go() end
	return true
end

-- (for Net.ChannelSlots) The names this module holds beside the one she speaks on now: the control's candidate, the look
-- down's name, the doubted name tested in place. They take NEXT's slot: while Mod.waiting() is true NEXT is not joined
-- (two Wuber names at most, always).
function Mod.holds()
	local out, seen, here = {}, {}, lower(W.CHANNEL)
	for k in pairs(controlOn) do if k ~= here and not seen[k] then seen[k] = true; out[#out + 1] = k end end
	for k in pairs(doubt) do if k ~= here and not seen[k] then seen[k] = true; out[#out + 1] = k end end
	table.sort(out)
	return out
end
function Mod.waiting() return #Mod.holds() > 0 end

-- (for Net.ChannelSlots) Whether her channel D rests after an outage (B8): D field 27 and the table header's place are
-- empty meanwhile (B12).
function Mod.resting()
	return now() < rest.untilT
end

-- (B8 v4 c, for Net.ChannelSlots' riderFailed) Whether the game told this client of a lock on name since session time t
-- (a password asked or refused, a ban or a kick naming her), and the wait the ladder gives a rider for it:
-- CHK.SKIP[1], [2], [3] for the first, second and third such lock of that name this session (memory only).
function Mod.lockedSince(name, t)
	local n = lower(name)
	return n ~= nil and lockedSince(n, t or -1e9)
end
function Mod.lockWait(name)
	local n = lower(name) or "?"
	riderLocks[n] = (riderLocks[n] or 0) + 1
	return ladder(n, riderLocks[n])
end

-- (B8 v4 a) The game asks for the password of a name of ours (CHK.PASSWORD.event), or answered a join of one with a wrong
-- password: a lock (for an open driver; a rider's is remembered for Mod.lockWait), and the game's password dialog for
-- THAT name is closed at once and again at the next frame (never another channel's dialog, never the player's own /join
-- of something else, never a Wuber-like name outside this faction's walk). Returns whether the name was ours.
local SPREAD = "Net.ChannelSpread"
function Mod.passwordAsked(name)
	local n = lower(name)
	local spread = W.modules[SPREAD] and W.Mod(SPREAD) or nil
	local stop = spread ~= nil and spread.isName(n) -- (2.9.9: a stop of Net.ChannelSpread; its box is closed the same way)
	if not W.CHANNEL_CYCLE_ON or not n or not (Mod.indexOf(n) or n == OLD_L or stop) then return false end
	local function close()
		if not CHK.PASSWORD.dialog or type(StaticPopup_Hide) ~= "function" then return end
		-- (never in a fight: the dialog is closed once it is over)
		if type(W.InCombat) == "function" and W.InCombat() then
			if type(W.AfterCombat) == "function" then W.AfterCombat(close) end
			return
		end
		pcall(StaticPopup_Hide, CHK.PASSWORD.dialog, name)
	end
	close()
	W.After(0, close)
	if stop then spread.locked(n) return true end
	lockAt[n] = now()
	Mod.lock(name, "password")
	return true
end

-- The look down (B8 v4 e): while she is an open driver, not in a doubt, a rest, a hold or the CHK.LOAD_QUIET s after a
-- loading screen, with two slots: when a usable name L lies below the name she speaks on (of several the one tested longest
-- ago; a dead name older than CHK.DEAD_LIFE and a silent one count here only), she tests it, lookWait() s apart: she leaves NEXT, joins L, sends one
-- test D there (the tests' allowance) and looks CHK.ECHO_WAIT s. Echo: L is her LIVE from that second (she leaves the
-- old name). Join refused, a lock notice or no echo: L is skipped by the ladder and NEXT joined again; she never stopped
-- speaking on LIVE. Nothing saved, no sign, no strike. Returns true when a look started.
-- first (2.9.17): the look at the start of a shift that passed over a name kept as refused (Mod.startLook): only at such a name,
-- also inside the loading screen's quiet (it can only find the name open again), and no step of CHK.LOOK_BACK.
function Mod.lookDown(first)
	if look or not W.CHANNEL_CYCLE_ON or not Mod.tester() or Mod.off() then return false end
	if next(doubt) ~= nil or speak or next(controlOn) ~= nil then return false end
	local t = now()
	if t < rest.untilT or t < holdUntil or not first and (t < lookDueAt or t - loadAt < CHK.LOAD_QUIET) then return false end
	local here = W.CHANNEL
	local hi = Mod.indexOf(here)
	if not hi or not isJoined(here) then return false end
	local s = state()
	-- (2.9.11: of several the one she tested longest ago, the lowest first: one lost message may have sent her past the name
	-- the others are on)
	local L, best
	for i = 1, hi - 1 do
		local m = Mod.Name(i)
		local at = lookedAt[lower(m)] or -1e9
		if usable(m, s, true) and (not best or at < best) and (not first or skip[lower(m)] and skip[lower(m)].kept) then L, best = m, at end
	end
	if not L then return false end
	local list, count = listed()
	local nx = Mod.nextAfter(here)
	local heldNext = nx and lower(nx) ~= lower(here) and lower(nx) ~= lower(L) and list[lower(nx)] and nx or nil
	if not heldNext and list[OLD_L] then heldNext = CHK.OLD end -- (the bridge holds NEXT's slot: it gives way the same)
	if Mod.limit() - count + (heldNext and 1 or 0) < 1 then return false end -- (no slot for it)
	local k = lower(L)
	lookedAt[k] = t
	if not first then backs = backs + 1 end
	lookAgain()
	look = { name = L, from = here }
	controlOn[k] = true
	stats.lookDowns = stats.lookDowns + 1
	if W.FindLog then W.FindLog.Channel("look", lower(here) .. " " .. k) end
	local mine = look
	local function done(ok, why)
		if look ~= mine then return end
		look = nil
		controlOn[k] = nil
		if ok and lower(W.CHANNEL) == lower(here) and Mod.tester() then
			stats.lookDownsMoved = stats.lookDownsMoved + 1
			if s.dead[k] then s.dead[k] = nil end -- (an old dead name that echoes again is alive)
			skip[k] = nil
			setLive(L)
			W.CHANNEL = L
			if isListed(here) then leave(here, nil, "an-earlier-name-works-again") end
			return
		end
		if ok == false then -- (nil: the look could not run, nothing is marked)
			skipName(k, (lockedSince(k, t) and "lock") or (why == "nojoin" and "refused") or "silent")
		end
		-- (also after an echo she can no longer move to: LIVE moved meanwhile, or she closed)
		if lower(W.CHANNEL) ~= k and listed()[k] then leave(L, nil, "its-test-is-over") end
		if heldNext then W.After(1, function() if not look then joinName(heldNext) end end) end
	end
	-- (still listed from before, a leave the game did not take: left first, or the look would test that deaf entry again; one
	-- she hears others on is not deaf)
	local function go()
		if not isListed(L) or hears(k) then return testName(L, done) end
		leaveFirst(L, function() testName(L, done) end)
	end
	if heldNext then leaveFirst(heldNext, go) else go() end
	return true
end

-- (2.9.17) A shift that started past a name kept as refused looks at it CHK.START_LOOK s later, once her own message has come
-- back on the name she speaks on (five tries; then the steps of CHK.LOOK_BACK). A name that lets everybody in again gets its
-- drivers back within seconds of their next shift, so those who were refused and those who were not still meet.
function Mod.startLook()
	local kept = false
	for _, e in pairs(skip) do kept = kept or e.kept == true end
	if not kept or not live then return end
	local tries, at = 0, now()
	local function go()
		tries = tries + 1
		if not Mod.tester() or not live or (echoedSince(live, at) and Mod.lookDown(true)) or tries >= 5 then return end
		W.After(CHK.START_LOOK, go)
	end
	W.After(CHK.START_LOOK, go)
end

local ticking = false
local function tick()
	W.Safe("channel look down", Mod.lookDown)
	W.After(CHK.LOOK_TICK, tick)
end

-- The place of a name of this faction's walk (nil: not one of ours).
function Mod.indexOf(name)
	local n = lower(name)
	if not n then return nil end
	for i = 1, CHK.PLACES do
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

-- One echo check: the send at t on name comes back within CHK.ECHO_WAIT s, else a dead sign. One runs at a time; the
-- newest send made meanwhile is checked when it ends.
local function echoCheck(name, t)
	local n = lower(name)
	echo.pending = true
	W.After(math.max(1, t + CHK.ECHO_WAIT - now()), function()
		echo.pending = false
		local nx = echo.next
		echo.next = nil
		if not (echoedSince(name, t) or lastThrottle >= t) and lower(W.CHANNEL) == n and W.OnNetwork() then
			Mod.sign(name, "noecho")
			return
		end
		local k = nx and lower(nx.name)
		if k and not doubt[k] and not controlOn[k] then echoCheck(nx.name, nx.t) end
	end)
end

-- Net.Base, after every channel send the game took (name: where it went; test: one of B8's tests, which watch their own
-- echo): check that it comes back (a live channel echoes our own message at once; none within CHK.ECHO_WAIT s is a dead
-- sign). Every send is checked (the check costs nothing; a sign only starts the control, which decides): checked now and
-- then only, a driver muted just after a send went on unseen until her next beacon, about five minutes. Only a send
-- that passed the budget and the game took gets here (a dropped or throttled one never does); open drivers only; never
-- for a name in doubt or under the control.
function Mod.sent(name, test)
	if not W.CHANNEL_CYCLE_ON or test or not Mod.tester() then return end
	name = name or W.CHANNEL
	local n = lower(name)
	if not n or doubt[n] or controlOn[n] then return end
	if echo.pending then echo.next = { name = name, t = now() } return end
	echoCheck(name, now())
end

local function prune(t)
	local keep = {}
	for _, at in ipairs(sentAt) do
		if t - at < 60 then keep[#keep + 1] = at end
	end
	sentAt = keep
	return #keep
end

-- (2.9.19) A driver who changes state at every summon fills the minute with her D alone, and her VIG proof for the channel was
-- dropped every time. While one waits (Mod.proofFirst, a time set by Net.Vig, a few seconds at most) a D leaves the minute's
-- last place to it: the D goes when the next place is free, as it does whenever the minute is full.
local function proofPlace(t)
	return (type(Mod.proofFirst) == "number" and t < Mod.proofFirst) and 1 or 0
end

-- Whether a D would pass now (Net.Beacons' dirty flag): no hold, no outage rest, room in the minute. proof: the same for a
-- VIG proof (Net.Vig).
function Mod.room(proof)
	if not W.CHANNEL_CYCLE_ON then return true end
	local t = now()
	return t >= holdUntil and t >= rest.untilT and prune(t) < CHK.PER_MIN - (proof and 0 or proofPlace(t))
end

-- Net.Transport, before every channel send: false = over Wuber's own channel budget, inside a hold or an outage's rest:
-- drop it (whispers never wait for it, and it costs the outbox nothing). kind: the message's kind; an X (closed) always
-- goes, past the budget and past a hold. test: one of B8's tests (name: where it goes): outside the minute's budget, in
-- the tests' own allowance (CHK.TEST_MAX in CHK.TEST_WINDOW s), past an outage's rest, never past a hold (B5 v3). Mod.copyTo
-- (Net.ChannelScale): the lower name her D's copies go to; a send there while no test runs is a copy. A D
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
	-- (faction first: the bridge's sends on WuberNet are no tests: B4, inside the one minute's budget)
	if test and lower(name) == OLD_L then test = false end
	-- (2.9.11) her D's copy on the name she holds beside her LIVE: no test (none runs there), its own allowance, no part of
	-- the minute's budget; dropped in a hold or a rest, and never sent again for its own sake
	if test and Mod.isCopy(name, kind) then
		local keep = {}
		for _, at in ipairs(copiesAt) do if t - at < CHK.COPY_WINDOW then keep[#keep + 1] = at end end
		copiesAt = keep
		if t < holdUntil or t < rest.untilT or #keep >= CHK.COPY_MAX then
			stats.copiesHeld = stats.copiesHeld + 1
			return false
		end
		keep[#keep + 1] = t
		stats.copies = stats.copies + 1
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
	elseif prune(t) >= CHK.PER_MIN - (kind == "D" and proofPlace(t) or 0) then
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
-- brief: only live, inDoubt, resting, restLeft, lookIn, paused and pausedUntil, in one kept table (the driver's Reach row asks every 5 seconds).
local briefly = {}
-- s to the next look at the walk's first name (nil: she speaks there, or nothing is due)
local function lookIn()
	return live and not isFirst(lower(live)) and lookDueAt < 1e17 and math.max(0, lookDueAt - now()) or nil
end
function Mod.status(brief)
	local s = state()
	local cur, i = Mod.current()
	if brief then
		local n = 0
		for _ in pairs(doubt) do n = n + 1 end
		briefly.live, briefly.inDoubt, briefly.resting, briefly.paused = cur, n, now() < rest.untilT, pausedNow(s)
		briefly.pausedUntil = briefly.paused and s.pausedUntil or nil
		briefly.restLeft = math.max(0, rest.untilT - now())
		briefly.lookIn = lookIn()
		return briefly
	end
	local dead, oldest = {}, nil
	for n, at in pairs(s.dead) do
		dead[#dead + 1] = n
		if type(at) == "number" and (not oldest or at < oldest) then oldest = at end
	end
	table.sort(dead)
	local paused = pausedNow(s)
	local skips = {}
	for _, k in ipairs({ "lock", "refused", "silent" }) do skips[k] = stats.skips[k] or 0 end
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
		-- (B15 v4) skips by kind, last looks, looks down, tests that could not be sent, test sends
		skips = skips, skippedNow = skippedNow, lookDowns = stats.lookDowns, lookDownsMoved = stats.lookDownsMoved,
		looksRefused = stats.looksRefused, copies = stats.copies, copiesHeld = stats.copiesHeld,
		looksTook = stats.looksTook, looksStuck = stats.looksStuck, looksInside = stats.looksInside, silent = stats.silent, testsUnsent = stats.testsUnsent, testSends = stats.testSends,
		live = cur, speaking = W.CHANNEL, resting = now() < rest.untilT, note = s.live,
		restLeft = math.max(0, rest.untilT - now()), -- s until the rest ends (UI.Driver.Reach counts it down)
		-- s to the next look at a lower name; nil on the first name, and before a start
		lookIn = lookIn(),
	}
end
W.ChannelStatus = Mod.status

-- The same as one line: "world=eu-pve|H name=WuberRideH #1 joined=yes kills24=0 dead=- paused=no ...".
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
	sentAt, holdUntil, hold, lastThrottle, leaving, doubt, echoS, othersAt = {}, 0, CHK.HOLD, -1e9, {}, {}, {}, {}
	copiesAt, Mod.copyTo = {}, nil
	testsAt, testSentAt, leftAt, held, outAt, refusedAt, lockAt = {}, {}, {}, {}, {}, {}, {}
	recalled, retoldAt, BaseMod.slowUntil = nil, -1e9, nil
	loadAt, echo = -1e9, { pending = false }
	speak, controlOn, rest, Mod.dirty = nil, {}, { untilT = -1e9, wait = CHK.REST }, false
	for k, v in pairs(stats) do stats[k] = type(v) == "table" and {} or 0 end
	skip, skipLevel, noneUntil, stepped, unheld = {}, {}, -1e9, 0, {}
	limitSeen, limitLineAt = nil, -1e9
	quietLook = {}
	Mod.lastBad, Mod.lastEcho = nil, nil
	live, lookDueAt, look, wasOpen, wasOff, riderLocks, owned = nil, 1e18, nil, false, false, {}, {}
	backs, firstSince, lookedAt = 0, nil, {}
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
	text = W.Str(text) -- (a line the client keeps secret is no limit line)
	if not W.CHANNEL_CYCLE_ON or not text then return end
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
W.On("PLAYER_LOGIN", function()
	W.Safe("channel name", Mod.sync)
	if not ticking then
		ticking = true
		W.After(CHK.LOOK_TICK, tick)
	end
end)
W.On(CHK.PASSWORD.event, function(name)
	name = W.Str(name)
	if W.CHANNEL_CYCLE_ON and name then Mod.passwordAsked(name) end
end)
