-- Module: Net.GroupRoute
-- Purpose: The guild and group route for drivers: now and then one hidden Q (who drives?) or K (the drivers we heard)
--   on GUILD, and on RAID or PARTY when strangers are in the group, so Wuber players who never meet on the channel
--   still learn each other's drivers. Sending only; hearing is in Net.Inbox (W.db.groupShare).
-- API: NETK.{GROUP_FIRST,GROUP_EVERY,GROUP_JITTER,GROUP_K_EVERY,GROUP_SOON,GROUP_SOON_GAP}, Mod.tick
-- Internals: guildAt, groupAt (when the next slot is due), kAt (the last K per route), lastGuildSoon, lastGuildSend, strangers, sendOn
-- Uses: Net.Base, Net.Transport, Net.Beacons, Net.Discovery
-- Later: Drive.Team (DR.GroupChannel: Team's own pick of RAID or PARTY), Drive.Core (DR.IsCrewKey)
-- Events: listens On GROUP_ROSTER_UPDATE, Listen SETTINGS, login; fires (none)
-- Standalone: no
-- Test: tests/net/grouproute_test.lua
-- From: new in 2.6.0
--
---------------------------------------------------------------------------
-- The guild and group question
---------------------------------------------------------------------------
-- Wire: no new kind and no new field. The ask is a Q and the names are a K, sent by Net.Transport (Mod.sendRoute: the one
-- outbox, channel priority, one waiting message per route and kind) with the chat type GUILD, PARTY or RAID. Old Wuber
-- drops both (a Q over anything but the channel or a whisper, a K over anything but a whisper). Never a D or X here.
-- Hearing (Net.Inbox): a Q is answered by a driver with a whisper of its own D (the asker is not put on the push list); a K
-- only adds unconfirmed names, listed once each driver answers with its own D. Nothing is printed to chat.
--
-- Slots, once a second from the Net tick: the guild's first one GROUP_FIRST seconds after login (plus up to 30 s), then
-- every GROUP_EVERY plus up to GROUP_JITTER. A slot sends ONE message: a K when we heard drivers directly in the last 30 min
-- and no K went on that route in the last GROUP_K_EVERY seconds, else a Q. The group has the same slots on RAID (in a raid) or
-- PARTY, only while a stranger is in it (not our crew, not one of our own characters: Drive.Team shares with those), and a
-- roster change with a stranger present brings the next slot forward to GROUP_SOON seconds from now (at most once per
-- GROUP_SOON_GAP). Nothing is sent in combat, in an instance, with the setting off or when this account can't send: a
-- slot that is due just waits.

local _, W = ...
local Mod = W.Module("Net.GroupRoute", { "Net.Base", "Net.Transport", "Net.Beacons", "Net.Discovery" })
local BaseMod = W.Mod("Net.Base")
local TransportMod = W.Mod("Net.Transport")
local BeaconsMod = W.Mod("Net.Beacons")
local DiscoveryMod = W.Mod("Net.Discovery")
local NETK, myKey, now = BaseMod.NETK, BaseMod.myKey, BaseMod.now
local plain = W.Plain

NETK.GROUP_FIRST = 60      -- the first ask this long after login (plus up to 30 s)
NETK.GROUP_EVERY = 600     -- then one per route this often (plus up to GROUP_JITTER)
NETK.GROUP_JITTER = 60
NETK.GROUP_K_EVERY = 1800  -- a K on the same route at most this often (a Q goes in between)
NETK.GROUP_SOON = 10       -- a roster change with a stranger brings the next group slot to this many seconds from now
NETK.GROUP_SOON_GAP = 120  -- ... at most once per this many seconds

local FIRST_SPREAD = 30
local guildAt, groupAt = nil, nil     -- when each route's next slot is due (nil until login)
local loginAt, lastSoon, lastGroupSend = nil, nil, nil
local lastGuildSoon, lastGuildSend = nil, nil
local openKPending = false
local kAt = {}                        -- route ("GUILD" or "GROUP") -> when our last K went there

local function ready()
	local db = W.db
	if type(db) ~= "table" or db.groupShare == false then return false end
	if W.net.cantSend or W.InCombat() or W.InInstance() then return false end
	return true
end

local function inGuild()
	local fn = rawget(_G, "IsInGuild")
	if type(fn) ~= "function" then return false end
	local ok, yes = pcall(fn)
	return ok and plain(yes) == true
end

-- Whether someone in the group is neither our crew nor one of our own characters.
local function strangers()
	local me, own = myKey(), (type(W.db) == "table" and W.db.chars) or {}
	local DR = W.Drive
	local seen = {}
	local function stranger(unit)
		local k = W.Key(W.UnitName(unit))
		if not k or k == me or seen[k] then return false end
		seen[k] = true
		if own[k] then return false end
		if type(DR) == "table" and type(DR.IsCrewKey) == "function" then
			local ok, crew = pcall(DR.IsCrewKey, k)
			if ok and crew == true then return false end
		end
		return true
	end
	for i = 1, 4 do
		if stranger("party" .. i) then return true end
	end
	for i = 1, 40 do
		if stranger("raid" .. i) then return true end
	end
	return false
end

-- One message on a chat type: a K when drivers were heard directly lately (and no K went on this route lately), else a Q.
-- Returns whether it was queued.
local function sendOn(chan, route)
	local t = now()
	local last = kAt[route]
	local forceK = route == "GUILD" and openKPending and BeaconsMod.beaconFor(nil) ~= nil
	if not last or t - last >= NETK.GROUP_K_EVERY or forceK then
		local names = {}
		if BeaconsMod.beaconFor(nil) ~= nil then
			local meName = DiscoveryMod.goodName(W.UnitName("player"))
			if meName then names[1] = meName end
		end
		for _, n in ipairs(DiscoveryMod.gossipNames(nil)) do
			if not (names[1] and n:find(":", 1, true)) then names[#names + 1] = n end
		end
		if names[1] and not names[1]:find(":", 1, true) then -- (a name with ":minutes" was seen, not heard just now)
			while #names > 0 and #W.Encode("K", unpack(names)) > 250 do table.remove(names) end
			if #names > 0 and W.SendRoute(chan, "K", unpack(names)) then
				kAt[route] = t
				if route == "GUILD" then openKPending = false end
				return true
			end
			return false
		end
	end
	if route == "GUILD" then openKPending = false end
	return W.SendRoute(chan, "Q", unpack(BeaconsMod.qArgs())) -- (the fields of every question: Net.Beacons qArgs)
end

local function nextSlot()
	return now() + NETK.GROUP_EVERY + math.random() * NETK.GROUP_JITTER
end

-- Every second (Net.Inbox's tick): sends what is due.
function Mod.tick()
	if not guildAt then return end
	local t = now()
	local dueGuild, dueGroup = t >= guildAt, t >= groupAt
	if not (dueGuild or dueGroup) or not ready() then return end
	-- (a send the outbox refused, or the test addon's photo tour held, is not tried again every second: the slot is spent)
	if dueGuild and inGuild() then
		if sendOn("GUILD", "GUILD") then lastGuildSend = t end
		guildAt = nextSlot()
	end
	if dueGroup then
		local DR = W.Drive
		local chan = type(DR) == "table" and type(DR.GroupChannel) == "function" and DR.GroupChannel() or nil
		if chan and strangers() then
			if sendOn(chan, "GROUP") then lastGroupSend = t end
			groupAt = nextSlot()
		end
	end
end

-- Someone joined or left: with a stranger there, the next group slot comes soon (never sooner than the first one after login).
W.On("GROUP_ROSTER_UPDATE", function()
	if not groupAt or not loginAt then return end
	local t = now()
	if lastSoon and t - lastSoon < NETK.GROUP_SOON_GAP then return end
	if lastGroupSend and t - lastGroupSend < NETK.GROUP_SOON_GAP then return end
	if not (W.InGroup() and strangers()) then return end
	lastSoon = t
	local soon = math.max(t + NETK.GROUP_SOON, loginAt + NETK.GROUP_FIRST)
	if groupAt > soon or groupAt < t then groupAt = soon end
end)

-- Opening a driver shift while in a guild brings the next guild slot forward to GROUP_SOON seconds from now.
W.Listen("SETTINGS", function(key)
	if key ~= "drive" or not guildAt or not loginAt then return end
	local t = now()
	if lastGuildSoon and t - lastGuildSoon < NETK.GROUP_SOON_GAP then return end
	if lastGuildSend and t - lastGuildSend < NETK.GROUP_SOON_GAP then return end
	local driving = BeaconsMod.beaconFor(nil) ~= nil or (type(W.Char) == "function" and W.Char().drive == true)
	if not (driving and inGuild()) then return end
	lastGuildSoon = t
	openKPending = true
	local soon = math.max(t + NETK.GROUP_SOON, loginAt + NETK.GROUP_FIRST)
	if guildAt > soon or guildAt < t then guildAt = soon end
end)

W.OnLogin(function()
	loginAt = now()
	guildAt = loginAt + NETK.GROUP_FIRST + math.random() * FIRST_SPREAD
	groupAt = loginAt + NETK.GROUP_FIRST + math.random() * FIRST_SPREAD
end)
