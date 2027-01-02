-- Module: Drive.Service
-- Purpose: Open/pause, price, place, service, caster, summoners, who casts, soul shards, advert
--   targets.
-- API: W.Drive, DR.refusals, DR.adPosted, DR.IsOpen, DR.Selling, DR.Mode, DR.RaidOn, DR.IsPaused,
--   DR.AutoPauseReason, DR.AutoPauseLine, DR.AutoPauseCheck (driver auto pause),
--   DR.CREW_NEED, DR.CREW_LINE, DR.CrewHere, DR.CrewShort, DR.CrewOffline (Open needs the crew, 2.4.8),
--   DR.InviteMissingCrew, DR.InviteClicker, DR.CrewRefusalButtons (2.6.2: refusal buttons when crew is short),
--   DR.CrewWaitLine (2.5.1: a crew member relogging),
--   DR.CrewGuests, DR.AddCrewGuests, DR.CrewLine (3.0.0: people in my group who could click but are not in my crew),
--   DR.recentPaid, DR.RecentPaidSave, DR.RecentPaidLoad, DR.IsRider, DR.HelpersHere, DR.HelpersToTake, DR.TakeHelpers, DR.TakeHelper, DR.HELPERS_MAX, DR.HeardClosed (3.0.0: who may be made a helper by one
--   click, and never a rider), DR.CanBeClicker, DR.MakeClicker, DR.UndoClicker (4.2.1: "Clicker" on a rider's row),
--   DR.CrewParked, DR.CrewStops, DR.CrewHold, DR.CrewParkedLine, DR.CrewOnCall (2.5.1/2.6.2: "Keep driving with clickers offline", "Open with my crew on call"),
--   DR.ClickersOfflineWire, DR.ClickersOfflineHeard (2.5.1: a crew window follows its captain's setting),
--   DR.TakesNext, DR.TakeNextWire, DR.TakeNextHeard, DR.ClearTakeNext, DR.TakeNextKnown (the next rider while one is on the way, for the
--   summons of two Warlocks: always, but a crew window follows a captain with an older Wuber who has it off),
--   DR.TakesTurns, DR.TakeTurnsWire, DR.TakeTurnsHeard, DR.ClearTakeTurns, DR.TurnsByShards (2.9.1 "Take turns": the cast
--   order by Soul Shards, CFG field 16),
--   DR.WuberHourWindow, DR.WuberHourOptedIn, DR.WuberHourActive, DR.WuberHourJoinToday, DR.WuberHourSkipToday,
--   DR.WuberHourSetAuto, DR.EffectivePrice, DR.WuberHourWire, DR.WuberHourHeard, DR.ClearWuberHour, DR.CheckWuberHourNudge, DR.WuberHourAdvertDue, DR.WuberHourDue (2.9.1 WUBER HOUR, CFG field 17),
--   DR.SetOpen, DR.OpenNeedsCrew (3.0.0), DR.LeadOpen, DR.OpenedBy, DR.LeadSign, DR.LeadClosed, DR.OpenSaid (2.9.6: the leading crew Warlock's Open and Close), DR.HeardSign, DR.OpenClickAt, DR.PriceClickAt, DR.PriceFrom, DR.PriceFromLine (3.0.0: one open sign for the crew, and whose price counts), DR.LeadCasts (2.9.6: two captains, the leader summons first), DR.SetPaused, DR.LastRide, DR.SetLastRide, DR.UnfinishedCount, DR.LastRideOwed, DR.CheckLastRide, DR.SetPrice, DR.TellPriceRaised (3.0.0), DR.SetDest, DR.SetService, DR.SetCaster, DR.NameOf,
--   DR.Summoners, DR.SetSummoners, DR.AddSummoner, DR.RemoveSummoner, DR.SetOpt, DR.CastOrder,
--   DR.MainCaster, DR.CanCast, DR.MayCast, DR.NextCaster, DR.Payee, DR.PayeeHasApp, DR.WhoIs,
--   DR.TeamShards, DR.ShardsChanged, DR.AdTargets, DR.NextAd, DR.MarkAdvert, DR.AdvertDue,
--   DR.AdvertText, DR.CheckAdvert
-- Internals: myKey, o, AUTO_LINES, autoSeen, parkFrom, clickersOffline, onCallFrom, hasTwoCrew, crewOnCall, missingCrew,
--   RODE_FOR, rode, cameAlong, ASKED_MAX, LOUD_MAX, loud, booking, asksRide, PAID_MAX, PAID_KEEP, paidFor, notePaid, asked, isRider, take,
--   asksCrew, crewTurns, byChoice, crewLocks, startChoice, heldUp, knownShards, turnsShared, byShards, LINE_EVERY, lineTold, lineDue, AGAIN_EVERY,
--   leadSign, openSaid, freshSaid, againAt, againDue, sayAgain, tellClosed, leadCasts, led, leadCaster, leadMoved, serverNow, clickAt, lastClick, newer, clicked, closedNow, openedNow, takeSign, heardPrice, typedPrice
-- Uses: (none)
-- Later: (none)
-- Events: listens On BAG_UPDATE_DELAYED, On PLAYER_FLAGS_CHANGED, On PLAYER_ENTERING_WORLD, On PARTY_LEADER_CHANGED, On GROUP_ROSTER_UPDATE,
--   On GROUP_LEFT, Listen ADVERT, Listen WUBER_HOUR_CHANGED, Listen DRIVE_PAID, Listen DRIVE_REMOVED, Listen RIDER_ASKED, login; fires DRIVE_CREW, SETTINGS
-- Standalone: no
-- Test: tests/drive/service_test.lua
-- From: Drive_Service.lua 1-602 (Wuber 2.2.1)
--
-- Drive_Service: running the service as one crew (Ritual Rides' Service.lua and the settings
-- side of its Commands.lua).
--
--   Open / Pause, price, place, service name, caster and habits: set here, shared with the
--   crew (CFG, PAU, SVC). Open is W.Char().drive (GO ONLINE).
--   Who casts (3.0.0): every Warlock of the crew, whoever clicks. Only with "Choose who summons" on is there a main caster
--   (W.Char().caster, "-" = whoever clicks): when it cannot (no shard, cooldown, dead, in a fight, not in the group, silent
--   45 s) the next crew Warlock takes over, and it goes on when it can again.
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
-- (3.0.3, the memory and CPU hotfix: these are asked some hundred times a second, and each looked the settings up, made sane, three or
-- four times. They only read them: once each, DR.CharOnce)
local function isOpen()
	if DR.Mode() == "raid" then return DR.RaidOn() end
	return DR.Selling()
end
function DR.IsOpen()
	if not DR.on then return false end
	return DR.CharOnce(isOpen)
end

-- Selling summons now (sell mode, open): what invites, whispers, trades and beacons need.
local function selling()
	if DR.Mode() ~= "sell" then return false end
	if DR.Role() == "driver" then return DR.char().drive == true end
	return DR.crewOpen == true
end
function DR.Selling()
	if not DR.on then return false end
	return DR.CharOnce(selling)
end

-- Sell or raid mode: the runner's choice; a crew member follows the runner's CFG.
function DR.Mode()
	local ch = DR.char()
	if ch.captain ~= "" then return DR.crewMode == "raid" and "raid" or "sell" end
	return ch.mode == "raid" and "raid" or "sell"
end

-- Raid summons running (the console's Start), in raid mode.
local function raidOn()
	if DR.Mode() ~= "raid" then return false end
	if DR.char().captain ~= "" then return DR.crewRaidRun == true end
	return DR.char().raidRun == true
end
function DR.RaidOn()
	if not DR.on then return false end
	return DR.CharOnce(raidOn)
end

function DR.IsPaused() return DR.char().paused == true end

---------------------------------------------------------------------------
-- (driver auto pause) A runtime pause, never saved: while the driver is AFK, dead, inside an instance (dungeon, raid,
-- battleground, arena) or on a flight path, nothing is invited or whispered by itself. It is read live from the
-- game each time, so it ends by itself when the driver is back and leaves the saved driving setting alone.
---------------------------------------------------------------------------

local AUTO_LINES = W.LWords(function() return { away = W.L["Paused: away"], instance = W.L["Paused: in an instance"], flight = W.L["Paused: on a flight"],
	dead = W.L["Paused: you are dead"], crew = W.L["Paused: crew not complete"], shards = W.L["Paused: not enough Soul Shards"] } end)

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

-- (3.0.0) Open, and somebody who could click is in the group but not in the crew: the line about them.
function DR.CrewWaitLine()
	if not DR.IsOpen() or not DR.CrewShort() then return nil end
	local names = offlineCrew()
	if #names == 0 or DR.CrewHere() + #names < DR.CREW_NEED then
		local g = DR.CrewGuests()
		return g and g.line or nil
	end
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

-- The click on "Invite my crew" (3.0.0): the game's own invite, as riders get it (Drive.Queue), when nobody has to be chosen: no more of
-- the crew are missing than the portal still needs. The list keeps everybody who ever clicked for this driver, and who once said Yes has
-- the invite accepted for them: with more of them missing "/invite <name>" waits in the chat box, one name a click, and the driver sees
-- whom it is for (who is known to be offline comes only when nobody else is missing). So it does where Wuber may not invite just now
-- (somebody else leads, a fight, an instance, the game said no: a call refused there would switch the riders' invites off too).
local CREW_INVITE_GAP = 1.5 -- s between two of these clicks, as between two riders' invites: the second press of a double click asks nobody
local inviteCrewIdx, crewInvitedAt = 0, -100
function DR.InviteMissingCrew()
	local all, missing, offline, total = {}, {}, {}, 0
	for _, m in ipairs(DR.Crew()) do
		if not m.me then
			total = total + 1
			if not m.here and m.name and m.name ~= "" then
				local list = DR.KnownOffline(m.name) and offline or missing
				list[#list + 1], all[#all + 1] = m.name, m.name
			end
		end
	end
	if #missing == 0 then missing = offline end
	if #missing == 0 then
		if W.UI and W.UI.Toast then
			W.UI.Toast(total == 0 and W.L["No saved crew members to invite"] or W.L["All saved crew members are already in your group"], "info")
		end
		return false
	end
	local now = GetTime()
	if now - crewInvitedAt < CREW_INVITE_GAP then return true end
	if #all <= DR.CREW_NEED - DR.CrewHere() and (not W.InGroup() or DR.IsLeader()) and not W.Restricted() and not W.InInstance() then
		local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or rawget(_G, "InviteUnit")
		local sent = false
		for _, name in ipairs(all) do
			if W.LabStranger(name) or not W.Try("invite", invite, name) then break end
			sent = true
		end
		if sent then
			crewInvitedAt, DR.lastInviteAt = now, now -- (a waiting rider's own invite keeps its distance too)
			return true
		end
	end
	inviteCrewIdx = (inviteCrewIdx % #missing) + 1
	if type(DR.ChatBox) ~= "function" then error("DR.ChatBox missing") end
	return DR.ChatBox("/invite " .. missing[inviteCrewIdx])
end

-- (3.0.0) The click on "Invite" beside a stranger who can click (UI.Driver.FindClickers), and nothing else: they are asked into the crew
-- (their own Yes) and into the group (the game's own box). Where Wuber may not invite just now, "/invite <name>" waits in the chat box.
-- Returns whether they were asked, or false and why. No rider's invite waits for it (DR.lastInviteAt stays as it is).
function DR.InviteClicker(name)
	if W.LabStranger(name) then return false, "failed" end
	local ok, why = DR.OfferCrew(name)
	if not ok then return false, why end
	if W.InGroup() and (not DR.IsLeader() or not DR.InRaid() and DR.GroupSize() >= 5) then return true end
	if W.Restricted() or W.InInstance() then return DR.ChatBox("/invite " .. name) == true, "failed" end
	W.Try("invite", (C_PartyInfo and C_PartyInfo.InviteUnit) or rawget(_G, "InviteUnit"), name)
	return true
end

---------------------------------------------------------------------------
-- (3.0.0) "They stand right here": the crew is short, and people are in my group who are neither my crew nor my riders. The
-- screens name them, and one button beside the line asks them into the crew (the usual offer: they tap Yes) or, when no Wuber
-- answered it, takes them as helpers without it ("Add anyway", by the Crew page's own rule). Only the driver's click does it,
-- and nobody counts as a clicker before they are in the crew (DR.CrewHere is as it was).
---------------------------------------------------------------------------

local RODE_FOR = 3600 -- s: whoever was a rider of mine is not offered for the crew this long after their row went
local rode = {}       -- [key] = GetTime() of that

-- A row that Drive.Queue made only because somebody came into the group while I was open (DR.SyncRoster): they did not ask, no
-- invite of Wuber brought them, and nothing was summoned, paid or agreed.
local function cameAlong(c)
	if c.source ~= "group" or c.byCrew then return false end -- (byCrew: a crew window has them as a rider)
	-- ("arrived" and walked: they stood here already; cameWith: they came while a rider was waiting)
	if c.state ~= "joined" and not (c.state == "arrived" and c.walked) and not (c.state == "lead" and c.cameWith) then return false end
	if c.invitedAt or c.wuberRide or c.rideId or c.agreed or c.askedFor or c.caster or c.crewRide or c.guildHouse then return false end
	if (c.paid or 0) > 0 or c.prepaid or c.gifted or (c.tries or 0) > 0 or c.offerTold then return false end
	if c.wished or c.msg and DR.Classify(c.msg) ~= "other" then return false end -- (they whispered, and it was about a ride; 4.2.1, wished: before their last words)
	local GF = W.GroupFinder -- (while my Group Finder listing is up, whoever joins may have booked there)
	return not (GF and GF.MyListing and GF.MyListing())
end

W.Listen("DRIVE_REMOVED", function(c, why)
	if type(c) == "table" and c.key and why ~= "crew" and not cameAlong(c) then rode[c.key] = GetTime() end
end)

-- Closed, no line is answered. But whoever asks for a ride then and is invited by hand is a rider, and the click that takes everybody
-- here as helpers would summon them for nothing. So it is remembered: a whisper with the character (over a /reload too), for an hour,
-- the last ASKED_MAX players; a public line only as it was heard, and read when somebody with that name stands in the group.
local ASKED_MAX, LOUD_MAX = 20, 60
local loud, loudKeys, loudAt = {}, {}, 0 -- [key] = { text =, at = }; the keys in a ring

-- (Net: a Wuber asked me for a ride, or told me that its player has one with another driver)
local booking = {} -- [key] = GetTime()
W.Listen("RIDER_ASKED", function(key)
	local now = GetTime()
	for k, at in pairs(booking) do if now - at > RODE_FOR then booking[k] = nil end end
	booking[key] = now
end)

local function asksRide(text) return DR.Classify(text) ~= "other" or (DR.BareAsk and DR.BareAsk(text)) and true or false end

local function nowWall()
	return (type(time) == "function" and time()) or 0
end

-- The last PAID_MAX rides booked through Wuber that were paid by trade: { ride (its id), key, paidAt, endedAt }, by the clock on the wall.
-- Kept over a /reload with the queue (Drive.Core), as `rode` is not. (Until 3.0.0 in Drive.Raincheck.)
local PAID_MAX, PAID_KEEP = 20, 86400
DR.recentPaid = DR.recentPaid or {}
local function paidFor(ride)
	for _, e in ipairs(DR.recentPaid) do if ride and e.ride == ride then return e end end
	return nil
end
local function notePaid(ride, key, paidAt, endedAt)
	local e = paidFor(ride)
	if not e then
		e = { ride = ride, key = key }
		table.insert(DR.recentPaid, e)
		if #DR.recentPaid > PAID_MAX then table.remove(DR.recentPaid, 1) end
	end
	e.paidAt, e.endedAt = e.paidAt or paidAt, e.endedAt or endedAt
end
W.Listen("DRIVE_PAID", function(name, _, _, _, _, how)
	local c = how == "t" and DR.Find(name) or nil
	local ride = c and (c.wuberRide or c.rideId)
	if ride then notePaid(ride, c.key, nowWall()) end
end)
W.Listen("DRIVE_REMOVED", function(c)
	local e = type(c) == "table" and paidFor(c.wuberRide or c.rideId)
	if e then e.endedAt = e.endedAt or nowWall() end
end)

function DR.RecentPaidSave()
	local out = {}
	for i, e in ipairs(DR.recentPaid) do out[i] = { ride = e.ride, key = e.key, paidAt = e.paidAt, endedAt = e.endedAt } end
	return out[1] and out or nil
end

function DR.RecentPaidLoad(list)
	for _, s in ipairs(type(list) == "table" and list or {}) do
		local at = type(s) == "table" and W.Str(s.ride) and W.Str(s.key) and tonumber(s.paidAt)
		if at and nowWall() - at < PAID_KEEP then notePaid(s.ride, s.key, at, tonumber(s.endedAt)) end
	end
end

-- public: it was said in a channel or aloud, not whispered. A whisper about anything counts unless a friend or guildmate wrote it.
function DR.HeardClosed(key, text, public)
	if public then
		local e = loud[key]
		if not e then
			loudAt = loudAt % LOUD_MAX + 1
			if loudKeys[loudAt] then loud[loudKeys[loudAt]] = nil end
			loudKeys[loudAt], e = key, {}
			loud[key] = e
		end
		e.text, e.at = text, GetTime()
		return
	end
	if not asksRide(text) and (DR.KnownFriend(key) or W.InMyGuild and (W.InMyGuild(key)) == true) then return end
	local ch, now = DR.char(), nowWall()
	local list = type(ch.askedClosed) == "table" and ch.askedClosed or {}
	ch.askedClosed = list
	list[key] = now
	local n, first = 0, nil
	for k, at in pairs(list) do
		if type(at) ~= "number" or at > now or now - at > RODE_FOR then
			list[k] = nil
		else
			n = n + 1
			if not first or at < list[first] then first = k end
		end
	end
	if n > ASKED_MAX then list[first] = nil end
end

-- They asked somebody for a ride within the hour: me while closed (above, or by the button of their Wuber), or another driver.
local function asked(k)
	local list = DR.char().askedClosed -- (by the clock on the wall: it is saved, and the game's own clock starts again with the PC)
	local at = type(list) == "table" and tonumber(list[k])
	local wall = nowWall()
	if at and at <= wall and wall - at <= RODE_FOR then return true end
	local e, now = loud[k], GetTime()
	if e and now - e.at <= RODE_FOR and asksRide(e.text) then return true end
	return booking[k] ~= nil and now - booking[k] <= RODE_FOR
end

-- Is somebody in my group a rider? "rider": on my list, owes me, or I do not serve them: never offered as a helper. "maybe": rode with
-- me or asked for a ride within the hour, or I took them off the list: only a click on their own name makes them one. nil: neither.
local function isRider(k)
	if DR.owing[k] or DR.leftUnpaid[k] or DR.BlockEntry(k) then return "rider" end
	local maybe = DR.ignored[k] or rode[k] and GetTime() - rode[k] <= RODE_FOR or asked(k)
	for key, c in pairs(DR.customers) do
		-- (a chat line may have given only the first half of the name)
		if (key == k or key:sub(1, #k + 1) == k .. " " or k:sub(1, #key + 1) == key .. " ") and not cameAlong(c) then
			if c.state ~= "lead" and c.state ~= "done" then return "rider" end
			maybe = true
		end
	end
	for _, e in ipairs(DR.recentPaid) do -- (paid by trade; kept over a /reload)
		local at = tonumber(e.endedAt) or tonumber(e.paidAt)
		if e.key == k and (not at or type(time) ~= "function" or time() - at <= RODE_FOR) then maybe = true end
	end
	return maybe and "maybe" or nil
end
DR.IsRider = isRider

-- Everybody in my group whom one click may take as helpers, { { name, key, class, unit } }: not in my crew, no rider, who did not say no.
function DR.HelpersHere()
	local list = {}
	if not W.InGroup() or not DR.IsCaptain() or DR.WantedBy() then return list end -- (another driver's clicker takes nobody)
	for _, p in ipairs(DR.Roster()) do
		local o = DR.offers[p.key]
		if not DR.CrewEntry(p.key) and DR.Online(p.unit) ~= false and not isRider(p.key) and not (o and o.state == "no") then list[#list + 1] = p end
	end
	return list
end

-- Whom one click takes along, at most four, and how many it leaves to a click on their own name. In a party: everybody here. In a bigger
-- group most are strangers: only who was in this player's crew before or is marked as their own character, Warlocks first.
DR.HELPERS_MAX = 4
function DR.HelpersToTake()
	local here = DR.HelpersHere()
	if #DR.Roster() <= DR.HELPERS_MAX then return here, 0 end
	local list = {}
	for _, lock in ipairs({ true, false }) do
		for _, p in ipairs(here) do
			local was = DR.WasCrew(p.key)
			local own = was and was ~= "out" or DR.BookOwn(p.key)
			if own and (DR.UnitClassKey(p.key) == "WARLOCK") == lock and #list < DR.HELPERS_MAX then list[#list + 1] = p end
		end
	end
	return list, #here - #list
end

-- The crew list keeps everybody who ever helped, eight of them. A full one must not stop tonight's helper: whoever has been on it longest
-- and is not here makes room, those without Wuber first, and never one of the driver's own characters.
local function makeRoom()
	local crew = DR.char().crew
	if #crew < DR.CREW_MAX then return end
	for _, withApp in ipairs({ false, true }) do
		for _, m in ipairs(crew) do
			local k = W.Key(m.name)
			if k and not DR.units[k] and (withApp or m.app == false) and not DR.BookOwn(k) then
				DR.RemoveCrew(m.name)
				return
			end
		end
	end
end

-- One of them, from now on: counts at once, without Wuber or with it. Who has Wuber gets their one Yes card by itself.
local function take(p)
	local class = p.class or DR.UnitClassKey(p.key)
	makeRoom()
	if not DR.AddPlainHelper(p.name, class == "WARLOCK" and "lock" or nil) then
		if W.UI and W.UI.Toast then W.UI.Toast(W.Lf("Crew is full (%d players)", DR.CREW_MAX), "warn") end
		return false
	end
	DR.AskPlain(p.key, true)
	return true
end

-- The click that takes them all. keys: whom the button was drawn for. Only when exactly these may still be taken: when somebody came,
-- left or asked for a ride since, nobody is. Never more than a party's other four. Drawn for nobody (in a raid): nobody, and no refusal.
function DR.TakeHelpers(keys)
	if #keys == 0 then return true end
	local list, want = DR.HelpersToTake(), {}
	for _, k in ipairs(keys) do want[k] = true end
	if #list ~= #keys then return false, "changed" end
	for _, p in ipairs(list) do if not want[p.key] then return false, "changed" end end
	for _, p in ipairs(list) do if not take(p) then return false, "full" end end
	return true
end

-- The click on one player's own button: also who may be a rider, never one who is.
function DR.TakeHelper(key)
	if not DR.IsCaptain() or DR.CrewEntry(key) or isRider(key) == "rider" then return false, "changed" end
	for _, p in ipairs(DR.Roster()) do
		if p.key == key then return take(p), "full" end
	end
	return false, "changed"
end

-- (4.2.1) "Clicker" on a rider's row (UI.Driver.Rows). Whoever comes into the group by the driver's own invite is listed as a rider with a fare, also a
-- friend who only came to click the portal; one click puts that right. The button is there only while nothing says that they want a ride: they came by
-- the driver's own invite, or along with a rider; they asked nobody for a ride within the hour, no summon was cast or called for them, no gold of
-- theirs is on the table. It is the captain's button: the crew is theirs.
function DR.CanBeClicker(c)
	if type(c) ~= "table" or DR.customers[c.key] ~= c or not DR.units[c.key] or not cameAlong(c) or c.calledAt then return false end
	if DR.Role() ~= "driver" or not DR.IsCaptain() or DR.Mode() == "raid" or DR.CrewEntry(c.key) or isRider(c.key) then return false end
	local t = DR.trade
	if t and t.key == c.key and (t.money or 0) > 0 or DR.JustTraded(c.key) then return false end
	return DR.SummonUnderWay(c) == nil
end

-- (4.2.1) The click on it: taken as on the Crew page (DR.TakeHelper). Their row goes in every window of the crew, which hears the new list.
function DR.MakeClicker(c)
	if not DR.CanBeClicker(c) then return false, "changed" end
	local k, of = c.key, type(DR.db.matesOf) == "table" and DR.db.matesOf[c.key]
	c.crewBefore = { how = DR.WasCrew(k) or nil, mine = type(of) == "table" and of[W.myKey] or nil }
	return DR.TakeHelper(k)
end

-- (4.2.1) Undo, for the wrong person: out of the crew, and the row they had (c) is made anew, for the fare of now, in every window. They were in the crew
-- by mistake, so it is not remembered: whoever was in it is never blocked by itself for not paying (DR.WasCrew). Not so once they said Yes.
function DR.UndoClicker(c)
	local k, was = c.key, c.crewBefore
	local m = was and DR.IsCaptain() and DR.CrewEntry(k)
	if not m then return false end
	DR.RemoveCrew(m.name)
	if m.app == false then
		DR.db.mates[k] = was.how
		if type(DR.db.matesOf[k]) == "table" then DR.db.matesOf[k][W.myKey] = was.mine end
	end
	DR.SyncRoster()
	local back = DR.customers[k]
	if back and back.cameWith and not c.cameWith then back = DR.Invite(back) end -- (a rider waits by now: they were one themselves)
	if back and back.state == "joined" then DR.Send("ADD", back.name, back.station) end
	return true
end

-- nil, or what to say and offer about them: { kind, line, label, tip, off, list = { { name, key, class } }, sig }
--   "ask"  they can be taken as helpers, "no"  they said no (no button), "many"  a group of more than five, and nobody there was in this
--   crew before (the button opens the Crew page)
function DR.CrewGuests()
	if not W.InGroup() or not DR.IsCaptain() or DR.Role() ~= "driver" or not DR.CrewStops() or DR.WantedBy() then return nil end
	local list, more = DR.HelpersToTake()
	local kind, many = "ask", #list == 0 and more > 0
	if many then
		list = DR.HelpersHere()
	elseif #list == 0 then
		kind = "no"
		for _, p in ipairs(DR.Roster()) do
			local offer = DR.offers[p.key]
			if offer and offer.state == "no" and not DR.CrewEntry(p.key) and not isRider(p.key) then list[#list + 1] = p end
		end
	end
	if #list == 0 then return nil end
	local g = { kind = kind, list = list }
	local names, keys = {}, {}
	for i, p in ipairs(g.list) do
		if i <= 2 then names[i] = W.ShowName(p.name, "driver", "full") end
		keys[i] = p.key
	end
	local who = table.concat(names, ", ") .. (#keys > 2 and " +" .. (#keys - 2) or "")
	if kind == "ask" then
		g.line = W.Lf("In your group but not in your crew yet: %s.", who)
		g.label, g.tip = W.L["Add to crew"], W.L["They click the portal for you. A clicker never pays."]
		if many then g.kind, g.label, g.tip = "many", W.L["Crew"], nil end
	else
		g.line = W.Lf("%s said no", who)
	end
	g.sig = g.kind .. ":" .. table.concat(keys, ",")
	return g
end

-- The click on that button. sig: DR.CrewGuests().sig as it was drawn; when it is about others by now, or about something else,
-- nothing is sent and nobody is added.
function DR.AddCrewGuests(sig)
	local g = DR.CrewGuests()
	if not g or g.sig ~= sig or not g.label or g.off then
		DR.Changed()
		return false, "changed"
	end
	if g.kind == "many" then
		if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("crew") end
		return true
	end
	local keys = {}
	for i, p in ipairs(g.list) do keys[i] = p.key end
	return DR.TakeHelpers(keys)
end

-- Why Open waits for the crew: who stands here without being in it, else "invite them".
function DR.CrewLine()
	local g = DR.CrewGuests()
	return g and g.line or DR.CREW_LINE
end

-- The two buttons shown on the Ready card and when Open is refused with "crew".
function DR.CrewRefusalButtons()
	local inv = function() DR.InviteMissingCrew() end
	local crew = function() if W.UI and W.UI.ShowDrive then W.UI.ShowDrive("crew") end end
	local invite = { W.L["Invite my crew"], inv, label = W.L["Invite my crew"], run = inv }
	local page = { W.L["Crew"], crew, label = W.L["Crew"], run = crew }
	local g = DR.CrewGuests()
	if not g or not g.label then return { invite, page } end
	-- (somebody is here to add: beside it the one way that still helps)
	local add = function() DR.AddCrewGuests(g.sig) end
	return { { g.label, add, label = g.label, run = add, tip = g.tip, off = g.off, sig = g.sig }, #missingCrew() > 0 and invite or page }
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

-- (3.0.0) Never "away" while another window of the crew is there that drives with this one: my own window, or a Warlock who can
-- summon. A game that does not say whether they are away changes nothing.
local function crewAwake()
	for k, unit in pairs(DR.units) do
		if k ~= W.myKey and DR.peers[k] and DR.TrustKey(k) and DR.Online(unit) ~= false
			and (DR.BookOwn(k) or DR.UnitClassKey(k) == "WARLOCK" and not DR.CantSummon(k)) then
			local ok, v = pcall(UnitIsAFK, unit)
			if ok and W.Plain(v) == false then return true end
		end
	end
	return false
end

-- (3.0.0) The crew goes on without a dead driver: three more of it are alive here, and one of them is next in the order of the casts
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

-- "crew" (the crew is not complete: always, whatever the setting), "shards" (DR.ShardsShort: always too, named only when nothing else pauses), "flight", "dead", "instance", "away" or nil (not paused,
-- or "Pause driving when I am away, in an instance or on a flight" is off). (2.8.2) A battleground is "instance" whatever
-- the setting: Wuber never invites or whispers anyone for the driver there ("Alerts in battlegrounds" tooltip).
function DR.AutoPauseReason()
	if not DR.on then return nil end
	if DR.CrewStops() then return "crew" end
	if W.InBattleground and W.InBattleground() then return "instance" end
	local shards = DR.ShardsShort() and "shards" or nil
	if DR.opts().autoPause == false then return shards end
	if type(UnitOnTaxi) == "function" then
		local ok, v = pcall(UnitOnTaxi, "player")
		if ok and W.Plain(v) == true then return "flight" end
	end
	if DR.Dead("player") and not crewAlive() then return "dead" end -- (3.0.0) nobody can be summoned before the driver is back in their body
	if W.InInstance and W.InInstance() then return "instance" end
	-- (4.2.1) only the driver's own window pauses because its player is away. Who clicks stands still between two portals and is away to the game all the
	-- time: their window goes on passing on the riders it sees asking in chat
	if DR.IsCaptain() and type(UnitIsAFK) == "function" then
		local ok, v = pcall(UnitIsAFK, "player")
		if ok and W.Plain(v) == true and not crewAwake() then return "away" end
	end
	return shards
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
	W.LogState("drive.waits", seen, nil, DR.CrewHere())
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

-- (3.0.0) This character's saved fare was under today's lowest and was raised (W.Char): the driver is told once, some seconds
-- after they open or log in open (the toast of the opening itself has been read then), after a fight. A price they set
-- themselves before that needs no telling (DR.SetPrice). Returns whether it was said now.
local PRICE_TOLD_AFTER = 6
function DR.TellPriceRaised()
	local ch = DR.char()
	if ch.priceRaised ~= true or ch.drive ~= true or not DR.IsCaptain() then return false end
	ch.priceRaised = nil
	DR.Alert(W.Lf("Wuber's lowest fare is %s: your price is %s", W.Money(W.MIN_PRICE), W.Money(ch.price)), "info")
	return true
end
local function tellPriceRaisedSoon()
	if DR.char().priceRaised ~= true then return end
	W.After(PRICE_TOLD_AFTER, function() W.AfterCombat(DR.TellPriceRaised) end)
end
W.OnLogin(function() if DR.on then tellPriceRaisedSoon() end end)

-- (2.9.6) In a captain's window: the Warlock who leads the group (k: in my crew, not marked as my own window) pressed Open
-- (on) or Close. Their Open opens this window too: they invite, and I may be the one to summon. Their Close ends only what
-- they opened (DR.openedBy; nil = I opened). After my own Close in this group only I open again (ch.shut), and a window that
-- follows mine hears that I am closed, so nobody is invited for me. Returns false when their word did not count. (3.0.0) Only
-- beside an older Wuber or another captain now: DR.HeardSign.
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
		if not (DR.on and (DR.IsCaptain() or DR.IsWarlock())) then return end
		againAt = GetTime()
		DR.SendConfig()
		freshSaid = -100
	end)
end
function DR.OpenSaid() -- (DR.SendConfig)
	openSaid = GetTime()
	freshSaid = openSaid
end

-- (3.0.0) One open sign for the whole crew, whichever of its Warlocks leads the group: the newest click on Open or Close counts, in
-- whatever Warlock window of the crew it was made. Every window keeps when that click was (W.Char().openAt, server time from SINCE on; 0: nobody
-- clicked, and then the captain's sign counts) and says it in each CFG, so settings that are only said again never open or close
-- anybody. The price goes the same way (priceAt), but only between windows marked as my own; else it is the captain's.
local AHEAD = 60 -- a click from later than this many seconds from now is no click
local SINCE = 1700000000 -- the times are counted from here (November 2023), so that W.Int reads them
local FIRST = 50000000 -- and none is as early as this: a smaller number is one that was cut off
local function serverNow()
	local t = type(GetServerTime) == "function" and W.Num(GetServerTime()) or nil
	return math.floor(t or type(time) == "function" and time() or 0) - SINCE
end
-- The time of a click a CFG names; nil: an older Wuber says none (or it was cut off with the end of a long message).
local function clickAt(v)
	v = W.Int(v)
	return v and (v == 0 or v >= FIRST and v <= serverNow() + AHEAD) and v or nil
end
local function lastClick(what) return clickAt(DR.char()[what]) or 0 end
-- A time newer than that one, and never so far ahead that it reads as no click (clickAt).
local function newer(at) return math.min(serverNow() + AHEAD, math.max(serverNow(), at + 1)) end
-- A click made here: newer than every one heard, also within one second.
local function clicked(what) DR.char()[what] = newer(lastClick(what)) end
function DR.OpenClickAt() return lastClick("openAt") end -- (DR.SendConfig)
function DR.PriceClickAt() return lastClick("priceAt") end

-- What goes with every close, by whichever window
local function closedNow(ch)
	DR.adReminded, DR.adDue = nil, nil -- a later shift gets its own reminder
	ch.lastRide = nil
	if DR.ClearStay then DR.ClearStay() end
	if ch.captain == "" and W.InGroup() then ch.shut = true end
	if not W.InGroup() then ch.openAt = 0 end -- (closed alone: no word about the next group's crew)
end
local function openedNow(ch)
	ch.shut = nil
	if DR.PumpInvites then
		-- (AUD-66) riders who queued over QUEUE_TTL ago expire first: no invite out of the blue on reopen
		local now = GetTime()
		for _, c in pairs(DR.customers) do
			if c.state == "queued" and now - (c.at or now) > DR.QUEUE_TTL then DR.Remove(c, "expired") end
		end
		DR.PumpInvites()
	end
end

-- (3.0.0) A crew member's window that is open because the crew is (W.Char().followsOpen), not by a click of its own, is no driver
-- by itself: it closes when it leaves the crew, or the group. A captain's window stays open.
function DR.FollowOpen(on)
	DR.char().followsOpen = on and not DR.IsCaptain() or nil
end
function DR.StopFollowing()
	local ch = DR.char()
	local was = ch.followsOpen == true and ch.drive == true
	ch.followsOpen = nil
	if not was then return false end
	W.Log("drive.closed", "by-itself")
	local shut = ch.shut
	ch.drive, DR.openedBy = false, nil
	closedNow(ch)
	ch.shut = shut
	if DR.PlaceSweep then DR.PlaceSweep(true) end
	W.Fire("SETTINGS", "drive")
	DR.Changed()
	return true
end
local function stopAlone()
	if not W.InGroup() and not DR.IsCaptain() then DR.StopFollowing() end
end

-- Another crew window's click on Open or Close, newer than any known here
local function takeSign(k, on, at)
	local ch = DR.char()
	local pressed = at > lastClick("openAt")
	ch.openAt = at
	if DR.Role() ~= "driver" then
		if DR.crewOpen == on then return end
		W.Log(on and "drive.open" or "drive.closed", "crew-window-clicked-and-i-follow", k)
		pressed = pressed and DR.crewOpen ~= nil
		DR.crewOpen = on
	else
		if (ch.drive == true) == on then return end
		W.Log(on and "drive.open" or "drive.closed", pressed and "crew-window-clicked" or "crew-settings-say-so", k)
		ch.drive, DR.openedBy = on, on and k or nil
		DR.FollowOpen(on)
		if DR.PlaceSweep then DR.PlaceSweep(true) end
		if on then openedNow(ch) else closedNow(ch) end
		if pressed and not on and DR.StopWaiting then DR.StopWaiting(DR.SteerKey(k)) end -- (3.0.3)
	end
	W.Fire("SETTINGS", "drive")
	if DR.IsCaptain() then
		if lineDue(on and "open" or "close", k) then
			W.Print(on and W.Lf("%s pressed Open, so you are open too.", DR.WhoShown(k)) or W.Lf("%s stopped driving, so you are closed too.", DR.WhoShown(k)))
		end
		sayAgain() -- (the crew's clickers and older windows go by the captain's word)
	elseif pressed and not on and k == DR.CaptainKey() and lineDue("close", k) then -- (their main driver closed: the crew reads who did)
		W.Print(W.Lf("%s stopped driving, so you are closed too.", DR.WhoShown(k)))
	end
	DR.Changed()
end

-- My captain's key while their price is what counts in this window: they are in my group, and not a window of my own. Else nil.
function DR.PriceFrom()
	if DR.IsCaptain() then return nil end
	local k = DR.CaptainKey()
	if not k or not DR.units[k] or DR.Online(DR.units[k]) == false or DR.BookOwn(k) then return nil end
	return k
end
-- The one line for a price typed where the captain's counts
function DR.PriceFromLine()
	return W.L["Price"] .. ": " .. W.Money(DR.char().price) .. ". " .. W.L["Follows your driver's setting."]
end
local typedPrice = false -- a price was typed here, and the captain's may still take its place

local function heardPrice(k, p, captain)
	local ch = DR.char()
	local at, mine, price = clickAt(p[22]), lastClick("priceAt"), W.Int(p[4])
	if not at or not price then return end
	local takes
	if captain then takes = at >= mine or not DR.BookOwn(k)
	elseif DR.IsCaptain() then takes = at > mine and DR.SteerKey(k)
	else takes = at > mine and (DR.IsLeaderKey(k) or DR.SteerKey(k)) end
	if takes then
		if DR.KeepOwnConfig then DR.KeepOwnConfig() end -- (before the first of the captain's settings: Drive.Queue applyConfig)
		local was = ch.price
		ch.price, ch.priceAt = math.max(W.MIN_PRICE_HEARD or 5000, math.min(99999999, price)), at
		if was ~= ch.price then
			W.Log("price.changed", captain and "captain" or "crew-window-typed-it", k, ch.price)
			W.Fire("SETTINGS", "price")
			DR.Changed()
			if captain and typedPrice then W.Print(DR.PriceFromLine()) end
			if DR.IsCaptain() then sayAgain() end
		end
		if captain then typedPrice = false end
	else
		if price ~= ch.price then W.Log("price.ignored", at > mine and "not-marked-as-my-own-window" or "mine-was-typed-later", k, price) end
		if DR.IsCaptain() and at > mine and DR.CrewEntry(k) then
			ch.priceAt = newer(at) -- (typed in a window that is not marked as mine: my price is said once more, and counts)
			sayAgain()
		elseif at < mine and (captain or DR.SteerKey(k)) then sayAgain() end
		p[4] = tostring(ch.price)
	end
end

-- A crew window's CFG (Drive.Team), before its other fields are used: its open sign and price count when their click is the newest.
-- When they do not, the fields of p are set to what counts here, so nothing after this changes it.
function DR.HeardSign(k, p)
	local at = clickAt(p[21])
	if not at or p[10] == "raid" then return end
	local captain = not DR.IsCaptain() and DR.CaptainKey() == k
	if p[20] == "1" and not captain and not DR.SteerKey(k) then return end -- (a crew of somebody else's: DR.LeadOpen)
	if DR.Mode() ~= "sell" then -- (my captain ends raid summons with this one: all of it counts)
		if captain then DR.char().openAt = at end
		return
	end
	heardPrice(k, p, captain)
	local ch, m, driver = DR.char(), DR.CrewEntry(k), DR.Role() == "driver"
	local lock = m ~= nil and m.app ~= false and (m.role == "lock" or DR.UnitClassKey(k) == "WARLOCK") and not DR.NoWarlock(k)
	local counts = lock or captain or not DR.IsCaptain() and DR.IsLeaderKey(k)
	local mine, on, is = lastClick("openAt"), p[3] == "1", nil
	if driver then is = ch.drive == true else is = DR.crewOpen end
	if on and driver and type(W.provider) == "table" then counts = false end -- (another addon drives in this window)
	if counts and (at > mine or captain and at == mine or is == nil) then
		takeSign(k, on, at)
	elseif is ~= nil then
		if is ~= on then W.Log("drive.sign-ignored", not counts and "not-a-warlock-window-of-my-crew" or "my-click-is-newer", k, on and "open" or "closed") end
		p[3] = is and "1" or "0"
		if at < mine and (captain or lock and DR.SteerKey(k)) then sayAgain() end -- (they were away when it was clicked)
	end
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
		W.Log("drive.sign-ignored", "i-pressed-close-in-this-group", k, "open")
		return false
	end
	if not on and DR.openedBy ~= k then W.Log("drive.sign-ignored", "i-opened-myself", k, "closed") return false end
	W.Log(on and "drive.open" or "drive.closed", "group-leader-clicked", k)
	ch.drive, DR.openedBy = on, on and k or nil
	DR.FollowOpen(on)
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
		W.Log("drive.hidden", "group-leader-is-closed", k)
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
-- (3.0.0: a battleground's group that ends leaves me in my own: nothing starts afresh)
W.On("GROUP_LEFT", function()
	if W.InGroup() then return end
	stopAlone()
	-- (3.0.0) nor does what the crew runs hold for me alone: it is heard again in their group
	if DR.crewOpen ~= nil or DR.crewMode ~= nil or DR.crewRaidRun then
		local raid = DR.crewMode == "raid"
		DR.crewOpen, DR.crewMode, DR.crewRaidRun, DR.raidKeeperGoneAt = nil, nil, nil, nil
		if raid then W.Fire("DRIVE_MODE", "sell") W.Fire("DRIVE_RAID") end
		W.Fire("SETTINGS", "drive")
		DR.Changed()
	end
	local ch = DR.char()
	ch.shut = nil
	if ch.drive ~= true then ch.openAt = 0 end
	for k in pairs(leadSign) do leadSign[k] = nil end
end)
W.On("PLAYER_ENTERING_WORLD", function(isInitialLogin)
	if W.Plain(isInitialLogin) == true then
		local ch = DR.char()
		ch.shut, ch.openAt = nil, 0 -- (what the crew clicked while I was away is newer than anything saved here)
	end
	if DR.char().shut then W.After(3, function() if not W.InGroup() then DR.char().shut = nil end end) end
	if DR.char().followsOpen then W.After(3, stopAlone) end
end)

-- Open (GO ONLINE) or close; in raid mode Start / Stop raid summons. Returns ok, why ("rr",
-- "provider", "class", "summoner": a non-Warlock runner with nobody to cast, "lead": raid
-- summons without lead or assist, "crew": fewer than 3 of the crew in the group, DR.CREW_LINE; a
-- crew member hears it only while alone).
-- (2.5.3) waitCrew: opens with a short crew too (3.0.0: no button asks for this); it is paused for the crew
-- (DR.AutoPauseReason "crew": not listed, nothing invited or whispered) until 2 clickers are in the group.
-- (3.0.0) byItself: nobody clicked (another addon drives here now), so the crew's other windows stay as they are.
local function notOpen(why, more)
	W.Log("drive.open-refused", why, nil, why == "crew" and DR.CrewHere() or nil)
	return false, why, more
end
-- (3.0.0) Whom Open asks for the crew: the runner; and a crew's Warlock who is in no group and has no rider on the list, since riders
-- would not see them, and nobody is here to click. Every other crew member follows the captain.
local function asksCrew()
	return DR.IsCaptain() or DR.IsWarlock() and not W.InGroup() and DR.UnfinishedCount() == 0
end
-- Whether Open would be refused now because the crew is not complete (DR.SetOpen, and the small console's button).
function DR.OpenNeedsCrew() return asksCrew() and DR.CrewStops() end
function DR.SetOpen(on, waitCrew, byItself)
	on = on and true or false
	if on then
		local lock = DR.Lock()
		if lock then return notOpen(lock) end
		if not DR.on then return notOpen("rr") end
		if DR.Role() ~= "driver" then return notOpen("class") end
	end
	if DR.Mode() == "raid" then return DR.SetRaidRun(on) end
	if on and not DR.IsWarlock() and #DR.Summoners() == 0 then return notOpen("summoner") end
	-- (2.4.8) the runner opens only with the crew in the group
	if on and asksCrew() then
		if DR.SyncRoster then DR.SyncRoster() end
		if DR.OpenNeedsCrew() and not waitCrew then
			local btns = DR.CrewRefusalButtons()
			if btns[1].off then table.remove(btns, 1) end -- (they still have to tap Yes: nothing to click for that)
			return notOpen("crew", btns)
		end
	end
	local ch = DR.char() -- (its price is made sane there: 1g or more, or the captain's)
	local was = ch.drive == true
	ch.drive, DR.openedBy, ch.followsOpen = on, nil, nil
	if byItself or DR.lastRideCloses then W.Log("drive.closed", "by-itself")
	else W.Log(on and "drive.open" or "drive.closed", "my-click", nil, was == on and "already" or on and ch.price or nil) end
	if not byItself then clicked("openAt") end
	if on then ch.shut = nil else
		local shut = ch.shut
		closedNow(ch)
		if not was then ch.shut = shut end
	end
	if DR.SyncRoster then DR.SyncRoster() end
	-- Close/Open: riders for a place we no longer serve go now (Drive.Queue)
	if DR.PlaceSweep then DR.PlaceSweep(true) end
	DR.SendConfig() -- (first: the crew's window that invites is closed before anything else)
	-- (3.0.3) my Stop: who only waits goes now. A crew's Warlock in the captain's group closes the crew, and the invited keep their ride
	if was and not on and not byItself and not DR.lastRideCloses and DR.StopWaiting then
		DR.StopWaiting(DR.IsCaptain() or not W.InGroup() or DR.BookOwn(DR.CaptainKey()), true)
	end
	if on then tellClosed() end -- (another captain leads and is closed)
	if was ~= on then W.Fire("SETTINGS", "drive") end
	if on then tellPriceRaisedSoon() end
	if on then openedNow(ch) end -- (first: who asked too long ago goes before anybody is invited)
	if on and not was and ch.paused == true and DR.IsCaptain() then DR.SetPaused(false, "opened") end -- (3.0.0) a pause from before the break
	DR.Changed()
	return true
end

-- Pause: no new invites in any crew window; the rides going on carry on.
-- Returns true, or false and "helper": a crew helper's window never pauses (
-- review #17: the Warlocks would stay open while the helper's screen said Paused).
function DR.SetPaused(on, why, who) -- (why, who: for the log, when it was not a click here)
	if DR.Role() == "helper" then W.Log("drive.pause-refused", "a-helper-window-never-pauses") return false, "helper" end
	local ch = DR.char()
	local was = ch.paused
	W.Log(on and "drive.paused" or "drive.resumed", why or "this-window", who)
	ch.paused = on and true or false
	DR.pausedBy = ch.paused and myKey() or nil
	DR.Send("PAU", ch.paused and 1 or 0)
	-- (review 2.2 #9: a paused raid says so in HI - no "Summon me" for the group)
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

-- Unfinished riders listed (every state except lead, done, paid, a landed gifted summon and who stands here without a ride).
function DR.UnfinishedCount()
	local n = 0
	for _, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" and c.state ~= "paid"
			and not (c.state == "arrived" and (c.gifted or c.walked)) then
			n = n + 1
		end
	end
	return n
end

-- (#920) Riders who have paid (or had a gift ride) but whose finish still waits for the big button: the
-- thank-you whisper, and with "remove right after thank you" the uninvite this window leads. A thanked rider
-- who has left owes nothing. (3.0.0) A removal alone never keeps a shift open: it waits KICK_WAIT s for its click and KICK_GONE s for the
-- game to do it, once; who is in the group after that stays there. Nor does somebody who said no to the summon.
local KICK_WAIT, KICK_GONE = 60, 3
local function kickOwed(c, t)
	if c.refused then return false end
	if (c.kicks or 0) > 0 then return t - (c.kickedAt or t) < KICK_GONE end
	return t - (c.doneAt or c.paidAt or c.arrivedAt or c.at or t) < KICK_WAIT
end
function DR.LastRideOwed()
	local opts, t = DR.opts(), GetTime()
	local kick = opts.kickNow == true and opts.kickAfter ~= false and W.InGroup() and DR.IsLeader()
	local n = 0
	for key, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		local over = c.state == "done" or c.state == "paid" or (c.state == "arrived" and c.gifted and not c.walked)
		if (c.state == "paid" and not c.thanked)
			or (kick and over and DR.units[key] and not DR.IsCrewKey(key) and not c.crewRide and kickOwed(c, t)) then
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
		W.Log("drive.last-ride", "captain", key, on)
		W.Fire("SETTINGS", "lastRide")
		DR.Changed()
	end
end

function DR.ClearLastRideFrom()
	for k in pairs(lastRideFrom) do lastRideFrom[k] = nil end
end

-- Taking the next rider while one is on the way, at the portal (Drive.Cast, Drive.Bell, whose turn it is). (3.0.0) A driver of
-- their own crew always does, and riders always book ahead (Drive.Net): there is no setting for it any more. In someone's crew the
-- captain's word (CFG field 15, kept in memory) still counts, because a captain with an older Wuber may have it off: then, or not
-- heard, one portal after the other. Which step the button takes first never asks this.
local crewTakeNext = {} -- [captain key] = true: that captain's CFG said on
local crewTold = {} -- [captain key] = true: that captain's CFG was heard at all, on or off

function DR.TakesNext()
	if DR.IsCaptain() then return true end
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
	if not DR.ChoosesCaster() then return false end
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

-- Today's WUBER HOUR waits for this driver's answer (join, not today, every day): it is on or begins in five minutes, they run
-- their own service, and they have said nothing yet. Drive.Net's tick fires WUBER_HOUR_DUE by it, and a screen asks.
function DR.WuberHourDue()
	if not DR.WuberHourWindow() then return false end
	if DR.Role() ~= "driver" or not DR.IsCaptain() or DR.Mode() == "raid" or DR.Lock() then return false end
	local ch = DR.char()
	local day = type(W.RealmDay) == "function" and W.RealmDay() or nil
	if day == nil or ch.wuberHourAuto == true then return false end
	return ch.wuberHourJoinDay ~= day and ch.wuberHourSkipDay ~= day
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
	W.LogState("price.hour", DR.WuberHourActive() and "on" or "off", nil, DR.EffectivePrice())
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
	local p = tonumber(base) or tonumber(DR.char().price) or W.MIN_PRICE
	if p < (W.MIN_PRICE_HEARD or 5000) then p = W.MIN_PRICE_HEARD or 5000 end -- (DR.char has raised my own; a crew member's is the captain's)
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
	DR.Alert(W.Lf("It's gone 4:20pm, it's WUBER HOUR! Click Advertise to share your %s summons.", priceStr), "advert", "hour")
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
	closingLastRide, DR.lastRideCloses = true, true -- (the second: for the log, it is no click of mine)
	W.Log("drive.last-ride", "all-riders-done-so-closing")
	-- the riders' clock stops at close: take off the rows of thanked riders who have left, which it would have
	for key, c in pairs(DR.customers) do
		if c.state == "done" and not DR.units[key] then DR.Remove(c, "done") end
	end
	local ch = DR.char()
	if ch then ch.lastRide = nil end
	if DR.ClearStay then DR.ClearStay() end
	if W.Driver and type(W.Driver.SetOnline) == "function" then
		local ok, err = pcall(W.Driver.SetOnline, false)
		if not ok and W.Error then W.Error("lastRide SetOnline", err) end
	else
		DR.SetOpen(false)
	end
	closingLastRide, DR.lastRideCloses = false, nil
	return true
end

function DR.SetLastRide(on)
	on = on and true or false
	local ch = DR.char()
	if on then
		if not DR.Selling() then return false end
		ch.lastRide = { at = nowWall() }
		W.Log("drive.last-ride", "my-click", nil, true)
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
-- (3.0.0) In a crew member's window while the captain is in the group the captain's price stays: price, false, "captain".
function DR.SetPrice(copper)
	copper = tonumber(copper)
	if not copper or copper ~= copper then return DR.char().price, false end
	if DR.PriceFrom() then W.Log("price.ignored", "captains-price-counts-here", DR.PriceFrom(), copper) return DR.char().price, false, "captain" end
	copper = math.floor(copper + 0.5)
	local min = W.MIN_PRICE or 5000
	local clamped = copper < min
	if clamped then copper = min end
	copper = math.min(99999999, copper)
	local ch = DR.char()
	ch.price, ch.priceRaised = copper, nil
	W.Log("price.changed", clamped and "typed-here-raised-to-the-lowest" or "typed-here", nil, copper)
	clicked("priceAt")
	typedPrice = not DR.IsCaptain()
	DR.SendConfig()
	W.Fire("SETTINGS", "price")
	DR.Changed()
	return copper, clamped
end

-- The place: "" = where I stand. `words`: the "Also called" names (comma separated), or nil.
function DR.SetDest(text, words)
	local ch = DR.char()
	ch.dest = W.Clean(text or "", 32)
	W.Log("place.changed", ch.dest == "" and "where-i-stand" or "typed-here", nil, W.LogPlace(ch.dest))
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
		local name, why = W.CleanService(text, W.myName)
		if why then W.Log("setting.refused", "service-name", nil, why) return false, why end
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

-- (3.0.0) Every Warlock of the crew summons: whoever presses the big button casts, there is nothing to choose. "Choose who
-- summons" (DR.Opt("chooseCaster"), off by default) brings the list, its order, a main caster and "Take turns" back: the captain's
-- own switch, and in someone's crew the captain's word (SVC field 5; a Wuber before 3.0.0 never says it, so its list rules
-- nothing here). What 2.9 saved stays saved, and rules nothing while the switch is off.
function DR.ChoosesCaster()
	if DR.IsCaptain() then return DR.Opt("chooseCaster") == true end
	return DR.crewChooses == true
end
-- (raid summons always go by the Warlocks picked for the raid)
local function byChoice() return DR.Mode() == "raid" or DR.ChoosesCaster() end

-- The crew's Warlocks who can summon, by key: those with Wuber first, then those without (they are asked in chat: Drive.Plan).
local function crewLocks()
	local out, plain = {}, {}
	for _, m in ipairs(DR.char().crew) do
		local k = W.Key(m.name)
		if k and k ~= myKey() and lockKey(k) then
			local to = m.app == false and plain or out
			to[#to + 1] = k
		end
	end
	table.sort(out)
	table.sort(plain)
	return out, plain
end

-- The switch goes on: the page starts with the list saved before, and everybody it does not name; with none saved, with everybody
-- and nobody first, so that nothing changes until the driver does.
local function startChoice()
	local ch = DR.char()
	if ch.captain ~= "" then return end
	if #ch.summoners == 0 then ch.caster = "-" end
	local have = {}
	for _, n in ipairs(ch.summoners) do have[W.Key(n) or ""] = true end
	local function add(k)
		if have[k] or #ch.summoners >= 8 then return end
		have[k] = true
		ch.summoners[#ch.summoners + 1] = W.Clean(DR.NameOf(k) or k, 48)
	end
	if DR.IsWarlock() and not DR.CantSummon(myKey()) then add(myKey()) end
	local out, plain = crewLocks()
	for _, k in ipairs(out) do add(k) end
	for _, k in ipairs(plain) do add(k) end
end

-- The summoners' keys in cast order (empty: every Warlock here). A driver who is no Warlock has the crew's Warlocks.
function DR.Summoners()
	local ch = DR.char()
	if not byChoice() then
		if ch.captain ~= "" or DR.IsWarlock() then return {} end
		local all, plain = crewLocks()
		for _, k in ipairs(plain) do all[#all + 1] = k end
		return all
	end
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

-- The runner picks who summons (keys or names, in order). Marks this character a runner.
function DR.SetSummoners(list)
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
	ch.runner = true
	DR.SendService()
	W.Fire("DRIVE_CREW")
	W.Fire("SETTINGS", "summoners")
	DR.Changed()
	return true
end

-- One more summoner at the end of the list (a raid pick, a plain Warlock added).
function DR.AddSummoner(name)
	local ch = DR.char()
	local k = W.Key(name)
	if not k or ch.captain ~= "" then return false end
	local list = {}
	for _, n in ipairs(ch.summoners) do
		if W.Key(n) == k then return true end
		list[#list + 1] = n
	end
	list[#list + 1] = name
	return DR.SetSummoners(list)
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
	ch.summoners = list
	DR.SendService()
	W.Fire("DRIVE_CREW")
	W.Fire("SETTINGS", "summoners") -- as DR.SetSummoners: a removal is a change of the list too
	DR.Changed()
	return true
end

local SHARED_CFG = { kickAfter = true, kickNow = true, whisperMode = true, maxGroup = true, raidsum = true, raidclick = true, showPass = true,
	clickersOffline = true, crewOnCall = true, takeTurns = true }

-- One habit (W.db.drive.opts[key]), cleaned; the shared ones go to the crew.
function DR.SetOpt(key, value)
	local clean = DR.CleanOpt(key, value)
	if clean == nil then return nil end
	o()[key] = clean
	W.Log("setting.changed", key, nil, type(clean) ~= "string" and type(clean) ~= "table" and clean or key == "whisperMode" and clean or "own-words")
	if SHARED_CFG[key] then DR.SendConfig() end
	if key == "chooseCaster" then
		if clean then startChoice() end
		DR.SendConfig()
		W.Fire("DRIVE_CREW")
	end
	if key == "keywords" or key == "chooseCaster" then DR.SendService() end
	if key == "autoInvite" or key == "maxGroup" then
		if DR.PumpInvites then DR.PumpInvites() end
	end
	if key == "ritual" then DR.lastCd = nil end
	if key == "acceptUnder" and DR.SettleShort then DR.SettleShort() end
	if key == "guildHouse" and DR.GuildHouseSweep then DR.GuildHouseSweep() end -- (2.9.6) the riders already here too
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
	if not byChoice() then
		table.sort(keys)
		-- (one without Wuber comes last: asked in chat, when nobody with a button can)
		local _, plain = crewLocks()
		for _, k in ipairs(plain) do
			if DR.units[k] and atPlace(k, place) then keys[#keys + 1] = k end
		end
		return keys
	end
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
	if not byChoice() then return nil end -- (3.0.0) whoever clicks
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
		if DR.CantSummon(myKey()) then return false, turnNow(order) end -- (3.0.0: too low for the spell: this window clicks)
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
local function nextCaster(name)
	local c = name and DR.Find(name)
	if c and c.caster and DR.Rank(c.state) >= DR.Rank("summoning") then return c.caster end
	local place = c and c.station
	if place and not (DR.MultiStation and DR.MultiStation()) then place = nil end
	local order = DR.CastOrder(place)
	-- (3.0.0) nobody chose: a window that can cast expects to be the one, for its click tells the price and casts at once
	if not byChoice() then
		for i, k in ipairs(order) do
			if k == myKey() and DR.CanCast(k) then table.insert(order, 1, table.remove(order, i)) break end
		end
	end
	-- (in the group, ready now: the one who takes them while the first is in the middle of a summon)
	local turn = c and c.state == "joined" and turnNow(order) or turnIn(order)
	if turn then return turn end
	if DR.IsWarlock() then return myKey() end
	return DR.MainCaster()
end
function DR.NextCaster(name) return DR.CharOnce(nextCaster, name) end -- (it only reads the settings)

-- Who the rider pays: the summoner who cast them, else the one expected to. A
-- key; the runner's when nobody summons.
function DR.Payee(name)
	local c = name and DR.Find(name)
	return c and DR.CastBy(c) or DR.NextCaster(name) or DR.CaptainKey()
end

-- (3.0.0) The Warlock whose summon of this rider runs or went through. A summon that failed leaves its caster in the row of a rider
-- who waits again: the next one may be somebody else's.
function DR.CastBy(c)
	local rank = DR.Rank(c.state)
	if rank > 0 and rank < DR.Rank("summoning") then return nil end
	return c.caster
end

-- (3.0.0) Whether it is still open who gets this rider's gold: nobody has cast them yet, and more than one Warlock here may (no main
-- caster, no turns). Then who may, as a list of keys.
local function fareOpen(c)
	if type(c) ~= "table" or DR.CastBy(c) or DR.MainCaster() or DR.TurnsByShards() then return false end
	local place = c.station
	if place and not (DR.MultiStation and DR.MultiStation()) then place = nil end
	local order = DR.CastOrder(place)
	return #order > 1, order
end
function DR.FareOpen(c) return DR.CharOnce(fareOpen, c) end -- (it only reads the settings)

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
		if s == "invited" and not DR.StillGrouped(c) -- (4.2.1: none is kept for a rider who sits in another group)
			or s == "joined" and not (u and DR.Here(u)) or s == "summoning" and not spent[c] then n = n + 1 end
	end
	return n
end

local function shardsShort()
	if not (DR.on and DR.IsOpen()) or DR.Mode() ~= "sell" or o().needShards == false then return false end
	local need = shardsNeeded()
	local mine = DR.IsWarlock() and DR.Shards() or nil
	if mine and mine > need and (not byChoice() or #DR.Summoners() == 0) and not DR.CantSummon(myKey()) then return false end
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
function DR.ShardsShort() return DR.CharOnce(shardsShort) end -- (it only reads the settings)

local lastShards, warnedAt
function DR.ShardsChanged()
	if not DR.IsWarlock() then return end
	local n = DR.Shards()
	if n == nil then return end
	W.LogState("shards.now", n == 0 and "none" or "some", nil, nil, "shards")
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

-- An advert is due: open and not paused (nor paused by itself), the leader's window, adEvery set, the network's
-- 15-minute gap over, and a channel not posted to for adEvery minutes. Never in raid mode.
function DR.AdvertDue()
	local every = (tonumber(o().adEvery) or 0) * 60
	if every <= 0 or not DR.Selling() or DR.IsPaused() or not DR.IsLeader() or DR.Role() ~= "driver" then return false end
	if DR.AutoPauseReason() then return false end -- (3.0.0: whatever the reason) nobody new is taken now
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
		if t then DR.Alert(W.Lf("Time to advertise in %s: click Advertise.", t.name), "advert")
		else DR.Alert(W.L["Time to advertise: click Advertise."], "advert") end
	end
	if not due then DR.adReminded = nil end
end

-- for other modules (REFACTOR-MAP section 2): set at the end, when every local holds its final value
Mod.myKey = myKey
Mod.o = o
