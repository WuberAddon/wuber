-- Module: Drive.Net
-- Purpose: Engine to network bridge (was Drive_Net.lua).
-- API: W.Drive, DR.net, DR.NetDriver, DR.SeenThrough (3.0.0), DR.AloneWhy (3.0.0), DR.NetBeacon, DR.NetCheck, DR.NetAfterChange, DR.NetGift (3.0.0), DR.NetGiftAgain (3.0.0), DR.NetHeldBack,
--   DR.ENGINE, DR.NetAttach, DR.ChosenMismatch, DR.NamesFor, W.PassphraseOn, DR.PassWire, DR.PassHeard, DR.PriceShown, DR.TakesFare,
--   DR.CancelAlert (Drive.Cast asks as my own ritual starts), DR.CancelledLate (its words during a cast; 3.0.0)
-- Internals: (none) (2.3.0: a 2.3.0 rider's request with a new ride id takes their old row off first,
--   unless its summon is under way and the rider didn't cancel it:
--   then the request is answered N busy)
-- Uses: (none)
-- Later: Drive.Danger (DR.DangerLevel: beacon D field 18), Drive.Rank (DR.RankCount: beacon D field 22), Drive.Core (DR.UnitClassKey), Drive.Book (DR.BookOwn): who
--   a ride's S names for the fare
-- Events: listens login, Listen DRIVE_STATE, Listen DRIVE, Listen DRIVE_REMOVED, Listen DRIVE_CREW,
--   Listen DRIVE_RANK, Listen SETTINGS, Listen PROVIDER; fires DRIVE_ALERT, WUBER_HOUR_DUE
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
local CUT_LOOK = 6      -- seconds after a /reload in the middle of a summon: is it gone, the rider is told so
local CANCEL_TOLD = 300 -- seconds after a cancel in my group in which a cast of mine on that player says so once more
local LINE_NEAR, LINE_GAP = 5, 20 -- (3.0.0) in the group: the first five places are told at once, those behind them at most every 20 s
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
	local ok, a, b = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, a)
		return nil
	end
	return a, b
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
-- as: a place to read it with as if it were the chosen one (DR.PlaceOf); nil: the one that is chosen.
local function standingHere(as)
	if type(DR.PlaceOf) == "function" then
		if W.IsWarlock() and (type(DR.units) ~= "table" or next(DR.units) == nil) then
			local p, map = call("PlaceOf", "player", as)
			return validSpot(p), map
		end
		local chosen = call("Summoners")
		if type(chosen) == "table" and #chosen > 0 then
			for _, k in ipairs(chosen) do
				if k == W.myKey then
					local p, map = call("PlaceOf", "player", as)
					p = validSpot(p)
					if p then return p, map end
				elseif DR.units and DR.units[k] then
					local p, map = call("PlaceOf", k, as)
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
		local p, map = call("PlaceOf", "player", as)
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
	local named, zone = W.PlaceNamed(chosen), W.PlaceOfMap(map)
	if named and zone and named.name == zone then return true end -- (3.0.0) the zone they stand in, in whatever language
	if not named and W.ZoneSaid(chosen) then return true end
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
-- as: the same question about a place that is not saved yet (the price sheet asks before Save); nil: the saved one.
function DR.ChosenMismatch(as)
	if call("Mode") == "raid" then return nil end
	local ch = call("char")
	local typed = validSpot(as) or type(ch) == "table" and validSpot(ch.dest) or nil
	if not typed then return nil end
	if call("MultiStation") == true then return nil end
	local here, map = standingHere(validSpot(as))
	if here and sameStanding(typed, here, map) then return nil end
	local p = W.PlaceNamed(typed)
	return (type(p) == "table" and str(p.name)) or typed, here
end

-- The other names riders use for `place` ("Also called"): the saved ones when it is the saved place, else none ("uc" never goes along to
-- Ratchet). Asked by whoever chooses a place: the price sheet and /wuber drive dest.
function DR.NamesFor(place)
	local ch = call("char")
	local saved = type(ch) == "table" and str(ch.dest) or ""
	place = str(place) or ""
	if saved == "" or place ~= saved and not W.SamePlace(place, saved) then return "" end
	return str(ch.destWords) or ""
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
		-- (3.0.0) by its one name, whatever they typed: riders read it in every language, and no words of a driver's own travel
		if here and sameStanding(typed, here, map) then
			local p = W.PlaceNamed(typed)
			return p and p.name or typed
		end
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

-- (3.0.0) A Warlock of somebody's crew who opened by their own click and has no group yet is seen, unless another Warlock window of
-- that crew is on the network: a crew is one driver on the riders' lists. The captain and the crew's other Warlocks are asked first
-- (the question a rider asks); whoever is there answers, and riders see that one. Of two who start at the same moment the first by
-- key stays. A ride already going on keeps this window listed.
local ALONE = { WAIT = 8, AGAIN = 300, HIDDEN = 100 } -- s: for the first answers; the next question while listed, while not
local alone -- { from, asked, other } while that is so
local rideGoing

