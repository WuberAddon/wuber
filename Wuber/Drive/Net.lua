-- Module: Drive.Net
-- Purpose: Engine to network bridge (was Drive_Net.lua).
-- API: W.Drive, DR.net, DR.NetDriver, DR.NetBeacon, DR.NetCheck, DR.NetAfterChange, DR.NetHeldBack,
--   DR.ENGINE, DR.NetAttach, DR.ChosenMismatch, W.PassphraseOn, DR.PassWire, DR.PassHeard, DR.TakesFare,
--   DR.CancelAlert (Drive.Cast asks as my own ritual starts)
-- Internals: (none) (2.3.0: a 2.3.0 rider's request with a new ride id takes their old row off first,
--   unless a raincheck pays for that row or its summon is under way and the rider didn't cancel it:
--   then the request is answered N busy)
-- Uses: (none)
-- Later: Drive.Danger (DR.DangerLevel: beacon D field 18), Drive.Raincheck (DR.RaincheckRedeem: R field 7,
--   A's last field), Drive.Rank (DR.RankCount: beacon D field 22), Drive.Core (DR.UnitClassKey), Drive.Book (DR.BookOwn): who
--   a ride's S names for the fare
-- Events: listens login, Listen DRIVE_STATE, Listen DRIVE, Listen DRIVE_REMOVED, Listen DRIVE_CREW,
--   Listen DRIVE_RANK, Listen SETTINGS, Listen PROVIDER; fires DRIVE_ALERT
-- Standalone: no
-- Test: tests/drive/net_test.lua
-- From: Drive_Net.lua 1-631 (Wuber 2.2.1)
--
-- Wuber Drive: the network bridge (agent B). Ported from Ritual Rides 1.4.1's Wuber.lua.
--
-- The built-in engine is Wuber's driver on the network through W.SetEngine (Net.lua), with
-- the same table a provider hands WuberAPI.SetDriver: beacon, onRequest, onCancel, onRating.
--
--   beacon      what riders see: one crew window only (DR.NetDriver(): in a group the
--               leader's, ungrouped the captain's), and only while open. Sent again whenever
--               a field riders should see at once changes (open, paused, busy, price, dest,
--               service, team, seats, queue).
--   onRequest   a ride request (Wuber's R): taken only for our destination and a price we
--               show (or showed in the last 150 s; that price is kept for the ride). A gets
--               the price the ride is really charged. The rider's click also whispers
--               "WTB summon to X for N", which the engine reads as a request too: both end in
--               one customer, whichever comes first.
--   stages      each step goes back to the rider once, in order, from the window that took
--               the request: invited, summoning, portal (the engine's "waiting"), arrived,
--               paid, done. A rider put back in the queue keeps the ride for 10 minutes.
--   queue       a Wuber rider in the queue is told their place (1 = next) and the wait, and
--               the same place again every 60 s while they wait (QUEUE_AGAIN).
--   onCancel    off the list in every crew window unless the summon has begun; their
--               whispers are not taken as requests for 30 s.
--   onRating    "Dan Miller rated the ride 5 stars", once.
--
-- Nothing here runs at load time except defining functions: other Drive files are reached
-- from W.OnLogin, events and timers only, and always nil-guarded.

local ADDON, W = ...
local Mod = W.Module("Drive.Net", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local plain, str, num = W.Plain, W.Str, W.Num

-- the engine's customer state -> the stage the rider is shown (each sent once, in order)
local STAGE = { invited = "invited", summoning = "summoning", waiting = "portal", arrived = "arrived", paid = "paid", done = "done" }
local STAGE_RANK = { invited = 1, summoning = 2, portal = 3, arrived = 4, paid = 5, done = 6 }

local HOLD = 60         -- seconds a declined rider's "WTB summon to" whisper is not a request
local CANCEL_HOLD = 30  -- seconds a rider who cancelled is not taken by whisper at all
local PRICE_KEPT = 150  -- seconds a price riders were shown is still honoured
local RIDE_KEPT = 600   -- seconds a Wuber ride still belongs to a rider put back in the queue
local CANCEL_TOLD = 300 -- seconds after a cancel in my group in which a cast of mine on that player says so once more
local QUEUE_AGAIN = 60  -- seconds after which a rider still in the queue is sent the same place again

local NET = {
	rides = {},      -- [customer key] = { id, buyer, stage (rank sent), price (kept) or nil, at, pos, posAt, label }
	held = {},       -- [key] = when a Wuber request was declined
	cancelled = {},  -- [key] = when the rider cancelled on Wuber
	calledOff = {},  -- [key] = { at, text }: cancelled while in my group, gone once they ride again
	rated = {},      -- [rideId] = true
	shown = {},      -- [price] = when riders were last shown it
	sig = nil,       -- the beacon's signature last time
	attached = false,
	toldProvider = false,
}
DR.net = NET -- read by the tests and the console

local function now() return W.Now() end

local function call(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b, c
end

local function charDB() return W.Char() end

local function myPrice()
	if type(DR.EffectivePrice) == "function" then return DR.EffectivePrice() end
	local p = tonumber(charDB().price) or W.MIN_PRICE
	if p < W.MIN_PRICE then p = W.MIN_PRICE end
	return math.floor(p)
end

-- The destination as Wuber carries it (letters, digits, spaces, ' and -, 32 bytes at most).
local function wuberDest(text)
	if W.CleanDest then return W.CleanDest(text or "") end
	local d = tostring(text or ""):gsub("[^%w%s'%-]", ""):gsub("%s+", " "):gsub("^ ", "")
	return (d:sub(1, 32):gsub(" $", ""))
end

local function validSpot(name)
	name = str(name)
	if not name or name == "" or name == "Unknown" or name == "our spot" then return nil end
	return name
end

-- Where the driver's own summoner actually stands (name, mapID), or nil when at no summoning spot
-- (Unknown, wide map, instance, or a non-Warlock runner with no summoner at a valid place).
local function standingHere()
	if type(DR.PlaceOf) == "function" then
		if W.IsWarlock() and (type(DR.units) ~= "table" or next(DR.units) == nil) then
			local p, map = call("PlaceOf", "player")
			return validSpot(p), map
		end
		local chosen = call("Summoners")
		if type(chosen) == "table" and #chosen > 0 then
			for _, k in ipairs(chosen) do
				if k == W.myKey then
					local p, map = call("PlaceOf", "player")
					p = validSpot(p)
					if p then return p, map end
				elseif DR.units and DR.units[k] then
					local p, map = call("PlaceOf", k)
					p = validSpot(p)
					if p then return p, map end
				end
			end
			if not W.IsWarlock() then return nil end
		end
		if not W.IsWarlock() then
			for _, st in ipairs(call("Stations") or {}) do
				if st.open then
					local p = validSpot(st.place)
					if p then return p, st.map end
				end
			end
			return nil
		end
		local p, map = call("PlaceOf", "player")
		p = validSpot(p)
		if p then return p, map end
		return nil, map
	end
	local p = validSpot(W.DestHere and W.DestHere())
	if p then return p end
	return nil
end

-- Whether `here` (with optional `map`) counts as standing in the chosen place `chosen`:
-- reuses Drive/Queue.lua's same-zone-or-town rule (DR.SamePlace) and Core/Places.lua's map-name match.
local function sameStanding(chosen, here, map)
	if type(chosen) ~= "string" or chosen == "" or type(here) ~= "string" or here == "" or here == "Unknown" then
		return false
	end
	if type(DR.SamePlace) == "function" then
		if call("SamePlace", chosen, here) == true then return true end
	elseif W.SamePlace and W.SamePlace(chosen, here) then
		return true
	end
	map = tonumber(plain(map))
	if map and map > 0 and type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" and W.NormPlace then
		local ok, info = pcall(C_Map.GetMapInfo, map)
		info = ok and plain(info)
		local name = type(info) == "table" and str(info.name) or nil
		if name then
			local n, nd = W.NormPlace(name), W.NormPlace(chosen)
			if n ~= "" and (n == nd or n == "the " .. nd or nd == "the " .. n) then return true end
		end
	end
	return false
end

-- Chosen place if set while the driver's own summoner does not stand in it (outside raid mode and multi-station), else nil.
function DR.ChosenMismatch()
	if call("Mode") == "raid" then return nil end
	local ch = call("char")
	local typed = type(ch) == "table" and validSpot(ch.dest) or nil
	if not typed then return nil end
	if call("MultiStation") == true then return nil end
	local here, map = standingHere()
	if here and sameStanding(typed, here, map) then return nil end
	local p = W.ExactPlace and W.ExactPlace(typed) or nil
	return (type(p) == "table" and str(p.name)) or typed, here
end

local function destHere()
	local ch = call("char")
	local typed = type(ch) == "table" and ch.dest
	if call("MultiStation") == true then
		local served = call("ServedPlaces")
		if type(served) == "table" and type(served[1]) == "string" and served[1] ~= "" then return served[1] end
	end
	local here, map = standingHere()
	if type(typed) == "string" and typed ~= "" then
		if here and sameStanding(typed, here, map) then return typed end
		if here then return here end
		return ""
	end
	-- no place typed: where the crew summons to (the Warlock's city), else where we stand
	if here then
		if W.IsWarlock() and (type(DR.units) ~= "table" or next(DR.units) == nil) then return here end
		local served = call("ServedPlaces")
		if type(served) == "table" and type(served[1]) == "string" and served[1] ~= "" then return served[1] end
		return here
	end
	return ""
end

local function sameDest(a, b)
	a, b = wuberDest(a), wuberDest(b)
	if a == "" or b == "" then return false end
	if W.Key(a) == W.Key(b) then return true end
	if W.NormPlace then
		local na, nb = W.NormPlace(a), W.NormPlace(b)
		if na and nb and na ~= "" and na == nb then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Which window is the driver on the network
---------------------------------------------------------------------------

local function isLeader()
	local v = call("IsLeader")
	if v == nil then
		if not W.InGroup() then return true end
		return type(UnitIsGroupLeader) == "function" and plain(UnitIsGroupLeader("player")) == true
	end
	return v == true
end

-- The key of the group's leader, or nil.
local function leaderKey()
	local roster = call("Roster")
	if type(roster) ~= "table" then return nil end
	for _, m in ipairs(roster) do
		if type(m) == "table" and m.unit and type(UnitIsGroupLeader) == "function" then
			local ok, lead = pcall(UnitIsGroupLeader, m.unit)
			if ok and plain(lead) == true then return m.key end
		end
	end
	return nil
end

local function crewRole(key)
	local crew = call("Crew")
	if type(crew) ~= "table" then return nil end
	for _, m in ipairs(crew) do
		if type(m) == "table" and m.key == key then return m.warlock and "lock" or m.role end -- (a Warlock's window, one who only clicks too)
	end
	return nil
end

-- Whether this window is the one riders see. In a group: the leader's (when the leader is a
-- Warlock who drives); a helper leading the group leaves it to the captain's window.
-- Ungrouped: the captain's (a solo driver is his own captain).
function DR.NetDriver()
	local role = call("Role")
	if role ~= nil and role ~= "driver" then return false end
	local captain = call("IsCaptain")
	if captain == nil then captain = true end
	if not W.IsWarlock() then
		-- a runner of another class: riders see and whisper the runner
		return captain == true and call("IsRunner") == true
	end
	if not W.InGroup() then return captain == true end
	-- a Warlock summoner whose runner is no Warlock: the runner's window is on the network
	local cap = not captain and call("CaptainKey")
	if cap and DR.units and DR.units[cap] and DR.peers and DR.peers[cap] and DR.peers[cap].role == "H" then return false end
	if isLeader() then return true end
	local lk = leaderKey()
	-- (a crew Warlock leading keeps the captain silent, unless the crew list says he has no Wuber
	-- (app == false): then no window of his is on the network and the captain's must be)
	if lk and call("IsCrewKey", lk) and crewRole(lk) ~= "helper" then
		local e = call("CrewEntry", lk)
		if not (type(e) == "table" and e.app == false) then return false end
	end
	-- the leader is a helper, has no Wuber or is not one of us: the captain's window drives
	return captain == true
end

-- The crew in the group now, me included (1 to 3): riders bring 3 - team helpers.
local function teamHere()
	local n = 1
	local roster = call("Roster")
	if type(roster) == "table" then
		for _, m in ipairs(roster) do
			if type(m) == "table" and m.key and call("IsCrewKey", m.key) then n = n + 1 end
		end
	end
	return math.min(3, n)
end

local function count(state)
	local n = call("Count", state)
	return tonumber(n) or 0
end

-- (2.4.8) a rider taken already (invited, in the group, summoned, paying): not a lead, a queued asker or done.
-- A Wuber rider whose request was accepted and who waits in the queue counts too: their Wuber keeps the driver
-- (a paused beacon) instead of hearing X while still told their place in the queue.
local function rideGoing()
	for key, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" then
			if c.state ~= "queued" or NET.rides[key] ~= nil then return true end
		end
	end
	return false
end

local function bookedDest()
	for key, c in pairs(type(DR.customers) == "table" and DR.customers or {}) do
		if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" then
			if c.state ~= "queued" or NET.rides[key] ~= nil then
				local d = validSpot(c.station) or validSpot(c.forPlace) or validSpot(c.dest)
				if d then return d end
			end
		end
	end
	return nil
end

-- What this window tells riders, or nil (closed, locked, or not the window on the network).
local beaconReuse
local function netBeacon()
	if call("Lock") ~= nil then return nil end
	if not call("Active") then return nil end
	-- selling only: raid summons never beacon
	local selling = call("Selling")
	if selling == nil then selling = call("IsOpen") end
	if not selling then return nil end
	if not DR.NetDriver() then return nil end
	-- (2.4.8) the crew is not complete: off the list; a ride already going on keeps a paused beacon (its rider
	-- keeps the driver)
	local crewShort = call("CrewStops") == true
	if crewShort and not rideGoing() then return nil end
	-- (2.5.1) "Keep driving with clickers offline": listed, but busy (never open: nothing is summoned until they log in)
	local parked = call("CrewParked") == true
	-- a runner who is no Warlock and has nobody to summon is not open to riders
	local chosen = call("Summoners")
	if not W.IsWarlock() and (type(chosen) ~= "table" or #chosen == 0) then return nil end
	-- (2.9.2 A1) no valid summoning spot (Unknown / wide map): off the list unless a ride is already going on
	local dest = destHere()
	local pins, primary, caster = call("MapStations", chosen)
	if pins then
		dest = primary or pins[1] or ""
		if not primary then parked = true end
	end
	local noSpot = dest == ""
	if noSpot and not rideGoing() then return nil end
	local state = "open"
	local takeNext = DR.Opt and DR.Opt("takeNextRider") == true
	local ahead = takeNext and (tonumber(call("AheadCount")) or 0) or 0
	local seats = tonumber(call("FreeSeats")) or 0
	local isBusy
	if takeNext then
		isBusy = (seats <= 0) or (ahead > (DR.MAX_AHEAD or 2))
	else
		isBusy = call("Busy") == true
	end
	-- nobody in the group can invite (a helper or a stranger leads): not open to riders; nor while Wuber has paused
	-- the driver by itself (away, on a flight, in an instance): nobody is invited then, so riders see paused
	if call("IsPaused") or call("CanInvite") == false or crewShort or noSpot or call("AutoPauseReason") ~= nil then
		state = "paused"
	elseif isBusy or parked or call("LastRide") == true then
		state = "busy"
	end
	local c = charDB()
	-- "Summoned by Bea" on the rider's card when the runner is not the one who summons
	local summoner
	if not pins and type(chosen) == "table" then caster = chosen[1] end
	if caster and caster ~= W.myKey then summoner = call("NameOf", caster) end
	-- the test addon's test mode (DR.SimHooks.peers, review 2.2 #3): off the public network;
	-- only riders who run the test mode too hear this driver ({ [key] = name }, maybe empty)
	local only
	local sim = DR.SimHooks
	if type(sim) == "table" and type(sim.peers) == "function" then
		local okP, set = pcall(sim.peers)
		if okP and type(set) == "table" then only = set end
	end
	-- 2.3.0: the crew's PvP danger (D field 18 "level:seconds"), only when there is some
	local level, secs = call("DangerLevel")
	level = tonumber(level) or 0
	local rank = tonumber(call("RankCount")) or 0
	local out = beaconReuse or {}
	out.dest = noSpot and wuberDest(bookedDest() or "Unknown") or wuberDest(dest)
	out.price = myPrice()
	out.service = c.service
	out.state = state
	out.team = pins and not primary and 1 or teamHere()
	out.mapSpots = pins and state ~= "paused" and seats > 0 and not isBusy and not call("LastRide") and pins or nil
	out.mapOnly = pins and not primary and not noSpot or nil
	-- The captain can be in an unrelated zone. Use the catalogue for remote pins.
	local pin = pins and not noSpot and W.ExactPlace(dest)
	out.mapID, out.x, out.y = pin and pin.mapID or nil, pin and pin.x or nil, pin and pin.y or nil
	out.seats = seats
	out.queue = math.min(40, count("queued"))
	out.summoner = summoner
	out.only = only
	out.danger = level > 0 and level or nil
	out.dangerSecs = level > 0 and math.floor(tonumber(secs) or 0) or nil
	out.showPass = W.PassphraseOn() or nil -- round 9: D field 19
	out.avgSummon = (call("SummonAvg")) -- FEAT-01: D field 21, the usual (2.6.0: median) summon of 3+ whole rides (nil: not sent)
	out.rank = rank >= 1 and math.floor(rank) or nil -- 2.4: D field 22, verified summons (nil when 0)
	out.onCall = out.mapOnly or call("CrewOnCall") == true or nil -- 2.6.2: D field 24, "Open with my crew on call"
	out.guildHouse = call("Opt", "guildHouse") == true or nil -- 2.8.2: D field 31, "Guild rides on the house"
	out.ahead = (takeNext and state == "open" and ahead >= 1 and ahead <= (DR.MAX_AHEAD or 2)) and ahead or nil -- 2.7.2: D field 28, riders ahead (1 or 2)
	out.glow = (type(DR.GlowWire) == "function" and DR.GlowWire()) or nil -- 2.9.0: D field 30, GLOW UP (nil: not sent; Drive.Glow missing after a /reload: nil)
	out.wuberHour = call("WuberHourActive") == true or nil -- 2.9.1: D field 33, WUBER HOUR active
	return out
end
-- (building it only reads the driver's settings, through a dozen questions: they are looked up once for it, DR.CharOnce)
function DR.NetBeacon()
	if type(DR.CharOnce) == "function" then return DR.CharOnce(netBeacon) end
	return netBeacon()
end

local beaconScratch = {}
local function netBeaconScratch()
	beaconReuse = beaconScratch
	local ok, b = pcall(DR.NetBeacon)
	beaconReuse = nil
	if not ok then error(b, 0) end
	return b
end

local function providerBeacon()
	local b = netBeaconScratch()
	if b then NET.shown[b.price] = now() end
	return b
end

-- (2.9.0) GLOW UP's part of a signature: the TIER ("off" when switched off), never the bars (a new bar inside a tier
-- rides on the next ordinary beacon)
local function glowSig(g)
	if g == nil then return "" end
	if g == "0" then return "off" end
	return W.GlowTier and tostring(W.GlowTier(g)) or ""
end

local function signature()
	local b = netBeaconScratch()
	if not b then return "off" end
	local peers = 0
	for _ in pairs(type(b.only) == "table" and b.only or {}) do peers = peers + 1 end
	return table.concat({ tostring(b.dest), tostring(b.price), tostring(b.service), b.state, b.team, b.seats, b.queue,
		tostring(b.summoner), b.mapSpots and table.concat(b.mapSpots, ",") or "", b.only and ("p" .. peers) or "", b.danger or "", b.showPass and "s" or "", b.onCall and "c" or "", glowSig(b.glow), b.wuberHour and "wh" or "" }, "~") -- (2.4) not b.rank: a new count waits for the next regular beacon
end

-- A change riders should hear about now (Net keeps beacons 5 s apart by itself).
local function checkBeacon()
	if not NET.attached then return end
	local sig = signature()
	if sig == NET.sig then return end
	NET.sig = sig
	W.SendBeacon()
end
DR.NetCheck = checkBeacon

---------------------------------------------------------------------------
-- (round 9, the author) The ride passphrase is off by default: a driver setting "Show ride passphrase"
-- (DR.Opt("showPass")). Riders see it only when their driver's beacon says so (D field 19); a crew
-- window follows its captain's setting (CFG field 12, heard from the captain only, kept in memory).
---------------------------------------------------------------------------

local passFrom = {} -- [captain key] = true: that captain's CFG said "show the passphrase"

-- true only when this character's setting is on (a crew member: its captain's setting).
function W.PassphraseOn()
	local okC, captain = pcall(function() return DR.IsCaptain() end)
	if not okC or captain ~= false then
		local okO, v = pcall(function() return DR.Opt("showPass") end)
		return okO and v == true
	end
	local cap = call("CaptainKey")
	return cap ~= nil and passFrom[cap] == true
end

-- CFG field 12: "1" while riders see the passphrase, else "" (an old CFG byte for byte).
function DR.PassWire() return W.PassphraseOn() and "1" or "" end

-- A CFG's field 12 from a crew window (Drive.Team): counts only from my captain.
function DR.PassHeard(key, v)
	local cap = call("CaptainKey")
	if not key or key ~= cap or key == W.myKey then return end
	local on = v == "1"
	if (passFrom[key] == true) == on then return end
	passFrom[key] = on or nil
	W.Fire("SETTINGS", "drive.showPass")
end

local function beaconNow()
	NET.sig = signature()
	W.SendBeacon()
end

---------------------------------------------------------------------------
-- The ride's steps, back to the rider
---------------------------------------------------------------------------

local function customerOf(key)
	local list = DR.customers
	return type(list) == "table" and list[key] or nil
end

-- Whether the crew member k may take a fare: a Warlock (they summon and are paid), a window marked "My own window" on the
-- Crew page (or this one, when its captain is marked), or the captain this window drives for. Who only clicks the portal is
-- none of these. The class is the game's own word for a group member; warlock: what the crew list says, for a class the game
-- does not give. (The S to the rider's Wuber below, and the words whispered to a rider: Drive.Chat.)
function DR.TakesFare(k, warlock)
	local captain = call("CaptainKey")
	if k == captain or call("BookOwn", k) == true or (k == W.myKey and call("BookOwn", captain) == true) then return true end
	local class = call("UnitClassKey", k)
	if class then return class == "WARLOCK" end
	return warlock == true
end

-- Who the rider pays: the summoner's full name, when it is not this window. (2.9.13) Another Warlock named before broke their cast
-- off and I summon: my own name, or the rider's window would keep theirs. Nobody while it is open who casts (DR.FareOpen).
local function payeeOf(c, r)
	local k = call("FareOpen", c) ~= true and call("Payee", c.name)
	if not k or k == W.myKey or not DR.TakesFare(k, true) then return r.payTold and W.Me() or nil end
	r.payTold = call("NameOf", k) or nil
	return r.payTold
end

-- The others who may take the fare (full names, not this window): the rider's app warns about a trade with anyone it
-- was not told of (review 2.2 #1), so whoever only clicks the portal is left out. A crew Warlock counts while in the group.
local function crewNames()
	local list = call("Crew")
	local out = {}
	for _, m in ipairs(type(list) == "table" and list or {}) do
		if type(m) == "table" and not m.me and type(m.name) == "string" and m.key ~= W.myKey
			and DR.TakesFare(m.key, m.warlock and m.here) then out[#out + 1] = m.name end
	end
	return out
end

local function sendStage(c, r)
	local stage = STAGE[c.state]
	if not stage then return end
	-- (2.7.0) a landed crew ride is over: a rider app before 2.6.5 cannot read a fare of 0 and would sit at the pay step
	if c.crewRide and stage == "arrived" then stage = "done" end
	local rank = STAGE_RANK[stage]
	if rank <= (r.stage or 0) then return end -- sent already (or a later one)
	r.stage = rank
	W.SendStage(r.id, stage, r.buyer, payeeOf(c, r), crewNames())
	if stage == "paid" or stage == "done" then r.over = true end
end

local resummon -- (defined with the requests)

local function orderOf(c) return tonumber(c.order) or tonumber(c.at) or 0 end

-- Riders in the queue ahead of this one.
local function ahead(c)
	local n = 0
	for _, o in pairs(DR.customers or {}) do
		if o ~= c and o.state == "queued" and orderOf(o) < orderOf(c) then n = n + 1 end
	end
	return n
end

-- Every Wuber rider waiting in the queue whose place changed is told it. A rider still in the
-- queue whose last place is older than QUEUE_AGAIN is sent the same place again (the same P, by
-- the same whisper and outbox): a rider who hears no beacon of ours hears that we still keep him
-- (his Wuber gives up after NETK.QUEUE_SILENCE). Only riders in the queue: no queue, no message.
local function checkQueue()
	local t = now()
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if c and c.state == "queued" then
			local n = ahead(c)
			if r.pos ~= n + 1 then
				r.pos, r.posAt = n + 1, t
				W.SendQueue(r.id, n + 1, 60 * n, r.buyer)
			elseif t - (r.posAt or t) >= QUEUE_AGAIN - 0.01 then
				-- W.SendQueue sends a changed place only: the same place goes by W.SendTo, as it does
				r.posAt = t
				W.SendTo(r.buyer, "P", r.id, n + 1, 60 * n)
			end
			r.posAt = r.posAt or t
		elseif r.pos then
			r.pos, r.posAt = nil, nil -- out of the queue (invited): told again next time in it
		end
	end
end

-- A Wuber ride whose customer left the list: before the summon began, the rider is told
-- (N busy) instead of being left waiting; a cancel by the rider needs no answer.
local function rideGone(key, r, reason)
	NET.rides[key] = nil
	if r.over or (r.stage or 0) >= STAGE_RANK.summoning then return end
	if NET.cancelled[key] and now() - NET.cancelled[key] <= CANCEL_HOLD then return end
	W.DeclineRequest(r.id, reason or "busy", r.buyer)
end

local function stateChanged(c, was)
	local key = c and c.key
	local r = key and NET.rides[key]
	if not r then return end
	if c.state == "queued" then
		-- back in the queue (an invite declined, say): under 10 minutes old the ride is still
		-- theirs; an older one is over
		if (r.stage or 0) < STAGE_RANK.paid and now() - (r.at or -1e9) < RIDE_KEPT then
			if r.price and c.coupon ~= "available" and c.coupon ~= "redeemed" then c.price = r.price end
			return
		end
		NET.rides[key] = nil
		c.wuberRide, c.wuberBuyer, c.wuberPrice = nil, nil, nil
		return
	end
	-- (2.7.0) the summon did not go through: the rider is told once, and the next summon's stages are sent again
	if c.state == "joined" and c.summonFailed and (r.stage or 0) >= STAGE_RANK.summoning then
		r.stage = STAGE_RANK.invited
		W.SendStage(r.id, "failed", r.buyer)
		return
	end
	if not STAGE[c.state] and c.state ~= "lead" then
		-- dropped, blocked or otherwise off the list
		if customerOf(key) ~= c then rideGone(key, r) end
		return
	end
	-- joining sets the price to today's: the price the rider was shown stands
	if r.price and c.coupon ~= "available" and c.coupon ~= "redeemed" then c.price = r.price end
	sendStage(c, r)
end

-- After every change: rides whose customer is gone, the queue places, the beacon.
local function afterChange()
	-- a queue restored after a /reload (W.Char().queue) keeps its Wuber rides
	for key, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.wuberRide and c.wuberBuyer and not NET.rides[key] then
			local stage = STAGE[c.state]
			NET.rides[key] = { id = c.wuberRide, buyer = c.wuberBuyer, stage = stage and STAGE_RANK[stage] or 0,
				price = c.wuberPrice, at = now(), label = c.wuberLabel }
			-- Net's own list of the request too: cancels and ratings still count
			if W.RestoreIncoming then W.RestoreIncoming(c.wuberRide, c.wuberBuyer, c.dest, c.wuberPrice or c.price, stage, c.wuberVer, c.voucher, c.fullFare) end
		end
	end
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if not c then
			rideGone(key, r)
		elseif c.gifted and r.giftSent ~= c.state then
			-- (2.7.0) the rider is told, and told again at each later step (a lost whisper must not leave them paying)
			r.giftSent = c.state
			W.SendGift(r.id, r.buyer, c.crewRide and "crew" or nil, c.guildHouse and "g" or nil) -- (2.8.2: "g", a guild ride)
		elseif r.price and c.price ~= r.price and c.coupon ~= "available" and c.coupon ~= "redeemed"
			and (c.state == "joined" or c.state == "queued" or c.state == "invited") then
			c.price = r.price
		end
	end
	checkQueue()
	checkBeacon()
end
DR.NetAfterChange = afterChange

---------------------------------------------------------------------------
-- Requests, cancels, ratings
---------------------------------------------------------------------------

local function wuberLine(msg)
	local v = call("WuberLine", msg)
	if v ~= nil then return v and true or false end
	return type(msg) == "string" and msg:find("^WTB summon to ") ~= nil
end

-- DR.requestFilters: a whisper request not taken. Anything from a rider who cancelled on
-- Wuber in the last 30 s, and Wuber's chat line from one just declined.
local function heldBack(name, source, msg)
	if source ~= "whisper" then return false end
	local k = W.Key(name)
	if not k then return false end
	local t = NET.cancelled[k]
	if t then
		if now() - t <= CANCEL_HOLD then return true end
		NET.cancelled[k] = nil
	end
	local at = NET.held[k]
	if not at then return false end
	if now() - at > HOLD then
		NET.held[k] = nil
		return false
	end
	return wuberLine(msg)
end
DR.NetHeldBack = heldBack

local function logNet(what)
	if type(DR.LogNet) == "function" then W.Safe("drive log", DR.LogNet, what) end
end

local function decline(ride, buyer, reason)
	if not call("CrewRideKey", W.Key(buyer)) then logNet("wdec") end
	local k = W.Key(buyer)
	if k then
		NET.held[k] = now()
		-- the rider's chat line came first and queued them: off the list again
		local c = customerOf(k)
		if c and (c.state == "queued" or c.state == "invited") and not NET.rides[k] and wuberLine(c.msg) and DR.Do then call("Do", "DROP", c.name) end
	end
	W.DeclineRequest(ride.id, reason, buyer)
end

local function isBlocked(key)
	if type(DR.BlockEntry) == "function" then
		local ok, e = pcall(DR.BlockEntry, key)
		if ok then return e ~= nil and e ~= false end
	end
	local d = W.db and W.db.drive
	return type(d) == "table" and type(d.blocklist) == "table" and d.blocklist[key] ~= nil
end

-- (2.7.0) The row of a rider who asks again takes the new ride. With no ritual running for them and no summon box
-- the game knows of, the last one brought nothing: ready to summon again (and they are told so).
function resummon(c, key, id, buyer, ride, was, kept)
	local live = (DR.cast and W.Key(DR.cast.name or "") == key) or call("SummonPending", c) == true
	local free = c.coupon == "available" or c.coupon == "redeemed" or c.gifted
	local price = tonumber(was and was.price) or tonumber(c.wuberPrice) or kept
	local r = { id = id, buyer = buyer, stage = live and 0 or STAGE_RANK.summoning, price = price, at = now(), label = ride.label }
	NET.rides[key] = r
	c.calledOff = nil
	c.wuberRide, c.wuberBuyer, c.wuberLabel = id, buyer, ride.label
	local ver = str(ride.riderVer) or str(ride.version)
	c.wuberVer = ver and W.Clean(ver, 12) or nil
	W.AcceptRequest(id, 5, buyer, free and 0 or price, nil, free or nil)
	if live then sendStage(c, r) else call("Do", "FAIL", c.name) end
	if W.InGroup() then call("SendState", c) end
	checkBeacon()
end

-- (2.9.9) A summon was cast for this row and its fare is still due: the row keeps both, whatever its rider cancels or asks next.
local function summonedAndDue(c)
	return (tonumber(c.tries) or 0) > 0 and not c.walked and c.state ~= "paid" and c.state ~= "done" and (tonumber(call("Due", c)) or 0) > 0
end

-- (2.9.9) A row that stays although its rider asks anew, for another of our places: it goes there, in every crew window.
local function goesTo(c, place)
	if call("MultiStation") ~= true or not str(place) or sameDest(str(c.station), place) then return end
	c.station, c.forPlace, c.askWhere = place, place, nil
	call("Send", "ASK", c.name, "", place, c.price)
end

local function onRequest(ride)
	if type(ride) ~= "table" then return end
	local id, buyer = str(ride.id), str(ride.buyer)
	if not id or not buyer then return end
	local key = W.Key(buyer)
	if not call("CrewRideKey", key) then logNet("wreq") end -- (2.7.0) a crew ride is no demand
	if not key then return end
	if isBlocked(key) then
		call("BlockedAskToast", buyer)
		decline(ride, buyer, "blocked")
		return
	end
	-- a rider this driver already invited, has in its group or is summoning (taken from their chat line before their
	-- request came): closing or pausing keeps them, so their late request is no reason to say "closed". Nothing is said;
	-- the ride goes on as the row goes
	local served = customerOf(key)
	local stopped = not call("IsOpen") or call("IsPaused") or call("Lock") ~= nil or call("CrewStops") == true
		or call("AutoPauseReason") ~= nil
	if stopped and served and served.state ~= "lead" and served.state ~= "queued" and served.state ~= "done" then return end
	-- (driver auto pause) away, on a flight or in an instance: nobody is invited then, so no ride is taken
	if stopped then
		decline(ride, buyer, "closed")
		return
	end
	if call("CanInvite") == false or call("LastRide") == true then
		-- Last ride: busy. Nobody here can invite them now (riders see this driver paused): a 2.7.0 rider is told to try
		-- again a little later, not that a ride keeps us busy
		local later = call("CanInvite") == false and W.VerAtLeast and W.VerAtLeast(str(ride.riderVer), "2.7.0")
		decline(ride, buyer, later and "hold" or "busy")
		return
	end
	-- only for where we summon to, as riders see it (several stations: any open one)
	local here = destHere()
	local dest = str(ride.dest)
	local ours = dest and sameDest(dest, here)
	if dest and not ours and call("MultiStation") then
		for _, st in ipairs(call("Stations") or {}) do
			if st.open and sameDest(dest, st.place) then ours, here = true, st.place end
		end
	end
	if not ours then
		decline(ride, buyer, "closed")
		return
	end
	-- at the price now, or one riders were shown in the last 150 s (kept for this ride)
	local price = tonumber(plain(ride.price))
	local current = myPrice()
	local kept
	if not price or price < current then
		local at = price and NET.shown[price]
		local fresh = at and now() - at <= PRICE_KEPT
		if not fresh and price and W.PriceOk then fresh = W.PriceOk(price, current) end
		if not fresh then
			decline(ride, buyer, "price")
			beaconNow()
			return
		end
		kept = math.max(W.MIN_PRICE, math.floor(price))
	end
	-- (always locked at request time, a later price change never
	-- reaches this rider)
	kept = kept or math.max(W.MIN_PRICE, math.floor(current))
	local cancelledAt = NET.cancelled[key] -- the rider cancelled the ride before this request
	NET.held[key], NET.cancelled[key] = nil, nil
	-- 2.3.0: a new ride id from a rider whose old row (another ride, e.g. a paid one that failed) is
	-- still listed: that ride is over; the new one starts from a fresh row (never "paid" at once)
	-- A row a raincheck pays for (until its rider arrives), or a 2.3.0 rider's summon under way
	-- (summoning, waiting, arrived), keeps its ride unless the rider cancelled it: a second R with a
	-- new id is answered N busy then (the rider's app says try again). After the rider's cancel the
	-- new request replaces the row ("rebook"; a redeemed raincheck stays on its ride, and is used if
	-- the rider still takes that summon). (2.9.9) Not while a summon cast for the row is still due (summonedAndDue): a cancel changes
	-- nothing once they landed, and asking again before that is a resummon.
	local old = DR.customers and DR.customers[key]
	local oldRide = old and call("RideIdOf", old)
	local newVer = W.VerAtLeast and W.VerAtLeast(str(ride.riderVer), "2.3.0")
	-- (2.7.0) a gifted ride that has landed is as finished as a paid one
	local finished = old and (old.state == "paid" or old.state == "done" or (old.state == "arrived" and old.gifted and not old.walked))
	if old and not oldRide and finished then
		call("Remove", old, "rebook") -- a finished whisper or manual ride: the new Wuber ride starts fresh
	elseif oldRide and oldRide ~= id then
		local rank = call("Rank", old.state) or 0
		local under = not finished and rank >= (call("Rank", "summoning") or 5) and rank <= (call("Rank", "arrived") or 7)
		local due = summonedAndDue(old)
		local again = under and due and cancelledAt ~= nil and old.state ~= "arrived"
		if under and due then cancelledAt = nil end
		local held = old.voucher or (newVer and under)
		-- (2.7.0) asking again for the same place while their summon is being cast, or after one that brought them
		-- nothing, is a resummon: the row stays and takes the new ride id
		local was = NET.rides[key]
		-- Only while no summon is truly under way for them: our own ritual on the row, or one of ours that is
		-- no longer running. A summon that went out, or another window's, keeps the old answer (AUD-30).
		if held and not cancelledAt and newVer and not old.voucher and not old.summonAccepted
			and (again or old.state == "summoning" and old.caster == W.myKey
			and not (was and was.label and ride.label and was.label ~= ride.label)) then
			goesTo(old, here)
			resummon(old, key, id, buyer, ride, was, kept)
			return
		end
		if held and not cancelledAt then
			W.DeclineRequest(id, "busy", buyer)
			return
		end
		-- (a paid or done row of the old ride never carries over to the new ride id, any rider version)
		if (newVer or held or finished) and (not due or old.voucher) then call("Remove", old, "rebook")
		elseif due and old.state == "joined" then goesTo(old, here) end
	end
	local c = call("Request", buyer, "wuber", "WTB summon to " .. wuberDest(here) .. " (Wuber)")
	if type(c) ~= "table" then
		-- one of the crew, a helper, held, or a name that can't be served: a 2.7.0 rider is told which
		local why = W.VerAtLeast and W.VerAtLeast(str(ride.riderVer), "2.7.0") and call("WhyNot", key)
		decline(ride, buyer, why or "blocked")
		return
	end
	local ckey = c.key or key
	NET.rides[ckey] = { id = id, buyer = buyer, stage = 0, price = kept, at = now(), label = ride.label }
	c.wuberRide, c.wuberBuyer, c.wuberPrice, c.wuberLabel = id, buyer, kept, ride.label
	-- 2.3.0: the rider's version (R field 6) for the live tracker (G)
	local ver = str(ride.riderVer) or str(ride.version)
	c.wuberVer = ver and W.Clean(ver, 12) or nil
	-- (accept lower price) an asker whose own price was accepted in public chat (same place, deal still live) pays that
	local deal = call("AgreedPrice", c)
	if deal and deal < kept then kept = deal NET.rides[ckey].price, c.wuberPrice = kept, kept end
	local charged = tonumber(kept) or tonumber(c.price) or current
	local covered = c.coupon == "available" or c.coupon == "redeemed"
	-- (2.8.2) "Guild rides on the house": checked here, as the ride is taken, against the live guild roster
	if not c.crewRide and call("GuildHouseRide", c, buyer) == true then
		kept, charged = 0, 0
		c.wuberPrice, NET.rides[ckey].price = 0, 0
	end
	if c.crewRide then
		kept, charged, covered = 0, 0, false
		c.price, c.wuberPrice, NET.rides[ckey].price = 0, 0, 0
	end
	if covered then
		if not c.fullFare and (tonumber(kept) or 0) > 0 then c.fullFare = kept end
		c.price = 0
	elseif kept then
		c.price = kept
	end
	local before = ahead(c)
	-- 2.3.0: a raincheck (R field 7) the book takes lowers the fare due; A's last
	-- field tells the rider it was taken. The book decides; the sender is the event's sender.
	local taken = ride.voucher ~= nil and not c.crewRide and not c.guildHouse and call("RaincheckRedeem", ride.voucher, key, charged, c) == true
	if taken then
		-- the fare due is kept like a locked price; the crew windows hear it (ST flag v)
		NET.rides[ckey].price, c.wuberPrice = c.price, c.price
		if W.InGroup() then call("SendState", c) end
	elseif W.InGroup() and c.stTold ~= id and W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.3.0")
		and (tonumber(call("Rank", c.state)) or 0) >= (tonumber(call("Rank", "joined")) or 99) then
		-- (AUD-105) a rider already in the group who books again is joined at once, so the crew windows
		-- never see the join that tells them the ride id: they hear it now, once per ride
		c.stTold = id
		call("SendState", c)
	end
	-- (2.9.1) WUBER HOUR ride lock at accept time: sell mode only, never crew or guild-house rides; locked price & flag outlive 17:20
	if not c.crewRide and not c.guildHouse and call("WuberHourActive") == true then
		c.wuberHour = true
		c.agreedPrice = myPrice()
	else
		c.wuberHour = nil
		c.agreedPrice = nil
	end
	-- a fare the driver covers (a coupon) is quoted as 0; a raincheck named in the request keeps its quote
	local noCharge = c.crewRide or c.guildHouse or (covered and ride.voucher == nil) -- (2.7.0) a crew ride: 0 is what an older rider app reads as free
	W.AcceptRequest(id, (c.state ~= "queued" or before == 0) and 5 or 60 * before, buyer, noCharge and 0 or charged, taken or nil, noCharge or nil, c.wuberHour or nil)
	if c.crewRide then
		NET.rides[ckey].giftSent = c.state
		W.SendGift(id, buyer, "crew")
	elseif c.guildHouse then
		-- (2.8.2) told now as a gift (any rider from 2.7.0), the third field "g" for a guild ride; again at each step
		NET.rides[ckey].giftSent = c.state
		W.SendGift(id, buyer, nil, "g")
	end
	sendStage(c, NET.rides[ckey]) -- invited already (the invite goes out at once with room)
	checkQueue()                  -- still waiting: their place in the queue
	checkBeacon()
end

-- (2.9.6) The same request once more, from a rider we have accepted: another player's invite was open at theirs and is gone,
-- or they have left another group. ride.grouped: they sit in another group now.
local function onAgain(ride)
	local key = type(ride) == "table" and W.Key(str(ride.buyer))
	if key then call(ride.grouped and "InOtherGroup" or "InviteAgain", key) end
end

-- A rider in my group cancelled in the app: an alert beside the chat line (text), and the same once more as my own ritual starts on
-- that player (no text; begin in Drive.Cast, once a cast). Only this window is told; never in a raid summon or with the driver closed.
function DR.CancelAlert(key, text)
	if not key or not (DR.units and DR.units[key]) then return end
	local t = now()
	for k, e in pairs(NET.calledOff) do
		if t - e.at > CANCEL_TOLD then NET.calledOff[k] = nil end
	end
	if text then NET.calledOff[key] = { at = t, text = text } end
	local e = NET.calledOff[key]
	if e and call("IsOpen") and call("Mode") ~= "raid" then call("Alert", e.text, "info") end
end

local function onCancel(rideId, buyer, late)
	rideId, buyer = str(rideId), str(buyer)
	if not rideId or not buyer then return end
	local c, key = call("Find", buyer)
	key = (type(c) == "table" and c.key) or key or W.Key(buyer)
	local r = key and NET.rides[key]
	if not r or r.id ~= rideId then return end
	NET.cancelled[key] = now()
	local rank = tonumber(call("Rank", c and c.state or "")) or 0
	local summoning = tonumber(call("Rank", "summoning")) or 99
	if type(c) == "table" and rank >= summoning then
		if not late and (c.state == "summoning" or c.state == "waiting") then -- (2.9.31: no second summon, Drive.Queue)
			c.calledOff = true
			if W.InGroup() then call("SendState", c) end
		end
		W.Print(W.Lf("%s cancelled on Wuber, but the summon has begun.", W.ShowName(c.name, "rider", "as")))
		return
	end
	NET.rides[key] = nil
	if type(c) == "table" then
		if not late and c.state == "invited" and DR.lateYes then DR.lateYes[key] = now() end
		call("Do", "DROP", c.name) -- first: the book frees a raincheck tied to this ride while it still has its id
		c.wuberRide, c.wuberBuyer, c.wuberPrice = nil, nil, nil
	end
	local text = W.Lf("%s cancelled their Wuber ride.", W.ShowName(W.CleanName(buyer) or "?", "rider", "as"))
	W.Print(text)
	DR.CancelAlert(key, text)
end

local function onRating(rideId, buyer, stars)
	rideId, buyer, stars = str(rideId), str(buyer), tonumber(plain(stars))
	if not rideId or not buyer or not stars or NET.rated[rideId] then return end
	if call("CrewRideKey", W.Key(buyer)) then return end -- (2.7.0) no rating for a crew ride
	if isBlocked(W.Key(buyer) or "") then return end -- (never from a blocked rider)
	stars = math.floor(stars)
	if stars < 1 or stars > 5 then return end
	NET.rated[rideId] = true
	DR.LogRating(rideId, buyer, stars)
	local who = W.ShowName(W.CleanName(buyer) or buyer, "rider", "as")
	W.Print(W.Plural(stars, "%2$s rated the ride %1$d star.", "%2$s rated the ride %1$d stars.", who))
end

local function guarded(where, fn)
	return function(...)
		local ok, result = pcall(fn, ...)
		if not ok then
			W.Error(where, result)
			return nil
		end
		return result
	end
end

local ENGINE = {
	name = "Wuber",
	builtin = true,
	beacon = guarded("drive beacon", providerBeacon),
	onRequest = guarded("drive request", onRequest),
	onAgain = guarded("drive request again", onAgain),
	onCancel = guarded("drive cancel", onCancel),
	onRating = guarded("drive rating", onRating),
}
DR.ENGINE = ENGINE

---------------------------------------------------------------------------
-- Attaching to Net
---------------------------------------------------------------------------

-- Sets or clears W.engine as the lock and the crew say. Returns whether it is attached.
function DR.NetAttach()
	local lock = call("Lock")
	local want = lock == nil and type(W.provider) ~= "table" and call("Active") == true
	if want and W.engine ~= ENGINE then
		W.SetEngine(ENGINE)
		NET.attached = true
		NET.sig = signature()
		W.SendBeacon()
	elseif not want and W.engine == ENGINE then
		W.SetEngine(nil)
		NET.attached = false
		NET.sig = nil
		W.SendBeacon() -- X: off the network
	end
	return NET.attached
end

local function addFilter()
	DR.requestFilters = DR.requestFilters or {}
	for _, f in ipairs(DR.requestFilters) do
		if f == heldBack then return end
	end
	table.insert(DR.requestFilters, heldBack)
end

W.OnLogin(function()
	addFilter()
	DR.NetAttach()
	-- the place again for riders still in the queue (QUEUE_AGAIN); (2.9.0) and GLOW UP's road clocks (Drive.Glow: one nil
	-- check while nothing is lit)
	W.Every(5, function()
		checkQueue()
		if DR.GlowTick then W.Safe("glow", DR.GlowTick) end
		if DR.CheckWuberHourNudge then W.Safe("wuberHour", DR.CheckWuberHourNudge) end
		if W.Driver and W.Driver.CheckWuberHourPop then W.Safe("wuberHourPop", W.Driver.CheckWuberHourPop) end
		checkBeacon()
	end)
end)

W.Listen("DRIVE_STATE", function(c, was)
	if type(c) == "table" and c.key and c.state ~= "lead" then NET.calledOff[c.key] = nil end -- (they ride again)
	if type(c) == "table" then stateChanged(c, was) end
end)

W.Listen("DRIVE", function()
	if not NET.attached then return end
	afterChange()
end)

-- A customer left the list (A fires why: "timeout", "expired", "declined", "missing",
-- "left", "drop", "blocked", "done"): a Wuber rider not yet summoned is told N busy. Our group invite that never reached a
-- 2.7.0 rider is said as it is: "invite" (they, or the game for them, declined it) or "group" (the game said they are
-- in a group, the row waited as a lead and expired); an older rider app reads any new word as busy, so it hears busy.
W.Listen("DRIVE_REMOVED", function(c, why)
	local key = type(c) == "table" and c.key
	local r = key and NET.rides[key]
	if not r then return end
	if customerOf(key) == c then return end -- still listed (back in the queue)
	local reason = (why == "blocked" or why == "closed") and why or "busy"
	if W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.7.0") then
		if why == "declined" then
			reason = "invite"
		elseif why == "expired" and c.busy then
			reason = "group"
		end
	end
	if why == "missing" and not r.over and (r.stage or 0) >= STAGE_RANK.summoning then
		r.over = true
		for i = #W.incoming, 1, -1 do
			local inc = W.incoming[i]
			if inc.id == r.id and inc.buyerKey == key then
				table.remove(W.incoming, i)
				W.Fire("REQUESTS", W.incoming)
				break
			end
		end
	end
	rideGone(key, r, reason)
end)

W.Listen("DRIVE_CREW", function() DR.NetAttach() end)

W.Listen("DRIVE_RANK", function()
	if NET.attached then checkBeacon() end
end)

-- (2.6.5 review item 2) Closing (Close on the Drive tab): Wuber riders still waiting in the queue are told N closed and
-- leave the list, as a closed driver invites nobody and would otherwise keep them waiting with the place again every
-- minute. Riders already invited or in the group stay; pausing is not closing.
local function closedQueue()
	if not NET.attached or call("Selling") ~= false then return end
	local gone = {}
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if c and c.state == "queued" and (r.stage or 0) < STAGE_RANK.summoning then gone[#gone + 1] = c end
	end
	for _, c in ipairs(gone) do
		if W.InGroup() and call("IsLeader") then call("Send", "DROP", c.name) end
		call("Remove", c, "closed")
	end
end

W.Listen("SETTINGS", function(key)
	if key == "drive" then closedQueue() end
	if key == "drive" or key == "drive.showPass" or key == "price" or key == "driver" or key == "summoners" then
		if NET.attached then checkBeacon() else DR.NetAttach() end
	end
end)

-- Another addon took over as driver: the engine closes itself and says so once.
W.Listen("PROVIDER", function(p)
	if p == nil then
		DR.NetAttach()
		return
	end
	if W.engine == ENGINE then
		W.SetEngine(nil)
		NET.attached = false
	end
	if call("IsOpen") and DR.SetOpen then call("SetOpen", false) end
	-- (the old summoning addon is never named: SPEC5 rrmentions; while it holds the lock the
	-- retire card says it all, review #4)
	if not NET.toldProvider and not (DR.Lock and DR.Lock() == "rr") then
		NET.toldProvider = true
		local name = (type(p) == "table" and str(p.name)) or nil
		if not name or name:lower():find("ritual%s*rides") then name = W.L["Another addon"] end
		W.Fire("DRIVE_ALERT", W.Lf("%s drives for you now: Wuber's own driving is off.", name), "info")
	end
end)
