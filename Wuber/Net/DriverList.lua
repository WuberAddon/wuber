-- Module: Net.DriverList
-- Purpose: the data side of the rider's driver list: the driver's note (D field 23, opt-in), the rider's
--   sorted and filtered roster (price, ready now, best, free only), the open drivers' prices for the driver's price
--   sheet (PriceRange, 2.6.0) and the per-place counts of drivers seen in
--   the last 48 hours (from this PC's own seenDrivers; nothing is sent or asked for).
-- API: W.DriverList, W.DriverList.NOTE_MAX, W.DriverList.CleanNote, W.DriverList.Note, W.DriverList.NoteWire,
--   W.DriverList.Full, W.DriverList.Heard, W.DriverList.Sorted, W.DriverList.FreeOnly, W.DriverList.OpenFor,
--   W.DriverList.RecentPlaces, W.DriverList.SeenToday, W.DriverList.PriceRange, W.DriverList.AtFlightMaster (2.7.0)
-- Internals: readyRank, crewFull, bestBefore, noteOf, mine; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard
--   (field 23 of a heard D)
-- Uses: Net.Base, Net.Beacons
-- Later: UI.Rider.ListBar (Build B), Settings (Build C)
-- Events: listens (none); fires (none)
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
}
W.DriverList = DL

local LINKS = { "www", "http", "%.com", "%.net", "%.org", "%.gg", "%.io", "discord" }

-- The cleaned note and nil, or nil and why it was refused ("empty" is nil, nil: no note). why: "codes" (a colour
-- code, link or texture), "link", or the reason W.SentenceSpam gives.
function DL.CleanNote(text)
	local raw = W.Plain(text)
	if type(raw) ~= "string" then return nil, nil end
	if raw:find("|", 1, true) then return nil, "codes" end
	local low = raw:lower()
	for _, p in ipairs(LINKS) do
		if low:find(p) then return nil, "link" end
	end
	local why = W.SentenceSpam and W.SentenceSpam(raw, true)
	if why then return nil, why end
	local s = raw:gsub("[^%w '%-,%.!%?:%(%)]", "")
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

-- "Best" (2.6.0): VIG first, then ready now (open, then busy, then paused), a complete crew, the shorter queue, the shorter usual
-- summon (D field 21; none known goes after every known one), the lower price, more confirmed summons (D field 22),
-- then the founder, name and key as everywhere. Only fields the rider's client already heard and cleaned.
local function bestBefore(a, b)
	local ga, gb = isVigKey(a.key), isVigKey(b.key)
	if ga ~= gb then return ga end
	local ra, rb = readyRank(a), readyRank(b)
	if ra ~= rb then return ra < rb end
	local wa, wb = a.wuberHour == true, b.wuberHour == true
	if wa ~= wb then return wa end
	local aa, ab = a.ahead or 0, b.ahead or 0
	if ra == 0 and aa ~= ab then return aa < ab end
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
	local pa, pb = a.price or 0, b.price or 0
	if pa ~= pb then return pa < pb end
	local va, vb = tonumber(a.rank) or 0, tonumber(b.rank) or 0
	if va ~= vb then return va > vb end
	local ca, cb = a.creator == true, b.creator == true
	if ca ~= cb then return ca end
	local na, nb = tostring(a.name):lower(), tostring(b.name):lower()
	if na ~= nb then return na < nb end
	return tostring(a.key) < tostring(b.key)
end

-- The drivers in the order asked: "price" (W.DriversSorted as it is), "ready" (open, then busy by
-- queue, then paused; price, founder, name, key break ties) or "best" (bestBefore above). filter: nil, a function(d) -> boolean, or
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
		table.sort(list, bestBefore)
	end
	return list
end

-- Open drivers for `place` at or under `maxCopper` (optional), favourites first (`W.IsFav`), then "best".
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

-- (2.6.0) What open drivers ask now, for the driver's price sheet: lowest, middle (the median; with an even count
-- the mean of the two middle prices, to whole silver), highest and how many, or nil when no other open driver is
-- heard. From W.drivers as heard (open drivers only, hidden drivers are not in it; this character and its crew left
-- out). Nothing is sent or asked for: a hint only, the driver's price stays the driver's own.
function DL.PriceRange()
	local prices = {}
	for key, d in pairs(W.drivers or {}) do
		local p = type(d) == "table" and d.state == "open" and tonumber(d.price) or nil
		if p and p > 0 and not mine(key) then prices[#prices + 1] = p end
	end
	local n = #prices
	if n == 0 then return nil end
	table.sort(prices)
	local mid = (n % 2 == 1) and prices[(n + 1) / 2] or (prices[n / 2] + prices[n / 2 + 1]) / 2
	mid = math.floor(mid / 100 + 0.5) * 100
	return prices[1], mid, prices[n], n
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