local function crewmates()
	local out, ch = {}, charDB()
	if str(ch.captain) then out[1] = ch.captain end
	local cap = out[1] and W.Key(out[1]) -- (stands in the list of the crew too)
	for _, m in ipairs(type(ch.crew) == "table" and ch.crew or {}) do
		if type(m) == "table" and m.role == "lock" and m.app ~= false and str(m.name) and W.Key(m.name) ~= W.myKey and W.Key(m.name) ~= cap then out[#out + 1] = m.name end
	end
	return out
end

local function drivesAlone()
	if W.InGroup() or not W.IsWarlock() or call("IsCaptain") ~= false or call("Selling") ~= true then return false end
	return charDB().followsOpen ~= true
end

-- The key of the crew's window that riders see, as far as heard: its own word counts until it closes, or a whisper finds nobody there.
local function crewSeen(listed)
	local fb, t = W.Mod("Net.Base").fb, now()
	for i, name in ipairs(crewmates()) do
		local k = W.Key(name)
		local e = k and fb.direct and fb.direct[k]
		if e and t - e.at <= W.Mod("Net.Base").NETK.DRIVER_TTL_WHISPER and (fb.bounceAt[k] or -1) < e.at and (i == 1 or not listed or k < W.myKey) then return k end
	end
	return nil
end

local function seenAlone()
	if not drivesAlone() then return false end
	if rideGoing() then return true end
	local listed = NET.sig ~= nil and NET.sig ~= "off"
	local other = crewSeen(listed)
	if other then return false, other end
	return listed or alone ~= nil and now() - alone.from >= ALONE.WAIT
end

local checkBeacon
local function lookAlone()
	if not drivesAlone() then alone = nil return end
	local t = now()
	if not alone then
		alone = { from = t }
		W.After(ALONE.WAIT + 0.1, function() if NET.attached then checkBeacon() end end)
	end
	local _, other = seenAlone()
	if alone.other and not other then alone.asked = nil end -- (that one is gone: who else is there?)
	alone.other = other
	if alone.asked and t - alone.asked < (NET.sig ~= "off" and ALONE.AGAIN or ALONE.HIDDEN) then return end
	alone.asked = t
	-- (one that riders see already is the only one asked)
	for _, name in ipairs(crewmates()) do
		if not other or W.Key(name) == other then W.Mod("Net.Discovery").sendMentionQ(W.Key(name), name) end
	end
end

-- For the Drive page: why this window, driving alone, is not on the riders' lists: "asking", or "crew" (another window of it is there).
function DR.AloneWhy()
	if not drivesAlone() then return nil end
	local seen, other = seenAlone()
	if seen then return nil end
	return other and "crew" or "asking"
end

-- Whether this window is the one riders see, and if not, whose is (a key; nil: nobody's of this crew that I know of). In a group: the
-- leader's (when the leader is a Warlock who drives); a helper leading the group leaves it to the captain's window.
-- Ungrouped: the captain's (a solo driver is his own captain), or a crew Warlock's who drives alone (above).
local function riderWindow()
	local role = call("Role")
	if role ~= nil and role ~= "driver" then return false end
	local captain = call("IsCaptain")
	if captain == nil then captain = true end
	if not W.IsWarlock() then
		-- a runner of another class: riders see and whisper the runner
		return captain == true and call("IsRunner") == true
	end
	if not W.InGroup() then
		if captain == true then return true end
		return seenAlone()
	end
	-- a Warlock summoner whose runner is no Warlock: the runner's window is on the network
	local cap = not captain and call("CaptainKey") or nil
	if cap and DR.units and DR.units[cap] and DR.peers and DR.peers[cap] and DR.peers[cap].role == "H" then return false, cap end
	if isLeader() then return true end
	local lk = leaderKey()
	-- (a crew Warlock leading keeps the captain silent, unless the crew list says he has no Wuber
	-- (app == false): then no window of his is on the network and the captain's must be)
	if lk and call("IsCrewKey", lk) and crewRole(lk) ~= "helper" then
		local e = call("CrewEntry", lk)
		if not (type(e) == "table" and e.app == false) then return false, lk end
	end
	-- the leader is a helper, has no Wuber or is not one of us: the captain's window drives
	return captain == true, cap
end
function DR.NetDriver() return (riderWindow()) end

-- (3.0.0) A crew is one driver on the riders' lists. Riders see mine through another window of it: that one's key while it is in
-- my group, online and not known to be closed (nil: riders see mine itself, or nobody), and whether I have heard from it.
function DR.SeenThrough()
	local mine, key = riderWindow()
	local unit = not mine and key and DR.units and DR.units[key]
	if not unit or call("Online", unit) == false or call("LeadClosed") == key then return nil end
	return key, DR.peers ~= nil and DR.peers[key] ~= nil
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

-- (4.2.1) The riders in my queue whom a new booking waits for.
local function inQueue()
	local n = 0
	for _, c in pairs(DR.customers or {}) do
		if c.state == "queued" and not DR.StillGrouped(c) and not DR.Later(c) then n = n + 1 end
	end
	return n
end

-- (2.4.8) a rider taken already (invited, in the group, summoned, paying): not a lead, a queued asker or done.
-- A Wuber rider whose request was accepted and who waits in the queue counts too: their Wuber keeps the driver
-- (a paused beacon) instead of hearing X while still told their place in the queue.
function rideGoing()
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
local offWhy -- (3.0.0, for the log) why riders are told nothing
local function netBeacon()
	offWhy = "another-addon-drives"
	if call("Lock") ~= nil then return nil end
	offWhy = "not-a-driver"
	if not call("Active") then return nil end
	-- selling only: raid summons never beacon
	local selling = call("Selling")
	if selling == nil then selling = call("IsOpen") end
	offWhy = "i-am-closed"
	if not selling then return nil end
	offWhy = "another-window-of-the-crew-is-the-one-riders-see"
	if not DR.NetDriver() then return nil end
	-- (2.4.8) the crew is not complete: off the list; a ride already going on keeps a paused beacon (its rider
	-- keeps the driver)
	local crewShort = call("CrewStops") == true
	offWhy = "too-few-clickers"
	if crewShort and not rideGoing() then return nil end
	-- (2.5.1) "Keep driving with clickers offline": listed, but busy (never open: nothing is summoned until they log in)
	local parked = call("CrewParked") == true
	-- a runner who is no Warlock and has nobody to summon is not open to riders
	local chosen = call("Summoners")
	offWhy = "nobody-to-summon"
	if not W.IsWarlock() and (type(chosen) ~= "table" or #chosen == 0) then return nil end
	-- (2.9.2 A1) no valid summoning spot (Unknown / wide map): off the list unless a ride is already going on
	local dest = destHere()
	local noSpot = dest == ""
	offWhy = "no-place-to-summon-to"
	if noSpot and not rideGoing() then return nil end
	local state = "open"
	local ahead = tonumber(call("AheadCount")) or 0
	local seats = tonumber(call("FreeSeats")) or 0
	local isBusy = (seats <= 0) or (ahead > (DR.MAX_AHEAD or 2)) -- (riders book ahead: a ride on its way alone makes nobody busy)
	-- nobody in the group can invite (a helper or a stranger leads): not open to riders; nor while Wuber has paused
	-- the driver by itself (away, on a flight, in an instance): nobody is invited then, so riders see paused
	if call("IsPaused") or call("CanInvite") == false or crewShort or noSpot or call("AutoPauseReason") ~= nil then
		state = "paused"
		offWhy = call("IsPaused") and "i-am-paused" or call("CanInvite") == false and "nobody-of-us-can-invite" or crewShort and "too-few-clickers" or noSpot and "no-place-to-summon-to" or "waits-" .. tostring(call("AutoPauseReason"))
	elseif isBusy or parked or call("LastRide") == true then
		state = "busy"
		offWhy = seats <= 0 and "group-full" or call("LastRide") == true and "last-ride-is-on" or parked and "clickers-offline" or "enough-riders-waiting"
	else offWhy = "all-well" end
	local c = charDB()
	-- "Summoned by Bea" on the rider's card when the runner is not the one who summons
	local summoner
	if type(chosen) == "table" and chosen[1] and chosen[1] ~= W.myKey then summoner = call("NameOf", chosen[1]) end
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
	out.team = teamHere()
	out.seats = seats
	out.queue = math.min(40, inQueue())
	out.summoner = summoner
	out.only = only
	out.danger = level > 0 and level or nil
	out.dangerSecs = level > 0 and math.floor(tonumber(secs) or 0) or nil
	out.showPass = W.PassphraseOn() or nil -- round 9: D field 19
	out.avgSummon = (call("SummonAvg")) -- FEAT-01: D field 21, the usual (2.6.0: median) summon of 3+ whole rides (nil: not sent)
	out.rank = rank >= 1 and math.floor(rank) or nil -- 2.4: D field 22, verified summons (nil when 0)
	out.onCall = call("CrewOnCall") == true or nil -- 2.6.2: D field 24, "Open with my crew on call"
	out.guildHouse = call("GuildHouseOn") == true or nil -- 2.8.2: D field 31, "Guild rides on the house"
	out.ahead = (state == "open" and ahead >= 1 and ahead <= (DR.MAX_AHEAD or 2)) and ahead or nil -- 2.7.2: D field 28, riders ahead (1 or 2)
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
		tostring(b.summoner), b.only and ("p" .. peers) or "", b.danger or "", b.showPass and "s" or "", b.onCall and "c" or "", glowSig(b.glow), b.wuberHour and "wh" or "" }, "~") -- (2.4) not b.rank: a new count waits for the next regular beacon
end

-- What riders are told of this window now ("open", "busy", "paused", "nothing") and why (for the bug report).
local function told(sig) return sig == "off" and "nothing" or beaconScratch.state or "open" end
function DR.RidersSee()
	if not NET.attached then return nil end
	return told(signature()), offWhy
end

-- A change riders should hear about now (Net keeps beacons 5 s apart by itself).
function checkBeacon()
	if not NET.attached then return end
	lookAlone()
	local sig = signature()
	W.LogState("riders-see." .. told(sig), offWhy, nil, sig ~= "off" and beaconScratch.price or nil, "riders-see")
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

-- Who the rider pays: the summoner's full name, when it is not this window. (3.0.0) Once this ride (r) was told another name, this
-- window's own is said too: one Warlock's cast may break off and the next one be mine.
local function payeeOf(c, r)
	local k = call("PayeeKey", c)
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

-- Riders in the queue ahead of this one.
local function ahead(c)
	local n = 0
	for _, o in pairs(DR.customers or {}) do
		if o ~= c and o.state == "queued" and DR.AskOrder(o, c) and not DR.StillGrouped(o) then n = n + 1 end
	end
	return n
end

-- (3.0.0) Riders invited or in the group who are summoned before this one, who is too: the order of the big button (DR.NextSummon).
-- With several stations only those who are summoned at the same one.
local TO_SUMMON = { invited = true, joined = true }
local function toSummon(o) return TO_SUMMON[o.state] and not o.crewRide and not DR.StillGrouped(o) end
local function sameStation(c, o) return not c.station or not o.station or o.station == c.station end
local function summonedBefore(c)
	local n = 0
	for _, o in pairs(DR.customers or {}) do
		if o ~= c and toSummon(o) and sameStation(c, o) then
			local first
			if (o.priority and true or false) ~= (c.priority and true or false) then first = o.priority else first = DR.AskOrder(o, c) end
			if first then n = n + 1 end
		end
	end
	return n
end

-- (3.0.0) All summons before that of a rider who waits in the queue: the riders ahead there, and everybody in the group who still
-- needs one (not somebody who stands here already).
local function wholeLine(c)
	local n = ahead(c)
	for key, o in pairs(DR.customers or {}) do
		if toSummon(o) and sameStation(c, o) then
			local u = o.state == "joined" and DR.units and DR.units[key] or nil
			if not (u and call("HereFor", o, u)) then n = n + 1 end
		end
	end
	return n
end

-- Every Wuber rider waiting in the queue whose place changed is told it. A rider still in the
-- queue whose last place is older than QUEUE_AGAIN is sent the same place again (the same P, by
-- the same whisper and outbox): a rider who hears no beacon of ours hears that we still keep him
-- (his Wuber gives up after NETK.QUEUE_SILENCE). (3.0.0) An invited rider, or one in the group, is told
-- their place among those to be summoned, when it changed: far back in a long line at most every LINE_GAP.
-- (3.0.0) The place told in the queue is the one in the queue: a rider's Wuber holds it against the queue in my row (Net.Rides lookRow).
-- The time beside it is a minute for each summon before theirs, those in the group too, and from 3.0.0 on the rider's Wuber reads the
-- place in the whole line from it (W.RidePlace). An older Wuber is told the time for the queue alone, as before.
local function checkQueue()
	local t = now()
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if c and c.state == "queued" then
			local n, whole = ahead(c), nil
			if W.VerAtLeast(c.wuberVer, "3.0.0") then
				whole = math.min(wholeLine(c), r.whole or 1e9) -- (a place once told never goes up)
				n, r.whole = math.min(n, whole), whole
			end
			local eta = 60 * (whole or n)
			if r.pos ~= n + 1 then
				r.pos, r.posAt = n + 1, t
				W.SendQueue(r.id, n + 1, eta, r.buyer)
			elseif t - (r.posAt or t) >= QUEUE_AGAIN - 0.01 then
				-- W.SendQueue sends a changed place only: the same place goes by W.SendTo, as it does
				r.posAt = t
				W.SendTo(r.buyer, "P", r.id, n + 1, eta)
			end
			r.posAt = r.posAt or t
		elseif c and TO_SUMMON[c.state] and not c.crewRide and not r.over then
			local n = math.min(summonedBefore(c), (r.pos or 1e9) - 1) -- (a place once told never goes up)
			if r.pos ~= n + 1 and (n < LINE_NEAR or not r.posAt or t - r.posAt >= LINE_GAP) then
				r.pos = n + 1
				-- first from the start: nothing to tell, the summon comes next (who was told another place before does hear it)
				if n > 0 or r.posAt then
					r.posAt = t
					W.SendQueue(r.id, n + 1, 60 * n, r.buyer)
				end
			end
		elseif r.pos then
			r.pos, r.posAt, r.whole = nil, nil, nil -- being summoned, or gone: told again next time in line
		end
	end
end

-- A Wuber ride whose customer left the list: before the summon began, the rider is told
-- (N busy) instead of being left waiting; a cancel by the rider needs no answer.
local function rideGone(key, r, reason)
	NET.rides[key] = nil
	if r.over or (r.stage or 0) >= STAGE_RANK.summoning then return end
	if NET.cancelled[key] and now() - NET.cancelled[key] <= CANCEL_HOLD then return end
	-- (3.0.3) closed, and they have my invite: no late answer to a request, their ride is over
	W.DeclineRequest(r.id, reason or "busy", r.buyer, (r.stage or 0) >= STAGE_RANK.invited)
end

local function stateChanged(c, was)
	local key = c and c.key
	local r = key and NET.rides[key]
	if not r then return end
	if c.state == "queued" then
		-- back in the queue (an invite declined, say): under 10 minutes old the ride is still
		-- theirs; an older one is over
		-- (4.2.1) c.lineAgain: they are in line again with the same ride, however long the line was before
		if (r.stage or 0) < STAGE_RANK.paid and (c.lineAgain or now() - (r.at or -1e9) < RIDE_KEPT) then
			if r.price then c.price = r.price end
			return
		end
		NET.rides[key] = nil
		c.wuberRide, c.wuberBuyer, c.wuberPrice = nil, nil, nil
		return
	end
	-- (2.7.0) the summon did not go through: the rider is told once, and the next summon's stages are sent again
	if c.state == "joined" and c.summonFailed and (r.stage or 0) >= STAGE_RANK.summoning then
		r.stage, c.castCut = STAGE_RANK.invited, nil
		W.SendStage(r.id, "failed", r.buyer)
		return
	end
	-- (3.0.0) nor did this one, and it is no failure (two Warlocks at once, and one gave way): nothing to tell, and the next summon is told
	if c.state == "joined" and was == "summoning" and r.stage == STAGE_RANK.summoning then
		r.stage, c.castCut = STAGE_RANK.invited, nil
		return
	end
	if not STAGE[c.state] and c.state ~= "lead" then
		-- dropped, blocked or otherwise off the list
		if customerOf(key) ~= c then rideGone(key, r) end
		return
	end
	-- joining sets the price to today's: the price the rider was shown stands
	if c.guildHouse then r.price = 0 end -- (2.9.6) a guild ride on the house has no fare, however late it became one
	if r.price then c.price = r.price end
	sendStage(c, r)
end

-- After every change: rides whose customer is gone, the queue places, the beacon.
-- (2.7.0) the rider is told, and told again at each later step (a lost whisper must not leave them paying)
local function tellGift(c, r)
	if not c.gifted or c.giftHeld or r.giftSent == c.state then return end -- (3.0.0: held while the driver can take it back, DR.GiftSettle)
	r.giftSent = c.state
	W.SendGift(r.id, r.buyer, c.crewRide and "crew" or nil, (c.guildHouse or c.guildGift) and "g" or nil) -- (2.8.2: "g", a guild ride)
end
function DR.NetGift(c)
	local r = NET.rides[c.key]
	if r then tellGift(c, r) end
	return r ~= nil and r.giftSent ~= nil -- (4.2.1: whether their own Wuber was told; if not, a whisper tells them: DR.GiftSettle)
end
-- (3.0.0) They landed, the ride is a gift, and they open a trade: perhaps to pay it, as no later step tells them once more. Once a ride.
function DR.NetGiftAgain(c)
	local r = type(c) == "table" and c.gifted and c.state == "arrived" and not c.crewRide and NET.rides[c.key]
	if not r or r.giftAgain or r.giftSent ~= c.state then return end
	r.giftAgain, r.giftSent = true, nil
	tellGift(c, r)
end

local stillDue -- (defined with the requests)
local function afterChange()
	-- a queue restored after a /reload (W.Char().queue) keeps its Wuber rides
	for key, c in pairs(DR.customers or {}) do
		if type(c) == "table" and c.wuberRide and c.wuberBuyer and not NET.rides[key] then
			local stage = STAGE[c.state]
			NET.rides[key] = { id = c.wuberRide, buyer = c.wuberBuyer, stage = stage and STAGE_RANK[stage] or 0,
				price = c.wuberPrice, at = now(), label = c.wuberLabel }
			-- Net's own list of the request too: cancels and ratings still count
			if W.RestoreIncoming then -- (3.0.0: as it was accepted: less what they gave already, a gift, the WUBER HOUR lock)
				local ask = (c.gifted or c.crewRide) and 0 or stillDue(c, tonumber(c.wuberPrice or c.price) or 0)
				W.RestoreIncoming(c.wuberRide, c.wuberBuyer, c.dest, ask, stage, c.wuberVer, ask == 0, c.wuberHour)
			end
			-- (3.0.0) my summon of them was cut by a /reload: they still read that it is on its way. Told once, as when a summon
			-- fails (stateChanged, which may come first: a crew's windows give the row back as "summoning", DR.CastWatch ends it)
			if c.castCut then
				local r = NET.rides[key]
				W.After(CUT_LOOK, function()
					local cut = c.castCut
					c.castCut = nil
					if not cut or NET.rides[key] ~= r or customerOf(key) ~= c or (r.stage or 0) >= STAGE_RANK.summoning or call("SummonGone", c) ~= true then return end
					r.stage = STAGE_RANK.invited
					W.SendStage(r.id, "failed", r.buyer)
				end)
			end
		end
	end
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if c and c.guildHouse then r.price = 0 end
		if not c then
			rideGone(key, r)
		elseif c.gifted then
			tellGift(c, r)
		elseif r.price and c.price ~= r.price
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

local function decline(ride, buyer, reason, why)
	W.Log("ask.refused", why or reason, W.Key(buyer), "wuber")
	if not call("CrewRideKey", W.Key(buyer)) and not call("AskLater", W.Key(buyer)) then logNet("wdec") end
	local k = W.Key(buyer)
	if k then
		NET.held[k] = now()
		-- (3.0.0) or it named a fare below mine and made them a row that waits for my price: this answer names it
		local low = customerOf(k)
		if reason == "price" and low and low.state == "lead" and low.lowOffer and not NET.rides[k] and wuberLine(low.msg) then call("Do", "DROP", low.name) end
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

-- What a rider's own window is to ask for (copper): the fare, less the gold they gave already, for this ride or early for one that never
-- brought them (3.0.0, Drive.Queue).
function stillDue(c, fare)
	return math.max(0, fare - math.max(tonumber(c.paid) or 0, tonumber(call("EarlyPaid", c.key, true)) or 0))
end

-- (2.7.0) The row of a rider who asks again takes the new ride. With no ritual running for them and no summon box
-- the game knows of, the last one brought nothing: ready to summon again (and they are told so).
function resummon(c, key, id, buyer, ride, was, kept)
	local live = (DR.cast and W.Key(DR.cast.name or "") == key) or call("SummonPending", c) == true
	c.giftTell = nil -- (4.2.1: their own Wuber hears of a gift below, so no whisper about it is waiting any more)
	call("GiftSettle", c, "heard") -- (they hear that it is free now)
	local free = c.gifted
	local price = tonumber(was and was.price) or tonumber(c.wuberPrice) or kept
	local r = { id = id, buyer = buyer, stage = live and 0 or STAGE_RANK.summoning, price = price, at = now(), label = ride.label }
	NET.rides[key] = r
	c.wuberRide, c.wuberBuyer, c.wuberLabel, c.cancelled = id, buyer, ride.label, nil
	NET.calledOff[key] = nil -- (they ride again: a cast from now on says nothing of the cancel before)
	local ver = str(ride.riderVer) or str(ride.version)
	c.wuberVer = ver and W.Clean(ver, 12) or nil
	local ask = free and 0 or stillDue(c, price)
	W.AcceptRequest(id, 5, buyer, ask, free or ask == 0 or nil, c.wuberHour or nil)
	if live then sendStage(c, r) else call("Do", "FAIL", c.name) end
	if W.InGroup() then call("SendState", c) end
	checkBeacon()
end

-- Whether riders were shown this fare a moment ago (on the channel or in a whisper): it still holds for them.
function DR.PriceShown(price)
	price = tonumber(price)
	if not price then return false end
	local at = NET.shown[price]
	if at and now() - at <= PRICE_KEPT then return true end
	return W.PriceOk ~= nil and W.PriceOk(price, myPrice()) == true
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
	if not call("CrewRideKey", key) and not call("AskLater", key) then logNet("wreq") end -- (2.7.0) a crew ride is no demand
	if not key then return end
	if isBlocked(key) then
		call("BlockedAskToast", buyer)
		decline(ride, buyer, "blocked", "on-my-blocked-list")
		return
	end
	-- a rider this driver already invited, has in its group or is summoning (taken from their chat line before their
	-- request came): closing or pausing keeps them, so their late request is no reason to say "closed". Nothing is said;
	-- the ride goes on as the row goes
	local served = customerOf(key)
	local stopped = not call("IsOpen") or call("IsPaused") or call("Lock") ~= nil or call("CrewStops") == true
	local pause = call("AutoPauseReason")
	-- (3.0.0) nothing but Soul Shards is short, and one is kept for this rider, whom I have invited or in my group and who has no ride with
	-- me yet (DR.ShardsShort counts them): their booking is taken like any other. Nobody new comes in by it
	local keptFor = not stopped and pause == "shards" and served and TO_SUMMON[served.state] and not served.crewRide
		and (served.wuberRide or served.rideId or id) == id and call("CanInvite") ~= false and call("LastRide") ~= true
	stopped = stopped or pause ~= nil and not keptFor
	-- (3.0.0) a guild member who is one of my riders already, by a whisper or by hand, books now: their ride is free from here on, also
	-- while I am closed or can invite nobody
	local mate = served and not served.gifted and call("GuildHouseBooked", served) ~= true and (call("Rank", served.state) or 0) >= (call("Rank", "invited") or 3) and served.state ~= "paid" and served.state ~= "done"
		and call("GuildHouseFree", buyer) == true
	if stopped and served and not mate and served.state ~= "lead" and (served.state ~= "queued" or served.stayed) and served.state ~= "done" then
		served.booked = true -- (3.0.0: a guild member whom the game names later rides free all the same)
		W.Log("ask.kept", "invited-before-i-closed", key)
		return
	end
	-- (driver auto pause) away, on a flight or in an instance: nobody is invited then, so no ride is taken
	if stopped and not mate then
		decline(ride, buyer, "closed", not call("IsOpen") and "i-am-closed" or call("IsPaused") and "i-am-paused" or call("Lock") ~= nil and "another-addon-drives" or call("CrewStops") == true and "too-few-clickers" or "waits-" .. tostring(call("AutoPauseReason")))
		return
	end
	-- (3.0.0) nobody new comes in then, but whom I have invited or in my group already (by their chat line: the request itself got lost and
	-- comes once more) keeps their ride: a "busy" would end it on their screen, in my group
	local full = call("CanInvite") == false or call("LastRide") == true
	local stays = full and served and TO_SUMMON[served.state] and not served.crewRide and (served.wuberRide or served.rideId or id) == id
	if full and not mate and not stays then
		-- Last ride: busy. Nobody here can invite them now (riders see this driver paused): a 2.7.0 rider is told to try
		-- again a little later, not that a ride keeps us busy
		local later = call("CanInvite") == false and W.VerAtLeast and W.VerAtLeast(str(ride.riderVer), "2.7.0")
		decline(ride, buyer, later and "hold" or "busy", call("CanInvite") == false and "nobody-of-us-can-invite" or "last-ride-is-on")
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
		decline(ride, buyer, "closed", "asks-for-another-place")
		return
	end
	-- at the price now, or one riders were shown in the last 150 s (kept for this ride)
	local price = tonumber(plain(ride.price))
	local current = myPrice()
	local kept
	if price and price < current and call("GuildHouseOn") == true and W.InMyGuild(buyer) == true then
		kept = math.max(W.MIN_PRICE_HEARD, math.floor(price)) -- (3.0.0) a guild ride on the house: a fare that went up refuses nobody
	elseif not price or price < current then
		local fresh = DR.PriceShown(price)
		-- (3.0.0) or the one this rider is on the list at already, from their chat line for this same ride: that yes holds, also
		-- when the driver has updated since and asks more now
		local mine = not fresh and price and served and (not served.wuberRide or served.wuberRide == id) and tonumber(served.price)
		local rank = mine and call("Rank", served.state) or 0
		if mine and mine > 0 and mine <= price and rank >= (call("Rank", "queued") or 2) and rank < (call("Rank", "arrived") or 7) then
			fresh, price = true, mine
		end
		if not fresh then
			decline(ride, buyer, "price", "offers-less-than-my-price")
			beaconNow()
			return
		end
		kept = math.max(W.MIN_PRICE_HEARD, math.floor(price)) -- (one riders were shown: WUBER HOUR's too)
	end
	-- (always locked at request time, a later price change never
	-- reaches this rider)
	kept = kept or math.max(W.MIN_PRICE_HEARD, math.floor(current))
	local cancelledAt = NET.cancelled[key] -- the rider cancelled the ride before this request
	NET.held[key], NET.cancelled[key] = nil, nil
	-- 2.3.0: a new ride id from a rider whose old row (another ride, e.g. a paid one that failed) is
	-- still listed: that ride is over; the new one starts from a fresh row (never "paid" at once)
	-- A row with a 2.3.0 rider's summon under way
	-- (summoning, waiting, arrived) keeps its ride unless the rider cancelled it: a second R with a
	-- new id is answered N busy then (the rider's app says try again). After the rider's cancel the
	-- new request replaces the row ("rebook"). (2.9.9) Not while a summon cast for the row is still due (summonedAndDue): a cancel changes
	-- nothing once they landed, and asking again before that is a resummon.
	local old = DR.customers and DR.customers[key]
	local oldRide = old and (old.wuberRide or old.rideId)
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
		local held = under and (newVer or due) -- (a fare that is due keeps its ride, whatever version asks)
		-- (2.7.0) asking again for the same place while their summon is being cast, or after one that brought them
		-- nothing, is a resummon: the row stays and takes the new ride id
		local was = NET.rides[key]
		-- Only while no summon is truly under way for them: our own ritual on the row, or one of ours that is
		-- no longer running. A summon that went out, or another window's, keeps the old answer (AUD-30).
		if held and not cancelledAt and not old.summonAccepted
			and (again or old.state == "summoning" and old.caster == W.myKey
			and not (was and was.label and ride.label and was.label ~= ride.label)) then
			goesTo(old, here)
			resummon(old, key, id, buyer, ride, was, kept)
			return
		end
		if held and not cancelledAt then
			W.Log("ask.refused", "their-last-ride-is-not-over", key, "wuber")
			W.DeclineRequest(id, "busy", buyer)
			return
		end
		-- (a paid or done row of the old ride never carries over to the new ride id, any rider version)
		if (newVer or finished) and not due then call("Remove", old, "rebook")
		elseif due then if old.state == "joined" then goesTo(old, here) end
		else call("CameNot", old) end
	end
	local c = (mate or stays) and customerOf(key) == served and served or call("Request", buyer, "wuber", "WTB summon to " .. wuberDest(here) .. " (Wuber)")
	if type(c) ~= "table" then
		-- one of the crew, a helper, held, or a name that can't be served: a 2.7.0 rider is told which
		local why = W.VerAtLeast and W.VerAtLeast(str(ride.riderVer), "2.7.0") and call("WhyNot", key)
		if not why and call("AskLater", key) then why = "busy" end -- (4.2.1: a rider's Wuber older than 2.7.0 does not know the word for "later")
		decline(ride, buyer, why or "blocked", why and "is-" .. why or "not-taken-see-the-line-before")
		return
	end
	local ckey = c.key or key
	NET.rides[ckey] = { id = id, buyer = buyer, stage = 0, price = kept, at = now(), label = ride.label }
	c.wuberRide, c.wuberBuyer, c.wuberPrice, c.wuberLabel, c.cancelled = id, buyer, kept, ride.label, nil
	c.booked = true -- (3.0.0) through Wuber: only such a ride can be a guild ride on the house
	-- 2.3.0: the rider's version (R field 6) for the live tracker (G)
	local ver = str(ride.riderVer) or str(ride.version)
	c.wuberVer = ver and W.Clean(ver, 12) or nil
	-- (accept lower price) an asker whose own price was accepted in public chat (same place, deal still live) pays that
	local deal = call("AgreedPrice", c)
	if deal and deal < kept then kept = deal NET.rides[ckey].price, c.wuberPrice = kept, kept end
	local charged = tonumber(kept) or tonumber(c.price) or current
	-- (2.8.2) "Guild rides on the house": checked here, as the ride is taken, against the live guild roster
	-- (3.0.0) They may be a rider of mine already, who whispered first: the row becomes free at once, landed or not. Gold they gave
	-- before is counted already, so that fare stays as it was and nothing more is asked
	local free = not c.crewRide and (call("GuildHouseRide", c, buyer) == true or c.prepaid == true and call("GuildHouseFree", buyer) == true)
	if free then
		charged, kept = 0, c.guildHouse and 0 or nil
		c.wuberPrice, NET.rides[ckey].price = kept or c.price, kept
	end
	if c.crewRide then
		kept, charged = 0, 0
		c.price, c.wuberPrice, NET.rides[ckey].price = 0, 0, 0
	end
	if kept then c.price = kept end
	local before = ahead(c)
	if W.InGroup() and c.stTold ~= id and W.VerAtLeast and W.VerAtLeast(c.wuberVer, "2.3.0")
		and (tonumber(call("Rank", c.state)) or 0) >= (tonumber(call("Rank", "joined")) or 99) then
		-- (AUD-105) a rider already in the group who books again is joined at once, so the crew windows
		-- never see the join that tells them the ride id: they hear it now, once per ride
		c.stTold = id
		call("SendState", c)
	end
	-- (2.9.1) WUBER HOUR ride lock at accept time: sell mode only, never crew or guild-house rides; locked price & flag outlive 17:20
	if not c.crewRide and not free and call("WuberHourActive") == true then
		c.wuberHour = true
		c.agreedPrice = myPrice()
	else
		c.wuberHour = nil
		c.agreedPrice = nil
	end
	local noCharge = c.crewRide or free -- (2.7.0) a crew ride: 0 is what an older rider app reads as free
	local ask = noCharge and 0 or stillDue(c, charged)
	W.AcceptRequest(id, (c.state ~= "queued" or before == 0) and 5 or 60 * before, buyer, ask, noCharge or ask == 0 or nil, c.wuberHour or nil)
	if c.crewRide then
		NET.rides[ckey].giftSent = c.state
		W.SendGift(id, buyer, "crew")
	elseif free then
		-- (2.8.2) told now as a gift (any rider from 2.7.0), the third field "g" for a guild ride; again at each step
		NET.rides[ckey].giftSent = c.state
		W.SendGift(id, buyer, nil, "g")
		call("LogGuildLanded", c) -- (3.0.0: booked after landing)
	end
	sendStage(c, NET.rides[ckey]) -- invited already (the invite goes out at once with room)
	checkQueue()                  -- still waiting: their place in the queue
	checkBeacon()
end

-- (2.9.6) The same request once more, from a rider we have accepted: another player's invite was open at theirs and is gone,
-- or they have left another group. ride.grouped: they sit in another group now.
local function onAgain(ride)
	local key = type(ride) == "table" and W.Key(str(ride.buyer))
	if key then call(ride.grouped and "InOtherGroup" or "InviteAgain", key, true) end -- (4.2.1, true: their own word, DR.InviteAgain)
end

-- What is said of a rider who called off with the summon under way
function DR.CancelledLate(c)
	return W.Lf("%s cancelled on Wuber, but the summon has begun.", W.ShowName(c.name, "rider", "as"))
end

-- A rider in my group cancelled in the app: an alert beside the chat line (text), and the same once more as my own ritual starts on
-- that player (no text; begin in Drive.Cast, once a cast). Only this window says it; never in a raid summon or with the driver closed.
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

-- saidNo (3.0.0): the summon was up and they said no to it. That ride is over: nothing is owed and nobody is told to summon again.
-- late (2.9.31): their app ended a ride that ran out of time; nobody called it off.
-- unheard (3.0.0): their request never came here. It is about the row their Wuber's own chat line made, while no other ride of theirs is known.
local function onCancel(rideId, buyer, saidNo, late, unheard)
	rideId, buyer = str(rideId), str(buyer)
	if not rideId or not buyer then return end
	local c, key = call("Find", buyer)
	key = (type(c) == "table" and c.key) or key or W.Key(buyer)
	local r = key and NET.rides[key]
	if unheard then
		if r or type(c) ~= "table" or c.wuberRide or c.rideId and c.rideId ~= rideId or c.crewRide or not (wuberLine(c.msg) or wuberLine(c.autoMsg))
			or (tonumber(call("Rank", c.state)) or 99) >= (tonumber(call("Rank", "arrived")) or 0) then return end
		r, buyer = { id = rideId }, c.name
	end
	if not r or r.id ~= rideId then return end
	-- (4.2.1) A rider's Wuber gives the ride up a minute after it read "invited". If they are in line again by then (DR.SeatLost), or have a new invite, the
	-- ride goes on here, and their Wuber is told at once how it stands: it takes the ride up again on that word. Once for each invite.
	local sentAt = c and c.invitedAt or 0
	if late and not unheard and type(c) == "table" and (call("SeatLost", c) == true or (r.stage or 0) >= STAGE_RANK.invited
		and (c.state == "queued" or c.state == "invited" and c.lineAgain and (r.at or 0) < sentAt and now() - sentAt < 55)) then
		W.Log("ride.back", "out-of-time-but-there-was-no-seat", key)
		NET.rides[key] = nil
		afterChange()
		r = NET.rides[key]
		if r and c.state == "invited" then r.stage = 0 sendStage(c, r) end
		return
	end
	NET.cancelled[key] = now()
	local rank = tonumber(call("Rank", c and c.state or "")) or 0
	local summoning = tonumber(call("Rank", "summoning")) or 99
	if saidNo and type(c) == "table" and rank < (tonumber(call("Rank", "arrived")) or 0) and not c.prepaid and (tonumber(c.paid) or 0) <= 0 then
		NET.rides[key] = nil
		W.Log("ride.cancelled", "said-no-to-the-summon", key)
		call("SaidNo", c)
		return
	end
	if type(c) == "table" and rank >= summoning then
		-- the rider's app ends a ride by itself when the summon brought nothing for its whole time, and says it the same way: that rider
		-- did not call off (nobody answered the box, or an older version there got a no), so they stay on the list for another cast
		local up = c.state == "waiting"
		local limit = W.RIDE_LIMITS[up and "portal" or "summoning"][1]
		if not late and now() - (up and c.endAt or c.castAt or now()) < limit - 5 then
			c.cancelled = "app"
			if W.InGroup() then call("SendState", c) end -- (the crew's windows: not to be summoned again, and no fare for a no)
			DR.CancelAlert(c.key, DR.CancelledLate(c)) -- (3.0.0: nobody reads the chat during a cast; the cast itself goes on)
		end
		W.Log("ride.cancelled", "but-the-summon-has-begun", key)
		W.Print(DR.CancelledLate(c))
		return
	end
	NET.rides[key] = nil
	W.Log("ride.cancelled", "by-the-rider", key)
	local text = W.Lf("%s cancelled their Wuber ride.", W.ShowName(W.CleanName(buyer) or "?", "rider", "as"))
	if type(c) == "table" then
		-- (3.0.0) paid before the summon: that gold counts for their next ride, unless the driver hands it back
		if call("KeepEarly", c, true) == true then text = text .. " · " .. W.L["paid"] .. " " .. W.Money(c.paid) end
		call("CameNot", c, late)
		call("CallOff", c)
		if not late and c.state == "invited" and DR.lateYes then DR.lateYes[key] = now() end
		call("Do", "DROP", c.name)
		c.wuberRide, c.wuberBuyer, c.wuberPrice = nil, nil, nil
		if c.asksAgain and rank < (tonumber(call("Rank", "joined")) or 0) and (tonumber(c.paid) or 0) <= 0 then return end
	end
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

-- WUBER_HOUR_DUE (true): today's WUBER HOUR waits for the driver's answer. Again at every tick, because the pop-up that asks may
-- have to wait for room; (false) once when it does no longer. (Core.Runtime keeps it out of the bug report's last 20 events.)
local hourDue = false
local function checkHour()
	local due = call("WuberHourDue") == true
	if due or hourDue then W.Fire("WUBER_HOUR_DUE", due) end
	hourDue = due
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
		checkHour()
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
-- minute. Riders already invited or in the group stay, unless the driver pressed Stop (DR.StopWaiting, before this); pausing is not closing.
local function closedQueue()
	if not NET.attached or call("Selling") ~= false then return end
	local gone = {}
	for key, r in pairs(NET.rides) do
		local c = customerOf(key)
		if c and c.state == "queued" and not c.stayed and (r.stage or 0) < STAGE_RANK.summoning then gone[#gone + 1] = c end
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
	if call("IsOpen") and DR.SetOpen then call("SetOpen", false, nil, true) end
	-- (the old summoning addon is never named: SPEC5 rrmentions; while it holds the lock the
	-- retire card says it all, review #4)
	if not NET.toldProvider and not (DR.Lock and DR.Lock() == "rr") then
		NET.toldProvider = true
		local name = (type(p) == "table" and str(p.name)) or nil
		if not name or name:lower():find("ritual%s*rides") then name = W.L["Another addon"] end
		W.Fire("DRIVE_ALERT", W.Lf("%s drives for you now: Wuber's own driving is off.", name), "info")
	end
end)
