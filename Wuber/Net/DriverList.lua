-- Module: Net.DriverList
-- Purpose: the data side of the rider's driver list: the driver's note (D field 23, opt-in), the rider's
--   sorted and filtered roster (price, ready now, best, free only), the open drivers' prices for the driver's price
--   sheet (PriceRange, 2.6.0) and the per-place counts of drivers seen in
--   the last 48 hours (from this PC's own seenDrivers; nothing is sent or asked for).
-- API: W.DriverList, W.DriverList.NOTE_MAX, W.DriverList.CleanNote, W.DriverList.Note, W.DriverList.NoteWire,
--   W.DriverList.Full, W.DriverList.Heard, W.DriverList.Sorted, W.DriverList.FreeOnly, W.DriverList.OpenFor,
--   W.DriverList.RecentPlaces, W.DriverList.SeenToday, W.DriverList.PriceRange, W.DriverList.PlaceSummary, W.DriverList.AtFlightMaster (2.7.0),
--   W.DriverList.PlaceGroups, W.DriverList.MANY_THRESHOLD, W.DriverList.Quiet, W.DriverList.QuietLast, W.DriverList.QUIET_MIN_OPEN (3.0.0)
-- Internals: readyRank, crewFull, bestBefore, quietKeys, refreshQuiet, heardOf, noteOf, mine, isSummonDriver, canonPlace, median; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard
--   (field 23 of a heard D)
-- Uses: Net.Base, Net.Beacons
-- Later: UI.Rider.ListBar (Build B), Settings (Build C), Net.BusyZones (HourByPlace), Net.Bounty (Demand)
-- Events: listens DRIVERS, BUSYZONES, BOUNTY, SETTINGS, WUBER_HOUR_CHANGED; fires (none)
-- Standalone: no
-- Test: tests/driverlist/a_roster_test.lua, tests/net/quiet_price_test.lua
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
	MANY_THRESHOLD = 21, -- (3.0.0) this many drivers at one place: the rider's list shows places first (PlaceGroups), not drivers
	QUIET_MIN_OPEN = 4,  -- (3.0.0) from this many open drivers at a place on, a fare under half of the usual one there is quiet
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
	return DL.Note()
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

-- Free to take a rider now: open, nobody waiting, seats left (seats unknown, nil, counts as room: only a driver's own 0 is full).
function DL.FreeOnly(d)
	if type(d) ~= "table" then return false end
	if d.state ~= "open" then return false end
	if (d.queue or 0) > 0 then return false end
	if (d.ahead or 0) > 0 then return false end
	if d.seats == 0 then return false end
	return true
end

local function readyRank(d)
	if d.state == "open" then return 0 end
	if d.state == "busy" then return 1 end
	return 2
end

-- The crew in the driver's group is complete (D field 8 "team" is 3: the Warlock and two clickers), so the rider
-- brings nobody to click.
local function crewFull(d)
	return (tonumber(d.team) or 1) >= 3
end

local function isVigKey(key)
	return type(W.IsVig) == "function" and key ~= nil and W.IsVig(key) == true
end

-- (3.0.0) The drivers whose fare is very low now ([key] = true): filled by refreshQuiet below, read here at every comparison.
local quietKeys = {}

-- "Best" (2.6.0): VIG first, then ready now (open, then busy, then paused), a complete crew, the shorter queue, the shorter usual
-- summon (D field 21; none known goes after every known one), more confirmed summons (D field 22), the founder, and only then
-- (3.0.0) the lower price; name and key as everywhere. A very low fare (DL.Quiet) goes last among those as ready as it is and
-- leads nothing, VIG or not. Only fields the rider's client already heard and cleaned. Call refreshQuiet before a sort by it.
-- The first four of them are one number (VIG, ready, quiet, WUBER HOUR, in that order; the smaller leads): a sort works it out once
-- for each driver (sortBest) and not again at every comparison.
local function leadOf(d)
	local low = quietKeys[d.key] == true
	return ((not low and isVigKey(d.key)) and 0 or 12) + readyRank(d) * 4 + (low and 2 or 0) + (d.wuberHour == true and 0 or 1)
end
local leads = {} -- driver -> its number, while a sort runs
local function bestBefore(a, b)
	local la, lb = leads[a] or leadOf(a), leads[b] or leadOf(b)
	if la ~= lb then return la < lb end
	local aa, ab = a.ahead or 0, b.ahead or 0
	if aa ~= ab and readyRank(a) == 0 then return aa < ab end
	local fa, fb = crewFull(a), crewFull(b)
	if fa ~= fb then return fa end
	local qa, qb = a.queue or 0, b.queue or 0
	if qa ~= qb then return qa < qb end
	local ua, ub = tonumber(a.avgSummon), tonumber(b.avgSummon)
	if ua ~= ub then
		if not ua then return false end
		if not ub then return true end
		return ua < ub
	end
	local va, vb = tonumber(a.rank) or 0, tonumber(b.rank) or 0
	if va ~= vb then return va > vb end
	local ca, cb = a.creator == true, b.creator == true
	if ca ~= cb then return ca end
	local pa, pb = a.price or 0, b.price or 0
	if pa ~= pb then return pa < pb end
	local na, nb = tostring(a.name):lower(), tostring(b.name):lower()
	if na ~= nb then return na < nb end
	return tostring(a.key) < tostring(b.key)
end

local function sortBest(list)
	for _, d in ipairs(list) do leads[d] = leadOf(d) end
	local good, why = pcall(table.sort, list, bestBefore)
	for _, d in ipairs(list) do leads[d] = nil end
	if not good then error(why, 0) end
end

-- Warlock summon drivers only (excludes any Mage / Wuber Eats / raid beacon if ever present).
local function isSummonDriver(d)
	if type(d) ~= "table" then return false end
	if d.eats == true or d.isEats == true or d.kind == "eats" or d.service == "eats" or d.mode == "raid" then return false end
	if type(d.class) == "string" and d.class:upper() == "MAGE" then return false end
	return true
end

-- The middle of n sorted prices (with an even count the mean of the two middle ones), to whole silver.
local function median(prices, n)
	local mid = (n % 2 == 1) and prices[(n + 1) / 2] or (prices[n / 2] + prices[n / 2 + 1]) / 2
	return math.floor(mid / 100 + 0.5) * 100
end

-- (3.0.0) Very low fares are quiet: nobody has to race to the bottom to be seen. The fare itself is never changed or hidden, and
-- the driver can be booked as ever; they only lead nothing (bestBefore) and the screens draw a plain row (DL.Quiet). Very low is
--   under W.MIN_PRICE, the lowest fare Wuber lets a driver set (an older Wuber lets them ask 50s), or
--   under half of the usual fare at that place (the median of the open drivers there, this one too) with QUIET_MIN_OPEN or more open.
-- Never: a driver in WUBER HOUR, the rider's favourite, a guild ride on the house, or a place with no other open driver.
-- One pass over W.drivers answers for every row; the tables are kept, so asking makes no garbage.
local quietState = { dirty = true, at = nil, places = {}, placeKeys = {}, placeN = 0 }
local PLACES_KEPT = 200 -- (place names come over the network: the kept ones are thrown away at this many)

-- The place a booking means by this text (DL.PlaceGroups groups by the same rule).
local function quietPlace(dest)
	if type(dest) ~= "string" or dest == "" then dest = "Unknown" end
	local key = quietState.placeKeys[dest]
	if key then return key end
	local known = W.ExactPlace(dest)
	key = W.NormPlace(known and known.name or dest)
	if key == "" then key = dest end
	quietState.placeKeys[dest], quietState.placeN = key, quietState.placeN + 1
	return key
end

-- Whether the rider has this driver in the list at all (as W.DriversSorted) and it summons.
local function listed(key, d, ours)
	if not isSummonDriver(d) or key == W.myKey then return false end
	local theirs = d.ruleset
	if ours and theirs and theirs ~= "" and theirs ~= ours then return false end
	return not (W.IsHidden and W.IsHidden(key))
end

-- Whether this driver counts for the usual fare and the number at their place: open, and heard by this client. Hearsay (a told row)
-- counts for nothing, or one liar with three made-up fares could make honest drivers quiet; the row itself can be quiet.
local function counts(d)
	if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
	return d.state == "open"
end

local function veryLow(key, d, place)
	local price = num(d.price)
	if not price or price <= 0 or d.wuberHour == true or not place then return false end
	if price >= W.MIN_PRICE and not (place.usual and price * 2 < place.usual) then return false end
	if place.open - (counts(d) and 1 or 0) < 1 then return false end
	if W.IsFav and W.IsFav(key) then return false end
	return not (W.GuildRideWith and W.GuildRideWith(d))
end

-- Works out who is quiet now. force: also within the same moment (the drivers may have changed without an event yet).
local function refreshQuiet(force)
	local t = BaseMod.now and BaseMod.now() or 0
	if not force and not quietState.dirty and quietState.at == t then return end
	quietState.dirty, quietState.at = false, t
	for key in pairs(quietKeys) do quietKeys[key] = nil end
	if quietState.placeN >= PLACES_KEPT then quietState.places, quietState.placeKeys, quietState.placeN = {}, {}, 0 end
	for _, place in pairs(quietState.places) do place.open, place.usual = 0, nil end
	local ours = type(W.Ruleset) == "function" and W.Ruleset() or nil
	if ours == "" then ours = nil end
	for key, d in pairs(W.drivers or {}) do
		if listed(key, d, ours) and counts(d) then
			local at = quietPlace(d.dest)
			local place = quietState.places[at]
			if not place then
				place = { open = 0, prices = {} }
				quietState.places[at] = place
			end
			place.open = place.open + 1
			place.prices[place.open] = num(d.price) or 0
		end
	end
	for at, place in pairs(quietState.places) do
		if place.open >= DL.QUIET_MIN_OPEN and at ~= "unknown" then -- (drivers of no known place are not at one place)
			for i = #place.prices, place.open + 1, -1 do place.prices[i] = nil end
			table.sort(place.prices)
			place.usual = median(place.prices, place.open)
		end
	end
	for key, d in pairs(W.drivers or {}) do
		if listed(key, d, ours) and veryLow(key, d, quietState.places[quietPlace(d.dest)]) then quietKeys[key] = true end
	end
end

-- Whether this driver's fare is very low now, so that they are shown quietly: a shorter plain row, no card, never picked for a
-- headline, a suggestion or the island. d: an entry of W.drivers, a screen's row of one (row.raw), or a driver's key. A lookup:
-- ask it for every row, in the page's [data] part.
function DL.Quiet(d)
	local key = d
	if type(d) == "table" then key = d.key or (type(d.raw) == "table" and d.raw.key) or nil end
	if key == nil then return false end
	refreshQuiet()
	return quietKeys[key] == true
end

-- A list with the quiet drivers behind the others, both in the order given. An entry is a driver, or a table with one as .d.
function DL.QuietLast(list)
	refreshQuiet(true)
	local out, low = {}, nil
	for _, e in ipairs(list) do
		local d = type(e.d) == "table" and e.d or e
		if quietKeys[d.key] then
			low = low or {}
			low[#low + 1] = e
		else
			out[#out + 1] = e
		end
	end
	for _, e in ipairs(low or {}) do out[#out + 1] = e end
	return out
end

-- The drivers in the order asked: "price" (W.DriversSorted as it is), "ready" (open, then busy by
-- queue, then paused; price, founder, name, key break ties) or "best" (bestBefore above). The first two are what the player asked
-- to sort by: a very low fare stands where it belongs. filter: nil, a function(d) -> boolean, or
-- { free = true, match = function(d) }. Returns a new list of the driver tables (read only).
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
	if order == "ready" then
		table.sort(list, function(a, b)
			local ga, gb = isVigKey(a.key), isVigKey(b.key)
			if ga ~= gb then return ga end
			local ra, rb = readyRank(a), readyRank(b)
			if ra ~= rb then return ra < rb end
			local wa, wb = a.wuberHour == true, b.wuberHour == true
			if wa ~= wb then return wa end
			if ra == 0 and (a.ahead or 0) ~= (b.ahead or 0) then return (a.ahead or 0) < (b.ahead or 0) end
			if ra == 1 and (a.queue or 0) ~= (b.queue or 0) then return (a.queue or 0) < (b.queue or 0) end
			local pa, pb = a.price or 0, b.price or 0
			if pa ~= pb then return pa < pb end
			local ca, cb = a.creator == true, b.creator == true
			if ca ~= cb then return ca end
			local na, nb = tostring(a.name):lower(), tostring(b.name):lower()
			if na ~= nb then return na < nb end
			return tostring(a.key) < tostring(b.key)
		end)
	elseif order == "best" then
		refreshQuiet(true)
		sortBest(list)
	end
	return list
end

-- Open drivers for `place` at or under `maxCopper` (optional), favourites first (`W.IsFav`), then "best" (very low fares last).
-- Excludes self, hidden drivers (`W.DriversSorted` already drops them), and drivers when the rider is in another group.
-- busyToo: busy drivers stay in (a booking already under way: a busy driver takes new riders into her line).
function DL.OpenFor(place, maxCopper, busyToo)
	place = W.Str(place)
	if not place or place == "" then return {} end
	local cap = maxCopper ~= nil and num(maxCopper) or nil
	local inOtherGroup = W.InGroup and W.InGroup()
	local list = DL.Sorted("best", function(d)
		if type(d) ~= "table" or not (d.state == "open" or (busyToo and d.state == "busy")) then return false end
		if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
		if not d.dest or not W.SamePlace(d.dest, place) then return false end
		if d.key == W.myKey then return false end
		if W.IsHidden and W.IsHidden(d.key) then return false end
		if inOtherGroup and not (W.InGroupWith and W.InGroupWith(d.key)) then return false end
		if cap and (num(d.price) or 0) > cap then return false end
		return true
	end)
	local favs, rest = {}, {}
	for _, d in ipairs(list) do
		if W.IsFav and W.IsFav(d.key) then
			favs[#favs + 1] = d
		else
			rest[#rest + 1] = d
		end
	end
	for _, d in ipairs(rest) do favs[#favs + 1] = d end
	return favs
end

-- (2.7.0) Open drivers at or near one flight master (a W.TAXI.nodes id): the lookup of the flight map page. Reads only,
-- sends nothing. Returns { at = { drivers }, near = { { d = driver, yards = n }, ... } } or nil (an id W.TAXI does not
-- have, or a flight master of the other faction: never listed). at: drivers whose destination is that flight master's
-- town (W.FlightMasterPlace; DL.OpenFor's rules and order: favourites first, then best), then drivers whose beacon
-- position is within AT_YARDS of it. near: the other open drivers whose position, or whose destination's position, is
-- within NEAR_YARDS on the same continent, nearest first. In both a very low fare goes last. Summon drivers only (W.drivers: no Mage portals); maxCopper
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
	out.at, out.near = DL.QuietLast(out.at), DL.QuietLast(near)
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
-- only, hidden drivers left out; this character and its crew left out). Nothing is sent or asked for.
-- (3.0.0) Very low fares (DL.Quiet) are not in the numbers, nor in how many: no driver is asked to go under them. Where every
-- fare is very low the numbers are of all of them.
local function openPrices(want)
	local prices, low = {}, {}
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and d.state == "open" and not mine(key) and not (W.IsHidden and W.IsHidden(key)) then
			local p = tonumber(d.price)
			if p and p > 0 then
				if not want or (d.dest and type(W.SamePlace) == "function" and W.SamePlace(d.dest, want) == true) then
					local list = quietKeys[key] and low or prices
					list[#list + 1] = p
				end
			end
		end
	end
	return #prices > 0 and prices or low
end
function DL.PriceRange(place)
	local want = W.Str(place)
	if want == "" or want == "Unknown" then want = nil end
	refreshQuiet(true)
	-- (it only reads the driver's settings, for each driver heard: they are looked up once for it, DR.CharOnce)
	local once = type(W.Drive) == "table" and W.Drive.CharOnce
	local prices = type(once) == "function" and once(openPrices, want) or openPrices(want)
	local n = #prices
	if n == 0 then return nil end
	table.sort(prices)
	return prices[1], median(prices, n), prices[n], n
end

-- (2.9.2) Unified calm per-place board combining live Warlock summon drivers (W.drivers), rolling 60-min asks
-- (W.BusyZones.HourByPlace), and unserved bounties (W.Bounty.Demand). Memoized with dirty flag + SUMMARY_TTL (0
-- idle allocations). No player names or keys anywhere in the output.
-- (2.9.5) My own beacon counts as one driver at a place on the board (its row says mine = true): it never adds a row by
-- itself, is never in the prices (other drivers' only) and never makes a place "crowded".
-- (3.0.0) lo, mid, hi and priceCount leave very low fares out, as PriceRange does.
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
	summaryDirty, quietState.dirty = true, true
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
for _, ev in ipairs({ "DRIVERS", "BOUNTY", "SETTINGS", "WUBER_HOUR_CHANGED" }) do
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
			local pr = tonumber(d.price) or 0
			local q = tonumber(d.queue) or 0
			local a = tonumber(d.ahead) or 0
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
	refreshQuiet(true)
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and (d.state == "open" or d.state == "busy") and not (isHidden and isHidden(key)) then
			local e = getEntry(d.dest)
			if e then
				if d.state == "open" then
					e.open = e.open + 1
					local p = tonumber(d.price)
					if p and p > 0 and not mine(key) then
						local kind = quietKeys[key] and "_low" or "_prices"
						if not e[kind] then e[kind] = {} end
						e[kind][#e[kind] + 1] = p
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
		local ps = e._prices[1] and e._prices or e._low or e._prices
		local pn = #ps
		if pn > 0 then
			table.sort(ps)
			e.lo, e.mid, e.hi, e.priceCount = ps[1], median(ps, pn), ps[pn], pn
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
		e._prices, e._low = nil, nil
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

-- What this client heard of a driver, behind a row of the screens (UI.Drivers keeps it as row.raw; the row itself lacks what the
-- order "best" goes by, how many are ahead for one); an entry of W.drivers is that itself.
local function heardOf(d)
	return type(d.raw) == "table" and d.raw or d
end

-- (3.0.0) The drivers of a list (W.drivers entries, or the screens' own rows of them) gathered by place, for a long list. Every
-- driver is in one group. Two spellings are one place exactly when a booking says so (W.SamePlace), so a place opened from its
-- group lists the drivers it counted. Returns a new list of
--   { place, drivers = { as given, in that order }, count, openCount, wuberHour (an open driver has it),
--     minPrice = the lowest fare (of the open drivers; of all, when none is open; nil: none to show), always a driver's own fare,
--       never a very low one (DL.Quiet): where every open driver asks very little there is none, and the row says no fare,
--     quietCount = how many of the drivers are quiet,
--     fastest = the driver first in the order "best" among the open (none open: the first given), fastestSec = that driver's usual summon or nil }
-- in this order: somebody open, WUBER HOUR, more open drivers, the lower fare, the name.
-- fastest is for the words of a row. Whom a request for a place asks is OpenFor's to say: it knows favourites, the limit, the
-- rider's own group and which drivers are only hearsay.
function DL.PlaceGroups(list)
	local byKey, groups = {}, {}
	if type(list) ~= "table" then return groups end
	refreshQuiet(true)
	for _, given in ipairs(list) do
		if type(given) == "table" then
			local d = heardOf(given)
			local place = type(d.dest) == "string" and d.dest ~= "" and d.dest or "Unknown"
			local known = W.ExactPlace(place)
			if known then place = known.name end
			local key = W.NormPlace(place)
			if key == "" then key = place end -- (a name with no plain letter in it)
			local g = byKey[key]
			if not g then
				g = { place = place, drivers = {}, count = 0, openCount = 0, quietCount = 0, wuberHour = false }
				byKey[key] = g
				groups[#groups + 1] = g
			end
			g.count = g.count + 1
			g.drivers[g.count] = given
			if d.state == "open" then
				g.openCount = g.openCount + 1
				if d.wuberHour == true then g.wuberHour = true end
				if not g.fastest or bestBefore(d, heardOf(g.fastest)) then g.fastest = given end
			end
		end
	end
	for _, g in ipairs(groups) do
		for _, given in ipairs(g.drivers) do
			local d = heardOf(given)
			local price = num(d.price)
			if quietKeys[d.key] then
				g.quietCount = g.quietCount + 1
			elseif price and price > 0 and (d.state == "open" or g.openCount == 0) and not (g.minPrice and g.minPrice <= price) then g.minPrice = price end
		end
		g.fastest = g.fastest or g.drivers[1]
		g.fastestSec = num(heardOf(g.fastest).avgSummon)
	end
	table.sort(groups, function(a, b)
		local oa, ob = a.openCount > 0, b.openCount > 0
		if oa ~= ob then return oa end
		if a.wuberHour ~= b.wuberHour then return a.wuberHour end
		if a.openCount ~= b.openCount then return a.openCount > b.openCount end
		local pa, pb = a.minPrice or math.huge, b.minPrice or math.huge
		if pa ~= pb then return pa < pb end
		local na, nb = a.place:lower(), b.place:lower()
		if na ~= nb then return na < nb end
		return a.place < b.place
	end)
	return groups
end

BeaconsMod.noteWire = DL.NoteWire
BeaconsMod.noteHeard = DL.Heard
Mod.NOTE_MAX = DL.NOTE_MAX
