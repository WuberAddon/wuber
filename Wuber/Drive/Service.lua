-- Module: Drive.Service
-- Purpose: Open/pause, price, place, service, caster, summoners, who casts, soul shards, advert
--   targets.
-- API: W.Drive, DR.refusals, DR.adPosted, DR.IsOpen, DR.Selling, DR.Mode, DR.RaidOn, DR.IsPaused,
--   DR.AutoPauseReason, DR.AutoPauseLine, DR.AutoPauseCheck (driver auto pause),
--   DR.CREW_NEED, DR.CREW_LINE, DR.CrewHere, DR.CrewShort, DR.CrewOffline (Open needs the crew, 2.4.8),
--   DR.InviteMissingCrew, DR.CrewRefusalButtons (2.6.2: refusal buttons when crew is short),
--   DR.CrewWaitLine (2.5.1: a crew member relogging),
--   DR.CrewParked, DR.CrewStops, DR.CrewHold, DR.CrewParkedLine, DR.CrewOnCall (2.5.1/2.6.2: "Keep driving with clickers offline", "Open with my crew on call"),
--   DR.ClickersOfflineWire, DR.ClickersOfflineHeard (2.5.1: a crew window follows its captain's setting),
--   DR.TakesNext, DR.TakeNextWire, DR.TakeNextHeard, DR.ClearTakeNext, DR.TakeNextKnown ("Take the next rider while one is on the way",
--   for the summons of two Warlocks: a crew window follows its captain's setting),
--   DR.TakesTurns, DR.TakeTurnsWire, DR.TakeTurnsHeard, DR.ClearTakeTurns, DR.TurnsByShards (2.9.1 "Take turns": the cast
--   order by Soul Shards, CFG field 16),
--   DR.WuberHourWindow, DR.WuberHourOptedIn, DR.WuberHourActive, DR.WuberHourJoinToday, DR.WuberHourSkipToday,
--   DR.WuberHourSetAuto, DR.EffectivePrice, DR.WuberHourWire, DR.WuberHourHeard, DR.ClearWuberHour, DR.CheckWuberHourNudge, DR.WuberHourAdvertDue (2.9.1 WUBER HOUR, CFG field 17),
--   DR.SetOpen, DR.LeadOpen, DR.OpenedBy, DR.LeadSign, DR.LeadClosed, DR.OpenSaid (2.9.6: the leading crew Warlock's Open and Close), DR.LeadCasts (2.9.6: two captains, the leader summons first), DR.SetPaused, DR.LastRide, DR.SetLastRide, DR.UnfinishedCount, DR.LastRideOwed, DR.CheckLastRide, DR.SetPrice, DR.SetDest, DR.SetService, DR.SetCaster, DR.NameOf,
--   DR.Summoners, DR.SetSummoners, DR.AddSummoner, DR.FillTurns, DR.RemoveSummoner, DR.SetOpt, DR.CastOrder,
--   DR.MainCaster, DR.CanCast, DR.MayCast, DR.NextCaster, DR.Payee, DR.FareOpen, DR.PayeeHasApp, DR.WhoIs,
--   DR.TeamShards, DR.ShardsChanged, DR.AdTargets, DR.NextAd, DR.MarkAdvert, DR.AdvertDue,
--   DR.AdvertText, DR.CheckAdvert
-- Internals: myKey, o, AUTO_LINES, autoSeen, parkFrom, clickersOffline, onCallFrom, hasTwoCrew, crewOnCall, missingCrew,
--   crewTurns, heldUp, knownShards, turnsShared, byShards, LINE_EVERY, lineTold, lineDue, AGAIN_EVERY,
--   leadSign, openSaid, freshSaid, againAt, againDue, sayAgain, tellClosed, leadCasts, led, leadCaster, leadMoved
-- Uses: (none)
-- Later: (none)
-- Events: listens On BAG_UPDATE_DELAYED, On PLAYER_FLAGS_CHANGED, On PLAYER_ENTERING_WORLD, On PARTY_LEADER_CHANGED, On GROUP_ROSTER_UPDATE,
--   On GROUP_LEFT, Listen ADVERT, Listen WUBER_HOUR_CHANGED, login; fires DRIVE_CREW, SETTINGS
-- Standalone: no
-- Test: tests/drive/service_test.lua
-- From: Drive_Service.lua 1-602 (Wuber 2.2.1)
--
-- Drive_Service: running the service as one crew (Ritual Rides' Service.lua and the settings
-- side of its Commands.lua).
--
--   Open / Pause, price, place, service name, caster and habits: set here, shared with the
--   crew (CFG, PAU, SVC). Open is W.Char().drive (GO ONLINE).
--   The main caster: one Warlock summons (W.Char().caster, "" = whoever clicks); when it
--   cannot (no shard, cooldown, not in the group, silent 45 s) the next crew Warlock by name
--   takes over, and hands back when it can again.
--   Soul Shards: a warning at opts.lowShards and each lower count; the crew's total.
--   Adverts: which joined channel is next, and the reminder when one is due.
--   Blocked players: never invited, listed or served; shared BLK/UBL; told why once in 10 min.
--   DR.Readiness(): the "Ready to drive" card. DR.Tick(): once a second.

local _, W = ...
local Mod = W.Module("Drive.Service", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str, num = W.Plain, W.Str, W.Num

DR.refusals = DR.refusals or {}
DR.adPosted = DR.adPosted or {} -- [channel base, lower case] = GetTime() of the last post there

local function o() return DR.opts() end
local function myKey() return W.myKey end

---------------------------------------------------------------------------
-- Open, paused, and the settings the crew shares
---------------------------------------------------------------------------

-- Open: selling (GO ONLINE), or in raid mode raid summons running (Start). Mode-aware for the
-- UI; the selling side of the engine asks DR.Selling().
function DR.IsOpen()
	if not DR.on then return false end
	if DR.Mode() == "raid" then return DR.RaidOn() end
	return DR.Selling()
end

-- Selling summons now (sell mode, open): what invites, whispers, trades and beacons need.
function DR.Selling()
	if not DR.on or DR.Mode() ~= "sell" then return false end
	if DR.Role() == "driver" then return DR.char().drive == true end
	return DR.crewOpen == true
end

-- Sell or raid mode: the runner's choice; a crew member follows the runner's CFG.
function DR.Mode()
	local ch = DR.char()
	if ch.captain ~= "" then return DR.crewMode == "raid" and "raid" or "sell" end
	return ch.mode == "raid" and "raid" or "sell"
end

-- Raid summons running (the console's Start), in raid mode.
function DR.RaidOn()
	if not DR.on or DR.Mode() ~= "raid" then return false end
	if DR.char().captain ~= "" then return DR.crewRaidRun == true end
	return DR.char().raidRun == true
end

function DR.IsPaused() return DR.char().paused == true end

---------------------------------------------------------------------------
-- (driver auto pause) A runtime pause, never saved: while the driver is AFK, inside an instance (dungeon, raid,
-- battleground, arena) or on a flight path, nothing is invited or whispered by itself. It is read live from the
-- game each time, so it ends by itself when the driver is back and leaves the saved driving setting alone.
---------------------------------------------------------------------------

local AUTO_LINES = W.LWords(function() return { away = W.L["Paused: away"], instance = W.L["Paused: in an instance"], flight = W.L["Paused: on a flight"],
	dead = W.L["Paused: you are dead"],
	crew = W.L["Paused: crew not complete"], shards = W.L["Paused: not enough Soul Shards"] } end)

---------------------------------------------------------------------------
-- (2.4.8) Open needs the crew: a rider is summoned to the driver's place and brings nobody, so in sell mode a driver
-- lists only with at least 3 people in their own group who can click the ritual portal (the caster and 2 crew
-- members in the group). The crew list with "here" (DR.Crew) counts, not the group size: riders in the group never
-- count as clickers. Raid mode (the raid clicks) never asks.
---------------------------------------------------------------------------

DR.CREW_NEED = 3
W.LWords(function() DR.CREW_LINE = W.L["Open needs 2 others in your group to click the portal: invite them from Crew."] end) -- a string other files read at use

-- The people in my group who can click the portal: me and the crew members in my group who are online (the game
-- keeps a disconnected member in the group, but they cannot click). (2.7.0) The one being summoned on a crew ride
-- cannot click their own portal: not counted until they have landed.
local BEING_SUMMONED = { invited = true, joined = true, summoning = true, waiting = true }
function DR.CrewHere()
	local n = 0
	for _, m in ipairs(DR.Crew()) do
		local c = not m.me and DR.customers and DR.customers[m.key]
		local riding = c and c.crewRide and BEING_SUMMONED[c.state]
		if m.here and not riding and (m.me or DR.Online(DR.units[m.key]) ~= false) then n = n + 1 end
	end
	return n
end

-- A crew member in my group who is disconnected (the game keeps them in the party; they cannot click): the crew
-- screens say so (Ready checklist, Crew page), as CrewHere does not count them.
function DR.CrewOffline(key)
	local unit = key and DR.units[key]
	return unit ~= nil and DR.Online(unit) == false
end

-- (2.5.1) A crew member who logs out to relog (or to move to another zone) stays in the group, offline. The open
-- driver stays paused for the crew (nobody can click for them), but the Drive screen says whom it waits for and that
-- it goes on by itself (the queue timer looks every second), not "invite them". nil unless open and short with every
-- missing clicker one of those offline members (one who left the group still gets DR.CREW_LINE).
local function offlineCrew()
	local names = {}
	for _, m in ipairs(DR.Crew()) do
		if m.here and not m.me and DR.CrewOffline(m.key) then names[#names + 1] = W.ShowName(m.name, "driver", "full") end
	end
	return names
end

function DR.CrewWaitLine()
	if not DR.IsOpen() or not DR.CrewShort() then return nil end
	local names = offlineCrew()
	if #names == 0 or DR.CrewHere() + #names < DR.CREW_NEED then return nil end
	return W.Lf("Waiting for %s to come back online: driving goes on by itself.", table.concat(names, ", "))
end

-- (2.5.1, power users) "Keep driving with clickers offline" (DR.Opt("clickersOffline"), off by default): a player
-- with several Warlocks keeps the clickers logged out and logs them in when a rider is waiting. While it is on and
-- every missing clicker is a crew member in the group who is offline, the crew rule does not stop the service
-- (DR.CrewStops is false: open, listed as busy, riders taken), but DR.CrewHold keeps every summon back until enough of
-- the crew can click. A clicker who left the group still stops it: logging in would not bring them to the portal.
-- The setting as this window obeys it: the runner's own; a crew window follows its captain's (CFG field 13, heard
-- from the captain only), so a crew Warlock's own window holds exactly as the runner's does. A crew window of 2.5.0
-- does not hear it and does not hold. Off: "" on the wire, so the CFG is as before byte for byte.
-- What a crew window heard is kept in this character's saved data, per captain (DR.char().clickersOfflineFrom), so
-- after a /reload or a login the window holds from its first moment, not only once the captain's CFG comes in. The key
-- is written only when a captain's setting was heard on, and taken away when it is heard off: a crew window that never
-- heard it on writes nothing, and its saved data stays as in 2.5.0.
local function parkFrom() -- [captain key] = true: that captain's CFG said "keep driving with clickers offline"
	local ch = DR.char()
	return type(ch.clickersOfflineFrom) == "table" and ch.clickersOfflineFrom or nil
end
local function clickersOffline()
	if DR.IsCaptain() then return DR.Opt("clickersOffline") == true end
	local cap = DR.CaptainKey()
	local from = cap ~= nil and parkFrom()
	return from and from[cap] == true or false
end

local function onCallFrom() -- [captain key] = true: that captain's CFG said "Open with my crew on call"
	local ch = DR.char()
	return type(ch.crewOnCallFrom) == "table" and ch.crewOnCallFrom or nil
end
local function hasTwoCrew()
	local n = 0
	for _, m in ipairs(DR.Crew()) do
		if not m.me then n = n + 1 end
	end
	return n >= (DR.CREW_NEED - 1)
end
local function crewOnCall()
	if DR.IsCaptain() then return DR.Opt("crewOnCall") == true and hasTwoCrew() end
	local cap = DR.CaptainKey()
	local from = cap ~= nil and onCallFrom()
	return from and from[cap] == true or false
end
local function missingCrew()
	local names = {}
	for _, m in ipairs(DR.Crew()) do
		if not m.me and not m.here then names[#names + 1] = W.ShowName(m.name, "driver", "full") end
	end
	return names
end

-- CFG field 13: "" off, "1" clickersOffline, "2" crewOnCall, "3" both (2.5.1-2.6.1 crew windows read only "1" as on).
function DR.ClickersOfflineWire()
	local off, onCall = clickersOffline(), crewOnCall()
	if off and onCall then return "3"
	elseif onCall then return "2"
	elseif off then return "1"
	end
	return ""
end

-- A CFG's field 13 from a crew window (Drive.Team): counts only from my captain.
function DR.ClickersOfflineHeard(key, v)
	local cap = DR.CaptainKey()
	if not key or key ~= cap or key == W.myKey then return end
	local off = v == "1" or v == "3"
	local onCall = v == "2" or v == "3"
	local from = parkFrom()
	local fromCall = onCallFrom()
	local chOff = (from ~= nil and from[key] == true) ~= off
	local chCall = (fromCall ~= nil and fromCall[key] == true) ~= onCall
	if not chOff and not chCall then return end
	local ch = DR.char()
	if chOff then
		if off then
			ch.clickersOfflineFrom = from or {}
			ch.clickersOfflineFrom[key] = true
		else
			from[key] = nil
			if next(from) == nil then ch.clickersOfflineFrom = nil end
		end
		W.Fire("SETTINGS", "drive.clickersOffline")
	end
	if chCall then
		if onCall then
			ch.crewOnCallFrom = fromCall or {}
			ch.crewOnCallFrom[key] = true
		else
			fromCall[key] = nil
			if next(fromCall) == nil then ch.crewOnCallFrom = nil end
		end
		W.Fire("SETTINGS", "drive.crewOnCall")
	end
	if DR.on then DR.AutoPauseCheck() end
	DR.Changed()
end

function DR.CrewOnCall()
	return crewOnCall() and DR.CrewShort()
end

function DR.CrewParked()
	if not DR.CrewShort() then return false end
	if crewOnCall() then return true end
	if not clickersOffline() then return false end
	local n = #offlineCrew()
	return n > 0 and DR.CrewHere() + n >= DR.CREW_NEED
end

-- The crew rule stops the service (no Open, not listed, paused): the crew is short and not parked as above.
function DR.CrewStops()
	return DR.CrewShort() and not DR.CrewParked()
end

-- No summon now: the setting is on and fewer than DR.CREW_NEED can click (the setting off: never; the 2.4.8 pause does it).
function DR.CrewHold()
	return (clickersOffline() or crewOnCall()) and DR.CrewShort()
end

-- The Drive screen's line while parked, naming whom to log in or invite; nil otherwise.
function DR.CrewParkedLine()
	if not DR.CrewParked() then return nil end
	local miss = crewOnCall() and missingCrew() or {}
	if #miss > 0 then
		return W.Lf("Crew on call: invite %s when a rider is waiting.", table.concat(miss, ", "))
	end
	local off = offlineCrew()
	if clickersOffline() and #off > 0 then
		return W.Lf("Clickers offline: log in %s to summon riders.", table.concat(off, ", "))
	end
	if #off > 0 then
		return W.Lf("Crew on call: invite %s when a rider is waiting.", table.concat(off, ", "))
	end
	local all = {}
	for _, m in ipairs(DR.Crew()) do
		if not m.me then all[#all + 1] = W.ShowName(m.name, "driver", "full") end
	end
	return W.Lf("Crew on call: invite %s when a rider is waiting.", table.concat(all, ", "))
end

local inviteCrewIdx = 0

-- Opens the chat box with "/invite <name>" for each missing saved crew member, one at a time.
function DR.InviteMissingCrew()
	local crew = DR.Crew()
	local missing, total = {}, 0
	for _, m in ipairs(crew) do
		if not m.me then
			total = total + 1
			if not m.here and m.name and m.name ~= "" then
				missing[#missing + 1] = m.name
			end
		end
	end
	if #missing == 0 then
		if W.UI and W.UI.Toast then
			W.UI.Toast(total == 0 and W.L["No saved crew members to invite"] or W.L["All saved crew members are already in your group"], "info")
		end
		return false
	end
	inviteCrewIdx = (inviteCrewIdx % #missing) + 1
	local name = missing[inviteCrewIdx]
	if type(DR.ChatBox) ~= "function" then error("DR.ChatBox missing") end
	return DR.ChatBox("/invite " .. name)
end

-- The two buttons shown on the Ready card and when Open is refused with "crew".
function DR.CrewRefusalButtons()
	local inv = function() DR.InviteMissingCrew() end
	local find = function()
		local UI = W.UI
		if UI and UI.SelectTab then UI.SelectTab("Clickers") end
	end
	return {
		{ W.L["Invite my crew"], inv, label = W.L["Invite my crew"], run = inv },
		{ W.L["Find clickers"], find, label = W.L["Find clickers"], run = find },
	}
end

-- Sell mode with fewer than DR.CREW_NEED of the crew in my group: Open is refused, and while open nothing is
-- listed, advertised, invited or whispered by itself (a ride already going on finishes).
function DR.CrewShort()
	if not DR.on or DR.Mode() ~= "sell" then return false end
	-- TEST BUILDS ONLY: the two-account test has nobody to click (W.LabPrivate, Core.Base: the waiver beside
	-- the test-build marker, which a published zip never has; while it is on only the test's partner gets anything)
	if W.LabPrivate() then return false end
	return DR.CrewHere() < DR.CREW_NEED
end
local autoSeen = nil

-- (2.9.29) The crew goes on without a dead driver: three more of it are alive here, and one of them is next in the order of the casts
-- (every window passes the turn of a dead Warlock on, DR.CanCast).
local function crewAlive()
	local alive, n = {}, 0
	for _, m in ipairs(DR.Crew()) do
		local unit = not m.me and m.here and DR.units[m.key]
		if unit and DR.Online(unit) and not DR.Dead(unit) then alive[m.key], n = true, n + 1 end
	end
	if n < DR.CREW_NEED then return false end
	for _, k in ipairs(DR.CastOrder()) do if alive[k] then return true end end
	return false
end

-- "crew" (the crew is not complete: always, whatever the setting), "shards" (DR.ShardsShort: always too), "flight", "dead", "instance", "away" or nil (not paused,
-- or "Pause driving when I am away, in an instance or on a flight" is off). (2.8.2) A battleground is "instance" whatever
-- the setting: Wuber never invites or whispers anyone for the driver there ("Alerts in battlegrounds" tooltip).
function DR.AutoPauseReason()
	if not DR.on then return nil end
	if DR.CrewStops() then return "crew" end
	if W.InBattleground and W.InBattleground() then return "instance" end
	if DR.ShardsShort() then return "shards" end
	if DR.opts().autoPause == false then return nil end
	if type(UnitOnTaxi) == "function" then
		local ok, v = pcall(UnitOnTaxi, "player")
		if ok and W.Plain(v) == true then return "flight" end
	end
	if DR.Dead("player") and not crewAlive() then return "dead" end -- (2.9.29) nobody can be summoned before the driver is back in their body
	if W.InInstance and W.InInstance() then return "instance" end
	if type(UnitIsAFK) == "function" then
		local ok, v = pcall(UnitIsAFK, "player")
		if ok and W.Plain(v) == true then return "away" end
	end
	return nil
end

-- The one plain line for the Drive screen while paused this way; nil when not paused or not open
function DR.AutoPauseLine()
	local why = DR.AutoPauseReason()
	if not why or not DR.IsOpen() then return nil end
	return AUTO_LINES[why]
end

-- The reason changed (an event or the queue timer): screens redraw, and on the way back waiting riders go on
function DR.AutoPauseCheck()
	local why = DR.AutoPauseReason()
	-- (2.5.1) parked with the clickers offline counts as a change too: the screens redraw when they log in or out
	local seen = why or (DR.CrewParked() and "parked") or nil
	if seen == autoSeen then return end
	autoSeen = seen
	W.Fire("SETTINGS", "paused")
	DR.Changed()
	if not why and DR.PumpInvites then DR.PumpInvites() end
end

-- (no listener for PLAYER_CONTROL_LOST or _GAINED: a flight is seen on the queue timer, one second at most; Core.FlightTimes
-- keeps those two events unregistered for a player who never flies)
for _, ev in ipairs({ "PLAYER_FLAGS_CHANGED", "PLAYER_ENTERING_WORLD" }) do
	W.On(ev, function() if DR.on then DR.AutoPauseCheck() end end)
end
-- (2.4.8) the crew joins or leaves: looked at once the roster is read (Drive.Queue's own handler fills DR.units)
W.On("GROUP_ROSTER_UPDATE", function()
	if DR.on then W.After(0.1, function() if DR.on then DR.AutoPauseCheck() end end) end
end)
W.Listen("DRIVE_CREW", function()
	if DR.on then DR.AutoPauseCheck() end
end)

-- (2.9.6) In a captain's window: the Warlock who leads the group (k: in my crew, not marked as my own window) pressed Open
-- (on) or Close. Their Open opens this window too: they invite, and I may be the one to summon. Their Close ends only what
-- they opened (DR.openedBy; nil = I opened). After my own Close in this group only I open again (ch.shut), and a window that
-- follows mine hears that I am closed, so nobody is invited for me. Returns false when their word did not count.
local LINE_EVERY = 300 -- the same line about the same Warlock at most every 5 minutes
local lineTold = {}    -- [what .. key] = when
local function lineDue(what, k)
	local t = GetTime()
	if lineTold[what .. k] and t - lineTold[what .. k] < LINE_EVERY then return false end
	lineTold[what .. k] = t
	return true
end

-- My crew's windows hear my settings (and that I am open or closed) again: soon, at most every AGAIN_EVERY s.
local AGAIN_EVERY = 5
local openSaid, freshSaid = -100, -100 -- when a CFG last said that I am open; the same without the ones from here
local againAt, againDue = -100, false
local function sayAgain()
	if againDue then return end
	againDue = true
	W.After(math.max(0.3, againAt + AGAIN_EVERY - GetTime()), function()
		againDue = false
		if not (DR.on and DR.IsCaptain()) then return end
		againAt = GetTime()
		DR.SendConfig()
		freshSaid = -100
	end)
end
function DR.OpenSaid() -- (DR.SendConfig)
	openSaid = GetTime()
	freshSaid = openSaid
end

function DR.LeadOpen(k, on)
	local m = DR.CrewEntry(k)
	if not m or m.role ~= "lock" or m.app == false or DR.NoWarlock(k) or DR.Mode() ~= "sell" then return true end
	if DR.Role() ~= "driver" then -- (a clicker without a captain: open is what the leading Warlock says)
		if DR.crewOpen ~= on then
			DR.crewOpen = on
			W.Fire("SETTINGS", "drive")
			DR.Changed()
		end
		return true
	end
	local ch = DR.char()
	if not DR.IsWarlock() or (ch.drive == true) == on then return true end -- (a runner who is no Warlock opens and closes alone)
	if on and ch.shut then
		if not DR.CaptainToo(k) then sayAgain() end
		return false
	end
	if not on and DR.openedBy ~= k then return false end
	ch.drive, DR.openedBy = on, on and k or nil
	W.Fire("SETTINGS", "drive")
	if on and lineDue("open", k) then W.Print(W.Lf("%s pressed Open, so you are open too.", DR.OpenedBy())) end
	DR.Changed()
	return true
end

-- Whose Open opened this window: their name, or nil when I did (or it is closed).
function DR.OpenedBy()
	local k = DR.openedBy
	if not k or DR.char().drive ~= true then return nil end
	return DR.WhoShown(k)
end

-- The crew's Warlock who leads the group is closed while I am open: their window invites nobody, and riders see nobody (the
-- leader's window is the one on the network, Drive.Net). Their key, or nil. Over as soon as they open, somebody else leads, or
-- their window follows my own word again (a member's does; another captain's does not).
local leadSign = {} -- [key] = { on, at, sells }: the open sign last heard from a crew window (sells: no raid summons, no turns by shards)
function DR.LeadClosed()
	if next(leadSign) == nil or not DR.IsCaptain() or DR.Role() ~= "driver" or not DR.Selling() then return nil end
	local k = DR.LeaderOf()
	local s = k and leadSign[k]
	if not s or s.on or not (DR.CaptainToo(k) or s.at > openSaid) then return nil end
	local m = DR.CrewEntry(k)
	if not m or m.role ~= "lock" or m.app == false or DR.NoWarlock(k) then return nil end
	return k
end

-- The driver hears it once (LINE_EVERY); the button, the status line and the reach row say it for as long as it lasts.
local function tellClosed()
	W.After(0.5, function()
		local k = DR.on and DR.LeadClosed()
		if not k or not lineDue("closed", k) then return end
		local who = DR.WhoShown(k)
		local text = (DR.NetDriver() and W.L["Riders see you as paused"] or W.L["Riders can't see you"]) .. ". "
			.. W.Lf("%s leads the group: only the leader can invite. Ask %s to make you leader.", who, who)
		W.Print(text)
		DR.Alert(text, "info")
	end)
end

-- The open sign of a crew window's CFG (Drive.Team).
function DR.LeadSign(k, on, sells)
	local s = leadSign[k]
	local new = not s or s.on ~= on
	leadSign[k] = { on = on, at = GetTime(), sells = sells }
	-- (their "closed" and my "open" crossed: a member's window is told again, so that both know the same)
	if not on and GetTime() - freshSaid < 2 and DR.IsCaptain() and not DR.CaptainToo(k) then sayAgain() end
	if not on then tellClosed() end
	if new then DR.Changed() end
end

-- Two captains in one group: the Warlock who leads said, since they lead, that they summon themselves (their SVC). Nothing of mine
-- changes, but the first turn is theirs (DR.MainCaster), so that one window has the button. Only the leader is ever followed, so
-- never do both step aside; in doubt (closed, offline, another place, turns by shards) I keep my own.
local leadCasts, led -- the leader's key; whether I led
function DR.LeadCasts(k, name) -- (Drive.Team)
	if DR.IsLeaderKey(k) then leadCasts = W.Key(name) == k and k or nil DR.Changed() end
end
local function leadCaster()
	local k = leadCasts
	local s = k and leadSign[k]
	if not (s and s.on and s.sells and DR.IsLeaderKey(k) and DR.CaptainToo(k) and DR.TrustKey(k) and DR.UnitClassKey(k) == "WARLOCK")
		or not DR.IsCaptain() or DR.Mode() ~= "sell" or DR.Online(DR.units[k]) == false then return nil end
	local there, here = DR.PlaceOf(k), DR.PlaceOf("player")
	return not (there and here and not W.SamePlace(there, here)) and k or nil
end

-- (another leader: what the last one opened is mine to close; and who summons is said anew)
local function leadMoved()
	if leadCasts and not DR.IsLeaderKey(leadCasts) then leadCasts = nil end
	local was = led
	led = DR.IsLeader()
	for k, peer in pairs(led and was == false and DR.IsCaptain() and DR.peers or {}) do
		-- (an older Wuber would take my service name with it: there both show the button)
		if DR.CaptainToo(k) and DR.units[k] and W.VerAtLeast(peer.version, "2.9.6") then W.After(1, DR.SendService) break end
	end
	if DR.openedBy and not DR.IsLeaderKey(DR.openedBy) and (DR.IsLeader() or DR.LeaderOf()) then DR.openedBy = nil end
	if DR.on and DR.LeadClosed() then tellClosed() end
end
W.On("PARTY_LEADER_CHANGED", leadMoved)
W.On("GROUP_ROSTER_UPDATE", leadMoved)
-- (my own Close holds for this group: a new group or a new session starts afresh, also when the group ended during a /reload:
-- looked at 3 s later, the game may know the group only then)
W.On("GROUP_LEFT", function()
	DR.char().shut = nil
	for k in pairs(leadSign) do leadSign[k] = nil end
end)
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if W.Plain(isInitialLogin) == true then DR.char().shut = nil end
	if DR.char().shut then W.After(3, function() if not W.InGroup() then DR.char().shut = nil end end) end
end)

-- Open (GO ONLINE) or close; in raid mode Start / Stop raid summons. Returns ok, why ("rr",
-- "provider", "class", "summoner": a non-Warlock runner with nobody to cast, "lead": raid
-- summons without lead or assist, "crew": fewer than 3 of the crew in the group, DR.CREW_LINE).
-- (2.5.3) waitCrew: the Clickers tab's "I need clickers" click opens a short crew too; it is paused for the crew
-- (DR.AutoPauseReason "crew": not listed, nothing invited or whispered) until 2 clickers are in the group.
function DR.SetOpen(on, waitCrew)
	on = on and true or false
	if on then
		local lock = DR.Lock()
		if lock then return false, lock end
		if not DR.on then return false, "rr" end
		if DR.Role() ~= "driver" then return false, "class" end
	end
	if DR.Mode() == "raid" then return DR.SetRaidRun(on) end
	if on and not DR.IsWarlock() and #DR.Summoners() == 0 then return false, "summoner" end
	-- (2.4.8) the runner opens only with the crew in the group; a crew member follows the captain as before
	if on and DR.IsCaptain() then
		if DR.SyncRoster then DR.SyncRoster() end
		if DR.CrewStops() and not waitCrew then return false, "crew", DR.CrewRefusalButtons() end
	end
	local ch = DR.char()
	if ch.price < (W.MIN_PRICE or 5000) then ch.price = W.MIN_PRICE or 5000 end
	local was = ch.drive == true
	ch.drive, DR.openedBy = on, nil
	if on then ch.shut = nil elseif was and ch.captain == "" and W.InGroup() then ch.shut = true end
	if not on then
		DR.adReminded, DR.adDue = nil, nil -- a later shift gets its own reminder
		ch.lastRide = nil
		if DR.ClearStay then DR.ClearStay() end
	end
	if DR.SyncRoster then DR.SyncRoster() end
	-- Close/Open: riders for a place we no longer serve go now (Drive.Queue)
	if DR.PlaceSweep then DR.PlaceSweep(true) end
	DR.SendConfig()
	if on then tellClosed() end -- (another captain leads and is closed)
	if was ~= on then W.Fire("SETTINGS", "drive") end
	if on and DR.PumpInvites then
		-- (AUD-66) riders who queued over QUEUE_TTL ago expire first: no invite out of the blue on reopen
		local now = GetTime()
		for _, c in pairs(DR.customers) do
			if c.state == "queued" and now - (c.at or now) > DR.QUEUE_TTL then DR.Remove(c, "expired") end
		end
		DR.PumpInvites()
	end
	DR.Changed()
	return true
end

-- Pause: no new invites in any crew window; the rides going on carry on.
-- Returns true, or false and "helper": a crew helper's window never pauses (
-- review #17: the Warlocks would stay open while the helper's screen said Paused).
function DR.SetPaused(on)
	if DR.Role() == "helper" then return false, "helper" end
	local ch = DR.char()
	local was = ch.paused
	ch.paused = on and true or false
	DR.pausedBy = ch.paused and myKey() or nil
	DR.Send("PAU", ch.paused and 1 or 0)
	-- (review 2.2 #9: a paused raid says so in HI - no "Request a summon" for the group)
	if was ~= ch.paused and DR.Mode() == "raid" and W.InGroup() then DR.Hello() end
	if not ch.paused then
		DR.driverActAt = GetTime() -- Resume is the driver's action: the away clock starts again (AU24-02)
		for _, c in pairs(DR.customers) do c.awayAt = nil end
		if DR.PumpInvites then DR.PumpInvites() end
	end
	W.Fire("SETTINGS", "paused")
	DR.Changed()
	return true
end

local LAST_RIDE_TTL = 7200 -- 2 hours
local closingLastRide = false
local lastRideFrom = {} -- [captain key] = wall timestamp: captain's CFG said Last Ride is on

local function nowWall()
	return (type(time) == "function" and time()) or 0
end

-- Unfinished riders listed (every state except lead, done, paid and a landed gifted summon).
function DR.UnfinishedCount()
	local n = 0
	for _, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" and c.state ~= "paid"
			and not (c.state == "arrived" and c.gifted and not c.walked) then
			n = n + 1
		end
	end
	return n
end

-- (#920) Riders who have paid (or had a gift ride) but whose finish still waits for the big button: the
-- thank-you whisper, and with "remove right after thank you" the uninvite this window leads. A thanked rider
-- who has left owes nothing.
function DR.LastRideOwed()
	local opts = DR.opts()
	local kick = opts.kickNow == true and opts.kickAfter ~= false and W.InGroup() and DR.IsLeader()
	local n = 0
	for key, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		local over = c.state == "done" or c.state == "paid" or (c.state == "arrived" and c.gifted and not c.walked)
		if (c.state == "paid" and not c.thanked)
			or (kick and over and DR.units[key] and not DR.IsCrewKey(key) and not c.crewRide and (c.kicks or 0) < 3) then
			n = n + 1
		end
	end
	return n
end

-- Last ride: take no new riders, finish the ones we have, then close.
function DR.LastRide()
	if not DR.on or not DR.Selling() then return false end
	if DR.IsCaptain and not DR.IsCaptain() then
		local cap = DR.CaptainKey and DR.CaptainKey()
		local at = cap and tonumber(lastRideFrom[cap])
		if at and (nowWall() - at) <= LAST_RIDE_TTL then return true end
		if cap then lastRideFrom[cap] = nil end
		return false
	end
	local ch = DR.char()
	local lr = ch and ch.lastRide
	if type(lr) ~= "table" then return false end
	local at = tonumber(lr.at)
	if not at or (nowWall() - at) > LAST_RIDE_TTL then
		ch.lastRide = nil
		return false
	end
	return true
end

function DR.LastRideWire()
	return DR.LastRide() and "1" or ""
end

function DR.LastRideHeard(key, v)
	local cap = DR.CaptainKey and DR.CaptainKey()
	if not key or key ~= cap or key == W.myKey then return end
	local on = v == "1"
	local was = lastRideFrom[key] ~= nil
	lastRideFrom[key] = on and nowWall() or nil
	if was ~= on then
		W.Fire("SETTINGS", "lastRide")
		DR.Changed()
	end
end

function DR.ClearLastRideFrom()
	for k in pairs(lastRideFrom) do lastRideFrom[k] = nil end
end

-- "Take the next rider while one is on the way" (DR.Opt("takeNextRider"), on by default) as this window obeys it at
-- the portal (Drive.Cast, Drive.Plan, Drive.Bell, whose turn it is): in someone's crew the captain's word (CFG field
-- 15, kept in memory; not heard, or an older Wuber: off), else my own setting. Off: one summon after the other, as
-- in 2.7.4. A crew member's own setting is never touched; bookings and the beacon go by each driver's own setting.
local crewTakeNext = {} -- [captain key] = true: that captain's CFG said on
local crewTold = {} -- [captain key] = true: that captain's CFG was heard at all, on or off

function DR.TakesNext()
	if DR.IsCaptain() then return DR.Opt("takeNextRider") == true end
	local cap = DR.CaptainKey()
	return cap ~= nil and crewTakeNext[cap] == true
end

function DR.TakeNextWire()
	return DR.TakesNext() and "1" or ""
end

-- A CFG's field 15 from a crew window (Drive.Team): counts only from my captain.
function DR.TakeNextHeard(key, v)
	local cap = DR.CaptainKey()
	if not key or key ~= cap or key == W.myKey then return end
	crewTold[key] = true
	local on = v == "1"
	if (crewTakeNext[key] == true) == on then return end
	crewTakeNext[key] = on or nil
	DR.Changed()
end

function DR.ClearTakeNext()
	for k in pairs(crewTakeNext) do crewTakeNext[k] = nil end
	for k in pairs(crewTold) do crewTold[k] = nil end
end

-- (2.9.1) "Take turns" (DR.Opt("takeTurns"), off by default): the crew's Warlocks summon by who has the most Soul Shards
-- (DR.CastOrder), so the shards run down evenly. As "Take the next rider": in someone's crew the captain's word (CFG field
-- 16, kept in memory; not heard, or an older Wuber: off), else my own setting. Every window of the crew sorts alike.
local crewTurns = {} -- [captain key] = true: that captain's CFG said on

function DR.TakesTurns()
	if DR.IsCaptain() then return DR.Opt("takeTurns") == true end
	local cap = DR.CaptainKey()
	return cap ~= nil and crewTurns[cap] == true
end

function DR.TakeTurnsWire()
	return DR.TakesTurns() and "1" or ""
end

-- A CFG's field 16 from a crew window (Drive.Team): counts only from my captain. "1" = on; "0", "" or absent = off.
function DR.TakeTurnsHeard(key, v)
	local cap = DR.CaptainKey()
	if not key or key ~= cap or key == W.myKey then return end
	local on = v == "1"
	if (crewTurns[key] == true) == on then return end
	crewTurns[key] = on or nil
	DR.Changed()
end

function DR.ClearTakeTurns()
	for k in pairs(crewTurns) do crewTurns[k] = nil end
end

-- (2.9.1) WUBER HOUR (16:20-17:19 realm time, 67s cap, half-price BALLER):
-- Opted in today iff (ch.wuberHourAuto or ch.wuberHourJoinDay == realmDay) and ch.wuberHourSkipDay ~= realmDay.
-- Raid mode never discounts or awards WUBER HOUR. Crew windows follow their captain's CFG field 17.
local crewWuberHour = {} -- [captain key] = true: that captain's CFG said active
local whNudgeDay, whNudgePending, whAdvertSentDay, whLastActive = nil, false, nil, nil

function DR.WuberHourWindow()
	return type(W.WuberHourWindow) == "function" and W.WuberHourWindow() or nil
end

function DR.WuberHourOptedIn()
	local ch = DR.char()
	if type(ch) ~= "table" then return false end
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if day ~= nil then
		if ch.wuberHourSkipDay == day then return false end
		return ch.wuberHourAuto == true or ch.wuberHourJoinDay == day
	end
	return ch.wuberHourAuto == true
end

function DR.WuberHourActive()
	if DR.Mode and DR.Mode() == "raid" then return false end
	if DR.IsCaptain and not DR.IsCaptain() then
		local cap = DR.CaptainKey and DR.CaptainKey() or nil
		return cap ~= nil and crewWuberHour[cap] == true
	end
	return DR.WuberHourWindow() == "active" and DR.WuberHourOptedIn() == true
end

function DR.WuberHourWire()
	return DR.WuberHourActive() and "1" or ""
end

-- A CFG's field 17 from a crew window (Drive.Team): counts only from my captain. "1" = active; "" or absent = off.
function DR.WuberHourHeard(key, v)
	local cap = DR.CaptainKey and DR.CaptainKey() or nil
	if not key or key ~= cap or key == W.myKey then return end
	local on = v == "1"
	if (crewWuberHour[key] == true) == on then return end
	crewWuberHour[key] = on or nil
	DR.Changed()
end

function DR.ClearWuberHour()
	for k in pairs(crewWuberHour) do crewWuberHour[k] = nil end
end

local function notifyWuberHourChange()
	whLastActive = DR.WuberHourActive() == true
	DR.Changed()
	if DR.SendConfig and DR.IsCaptain and DR.IsCaptain() then DR.SendConfig() end
	if DR.NetCheck then DR.NetCheck() end
end

local function shouldSyncWuberHour(old, activeNow)
	if DR.Mode and DR.Mode() == "raid" then return false end
	if activeNow then return true end
	if whLastActive == true then return true end
	if old == "active" and DR.WuberHourOptedIn() == true then return true end
	return false
end

W.OnLogin(function()
	if DR.on and DR.db then whLastActive = DR.WuberHourActive() == true end
end)

-- (2.9.1) React to 16:15 / 16:20 / 17:20 window transitions immediately: refresh Drive UI,
-- resend crew CFG once and beacon once when active status can change, and trigger/clear the 4:20 nudge.
W.Listen("WUBER_HOUR_CHANGED", function(old, new)
	if not (DR.on and DR.db) then return end
	DR.Changed()
	if old == "active" or new == "active" then
		local activeNow = DR.WuberHourActive() == true
		local sync = shouldSyncWuberHour(old, activeNow)
		whLastActive = activeNow
		if sync then
			if DR.SendConfig and DR.IsCaptain and DR.IsCaptain() and DR.Active and DR.Active() then W.Safe("wuberHour cfg", DR.SendConfig) end
			if DR.NetCheck then W.Safe("wuberHour beacon", DR.NetCheck) end
		end
		if DR.CheckWuberHourNudge then W.Safe("wuberHour", DR.CheckWuberHourNudge) end
	end
end)

function DR.WuberHourJoinToday()
	local ch = DR.char()
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if type(ch) == "table" and day ~= nil then
		ch.wuberHourJoinDay = day
		if ch.wuberHourSkipDay == day then ch.wuberHourSkipDay = 0 end
	end
	notifyWuberHourChange()
	return true
end

function DR.WuberHourSkipToday()
	local ch = DR.char()
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if type(ch) == "table" and day ~= nil then
		ch.wuberHourSkipDay = day
		if ch.wuberHourJoinDay == day then ch.wuberHourJoinDay = 0 end
	end
	notifyWuberHourChange()
	return true
end

function DR.WuberHourSetAuto(on)
	local ch = DR.char()
	local want = on and true or false
	if type(ch) == "table" then
		ch.wuberHourAuto = want
		local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
		if want then
			if day ~= nil and ch.wuberHourSkipDay == day then ch.wuberHourSkipDay = 0 end
		elseif day ~= nil and ch.wuberHourJoinDay == day then
			-- (2.9.4) switching WUBER HOUR off in Settings also leaves today's hour: a driver who joined from the pop-up
			-- earlier today kept the 67s cap in his advert after turning it off (player report, 21 Dec)
			ch.wuberHourJoinDay = 0
			ch.wuberHourSkipDay = day
		end
	end
	W.Fire("SETTINGS", "wuberHourAuto")
	notifyWuberHourChange()
	return ch and ch.wuberHourAuto == true or false
end

-- The live fare to quote/beacon/accept: caps at 67s (W.WUBER_HOUR_PRICE) while WUBER HOUR is active,
-- never mutating DR.char().price and keeping any lower base price untouched.
function DR.EffectivePrice(base)
	local p = tonumber(base) or tonumber(DR.char().price) or W.MIN_PRICE or 5000
	if p < (W.MIN_PRICE or 5000) then p = W.MIN_PRICE or 5000 end
	p = math.floor(p)
	if DR.WuberHourActive() then
		local cap = W.WUBER_HOUR_PRICE or 6700
		if p > cap then p = cap end
	end
	return p
end

-- 4:20pm toast/sound nudge helper (never auto-sends chat; combat-deferred).
function DR.CheckWuberHourNudge()
	if not DR.WuberHourActive() then
		whNudgePending = false
		return false
	end
	if not DR.Selling() or DR.IsPaused() or not DR.IsLeader() or DR.Role() ~= "driver" then return false end
	local day = type(W.RealmDay) == "function" and W.RealmDay() or 0
	if whNudgeDay == day then return false end
	if W.InCombat and W.InCombat() then
		whNudgePending = true
		return false
	end
	whNudgeDay, whNudgePending = day, false
	local priceStr = W.Money and W.Money(DR.EffectivePrice()) or "67s"
	DR.Alert(W.Lf("It's gone 4:20pm, it's WUBER HOUR! Tap Advertise to share your %s summons.", priceStr), "advert", nil, "wuber_hour")
	return true
end

W.On("PLAYER_REGEN_ENABLED", function()
	if whNudgePending then DR.CheckWuberHourNudge() end
end)

local function markWuberHourAdvert()
	if not DR.WuberHourActive() then return end
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if day == nil then return end
	whAdvertSentDay = day
	local ch = DR.char()
	if type(ch) == "table" then ch.wuberHourAdvertDay = day end
end

-- True while WUBER HOUR is active and no advert has been sent yet during today's WUBER HOUR.
function DR.WuberHourAdvertDue()
	if not DR.WuberHourActive() then return false end
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if day == nil then return false end
	local ch = DR.char()
	if type(ch) == "table" then return ch.wuberHourAdvertDay ~= day end
	return whAdvertSentDay ~= day
end

-- Whether this window knows the crew's word on it: my own crew, or my captain's CFG was heard (DR.PortalWhy).
function DR.TakeNextKnown()
	return DR.IsCaptain() or crewTold[DR.CaptainKey() or ""] == true
end

function DR.CheckLastRide()
	if DR.IsCaptain and not DR.IsCaptain() then return false end
	if closingLastRide or not DR.LastRide() then return false end
	if DR.UnfinishedCount() > 0 or DR.LastRideOwed() > 0 then return false end
	closingLastRide = true
	-- the riders' clock stops at close: take off the rows of thanked riders who have left, which it would have
	for key, c in pairs(DR.customers) do
		if c.state == "done" and not DR.units[key] then DR.Remove(c, "done") end
	end
	local ch = DR.char()
	if ch then ch.lastRide = nil end
	if DR.ClearStay then DR.ClearStay() end
	if W.Driver and type(W.Driver.SetOnline) == "function" then
		local ok, err = pcall(W.Driver.SetOnline, false, nil, true)
		if not ok and W.Error then W.Error("lastRide SetOnline", err) end
	else
		DR.SetOpen(false)
	end
	closingLastRide = false
	return true
end

function DR.SetLastRide(on)
	on = on and true or false
	local ch = DR.char()
	if on then
		if not DR.Selling() then return false end
		ch.lastRide = { at = nowWall() }
		if DR.CheckLastRide() then return true end
	else
		ch.lastRide = nil
	end
	if DR.SendConfig then DR.SendConfig() end
	if DR.NetCheck then DR.NetCheck() end
	W.Fire("SETTINGS", "lastRide")
	DR.Changed()
	return true
end

W.Listen("DRIVE_STATE", function() if DR.LastRide() then DR.CheckLastRide() end end)
W.Listen("DRIVE_REMOVED", function() if DR.LastRide() then DR.CheckLastRide() end end)

-- The price (copper), clamped to Wuber's lowest fare. Returns the price, and true when clamped.
function DR.SetPrice(copper)
	copper = tonumber(copper)
	if not copper or copper ~= copper then return DR.char().price, false end
	copper = math.floor(copper + 0.5)
	local min = W.MIN_PRICE or 5000
	local clamped = copper < min
	if clamped then copper = min end
	copper = math.min(99999999, copper)
	DR.char().price = copper
	DR.SendConfig()
	W.Fire("SETTINGS", "price")
	DR.Changed()
	return copper, clamped
end

-- The place: "" = where I stand. `words`: the "Also called" names (comma separated), or nil.
function DR.SetDest(text, words)
	local ch = DR.char()
	ch.dest = W.Clean(text or "", 32)
	if words ~= nil then ch.destWords = W.Clean(words, 120) end
	if DR.PlaceSweep then DR.PlaceSweep(true) end -- a new place: riders for the old one go
	DR.SendConfig()
	W.Fire("SETTINGS", "dest")
	DR.Changed()
	return ch.dest
end

-- The service name riders see. Refused with the spam reason ("word", "digits", ...).
function DR.SetService(text)
	text = W.Clean(plain(text) or "", 96)
	local ch = DR.char()
	if text == "" then
		ch.service = ""
	else
		local why = W.SpamReason(text)
		if why then return false, why end
		local name = W.CleanService(text, W.myName)
		ch.service = name
	end
	DR.SendService()
	W.Fire("SETTINGS", "service")
	DR.Changed()
	return true
end

function DR.SetCaster(name)
	DR.char().caster = W.Clean(name or "", 48)
	DR.SendService()
	W.Fire("SETTINGS", "caster")
	DR.Changed()
end

---------------------------------------------------------------------------
-- The chosen summoners: W.Char().summoners, full names in cast order
---------------------------------------------------------------------------

-- A full name for a key (me, a peer, a crew member, a group member), or nil.
function DR.NameOf(k)
	if not k then return nil end
	if k == myKey() then return W.myName or W.Me() end
	local peer = DR.peers[k]
	if peer and peer.name then return peer.name end
	local m = DR.CrewEntry(k)
	if m then return m.name end
	local app = DR.apps[k]
	if app and app.name then return app.name end
	local unit = DR.units[k]
	return unit and W.UnitName(unit) or nil
end

-- Whether a key may summon for this crew: me as a Warlock, or a crew Warlock (with or
-- without Wuber) who can summon at all (DR.CantSummon).
local function lockKey(k)
	if DR.CantSummon(k) then return false end
	if k == myKey() then return DR.IsWarlock() end
	local m = DR.CrewEntry(k)
	if m then return m.role == "lock" end
	local cap = DR.char().captain
	return cap ~= "" and W.Key(cap) == k and DR.peers[k] ~= nil and DR.peers[k].role == "L"
end

-- The summoners' keys in cast order (empty: 2.0's rule, the runner casts then the crew).
function DR.Summoners()
	local ch = DR.char()
	local names = ch.captain == "" and ch.summoners or DR.crewSummoners
	if not names or #names == 0 then return {} end
	local out, seen = {}, {}
	for i = 1, #names do
		local k = W.Key(names[i])
		if k and not seen[k] and lockKey(k) then
			seen[k] = true
			out[#out + 1] = k
		end
	end
	return out
end

local turnsAlone -- (DR.FillTurns) the list held only me when a login first looked, and nobody was picked by hand since

-- The runner picks who summons (keys or names, in order). Marks this character a runner. added: one more at the end, not a pick.
function DR.SetSummoners(list, added)
	local ch = DR.char()
	if ch.captain ~= "" then return false end
	local names, seen = {}, {}
	for _, v in ipairs(type(list) == "table" and list or {}) do
		local k = W.Key(v)
		if k and not seen[k] and #names < 8 then
			seen[k] = true
			names[#names + 1] = W.Clean(DR.NameOf(k) or v, 48)
		end
	end
	ch.summoners = names
	if not added then turnsAlone = false end
	ch.runner = true
	DR.SendService()
	W.Fire("DRIVE_CREW")
	W.Fire("SETTINGS", "summoners")
	DR.Changed()
	return true
end

local turnsSeen = {} -- key -> true: DR.FillTurns has nothing more to do for that Warlock in this session

-- One more summoner at the end of the list (a raid pick, a plain Warlock added).
function DR.AddSummoner(name)
	local ch = DR.char()
	local k = W.Key(name)
	if not k or ch.captain ~= "" then return false end
	turnsSeen[k] = true
	local list = {}
	for _, n in ipairs(ch.summoners) do
		if W.Key(n) == k then return true end
		list[#list + 1] = n
	end
	list[#list + 1] = name
	return DR.SetSummoners(list, true)
end

-- (2.9.25) "Take turns" with nobody but the captain on the "Who summons?" list has nobody to turn to: the crew's other Warlocks who
-- are here with Wuber and can summon go onto it (and so to every window of the crew, whatever version it runs). At the click on the
-- switch, and as each is first heard after a login (key: that one); one the driver takes off again after that stays off, and
-- a list the driver picks by hand stays as picked. Only those
-- whose window is in my crew: another one would never take the turn I wait for.
function DR.FillTurns(key)
	if not DR.IsCaptain() or DR.Opt("takeTurns") ~= true then return end
	local list = DR.char().summoners
	local alone = #list == 1 and W.Key(list[1]) == myKey()
	if key then
		if turnsAlone == nil then turnsAlone = alone end
		if not turnsAlone or turnsSeen[key] then return end
	elseif not alone then
		return
	else
		turnsAlone = true
	end
	for _, m in ipairs(DR.char().crew) do
		local k = W.Key(m.name)
		if (not key or k == key) and m.role == "lock" and m.app and DR.peers[k] and DR.peers[k].role == "L" and not DR.CantSummon(k)
			and not DR.NotLinked(k) then
			DR.AddSummoner(m.name)
		end
	end
end

function DR.RemoveSummoner(name)
	local ch = DR.char()
	local k = W.Key(name)
	if not k or ch.captain ~= "" then return false end
	local list = {}
	for _, n in ipairs(ch.summoners) do
		if W.Key(n) ~= k then list[#list + 1] = n end
	end
	if #list == #ch.summoners then return false end
	turnsSeen[k] = true
	ch.summoners = list
	DR.SendService()
	W.Fire("DRIVE_CREW")
	W.Fire("SETTINGS", "summoners") -- as DR.SetSummoners: a removal is a change of the list too
	DR.Changed()
	return true
end

local SHARED_CFG = { kickAfter = true, kickNow = true, whisperMode = true, maxGroup = true, raidsum = true, raidclick = true, showPass = true,
	clickersOffline = true, crewOnCall = true, takeNextRider = true, takeTurns = true }

-- One habit (W.db.drive.opts[key]), cleaned; the shared ones go to the crew.
function DR.SetOpt(key, value)
	local clean = DR.CleanOpt(key, value)
	if clean == nil then return nil end
	o()[key] = clean
	-- ("One at a time" also decides "Take the next rider" while that was never touched: DR.Opt)
	if SHARED_CFG[key] or key == "oneAtATime" and o().takeNextRider == nil then DR.SendConfig() end
	if key == "keywords" then DR.SendService() end
	if key == "autoInvite" or key == "maxGroup" or key == "oneAtATime" or key == "takeNextRider" then
		if DR.PumpInvites then DR.PumpInvites() end
	end
	if key == "takeTurns" and clean == true then DR.FillTurns() end
	if key == "ritual" then DR.lastCd = nil end
	if key == "acceptUnder" and DR.SettleShort then DR.SettleShort() end
	if key == "clickersOffline" or key == "crewOnCall" then DR.AutoPauseCheck() end -- (2.5.1/2.6.2) the crew pause lifts or comes back at once
	W.Fire("SETTINGS", "drive." .. key)
	DR.Changed()
	return clean
end

---------------------------------------------------------------------------
-- Who casts
---------------------------------------------------------------------------

local function peerIsLock(key)
	local peer = DR.peers[key]
	if peer and peer.role then return peer.role == "L" end
	local m = DR.CrewEntry(key)
	return m ~= nil and m.role == "lock"
end

-- At a station's place (nil: anywhere), for the cast order.
local function atPlace(key, place)
	if not place or not DR.PlaceOf then return true end
	local p = DR.PlaceOf(key)
	return p == nil or W.SamePlace(p, place)
end

-- (2.9.1) Take turns: the Soul Shards a summoner is known to have: mine from the last HI sent
-- (DR.lastHiShards, defaulting to DR.Shards() before the first HI), a Wuber window's from its HI
-- (DR.peers[k].shards), -1 when not known (a Warlock without Wuber, a window that never said).
local function knownShards(k)
	if k == myKey() then
		local s = tonumber(DR.lastHiShards)
		if s == nil then s = tonumber(DR.Shards()) end
		return s or -1
	end
	if not DR.SummonerHasApp(k) then return -1 end
	local peer = DR.peers[k]
	local s = peer and tonumber(peer.shards)
	if s and s >= 0 then return s end
	return -1
end

-- The first Wuber that sorts by shards (CFG field 16). An older crew Warlock would still put the main caster first,
-- so then every window keeps that order: never two windows that each think it is the other's turn.
-- (A window on the same version as this one runs this very code, also before the version number is raised.)
local TURNS_VERSION = "2.9.1"
local function turnsShared()
	for key, peer in pairs(DR.peers) do
		if key ~= myKey() and DR.units[key] and DR.TrustKey(key) and peerIsLock(key) and DR.SummonerHasApp(key) then
			local v = str(peer.version or peer.ver)
			if not (v and v:find("^%d") and (v == W.VERSION or (W.VerAtLeast and W.VerAtLeast(v, TURNS_VERSION)))) then return false end
		end
	end
	return true
end

-- Whether this window sorts its cast order by shards now (DR.CastOrder).
function DR.TurnsByShards()
	return DR.TakesTurns() == true and turnsShared()
end

-- Sorts summoner keys by known shards, most first; not known (-1) after those with some and before those with none.
-- Ties go the same way in every window: the chosen order, then the captain, then by key (never "me first").
local function byShards(keys, chosen)
	local idx, n = {}, {}
	for i, k in ipairs(chosen or {}) do idx[k] = i end
	for _, k in ipairs(keys) do n[k] = knownShards(k) end
	local cap = DR.CaptainKey()
	local function band(s)
		if s > 0 then return 2 end
		if s < 0 then return 1 end
		return 0
	end
	table.sort(keys, function(a, b)
		if a == b then return false end
		local sa, sb = n[a], n[b]
		local ba, bb = band(sa), band(sb)
		if ba ~= bb then return ba > bb end
		if sa ~= sb then return sa > sb end
		local ia, ib = idx[a] or 99, idx[b] or 99
		if ia ~= ib then return ia < ib end
		if a == cap then return true end
		if b == cap then return false end
		return a < b
	end)
	return keys
end

-- The crew Warlocks in casting order: the chosen summoners in their order; else the
-- main caster first, then the others by name. `place`: only those standing there (stations).
-- (2.9.1) Take turns on (DR.TurnsByShards): either list sorted by known shards instead (byShards). Off (the default):
-- the main caster keeps the first place, and the next one casts only when it cannot (no shard: DR.CanCast).
function DR.CastOrder(place)
	local keys = {}
	local chosen = DR.Summoners()
	if #chosen > 0 then
		for _, k in ipairs(chosen) do
			if (k == myKey() or (DR.units[k] and (DR.TrustKey(k) or not DR.SummonerHasApp(k)))) and atPlace(k, place) then
				keys[#keys + 1] = k
			end
		end
		if DR.TurnsByShards() then return byShards(keys, chosen) end
		return keys
	end
	if DR.IsWarlock() and not DR.CantSummon(myKey()) and atPlace(myKey(), place) then keys[1] = myKey() end
	for key in pairs(DR.peers) do
		if DR.TrustKey(key) and DR.units[key] and peerIsLock(key) and not DR.CantSummon(key) and atPlace(key, place) then keys[#keys + 1] = key end
	end
	if DR.TurnsByShards() then return byShards(keys) end
	local main = DR.MainCaster()
	table.sort(keys, function(a, b)
		if main then
			if a == main then return true end
			if b == main then return false end
		end
		return a < b
	end)
	return keys
end

-- The key of the main caster, or nil when anyone may cast. W.Char().caster: "" = me (the
-- default), "-" = whoever clicks, else a crew Warlock's full name.
function DR.MainCaster()
	local cv = DR.char().caster or ""
	if cv == "-" then return nil end -- whoever clicks
	local chosen = DR.Summoners()
	if #chosen > 0 then return chosen[1] end
	if cv == "" then return DR.IsWarlock() and (leadCaster() or myKey()) or nil end -- "" = me
	local want = W.Key(cv)
	if not want then return nil end
	if want == myKey() or (myKey() or ""):match("^(%S+)") == want then return myKey() end
	for key in pairs(DR.peers) do
		if key == want or key:match("^(%S+)") == want then return key end
	end
	return want -- named, but not in this group now
end

-- What the game itself says about a summoner (me too): dead, in a fight (the big button is locked there) or logged out.
-- Every window asks the game about the same Warlock, so all of them pass the turn on alike, and give it back alike.
local function heldUp(key)
	local mine = key == myKey()
	local unit = mine and "player" or DR.units[key]
	if not unit then return nil end
	if not mine and DR.Online(unit) == false then return W.L["offline"] end
	if DR.Dead(unit) then return W.Str(rawget(_G, "DEAD")) or "dead" end -- (the game's own word, in its language)
	if mine then return W.InCombat() and W.L["in combat"] or nil end
	local fn = rawget(_G, "UnitAffectingCombat")
	if type(fn) ~= "function" then return nil end
	local good, v = pcall(fn, unit)
	return good and W.Plain(v) == true and W.L["in combat"] or nil
end

-- Whether a crew Warlock (or this window) can summon now, and why not.
function DR.CanCast(key)
	local opts, now = o(), GetTime()
	local held = heldUp(key)
	if held then return false, held end
	if key == myKey() then
		if not DR.IsWarlock() then return false, W.L["is not a Warlock"] end
		local _, known, early = DR.Ritual()
		if not known and not early then return false, W.L["does not know the summoning spell"] end -- (early: the spellbook may not be loaded yet)
		local shards = DR.Shards()
		if opts.needShards and shards == 0 then return false, W.L["has no Soul Shards"] end
		if DR.RitualCooldown() > 0 then return false, W.L["summon on cooldown"] end
		return true
	end
	-- (2.9.15) their button takes no word from mine: the turn is not theirs. Only the window that leads the group says so, or two
	-- windows would have the button for one rider
	if DR.IsLeader() and not DR.HearsMe(key) then return false, W.L["not linked yet"] end
	if DR.units[key] and not DR.SummonerHasApp(key) then
		-- a summoner without Wuber: we can't see shards or cooldown; in the group is enough
		local m = DR.CrewEntry(key)
		if m and m.role == "lock" and not DR.CantSummon(key) then return true end
	end
	local peer = DR.peers[key]
	if not peer or not DR.units[key] then return false, W.L["not in the group"] end
	if not peerIsLock(key) then return false, W.L["is not a Warlock"] end
	if DR.CantSummon(key) then return false, W.L["does not know the summoning spell"] end
	if now - (peer.at or 0) > 45 then return false, W.L["its window is silent"] end
	if opts.needShards and peer.shards == 0 then return false, W.L["has no Soul Shards"] end
	if (peer.cdUntil or 0) > now then return false, W.L["summon on cooldown"] end
	return true
end

-- Whose turn it is in a cast order: the first who can, else the first.
local function turnIn(order)
	for _, key in ipairs(order) do
		if DR.CanCast(key) then return key end
	end
	return order[1]
end

-- The same, but (DR.TakesNext) a summoner in the middle of a summon passes the turn to the next one who can cast, as long as enough
-- others are there to click the portal that is up (DR.PortalClickers). Nobody to pass it to: it stays theirs.
local function turnNow(order)
	local first, busy
	for _, key in ipairs(order) do
		if DR.CanCast(key) then
			first = first or key
			if DR.CasterBusy(key) then busy = true
			elseif not busy or DR.PortalClickers(key) >= (DR.CLICKERS or 2) then return key end
		end
	end
	return first
end

-- The station place this window plans for (several stations: where I stand), or nil.
local function myPlace()
	if DR.MultiStation and DR.MultiStation() and DR.MyStation then return (DR.MyStation()) end
	return nil
end

-- Whether this window casts the next summon, and if not, whose turn it is. With several
-- stations, the turn goes round the summoners where this window stands.
function DR.MayCast()
	local place = myPlace()
	if not DR.IsWarlock() then
		local order = DR.CastOrder(place)
		return false, turnNow(order) or order[1]
	end
	local order = DR.CastOrder(place)
	if not DR.MainCaster() and not DR.TurnsByShards() then -- (2.9.1: taking turns, the turn goes by shards, not by who clicks)
		-- whoever clicks first: only among the ticked summoners, when some are ticked and here
		if #DR.Summoners() == 0 or #order == 0 then return true, myKey() end
		for _, key in ipairs(order) do
			if key == myKey() then return true, myKey() end
		end
		return false, turnIn(order)
	end
	local turn = turnNow(order)
	if turn then return turn == myKey(), turn end
	-- nobody can: this window may try (the game says why not), if it is one of the summoners
	for _, key in ipairs(order) do
		if key == myKey() then return true, myKey() end
	end
	if #order == 0 then return true, myKey() end
	return false, order[1]
end

-- The summoner (key) the queue expects to cast for this rider: who did, else the turn at
-- their station.
function DR.NextCaster(name)
	local c = name and DR.Find(name)
	if c and c.caster and DR.Rank(c.state) >= DR.Rank("summoning") then return c.caster end
	local place = c and c.station
	if place and not (DR.MultiStation and DR.MultiStation()) then place = nil end
	local order = DR.CastOrder(place)
	-- (in the group, ready now: the one who takes them while the first is in the middle of a summon)
	local turn = c and c.state == "joined" and turnNow(order) or turnIn(order)
	if turn then return turn end
	if DR.IsWarlock() then return myKey() end
	return DR.MainCaster()
end

-- Who the rider pays: the summoner who cast them, else the one expected to. A
-- key; the runner's when nobody summons.
function DR.Payee(name)
	local c = name and DR.Find(name)
	if c and c.caster then return c.caster end
	return DR.NextCaster(name) or DR.CaptainKey()
end

-- (2.9.13) Whoever clicks first summons (nobody is the main caster, no turns by shards) and nobody has begun: who will be paid is
-- not known yet.
function DR.FareOpen(c)
	if type(c) ~= "table" or DR.Rank(c.state) >= DR.Rank("summoning") or DR.MainCaster() or DR.TurnsByShards() then return false end
	return #DR.CastOrder() > 1
end

-- Whether the payee runs Wuber (a trade with a summoner without it can't be seen).
function DR.PayeeHasApp(name) return DR.SummonerHasApp(DR.Payee(name)) end

-- The name of a crew key (whole: crew characters often share a first name).
function DR.WhoIs(key)
	if key == myKey() then return W.Full(W.myName or "you") end
	local peer = key and DR.peers[key]
	if peer then return W.Full(peer.name) end
	local m = DR.CrewEntry(key)
	if m then return W.Full(m.name) end
	local captain = DR.char().captain
	if captain ~= "" and W.Key(captain) == key then return W.Full(captain) end
	return key and (key:gsub("^%l", string.upper):match("^(%S+)")) or "?"
end

-- (2.7.1) DR.WhoIs for a screen, a line or a toast (W.ShowName: "Streaming: hide names"). Whispers and net text keep DR.WhoIs.
function DR.WhoShown(key)
	local real = DR.WhoIs(key)
	if type(key) ~= "string" or key == "" or key == myKey() or not W.StreamOn() then return real end
	return W.ShowName(key, "driver", "full")
end

---------------------------------------------------------------------------
-- Soul Shards
---------------------------------------------------------------------------

-- The crew's shards: total, and a line ("Anita 5   Farra 8   Hayley 7").
function DR.TeamShards()
	local total, parts = 0, {}
	if DR.IsWarlock() then
		local mine = DR.Shards()
		if mine then total = total + mine end
		parts[#parts + 1] = DR.WhoIs(myKey()) .. " " .. tostring(mine or "?")
	end
	local peers = {}
	for key, peer in pairs(DR.peers) do
		if peerIsLock(key) then peers[#peers + 1] = { key = key, peer = peer } end
	end
	table.sort(peers, function(a, b) return a.key < b.key end)
	for _, x in ipairs(peers) do
		local s = x.peer.shards or -1
		if s >= 0 then total = total + s end
		parts[#parts + 1] = W.ShowName(x.peer.name, "driver", "full") .. " " .. (s >= 0 and s or "?")
	end
	return total, table.concat(parts, "   ")
end

-- (2.9.26) No Soul Shard is left for one more rider: the summoners' shards, less one for each rider in the group (or invited)
-- who still needs a summon. Nobody new is invited or listed for then (DR.AutoPauseReason "shards"); those already here are
-- summoned as before. A count nobody can tell (a summoner without Wuber, a window not heard yet) never stops the service.
local spent = setmetatable({}, { __mode = "k" }) -- [customer] = true: this summon's shard is gone from the bags already
local function shardsNeeded()
	local n, units = 0, DR.units or {}
	for _, c in pairs(DR.customers or {}) do
		local s = c.state
		if s ~= "summoning" then spent[c] = nil end
		local u = s == "joined" and units[c.key] or nil -- (somebody who stands here already needs no summon)
		if s == "invited" or s == "joined" and not (u and DR.Here(u)) or s == "summoning" and not spent[c] then n = n + 1 end
	end
	return n
end

function DR.ShardsShort()
	if not (DR.on and DR.IsOpen()) or DR.Mode() ~= "sell" or o().needShards == false then return false end
	local need = shardsNeeded()
	local mine = DR.IsWarlock() and DR.Shards() or nil
	if mine and mine > need and #DR.Summoners() == 0 and not DR.CantSummon(myKey()) then return false end
	local order, total = DR.CastOrder(), 0
	if #order == 0 then return false end
	for _, k in ipairs(order) do
		local n
		if k == myKey() then n = mine
		else
			local peer = DR.SummonerHasApp(k) and DR.peers[k] or nil
			n = peer and tonumber(peer.shards) or nil
		end
		if not n or n < 0 then return false end
		total = total + n
	end
	return total <= need
end

local lastShards, warnedAt
function DR.ShardsChanged()
	if not DR.IsWarlock() then return end
	local n = DR.Shards()
	if n == nil then return end
	if lastShards ~= nil and n ~= lastShards and W.InGroup() then DR.Hello() end
	local was = lastShards
	lastShards = n
	if was and n < was then
		for _, c in pairs(DR.customers or {}) do
			if c.state == "summoning" and (c.caster == nil or c.caster == myKey()) then spent[c] = true end
		end
	end
	if was ~= nil and n ~= was then DR.Changed() end -- (2.8.2) the console shows the new count at once, also while idle
	-- back above the low line: the next fall warns again, even if the rise was one shard
	if n > (tonumber(o().lowShards) or 0) then warnedAt = nil end
	if not (DR.IsOpen() and was and n < was) then return end
	local low = tonumber(o().lowShards) or 0
	if low > 0 and n <= low and warnedAt ~= n then
		warnedAt = n
		local main = DR.MainCaster()
		local more = (main and main ~= myKey()) and "" or (" " .. W.L["Drain Soul a mob as it dies to make more."])
		DR.Alert(W.Plural(n, "%d Soul Shard left.", "%d Soul Shards left.") .. more, "shards")
	end
end
W.On("BAG_UPDATE_DELAYED", function() if DR.on then DR.ShardsChanged() DR.AutoPauseCheck() end end)

---------------------------------------------------------------------------
-- Adverts: which channel, and when
---------------------------------------------------------------------------

-- "2. Trade - City" -> "trade"; "Trade (Services) - City" -> "services".
local function base(name)
	if W.ChannelBase then return W.ChannelBase(name) end
	local n = str(name)
	if not n then return nil end
	n = n:lower():gsub("^%d+%.%s*", "")
	if n:find("^trade %(services%)") then return "services" end
	return n:match("^(%a+)")
end

local joinedAt, joinedCache
-- The channels this character is in and may post to: { { index, name, base } }.
local function joined()
	local now = GetTime()
	if joinedAt == now and joinedCache then return joinedCache end
	local out = {}
	if type(GetChannelList) ~= "function" then return out end
	local list = { pcall(GetChannelList) }
	if not list[1] then return out end
	for i = 2, #list, 3 do
		local id, name, off = num(list[i]), str(list[i + 1]), plain(list[i + 2])
		if id and name and off ~= true then
			out[#out + 1] = { index = id, name = name, base = base(name) or name:lower() }
		end
	end
	joinedAt, joinedCache = now, out
	return out
end

-- Where adverts go, in opts.adChannels order (names or numbers), joined ones only.
function DR.AdTargets()
	local out, seen = {}, {}
	local chans = joined()
	local capital
	for entry in tostring(o().adChannels or ""):gmatch("[^,]+") do
		entry = entry:gsub("^%s+", ""):gsub("%s+$", "")
		local n = tonumber(entry:match("^/?(%d+)$") or "")
		for _, c in ipairs(chans) do
			local hit
			if n then
				hit = c.index == n
			elseif entry ~= "" then
				local want = entry:lower():gsub("%s+", "")
				hit = c.base == want or c.name:lower():gsub("%s+", ""):find(want, 1, true) ~= nil
			end
			if hit and c.base == "services" then
				if capital == nil then
					local ok, _, place = pcall(W.DestHere)
					capital = ok and type(place) == "table" and place.kind == "city"
				end
				hit = capital
			end
			if hit and not seen[c.index] then
				seen[c.index] = true
				out[#out + 1] = c
			end
		end
	end
	return out
end

-- The channel the next Advertise click posts to: the one posted to longest ago.
function DR.NextAd()
	local best, bestAt
	for _, t in ipairs(DR.AdTargets()) do
		local at = DR.adPosted[t.base] or -1e9
		if not bestAt or at < bestAt then best, bestAt = t, at end
	end
	if not best then return nil end
	return { index = best.index, name = best.name, base = best.base }
end

function DR.MarkAdvert(channelName)
	local b = base(channelName) or (type(channelName) == "string" and channelName:lower()) or nil
	if b then DR.adPosted[b] = GetTime() end
	DR.adReminded = nil
	markWuberHourAdvert()
	DR.Changed()
end

-- Wuber's ADVERT "posted" (Net) is a post too.
W.Listen("ADVERT", function(what, channel)
	if what ~= "posted" then return end
	local name = channel
	if type(channel) == "number" then
		for _, c in ipairs(joined()) do if c.index == channel then name = c.name end end
	end
	if type(name) == "string" then
		DR.MarkAdvert(name)
	else
		DR.adReminded = nil
		markWuberHourAdvert()
		DR.Changed()
	end
end)

-- An advert is due: open and not paused, the leader's window, adEvery set, the network's
-- 15-minute gap over, and a channel not posted to for adEvery minutes. Never in raid mode.
function DR.AdvertDue()
	local every = (tonumber(o().adEvery) or 0) * 60
	if every <= 0 or not DR.Selling() or DR.IsPaused() or not DR.IsLeader() or DR.Role() ~= "driver" then return false end
	if DR.CrewStops() then return false end -- (2.4.8) the crew is not complete: not listed anywhere
	if DR.ShardsShort() then return false end -- (2.9.26) nobody could be summoned
	if DR.AutoPauseReason() == "dead" then return false end -- (2.9.29) nor now
	if W.AdvertWait and W.AdvertWait() > 0 then return false end
	local now = GetTime()
	for _, t in ipairs(DR.AdTargets()) do
		if now - (DR.adPosted[t.base] or -1e9) >= every then return true end
	end
	return false
end

-- The driver's advert line: their own "advert" message when they wrote one, else Wuber's
-- line (W.AdvertText: the place, the fare, and where riders get Wuber; review
-- #13). "" when neither can be made.
function DR.AdvertText()
	local own = DR.db and type(DR.db.templates) == "table" and DR.db.templates.advert
	local wh = DR.WuberHourActive() == true
	local price = DR.EffectivePrice()
	if (type(own) ~= "string" or own == "" or wh) and W.AdvertText then
		local dest = DR.Dest and DR.Dest() or ""
		if dest == "" and W.DestHere then dest = W.DestHere() end
		local ok, text = pcall(W.AdvertText, dest, price, wh)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	if DR.Text then
		local ok, text = pcall(DR.Text, "advert")
		if ok and type(text) == "string" then return text end
	end
	return ""
end

-- (3045 answer 4) Wuber's own advert line as the driver would see it in the editor: the line
-- DR.AdvertText posts when no own words are saved, without the [Wuber] tag Wuber adds in front. "" when none.
function DR.DefaultAdvertLine()
	if not W.AdvertText then return "" end
	local dest = DR.Dest and DR.Dest() or ""
	if dest == "" and W.DestHere then dest = W.DestHere() end
	local wh = DR.WuberHourActive() == true
	local ok, text = pcall(W.AdvertText, dest, DR.EffectivePrice(), wh)
	if not ok or type(text) ~= "string" then return "" end
	local tag = W.ADVERT_TAG or "[Wuber]"
	if text:sub(1, #tag) == tag then text = text:sub(#tag + 1):gsub("^%s+", "") end
	return text
end

function DR.CheckAdvert()
	local now = GetTime()
	if DR.adReminded and DR.adDue and now - (DR.lastAdCheck or -100) < 5 then return end
	DR.lastAdCheck = now
	local due = DR.AdvertDue()
	DR.adDue = due or nil
	if due and not DR.adReminded then
		DR.adReminded = true
		local t = DR.NextAd()
		if t then DR.Alert(W.Lf("Time to advertise in %s: tap Advertise.", t.name), "advert")
		else DR.Alert(W.L["Time to advertise: tap Advertise."], "advert") end
	end
	if not due then DR.adReminded = nil end
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.myKey = myKey
Mod.o = o
