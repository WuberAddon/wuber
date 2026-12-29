-- Module: Net.DriverList
-- Purpose: the data side of the rider's driver list: the driver's note (D field 23, opt-in), the rider's
--   sorted and filtered roster (price, ready now, best, offer, free only), the open drivers' prices for the driver's price
--   sheet (PriceRange, 2.6.0) and the per-place counts of drivers seen in
--   the last 48 hours (from this PC's own seenDrivers; nothing is sent or asked for).
-- API: W.DriverList, W.DriverList.NOTE_MAX, W.DriverList.CleanNote, W.DriverList.Note, W.DriverList.NoteWire,
--   W.DriverList.Full, W.DriverList.Heard, W.DriverList.Sorted, W.DriverList.FreeOnly, W.DriverList.OpenFor,
--   W.DriverList.RecentPlaces, W.DriverList.SeenToday, W.DriverList.PriceRange, W.DriverList.PlaceSummary, W.DriverList.AtFlightMaster (2.7.0)
-- Internals: waiting (2.9.11), readyRank, apart, steps, closeTo, shareCloseFares, tieBefore, bestBefore, noteOf, mine,
--   isSummonDriver, canonPlace; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard (field 23 of a heard D)
-- Uses: Net.Base, Net.Beacons
-- Later: Drive.Tours (Note), Net.Rides (W.LetDown, W.SeenWaiting), UI.Rider.ListBar (Build B), Settings (Build C), Net.BusyZones (HourByPlace), Net.Bounty (Demand)
-- Events: listens DRIVERS, BUSYZONES, BOUNTY, DRIVE, SETTINGS; fires (none)
-- Standalone: no
-- Test: tests/driverlist/a_roster_test.lua
-- From: new in Wuber 2.4.4
--
-- The note: this character's own short line for riders (W.Char().driverNote, absent = none). It rides D as
-- field 23 (fields 17-22 are "" below it when unused), only while set. At most NOTE_MAX bytes after cleaning,
-- ASCII letters, digits, spaces and ' - , . ! ? : ( ) only, cut at a whole character; no link, no gold-seller
-- digits (W.SentenceSpam with own = true), no colour codes or textures. A note change is not part of the
-- beacon's change signature: it rides the next regular beacon. If a D with the note would pass 250 bytes the
-- note is left out of that beacon (nothing else is shortened) and Full() says so.
-- The rider's client cleans what it hears again (never trust the wire): a refused or over-long (48 bytes) note
-- is no note.

local _, W = ...
local Mod = W.Module("Net.DriverList", { "Net.Base", "Net.Beacons" })
local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local NETK, call = BaseMod.NETK, BaseMod.call
local num = W.Num

local DL = {
	NOTE_MAX = 32,       -- bytes of a note on our side (after cleaning)
	NOTE_HEARD_MAX = 48, -- bytes of field 23 a rider accepts
	RECENT_SECS = 172800, -- "seen in the last 48 hours"
	RECENT_MIN = 2,      -- a place counts only with this many different drivers
	RECENT_PLACES = 3,   -- at most this many places listed
	SEEN_TODAY_SECS = 86400, -- "seen earlier today" (last 24 hours)
	SEEN_TODAY_MIN = 1,      -- one driver is enough for a row in the empty Ride block
	SEEN_TODAY_PLACES = 3,   -- at most this many places listed
	AT_YARDS = 150,      -- (2.7.0) AtFlightMaster: a driver this near the flight master is "at" it
	NEAR_YARDS = 1500,   -- (2.7.0) AtFlightMaster: "near" (about 2 minutes on a fast mount, in a straight line)
	SUMMARY_TTL = 4,     -- (2.9.2) PlaceSummary memoization TTL in seconds (0 idle allocations)
}
W.DriverList = DL

local LINKS = { "www", "http", "%.com", "%.net", "%.org", "%.gg", "%.io", "discord" }

local function hasLink(text)
	local low = text:lower()
	for _, p in ipairs(LINKS) do
		if low:find(p) then return true end
	end
	return false
end

-- The cleaned note and nil, or nil and why it was refused ("empty" is nil, nil: no note). why: "codes" (a colour
-- code, link or texture), "link", or the reason W.SentenceSpam gives.
function DL.CleanNote(text)
	local raw = W.Plain(text)
	if type(raw) ~= "string" then return nil, nil end
	if raw:find("|", 1, true) then return nil, "codes" end
	if hasLink(raw) then return nil, "link" end
	local s = raw:gsub("[^%w '%-,%.!%?:%(%)]", "")
	if hasLink(s) then return nil, "link" end
	local why = W.SentenceSpam and W.SentenceSpam(raw, true)
	if why then return nil, why end
	s = W.Clean(s, DL.NOTE_MAX)
	if s == "" then return nil, nil end
	-- cutting may leave digits that read as gold-selling only in the cut text: check the result too
	local why2 = W.SentenceSpam and W.SentenceSpam(s, true)
	if why2 then return nil, why2 end
	return s, nil
end

-- This character's own note, cleaned, or nil (none, or a refused one).
function DL.Note()
	local c = W.Char()
	local raw = type(c) == "table" and c.driverNote or nil
	if raw == nil then return nil end
	local s = DL.CleanNote(raw)
	return s
end

-- The value of D field 23 for this beacon, or nil.
function DL.NoteWire()
	local tours = W.Mod("Drive.Tours")
	return (tours.Note and tours.Note()) or DL.Note()
end

-- Whether our note was left out of the last beacon because the D would pass 250 bytes ("beacon full").
function DL.Full()
	return BeaconsMod.noteFull == true
end

-- Reads field 23 of a heard D onto d.note (nil when absent, over 48 bytes, or refused here).
function DL.Heard(d, f)
	local v = f and f[23]
	if type(v) ~= "string" or v == "" or #v > DL.NOTE_HEARD_MAX then
		d.note = nil
		return nil
	end
	local s = DL.CleanNote(v) -- cleaned again here: never trust the wire
	d.note = s
	return s
end

-- The riders ahead and in the queue as they count here: what the row says, or (2.9.11) the riders this player saw waiting with that
-- driver when the row said less (W.SeenWaiting: one of them ahead, the others in the queue).
local function waiting(d)
	local n = W.SeenWaiting(d.key)
	return math.max(d.ahead or 0, math.min(1, n)), math.max(d.queue or 0, n - 1)
end

-- Free to take a rider now: open, nobody waiting, seats left (seats unknown, nil, counts as room: only a driver's own 0 is full).
function DL.FreeOnly(d)
	if type(d) ~= "table" then return false end
	if d.state ~= "open" then return false end
	local ahead, queue = waiting(d)
	if queue > 0 then return false end
	if ahead > 0 then return false end
	if d.seats == 0 then return false end
	return true
end

local function readyRank(d)
	if d.state == "open" then return 0 end
	if d.state == "busy" then return 1 end
	return 2
end

local function isVigKey(key)
	return type(W.IsVig) == "function" and key ~= nil and W.IsVig(key) == true
end
-- driver table -> has the mark, where it puts them in "best" (W.VigStanding), let this player down (W.LetDown), the price
-- "ready" and "best" compare: looked up once for each sort (DL.Sorted), not at every comparison
local vig, stand, down, cost = {}, {}, {}, {}
local even = {} -- (2.9.8, "offer" only) driver table -> counts as the cheapest while asking more: no mark goes before the others' turn

-- (2.9.6) A driver known only from others' tables stands below every open one heard first-hand, in both orders (W.RowStanding).
local function apart(a, b)
	if (a.told == true) == (b.told == true) then return nil end
	return W.RowStanding(a) < W.RowStanding(b)
end

-- The price as "best" compares it (2.9.6; W.OrderPrice: a lowered one settles first). The price is the one thing a driver is held to: it is what the player pays. A
-- complete crew, a quick usual summon and many summons are shown on the row and decide nothing here; the riders a driver has
-- ahead or waiting do: each makes them 15 % dearer (at most 2 ahead, 4 waiting).
local function steps(d)
	local ahead, queue = waiting(d)
	return W.OrderPrice(d) * (100 + 15 * math.min(2, ahead) + 15 * math.min(4, queue))
end

-- (2.9.8) Who is OFFERED at a place: fares close to the cheapest count as the same fare, so those drivers share the riders evenly
-- (W.TieRank: one rider always has the same one first). Until 2.9.7 a copper less took every rider of the place.
-- Close: at most CLOSE_FARE above the cheapest, and at most half as much again, where the cheapest counts as the next full step
-- (10 silver below 1 gold, 25 silver from there on; an exact step is itself): 1g 98s counts as 2g, so 3g is still close. A few
-- copper less by one driver then push nobody out; a real cut does. (CLOSE_FARE 0: off, for tests where every copper counts.)
DL.CLOSE_FARE = 10000
local function closeTo(low, price)
	if DL.CLOSE_FARE <= 0 then return false end
	local step = low < 10000 and 1000 or 2500
	local from = math.ceil(low / step) * step
	return price - from <= DL.CLOSE_FARE and price * 2 <= from * 3
end
-- Worked out once for a sort, from the cheapest of those bestBefore compares by price (an open driver of the same standing: a
-- driver only named by others, one who let this player down, a VIG or WUBER HOUR never sets the fare for the rest). Only a
-- driver free now (DL.FreeOnly) comes in; whoever has riders ahead or waiting keeps the cost steps gives, so stays behind them.
local function shareCloseFares(list)
	local low, group = {}, {}
	for _, d in ipairs(list) do
		if d.state == "open" then
			local g = (stand[d] or 0) + (d.wuberHour == true and 8 or 0) + (d.told == true and 16 or 0) + (down[d] and 32 or 0)
				+ (W.IsFav and W.IsFav(d.key) and 64 or 0)
			local p = W.OrderPrice(d)
			group[d] = g
			if not low[g] or p < low[g] then low[g] = p end
		end
	end
	for d, g in pairs(group) do
		local p = W.OrderPrice(d)
		if p > low[g] and DL.FreeOnly(d) and closeTo(low[g], p) then cost[d], even[d] = low[g] * 100, true end
	end
end

-- Two drivers alike: a VIG, then the founder as everywhere, then this player's own steady number (W.TieRank).
local function tieBefore(a, b)
	local ga, gb = vig[a] and not even[a] or false, vig[b] and not even[b] or false
	if ga ~= gb then return ga end
	local ca, cb = a.creator == true and not even[a], b.creator == true and not even[b]
	if ca ~= cb then return ca end
	local ta, tb = W.TieRank(a.key), W.TieRank(b.key)
	if ta ~= tb then return ta < tb end
	return tostring(a.key) < tostring(b.key)
end

-- "Best" (2.6.0, 2.9.6): ready now (open, then busy, then paused), who let this player down after the others, then
-- (2.9.8) a VIG who is free, also a dearer one (W.VigStanding: not above the rider's own price limit, and WUBER HOUR's drivers
-- before one above the hour's price), then the lowest price as steps gives it, then tieBefore. It is what a booking asks by itself.
local function bestBefore(a, b)
	local own = apart(a, b)
	if own ~= nil then return own end
	local ra, rb = readyRank(a), readyRank(b)
	if ra ~= rb then return ra < rb end
	if down[a] ~= down[b] then return down[b] == true end
	if stand[a] ~= stand[b] then return stand[a] < stand[b] end
	local wa, wb = a.wuberHour == true, b.wuberHour == true
	if wa ~= wb then return wa end
	if cost[a] ~= cost[b] then return cost[a] < cost[b] end
	return tieBefore(a, b)
end

-- The drivers in the order asked: "price" (W.DriversSorted as it is), "ready" (open, then busy by
-- queue, then paused, who let this player down after the others of the same state; a VIG, price, then tieBefore), "best" (above)
-- or "offer" (2.9.8: "best" with close fares as one, shareCloseFares: whom Wuber offers at ONE place; the lists stay cheapest first).
-- filter: nil, a function(d) -> boolean, or { free = true, match = function(d) }. Returns a new list of the driver tables (read only).
function DL.Sorted(order, filter)
	local list = W.DriversSorted()
	local fn
	if type(filter) == "function" then
		fn = filter
	elseif type(filter) == "table" then
		local free, match = filter.free == true, filter.match
		if free or match then
			fn = function(d)
				if free and not DL.FreeOnly(d) then return false end
				if match and not match(d) then return false end
				return true
			end
		end
	end
	if fn then
		local kept = {}
		for _, d in ipairs(list) do
			if fn(d) then kept[#kept + 1] = d end
		end
		list = kept
	end
	local best = order == "best" or order == "offer"
	if order == "ready" or best then
		vig, stand, down, cost, even = {}, {}, {}, {}, {}
		for _, d in ipairs(list) do
			if isVigKey(d.key) and (order == "ready" or DL.FreeOnly(d)) then vig[d] = true end -- ("best", "offer": the mark of one who is not free counts for nothing)
			if best then stand[d] = W.VigStanding(d) end
			if W.LetDown(d.key) or W.Unchecked(d.key) then down[d] = true end -- (2.9.14: or not known yet whether a whisper gets there)
			cost[d] = best and steps(d) or W.OrderPrice(d)
		end
		if order == "offer" then shareCloseFares(list) end
	end
	if order == "ready" then
		table.sort(list, function(a, b)
			local own = apart(a, b)
			if own ~= nil then return own end
			local ra, rb = readyRank(a), readyRank(b)
			if ra ~= rb then return ra < rb end
			if down[a] ~= down[b] then return down[b] == true end
			local ga, gb = vig[a], vig[b]
			if ga ~= gb then return ga end
			local wa, wb = a.wuberHour == true, b.wuberHour == true
			if wa ~= wb then return wa end
			local aheadA, queueA = waiting(a)
			local aheadB, queueB = waiting(b)
			if ra == 0 and aheadA ~= aheadB then return aheadA < aheadB end
			if ra == 1 and queueA ~= queueB then return queueA < queueB end
			if cost[a] ~= cost[b] then return cost[a] < cost[b] end
			return tieBefore(a, b)
		end)
	elseif best then
		table.sort(list, bestBefore)
	end
	return list
end

-- Open drivers for `place` at or under `maxCopper` (optional; by the present price), favourites first (`W.IsFav`), then "offer"; last of all, whoever
-- it is, who let this player down (W.LetDown: no answer, a refusal), so a booking asks the others first.
-- Excludes self, hidden drivers (`W.DriversSorted` already drops them), and drivers when the rider is in another group.
-- busyToo: busy drivers stay in (a booking already under way: a busy driver takes new riders into her line).
function DL.OpenFor(place, maxCopper, busyToo)
	place = W.Str(place)
	if not place or place == "" then return {} end
	local cap = maxCopper ~= nil and num(maxCopper) or nil
	local inOtherGroup = W.InGroup and W.InGroup()
	local list = DL.Sorted("offer", function(d)
		if type(d) ~= "table" or not (d.state == "open" or (busyToo and d.state == "busy")) then return false end
		if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
		if not d.dest or not W.GoesTo(d.dest, place) then return false end
		if d.key == W.myKey then return false end
		if W.IsHidden and W.IsHidden(d.key) then return false end
		if inOtherGroup and not (W.InGroupWith and W.InGroupWith(d.key)) then return false end
		if cap and (num(d.price) or 0) > cap then return false end
		return true
	end)
	local favs, rest, last = {}, {}, {}
	for _, d in ipairs(list) do
		if down[d] then
			last[#last + 1] = d
		elseif W.IsFav and W.IsFav(d.key) then
			favs[#favs + 1] = d
		else
			rest[#rest + 1] = d
		end
	end
	for _, d in ipairs(rest) do favs[#favs + 1] = d end
	for _, d in ipairs(last) do favs[#favs + 1] = d end
	return favs
end

-- (2.7.0) Open drivers at or near one flight master (a W.TAXI.nodes id): the lookup of the flight map page. Reads only,
-- sends nothing. Returns { at = { drivers }, near = { { d = driver, yards = n }, ... } } or nil (an id W.TAXI does not
-- have, or a flight master of the other faction: never listed). at: drivers whose destination is that flight master's
-- town (W.FlightMasterPlace; DL.OpenFor's rules and order: favourites first, then the offer), then drivers whose beacon
-- position is within AT_YARDS of it. near: the other open drivers whose position, or whose destination's position, is
-- within NEAR_YARDS on the same continent, nearest first. Summon drivers only (W.drivers: no Mage portals); maxCopper
-- as for OpenFor.
function DL.AtFlightMaster(nodeId, maxCopper)
	local T = type(W.TAXI) == "table" and type(W.TAXI.nodes) == "table" and W.TAXI.nodes or nil
	local n = T and T[num(nodeId) or -1]
	if type(n) ~= "table" or type(n[3]) ~= "number" or type(n[4]) ~= "number" then return nil end
	local side = W.Faction and W.Faction() or ""
	if (side == "H" or side == "A") and type(n[5]) == "string" and not n[5]:find(side, 1, true) then return nil end
	local cont, fx, fy = n[2], n[3], n[4]
	local place = W.FlightMasterPlace and W.FlightMasterPlace(nodeId) or nil
	local out, taken = { at = {}, near = {} }, {}
	if place then
		for _, d in ipairs(DL.OpenFor(place.name, maxCopper)) do
			out.at[#out.at + 1], taken[d.key] = d, true
		end
	end
	local function yardsTo(c, x, y)
		if c ~= cont or type(x) ~= "number" or type(y) ~= "number" then return nil end
		return math.sqrt((x - fx) ^ 2 + (y - fy) ^ 2)
	end
	local cap = maxCopper ~= nil and num(maxCopper) or nil
	local inOtherGroup = W.InGroup and W.InGroup()
	local rest = DL.Sorted("best", function(d)
		if type(d) ~= "table" or d.state ~= "open" or taken[d.key] or d.key == W.myKey then return false end
		if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
		if W.IsHidden and W.IsHidden(d.key) then return false end
		if inOtherGroup and not (W.InGroupWith and W.InGroupWith(d.key)) then return false end
		if cap and (num(d.price) or 0) > cap then return false end
		return true
	end)
	local near = {}
	for _, d in ipairs(rest) do
		local okW, c, x, y = pcall(W.WorldPos, d.mapID, d.x, d.y)
		local yd = okW and yardsTo(c, x, y) or nil
		if yd and yd <= DL.AT_YARDS then
			out.at[#out.at + 1] = d
		else
			local dp = W.ExactPlace and W.ExactPlace(d.dest or "") or nil
			if dp and dp.kind ~= "zone" and W.PlaceWorld then
				local okP, pc, px, py = pcall(W.PlaceWorld, dp)
				local pyd = okP and yardsTo(pc, px, py) or nil
				if pyd and (not yd or pyd < yd) then yd = pyd end
			end
			if yd and yd <= DL.NEAR_YARDS then near[#near + 1] = { d = d, yards = math.floor(yd + 0.5) } end
		end
	end
	table.sort(near, function(a, b)
		if a.yards ~= b.yards then return a.yards < b.yards end
		return tostring(a.d.key) < tostring(b.d.key)
	end)
	out.near = near
	return out
end

-- Whether key is this character or (driving) one of its own crew: left out of the price hint.
local function mine(key)
	if key == W.myKey then return true end
	local DR = W.Drive
	if type(DR) == "table" and type(DR.IsCrewKey) == "function" then
		local okCrew, crew = pcall(DR.IsCrewKey, key)
		if okCrew and crew == true then return true end
	end
	return false
end

-- Warlock summon drivers only (excludes any Mage / Wuber Eats / raid beacon if ever present).
local function isSummonDriver(d)
	if type(d) ~= "table" then return false end
	if d.eats == true or d.isEats == true or d.kind == "eats" or d.service == "eats" or d.mode == "raid" then return false end
	if type(d.class) == "string" and d.class:upper() == "MAGE" then return false end
	return true
end

-- Canonical place name (uses W.CleanDest + W.ValidDest, falls back to cleaned string; nil for empty/"Unknown").
local canonCache, canonN = {}, 0
local function canonPlace(raw)
	if type(raw) ~= "string" or raw == "" or raw == "Unknown" then return nil end
	local hit = canonCache[raw]
	if hit ~= nil then return hit or nil end
	local s = W.Str(raw)
	if not s or s == "" or s == "Unknown" then
		if canonN < 120 then canonCache[raw] = false; canonN = canonN + 1 end
		return nil
	end
	local cleaned = type(W.CleanDest) == "function" and W.CleanDest(s) or s
	if cleaned == "" or cleaned == "Unknown" then
		if canonN < 120 then canonCache[raw] = false; canonN = canonN + 1 end
		return nil
	end
	local out
	if type(W.ValidDest) == "function" then
		local name, valid = W.ValidDest(cleaned)
		if valid and W.Str(name) and name ~= "" then out = name end
	end
	if not out then
		out = W.Clean(cleaned, 32)
		if out == "" or out == "Unknown" then out = nil end
	end
	if canonN < 120 then canonCache[raw] = out or false; canonN = canonN + 1 end
	return out
end

-- (2.6.0, 2.9.2) What open drivers ask now, optionally filtered to one place (canonicalized via W.SamePlace):
-- lowest, middle (the median; with an even count the mean of the two middle prices, to whole silver), highest
-- and how many, or nil when no other open driver is heard. From W.drivers as heard (open Warlock summon drivers
-- only, hidden drivers left out; this character and its crew left out; 2.9.6: drivers known only from others' tables count
-- only while none is heard first-hand). (2.9.6) Each counts with the price the riders' lists have them at (W.OrderPrice), so a
-- price that comes and goes is not the lowest here either. Nothing is sent or asked for.
function DL.PriceRange(place)
	local want = W.Str(place)
	if want == "" or want == "Unknown" then want = nil end
	local prices, told = {}, {}
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and d.state == "open" and not mine(key) and not (W.IsHidden and W.IsHidden(key)) then
			local p = W.OrderPrice(d)
			if p > 0 then
				if not want or (d.dest and type(W.SamePlace) == "function" and W.SamePlace(d.dest, want) == true) then
					local to = d.told and told or prices
					to[#to + 1] = p
				end
			end
		end
	end
	if #prices == 0 then prices = told end
	local n = #prices
	if n == 0 then return nil end
	table.sort(prices)
	local mid = (n % 2 == 1) and prices[(n + 1) / 2] or (prices[n / 2] + prices[n / 2 + 1]) / 2
	mid = math.floor(mid / 100 + 0.5) * 100
	return prices[1], mid, prices[n], n
end

-- (2.9.2) Unified calm per-place board combining live Warlock summon drivers (W.drivers), rolling 60-min asks
-- (W.BusyZones.HourByPlace), and unserved bounties (W.Bounty.Demand). Memoized with dirty flag + SUMMARY_TTL (0
-- idle allocations). No player names or keys anywhere in the output.
-- (2.9.5) My own beacon counts as one driver at a place on the board (its row says mine = true): it never adds a row by
-- itself, is never in the prices (other drivers' only) and never makes a place "crowded".
local summaryOpen = false -- (was I open when the board was made?)
local function amOpen()
	local DR = W.Drive
	return type(DR) == "table" and type(DR.IsOpen) == "function" and DR.IsOpen() == true
end
local summaryDirty = true
local summaryCache = nil
local summaryAt = -100
local summaryDrvN, summaryDrvSum, summaryBzRev, summaryBtyN, summaryBtySum, summaryBtyFn, summaryWatchBty = -1, -1, -1, -1, -1, nil, nil
local origBountyDemand = nil

local function markSummaryDirty()
	summaryDirty = true
end
local function markBzDirty()
	if summaryCache then
		local BZ = W.BusyZones
		if type(BZ) == "table" and type(BZ.BucketRev) == "function" and BZ.BucketRev() == summaryBzRev then
			return
		end
	end
	summaryDirty = true
end
for _, ev in ipairs({ "DRIVERS", "BOUNTY", "SETTINGS" }) do
	W.Listen(ev, markSummaryDirty)
end
W.Listen("BUSYZONES", markBzDirty)

local function watchBountyOn()
	local DR = W.Drive
	if type(DR) == "table" and type(DR.opts) == "function" then
		local okO, o = pcall(DR.opts)
		if okO and type(o) == "table" and o.watchBounty == false then return false end
	end
	return true
end

local function quickSignature(watchBty)
	local drvN, drvSum = 0, 0
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and (d.state == "open" or d.state == "busy") then
			drvN = drvN + 1
			local sc = d.state == "open" and 1 or 2
			local pr = W.OrderPrice(d)
			local q = tonumber(d.queue) or 0
			local a = tonumber(d.ahead) or 0
			if d.told then sc = sc + 2 end
			drvSum = drvSum + sc + pr * 0.01 + q * 31 + a * 17 + (type(d.dest) == "string" and #d.dest or 0)
		end
	end
	local BZ = W.BusyZones
	local bzRev = (type(BZ) == "table" and type(BZ.BucketRev) == "function") and BZ.BucketRev() or 0
	local B = W.Bounty
	local btyFn = (watchBty and type(B) == "table" and type(B.Demand) == "function") and B.Demand or nil
	if btyFn and not origBountyDemand then origBountyDemand = btyFn end
	local btyN, btySum, rawB = 0, 0, nil
	-- Real W.Bounty.Demand fires BOUNTY on every change (don't call it on cache hit: 0 allocations).
	-- If a test stubbed W.Bounty.Demand, read its lightweight table directly to catch in-place stub edits.
	if btyFn and btyFn ~= origBountyDemand then
		local okB, res = pcall(btyFn)
		if okB and type(res) == "table" then
			rawB = res
			for i = 1, #res do
				local e = res[i]
				if type(e) == "table" then
					btyN = btyN + 1
					btySum = btySum + (tonumber(e.riders) or 0) * 13 + (tonumber(e.low) or 0) * 0.01
						+ (tonumber(e.high) or 0) * 0.01 + (tonumber(e.newest) or 0) * 7
						+ (type(e.place) == "string" and #e.place or 0)
				end
			end
		end
	end
	return drvN, drvSum, bzRev, btyN, btySum, btyFn, rawB
end

function DL.PlaceSummary()
	local t = BaseMod.now and BaseMod.now() or 0
	local B = W.Bounty
	local open = amOpen()
	if open ~= summaryOpen then summaryDirty = true end
	if not summaryDirty and summaryCache and (t - summaryAt) < DL.SUMMARY_TTL
		and (not origBountyDemand or (type(B) == "table" and B.Demand == origBountyDemand)) then
		return summaryCache
	end
	local watchBty = watchBountyOn()
	local curBtyFn = (watchBty and type(B) == "table" and type(B.Demand) == "function") and B.Demand or nil
	if curBtyFn and not origBountyDemand then origBountyDemand = curBtyFn end
	local fresh = not summaryDirty and summaryCache and (t - summaryAt) < DL.SUMMARY_TTL
		and watchBty == summaryWatchBty and curBtyFn == summaryBtyFn
	if fresh and (not curBtyFn or curBtyFn == origBountyDemand) then
		return summaryCache
	end
	local drvN, drvSum, bzRev, btyN, btySum, btyFn, rawB
	if fresh then
		drvN, drvSum, bzRev, btyN, btySum, btyFn, rawB = quickSignature(watchBty)
		if drvN == summaryDrvN and drvSum == summaryDrvSum and bzRev == summaryBzRev
			and btyN == summaryBtyN and btySum == summaryBtySum and btyFn == summaryBtyFn then
			return summaryCache
		end
	else
		btyFn = curBtyFn
		local BZ = W.BusyZones
		bzRev = (type(BZ) == "table" and type(BZ.BucketRev) == "function") and BZ.BucketRev() or 0
		drvN, drvSum, btyN, btySum = 0, 0, 0, 0
	end
	if btyFn and rawB == nil then
		rawB = btyFn()
	end

	local byKey, list = {}, {}
	local function getEntry(rawName, onlyListed)
		local place = canonPlace(rawName)
		if not place then return nil end
		local lk = place:lower()
		local e = byKey[lk]
		if not e and type(W.SamePlace) == "function" then
			for _, existing in ipairs(list) do
				if W.SamePlace(existing.place, place) == true then
					e = existing
					byKey[lk] = e
					break
				end
			end
		end
		if not e and not onlyListed then
			e = {
				place = place,
				open = 0,
				busy = 0,
				drivers = 0,
				waiting = 0,
				askedHour = 0,
				bountyRiders = 0,
				bountyLow = nil,
				bountyHigh = nil,
				bountyNewest = nil,
				lo = nil,
				mid = nil,
				hi = nil,
				priceCount = 0,
				status = "open",
				pressure = 0,
				_prices = {},
				_vig = false,
			}
			byKey[lk] = e
			list[#list + 1] = e
		end
		return e
	end

	-- 1. Live Warlock summon drivers (W.drivers)
	local isHidden = W.IsHidden
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and (d.state == "open" or d.state == "busy") and not (isHidden and isHidden(key)) then
			local e = getEntry(d.dest)
			if e then
				if d.state == "open" then
					e.open = e.open + 1
					local p = W.OrderPrice(d) -- (as PriceRange)
					if p > 0 and not mine(key) then
						local to = e._prices
						if d.told then
							e._told = e._told or {}
							to = e._told
						end
						to[#to + 1] = p
					end
				else
					e.busy = e.busy + 1
				end
				e.drivers = e.open + e.busy
				local q = math.max(0, math.floor(tonumber(d.queue) or 0))
				local a = math.max(0, math.floor(tonumber(d.ahead) or 0))
				e.waiting = e.waiting + q + a
				if isVigKey(key) then e._vig = true end
			end
		end
	end

	-- 2. Rolling 60-minute asks (W.BusyZones.HourByPlace)
	local BZ = W.BusyZones
	if type(BZ) == "table" and type(BZ.HourByPlace) == "function" then
		local hourMap = BZ.HourByPlace()
		if type(hourMap) == "table" then
			for place, cnt in pairs(hourMap) do
				local n = tonumber(cnt)
				if n and n >= 1 then
					local e = getEntry(place)
					if e then e.askedHour = e.askedHour + math.floor(n) end
				end
			end
		end
	end

	-- 3. Unserved bounties (W.Bounty.Demand)
	if type(rawB) == "table" then
		for _, b in ipairs(rawB) do
			if type(b) == "table" then
				local riders = tonumber(b.riders)
				if riders and riders >= 1 then
					local e = getEntry(b.place)
					if e then
						e.bountyRiders = e.bountyRiders + math.floor(riders)
						local blo, bhi = tonumber(b.low), tonumber(b.high)
						if blo and (not e.bountyLow or blo < e.bountyLow) then e.bountyLow = blo end
						if bhi and (not e.bountyHigh or bhi > e.bountyHigh) then e.bountyHigh = bhi end
						local bn = tonumber(b.newest)
						if bn and (not e.bountyNewest or bn < e.bountyNewest) then e.bountyNewest = bn end
					end
				end
			end
		end
	end

	-- 4. (2.9.5) Me, while I summon: W.drivers never holds my own character
	local own = not (W.drivers and W.drivers[W.myKey or "?"]) and type(W.DriverBeacon) == "function" and W.DriverBeacon() or nil
	if own and isSummonDriver(own) and (own.state == "open" or own.state == "busy") then
		local e = getEntry(own.dest, true)
		if e then
			e.mine = true
			e[own.state] = e[own.state] + 1
			e.drivers = e.open + e.busy
			e.waiting = e.waiting + math.max(0, math.floor(tonumber(own.queue) or 0)) + math.max(0, math.floor(tonumber(own.ahead) or 0))
		end
	end

	-- Compute per-place price ranges, status tags, and calm demand-to-supply pressure
	for _, e in ipairs(list) do
		local ps = #e._prices == 0 and e._told or e._prices -- (told prices only where nobody is heard first-hand)
		local pn = #ps
		if pn > 0 then
			table.sort(ps)
			local mid = (pn % 2 == 1) and ps[(pn + 1) / 2] or (ps[pn / 2] + ps[pn / 2 + 1]) / 2
			mid = math.floor(mid / 100 + 0.5) * 100
			e.lo, e.mid, e.hi, e.priceCount = ps[1], mid, ps[pn], pn
		end
		if e.drivers == 0 then
			e.status = "nodriver"
		elseif e.waiting >= 3 or (e.busy >= e.open and e.waiting >= 2) or e.askedHour >= 5 then
			e.status = "busy"
		elseif e.drivers - (e.mine and 1 or 0) >= 4 and e.waiting == 0 and e.askedHour < 5 then
			e.status = "crowded"
		else
			e.status = "open"
		end
		local demand = e.waiting * 2 + e.bountyRiders * 2 + e.askedHour * 0.9
		if demand > 0 then
			e.pressure = demand / math.max(1.5, e.drivers)
		else
			e.pressure = -e.drivers * 0.01
		end
	end

	local huge = math.huge
	table.sort(list, function(a, b)
		if math.abs(a.pressure - b.pressure) > 1e-6 then return a.pressure > b.pressure end
		local da, db = a.waiting + a.bountyRiders, b.waiting + b.bountyRiders
		if da ~= db then return da > db end
		local na, nb = a.bountyNewest or huge, b.bountyNewest or huge
		if na ~= nb then return na < nb end
		if a._vig ~= b._vig then return a._vig end
		if a.drivers ~= b.drivers then return a.drivers < b.drivers end
		return a.place < b.place
	end)

	-- Strip internal scratch fields before exposing
	for _, e in ipairs(list) do
		e._prices, e._told = nil, nil
		e._vig = nil
	end

	summaryCache = list
	summaryAt = t
	summaryDirty = false
	summaryOpen = open
	summaryDrvN, summaryDrvSum, summaryBzRev = drvN, drvSum, bzRev
	summaryBtyN, summaryBtySum, summaryBtyFn, summaryWatchBty = btyN, btySum, btyFn, watchBty
	return list
end

-- Up to 3 { place, count }: places where 2 or more different drivers were heard in the last 48 hours,
-- most first (then by name). From this PC's own seenDrivers: drivers who opted out of the starter list
-- (field 16 "0"), drivers of another ruleset, hidden drivers and entries without a known place are not counted. No names, no times.
function DL.RecentPlaces(at)
	at = num(at) or num(call(time)) or 0
	local counts = {}
	for key, s in pairs(BaseMod.seenList()) do
		if type(s) == "table" and W.SeenHere(s) and not s.unlisted and type(s.place) == "string" and s.place ~= "" then
			local when = num(s.at)
			if when and at - when <= DL.RECENT_SECS and when <= at + 86400 and not W.IsHidden(key) then
				counts[s.place] = (counts[s.place] or 0) + 1
			end
		end
	end
	local out = {}
	for place, n in pairs(counts) do
		if n >= DL.RECENT_MIN then out[#out + 1] = { place = place, count = n } end
	end
	table.sort(out, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.place < b.place
	end)
	while #out > DL.RECENT_PLACES do out[#out] = nil end
	return out
end

-- Up to 3 { place, count, ago }: places where 1 or more different drivers were heard in the last 24 hours,
-- most recently seen first (then more drivers, then by name). From this PC's own seenDrivers: drivers of
-- another ruleset, unlisted, hidden and entries without a known place are not counted. No driver names.
function DL.SeenToday(at)
	at = num(at) or num(call(time)) or 0
	local byPlace = {}
	for key, s in pairs(BaseMod.seenList()) do
		if type(s) == "table" and W.SeenHere(s) and not s.unlisted and type(s.place) == "string" and s.place ~= "" then
			local when = num(s.at)
			if when and at - when <= DL.SEEN_TODAY_SECS and when <= at + 86400 and not W.IsHidden(key) then
				local info = byPlace[s.place]
				if not info then
					byPlace[s.place] = { count = 1, lastAt = when }
				else
					info.count = info.count + 1
					if when > info.lastAt then info.lastAt = when end
				end
			end
		end
	end
	local out = {}
	for place, info in pairs(byPlace) do
		if info.count >= DL.SEEN_TODAY_MIN then
			out[#out + 1] = { place = place, count = info.count, ago = math.max(0, at - info.lastAt), _at = info.lastAt }
		end
	end
	table.sort(out, function(a, b)
		if a._at ~= b._at then return a._at > b._at end
		if a.count ~= b.count then return a.count > b.count end
		return a.place < b.place
	end)
	while #out > DL.SEEN_TODAY_PLACES do out[#out] = nil end
	for _, e in ipairs(out) do e._at = nil end
	return out
end

BeaconsMod.noteWire = DL.NoteWire
BeaconsMod.noteHeard = DL.Heard
Mod.NOTE_MAX = DL.NOTE_MAX
