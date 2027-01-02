-- Module: Net.DriverList
-- Purpose: the data side of the rider's driver list: the driver's note (D field 23, opt-in), the rider's
--   sorted and filtered roster (price, ready now, best, offer, free only), the open drivers' prices for the driver's price
--   sheet (PriceRange, 2.6.0) and the per-place counts of drivers seen in
--   the last 48 hours (from this PC's own seenDrivers; nothing is sent or asked for).
-- API: W.DriverList, W.DriverList.NOTE_MAX, W.DriverList.CleanNote, W.DriverList.Note, W.DriverList.NoteWire,
--   W.DriverList.Full, W.DriverList.Heard, W.DriverList.Sorted, W.DriverList.FreeOnly, W.DriverList.OpenFor,
--   W.DriverList.RecentPlaces, W.DriverList.SeenToday, W.DriverList.PriceRange, W.DriverList.PlaceSummary, W.DriverList.AtFlightMaster (2.7.0),
--   W.DriverList.PlaceGroups, W.DriverList.MANY_THRESHOLD, W.DriverList.Quiet, W.DriverList.QuietLast,
--   W.DriverList.Needs, W.DriverList.Lacks, W.DriverList.WithinPurse, W.DriverList.CloseTo (3.0.0),
--   W.DriverList.GROUP, W.DriverList.OneGroup, W.DriverList.SAME_TURN, W.DriverList.OpenNow (4.2.1: the turns of the drivers at a place)
-- Internals: Mod.groupHeard, Mod.groupReset, turnOf, inGroup, oneGroups, together, ownWord, takesTurns (4.2.1), waiting (2.9.11), readyRank, look, apart, steps, closeTo, shareCloseFares, tieBefore, bestBefore, quietKeys, lowKeys, refreshQuiet, fareKind, countedFares, heardOf, noteOf, mine, isSummonDriver, canonPlace, median; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard
--   (field 23 of a heard D)
-- Uses: Net.Base, Net.Beacons
-- Later: Net.Rides (W.LetDown, W.SeenWaiting, W.GroupKeys), Net.Transport (ORDER), UI.Rider.ListBar (Build B), Settings (Build C), Net.BusyZones (HourByPlace), Net.Bounty (Demand)
-- Events: listens On GROUP_ROSTER_UPDATE, On PLAYER_ENTERING_WORLD (4.2.1), DRIVERS, BUSYZONES, BOUNTY, SETTINGS, WUBER_HOUR_CHANGED; fires (none)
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
}
W.DriverList = DL

local LINKS = { "www", "http", "%.com", "%.net", "%.org", "%.gg", "%.io", "discord", "%w%.%a%a" } -- (4.2.1) the last: an address with any ending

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
	if Mod.groupHeard then W.Safe("one group", Mod.groupHeard, d, f) end -- (4.2.1: below, "One group, one turn")
	if Mod.unsaidHeard then W.Safe("riders unsaid", Mod.unsaidHeard, d, f) end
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
-- (4.2.1) Or more than that. Third: how many riders that is altogether. Everything that asks who is free now, or who goes first, asks here.
local unsaid -- (4.2.1, below)
local function waiting(d)
	local n, more = W.SeenWaiting(d.key), unsaid(d.key)
	local ahead, queue = math.max(d.ahead or 0, math.min(1, n)), math.max(d.queue or 0, n - 1)
	if more > 0 then ahead = math.max(ahead, queue + more) end
	return ahead, queue, math.max(ahead, queue, n)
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

-- driver table -> let this player down (W.LetDown), the price "ready" and "best" compare, and the first things
-- "best" goes by as one number: worked out once for each driver (look, below), not at every comparison of a sort
local down, cost, lead, tie = {}, {}, {}, {} -- (tie, 4.2.1: W.TieRank of whom the row takes its turn with)
local even = {} -- (2.9.8, "offer" only) driver table -> counts as the cheapest while asking more: the founder's mark does not go before the others' turn

-- (3.0.0) The drivers whose fare is very low now ([key] = true): filled by refreshQuiet below, read here at every comparison.
-- lowKeys: the same with everybody open counted as another one, riders waiting or not: only for the fares drivers read of each other
-- (fareKind), so that nobody is asked to go under a very low one while the others are full.
local quietKeys, lowKeys = {}, {}

-- (2.9.6) A driver known only from others' tables stands below every open one heard first-hand, in both orders (W.RowStanding).
local function apart(a, b)
	if (a.told == true) == (b.told == true) then return nil end
	return W.RowStanding(a) < W.RowStanding(b)
end

-- (4.2.1) Who takes turns with the free drivers of a place: also a driver with few riders ahead.
DL.SAME_TURN = 2 -- (0: every rider ahead counts, as until 4.2.0; tests)
local function takesTurns(d)
	if d.told or DL.SAME_TURN <= 0 then return DL.FreeOnly(d) end
	local _, _, riders = waiting(d)
	return d.seats ~= 0 and riders <= DL.SAME_TURN and (d.queue or 0) <= (d.ahead or 0)
end

-- The price as "best" compares it (2.9.6; W.OrderPrice: a lowered one settles first). The price is the one thing a driver is held to: it is what the player pays. A
-- complete crew and many summons are shown on the row and decide nothing here; a line of riders does: for who takes no turn with the free ones
-- (takesTurns) each of them makes the driver 15 % dearer (at most 2 ahead, 4 waiting).
local function steps(d)
	if takesTurns(d) then return W.OrderPrice(d) * 100 end
	local ahead, queue = waiting(d)
	return W.OrderPrice(d) * (100 + 15 * math.min(2, ahead) + 15 * math.min(4, queue))
end

-- (4.2.1) driver key -> the key this row takes its turn with (turnOf: itself, or the first of its group): worked out once for a
-- sort (oneGroups, below "One group, one turn")
local turnWith = {}
local leads = {} -- (4.2.1) driver key -> true: whose group it was, of the drivers who share a turn now (oneGroups; inGroup)
local function turnOf(key)
	local to = turnWith[key]
	while to and to ~= key do key, to = to, turnWith[to] end
	return key
end

-- Works out what a sort compares of one driver. lead, the smaller the better: how the driver stands (W.RowStanding: open, then busy,
-- then paused, each heard first-hand before told), (3.0.0) a very low fare after the others, let down after the others, then the
-- ride on the house and WUBER HOUR (W.LeadStanding, 0 to 4). shown: "list", the order of the driver list on the screen.
local function look(d, best, shown)
	if W.LetDown(d.key) or W.Unchecked(d.key) then down[d] = true end -- (2.9.14: or not known yet whether a whisper gets there)
	cost[d], tie[d] = best and steps(d) or W.OrderPrice(d), W.TieRank(turnOf(d.key))
	if best then lead[d] = W.RowStanding(d) * 32 + (quietKeys[d.key] and 16 or 0) + (down[d] and 8 or 0) + W.LeadStanding(d, shown) end
	if best and DL.GoesLast(d.key) then lead[d] = (d.state == "open" and 4 or d.state == "busy" and 6 or 8) * 32 + 31 end
end
local oneGroups -- (4.2.1, below "One group, one turn")
local function lookAt(list, best, shown)
	for d in pairs(cost) do down[d], cost[d], lead[d], even[d], tie[d] = nil, nil, nil, nil, nil end -- (the tables stay: no garbage)
	oneGroups() -- (before look: the tie is that of the driver a row takes its turn with)
	for _, d in ipairs(list) do look(d, best, shown) end
end

-- (2.9.8) Who is OFFERED at a place: fares close to the cheapest (4.2.1: of who takes turns) count as the same fare, so those drivers share the riders
-- evenly (W.TieRank: one rider has the same one first, 4.2.1: until their next ride). Until 2.9.7 a copper less took every rider of the place.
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
DL.CloseTo = closeTo

-- Worked out once for a sort, from the cheapest of those bestBefore compares by price (an open driver of the same standing, lead: a
-- driver only named by others, one who let this player down, one in WUBER HOUR never sets the fare for the rest, nor, 3.0.0, does
-- a very low fare: it is last, and what 50 silver counts as close to must not part two drivers at 1g and 1g 40s). Only an open
-- driver who takes turns (takesTurns) comes in; a full group and a longer line keep the cost steps
-- gives, so stay behind them.
-- (4.2.1) Close is measured from the cheapest of those who take turns. As before, they go before a driver with a line whose fare is close.
local function shareCloseFares(list)
	local low, least, turns, line = {}, {}, {}, {}
	for _, d in ipairs(list) do
		if d.state == "open" then
			local g = lead[d] + (d.wuberHour == true and 256 or 0) + (W.IsFav and W.IsFav(d.key) and 512 or 0)
			if takesTurns(d) then
				local p = W.OrderPrice(d)
				turns[d] = g
				if not low[g] or p < low[g] then low[g], least[g] = p, p end
			else line[d] = g end
		end
	end
	for d, g in pairs(line) do
		local p = W.OrderPrice(d)
		if low[g] and p < least[g] and closeTo(p, low[g]) then least[g] = p end
	end
	for d, g in pairs(turns) do
		local p = W.OrderPrice(d)
		if p > least[g] and (p == low[g] or closeTo(low[g], p)) then cost[d], even[d] = least[g] * 100, true end
	end
end

-- (4.2.1) The order inside one group: whose group it was before the others, and those by a number of their own.
local function inGroup(key) return W.TieRank(key) * 48271 % 2147483647 + (leads[key] and 0 or 2147483647) end

-- Two drivers alike: the founder, then this player's own steady number (W.TieRank; 4.2.1: one number for the drivers of one group).
local function tieBefore(a, b)
	local ca, cb = a.creator == true and not even[a], b.creator == true and not even[b]
	if ca ~= cb then return ca end
	local ta, tb = tie[a], tie[b]
	if ta ~= tb then return ta < tb end
	if a.key ~= b.key then ta, tb = inGroup(a.key), inGroup(b.key) end -- (4.2.1: of one group)
	if ta ~= tb then return ta < tb end
	return tostring(a.key) < tostring(b.key)
end

-- "Best" (2.6.0, 2.9.6): ready now (open, then busy, then paused), (3.0.0) a very low fare (DL.Quiet) after the others as ready
-- as it is, who let this player down after those, (2.9.8) WUBER HOUR (W.LeadStanding;
-- all this is lead), then the lowest price as steps gives it, then
-- tieBefore. It is what a booking asks by itself. Call refreshQuiet and look before a sort by it.
local function bestBefore(a, b)
	if lead[a] ~= lead[b] then return lead[a] < lead[b] end
	if cost[a] ~= cost[b] then return cost[a] < cost[b] end
	return tieBefore(a, b)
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
-- under W.MIN_PRICE, the lowest fare Wuber lets a driver set (an older Wuber lets them ask 50s). From there on a fare is like any
-- other, however much less it is than the fares around it (24 December: "under half of the usual one" was very low too until then).
-- Never: a driver in WUBER HOUR, the rider's favourite, a guild ride on the house, a place where no other driver can take the rider now
-- (DL.FreeOnly: beside one with a line of riders a free driver is no second choice).
-- One pass over W.drivers answers for every row; the tables are kept, so asking makes no garbage.
local quietState = { dirty = true, at = nil, places = {}, placeKeys = {}, placeN = 0, mine = {} }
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

-- How this driver counts as another one at their place: 1 when open, and 1 more when free to take the rider now, both only if heard by
-- this client. Hearsay (a told row) counts for nothing, or one made-up row could make an honest driver quiet; the row itself can be quiet.
local function counts(d)
	if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return 0, 0 end -- rings
	if d.state ~= "open" then return 0, 0 end
	return 1, DL.FreeOnly(d) and 1 or 0
end

-- Whether the fare is very low, and whether that puts the driver behind others who are free now (never the second without the first)
local function veryLow(key, d, place)
	local price = num(d.price)
	if not price or price <= 0 or d.wuberHour == true or not place then return false end
	if price >= W.MIN_PRICE then return false end
	local open, free = counts(d)
	if place.open - open < 1 then return false end
	if W.IsFav and W.IsFav(key) then return false end
	if W.GuildRideWith and W.GuildRideWith(d) then return false end
	return true, place.free - free >= 1
end

-- Works out who is quiet now. force: also within the same moment (the drivers may have changed without an event yet).
local function refreshQuiet(force)
	local t = BaseMod.now and BaseMod.now() or 0
	if not force and not quietState.dirty and quietState.at == t then return end
	quietState.dirty, quietState.at = false, t
	for key in pairs(lowKeys) do quietKeys[key], lowKeys[key] = nil, nil end
	if quietState.placeN >= PLACES_KEPT then quietState.places, quietState.placeKeys, quietState.placeN = {}, {}, 0 end
	for _, place in pairs(quietState.places) do place.open, place.free = 0, 0 end
	local ours = type(W.RulesetSure) == "function" and W.RulesetSure() or nil -- (as W.DriversSorted: never a guess, nor a type others doubt)
	if ours == "" then ours = nil end
	local rows = quietState.mine -- (the drivers this rider has in the list at all: asked once for each)
	for key in pairs(rows) do rows[key] = nil end
	for key, d in pairs(W.drivers or {}) do
		if listed(key, d, ours) then rows[key] = d end
		local open, free = 0, 0
		if rows[key] then open, free = counts(d) end
		if open > 0 then
			local at = quietPlace(d.dest)
			local place = quietState.places[at]
			if not place then
				place = { open = 0, free = 0 }
				quietState.places[at] = place
			end
			place.open, place.free = place.open + open, place.free + free
		end
	end
	for key, d in pairs(rows) do
		local low, behind = veryLow(key, d, quietState.places[quietPlace(d.dest)])
		if low then lowKeys[key], quietKeys[key] = true, behind or nil end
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

-- A list with the quiet drivers behind the others (and DL.GoesLast behind those), each in the order given. An entry is a driver, or a table with one as .d.
function DL.QuietLast(list)
	refreshQuiet(true)
	local out, low, last = {}, nil, nil
	for _, e in ipairs(list) do
		local d = type(e.d) == "table" and e.d or e
		if DL.GoesLast(d.key) then
			last = last or {}
			last[#last + 1] = e
		elseif quietKeys[d.key] then
			low = low or {}
			low[#low + 1] = e
		else
			out[#out + 1] = e
		end
	end
	for _, e in ipairs(low or {}) do out[#out + 1] = e end
	for _, e in ipairs(last or {}) do out[#out + 1] = e end
	return out
end

---------------------------------------------------------------------------
-- (4.2.1) One group, one turn
---------------------------------------------------------------------------
-- The open drivers of one group at one place take one turn among equal and close fares. No row and no fare changes.
DL.GROUP = {
	ON = true,        -- false: every row takes its own turn, as until 4.2.0
	READ_GAP = 5,
	MATE_FOR = 5,
	SAID_KEEP = 660,
	AGAIN = 120,
	AFTER = 3,
	SEEN_KEEP = 86400,
	SEEN_MOST = 60,
	WITHIN = 3,
	TIMES = 3,
	APART = 3,
	TELLS = 600,
	KEEP = 600,
	PAIRS = 60,
}
local GROUP = DL.GROUP
local rosterAt = nil  -- when my group last changed
local matesAt = nil   -- when my group was last read (nil: it changed since)
local mateSince = {}  -- key -> since when they have been in my group at the latest
local mateFrom = {}   -- key -> the number of the server the game gives for them (nil: it does not say)
local leader = nil    -- the key of who leads my group (nil: I do, or the game does not say)
local saidHere = {}   -- key -> { at, place }: said "open" while in my group
-- "a|b" -> two drivers who are one turn for now
local maybe, maybeN = {}, 0

local function pairId(a, b)
	if b < a then a, b = b, a end
	return a .. "|" .. b
end

local function seenTogether(m)
	local db = W.db
	if type(db) ~= "table" then return end
	if type(db.oneGroup) ~= "table" then db.oneGroup = {} end
	local list = db.oneGroup
	list[pairId(m.first, m.second)] = { at = time(), server = W.ServerId(), from = m.from, lead = m.lead }
	local n, oldest, oldestAt = 0, nil, nil
	for id, e in pairs(list) do
		local at = type(e) == "table" and tonumber(e.at) or 0
		n = n + 1
		if not oldestAt or at < oldestAt then oldest, oldestAt = id, at end
	end
	if n > GROUP.SEEN_MOST and oldest then list[oldest] = nil end
end

-- What the game says of somebody in my group (nil: nothing, or nothing that can be read).
local function gameSays(what, unit)
	local fn = rawget(_G, what)
	local fine, v
	if type(fn) == "function" then fine, v = pcall(fn, unit) end
	return fine and W.Plain(v) or nil
end

-- Who is in my group now, each with the time since when (nil: I am in none). Reads their servers and who leads as well.
local function mates(t)
	if not W.InGroup() or type(W.GroupKeys) ~= "function" then
		if next(mateSince) ~= nil then mateSince, saidHere = {}, {} end
		return nil
	end
	if matesAt and t - matesAt < GROUP.READ_GAP then return mateSince end -- (not at every driver heard: it asks the game for forty names)
	matesAt = t
	local keys = W.GroupKeys()
	for key in pairs(mateSince) do
		if not keys[key] then mateSince[key], saidHere[key] = nil, nil end
	end
	for key in pairs(keys) do
		if not mateSince[key] then mateSince[key] = rosterAt or t end
	end
	mateFrom, leader = {}, nil
	for i = 1, 44 do
		local unit = i <= 4 and "party" .. i or "raid" .. (i - 4)
		local key = W.Key(W.UnitName(unit))
		if key and keys[key] then
			mateFrom[key] = tostring(gameSays("UnitGUID", unit)):match("^Player%-(%d+)%-")
			if gameSays("UnitIsGroupLeader", unit) == true then leader = key end
		end
	end
	return mateSince
end

-- (4.2.1) Whether a D is this driver's own word to me: not what others say of them, and not over the community's channel.
local function ownWord(d)
	return type(d) == "table" and type(d.key) == "string" and not d.viaComm and not d.told
end

-- (4.2.1) The number of the server a D names (field 32, the server its sender is from), "" when it names none.
local function serverIn(f)
	local tag = type(f) == "table" and W.Str(f[32]) or nil
	return tag and #tag <= 9 and tag:match("^%u(%d+)$") or ""
end

-- Whether this row is that of the player who was in my group, and not of somebody else with the name (from: key -> the server the game gave for them).
local function rowOfMate(d, from)
	local server = type(from) == "table" and from[d.key] or nil
	return server == nil or server == d.says
end

-- One of two who are one turn for now was heard (d: the row as that D left it; place: where it says "open", nil for anything else). Kept when both are
-- still open beside each other.
local function saidAgain(d, place, t)
	local key = d.key
	for id, m in pairs(maybe) do
		if (m.first == key or m.second == key) and rowOfMate(d, m.from) then
			local other = W.drivers[m.first == key and m.second or m.first]
			local both = place == m.place and other and other.state == "open" and t - m.since <= GROUP.AGAIN
			if both and not other.told and rowOfMate(other, m.from) then
				if m.first == key then
					if not m.again and t - m.since >= GROUP.MATE_FOR then m.again = t end
				elseif m.again and t - m.again >= GROUP.AFTER then
					seenTogether(m)
					both = false -- (kept: done here)
				end
			end
			if not both then maybe[id], maybeN = nil, maybeN - 1 end
		end
	end
end

-- Every D that takes a row, from DL.Heard (d is the row as that D left it, f its fields). The row keeps the server it names (d.says).
function Mod.groupHeard(d, f)
	if type(d) ~= "table" then return end
	d.says = serverIn(f)
	if not GROUP.ON or not ownWord(d) then return end
	local key, t = d.key, BaseMod.now()
	if maybeN > 0 then saidAgain(d, d.state == "open" and quietPlace(d.dest) or nil, t) end
	local since = mates(t)
	since = since and since[key]
	if since and not rowOfMate(d, mateFrom) then return end -- (somebody else of that name)
	if not since or d.state ~= "open" then
		saidHere[key] = nil
		return
	end
	if t - since < GROUP.MATE_FOR then return end
	local place = quietPlace(d.dest)
	local s = saidHere[key]
	if not s then
		s = {}
		saidHere[key] = s
	end
	s.at, s.place = t, place
	for other, o in pairs(saidHere) do
		if other ~= key then
			local row, id = W.drivers[other], pairId(key, other)
			if t - o.at > GROUP.SAID_KEEP then
				saidHere[other] = nil
			elseif o.place == place and row and row.state == "open" and not row.told and not maybe[id] and maybeN < GROUP.PAIRS then
				-- whose group it is: of the driver I have booked, otherwise of who leads it
				local by = (leader == key or leader == other) and leader or type(W.ride) == "table" and W.ride.driverKey or nil
				local from = { [key] = mateFrom[key], [other] = mateFrom[other] }
				maybe[id] = { first = other, second = key, since = t, place = place, from = from, lead = from[by or ""] and from[key] and from[other] and by or nil }
				maybeN = maybeN + 1
			end
		end
	end
end

-- Puts two drivers (their keys) together for this sort, if both are open at one place now and their rows are those of the two players (from: rowOfMate; nil:
-- nothing was noted). Returns whether they are.
local oneVoice
local function together(a, b, from, lead)
	local da, db = W.drivers[a], W.drivers[b]
	if not (da and db) or da.state ~= "open" or db.state ~= "open" or da.told or db.told or not (oneVoice(a) and oneVoice(b)) then return false end
	if quietPlace(da.dest) ~= quietPlace(db.dest) or not (rowOfMate(da, from) and rowOfMate(db, from)) then return false end
	if lead then -- (the turn stays where the one whose group it was stands)
		local guest, to = lead == a and b or a, lead
		while to and to ~= guest do to = turnWith[to] end
		if not to then turnWith[guest] = lead end
		return true
	end
	a, b = turnOf(a), turnOf(b)
	if b < a then a, b = b, a end
	if a ~= b then turnWith[b] = a end
	return true
end

-- Works out who takes a turn with whom (turnWith), before a sort.
local rowsOfOneGroup -- (4.2.1, below)
function oneGroups()
	if next(turnWith) ~= nil then turnWith = {} end
	if next(leads) ~= nil then leads = {} end
	if not GROUP.ON then return end
	local saved = type(W.db) == "table" and W.db.oneGroup
	if type(saved) == "table" and next(saved) ~= nil then
		local wall, server = time(), W.ServerId()
		local last = {} -- who sat in somebody's group -> the last such pair
		for id, e in pairs(saved) do
			local a, b
			if type(id) == "string" then a, b = id:match("^(.-)|(.+)$") end
			if not a or type(e) ~= "table" or math.abs(wall - (tonumber(e.at) or 0)) > GROUP.SEEN_KEEP then saved[id] = nil
			elseif e.server ~= server then -- (another server's)
			elseif e.lead == a or e.lead == b then
				local guest = e.lead == a and b or a
				local o = last[guest]
				local at, was = tonumber(e.at), o and tonumber(o.at)
				if not o or at > was or at == was and e.lead < o.lead then last[guest] = e end
			else together(a, b, e.from) end
		end
		local under = {} -- who stands there now -> under whom
		for guest, e in pairs(last) do
			if together(guest, e.lead, e.from, e.lead) then under[guest] = e.lead end
		end
		for _, key in pairs(under) do leads[key] = not under[key] or nil end -- (not one who is a guest as well)
	end
	for id, m in pairs(maybe) do
		if BaseMod.now() - m.since > GROUP.AGAIN then maybe[id], maybeN = nil, maybeN - 1 else together(m.first, m.second, m.from) end
	end
	rowsOfOneGroup()
end

-- Whether these two drivers take one turn now.
function DL.OneGroup(a, b)
	a, b = W.Key(a), W.Key(b)
	if not a or not b then return false end
	oneGroups()
	return a ~= b and turnOf(a) == turnOf(b)
end

W.On("GROUP_ROSTER_UPDATE", function() rosterAt, matesAt = BaseMod.now(), nil end)
W.On("PARTY_LEADER_CHANGED", function() matesAt = nil end)

---------------------------------------------------------------------------
-- (4.2.1) How many riders a driver has
---------------------------------------------------------------------------
DL.UNSAID = {
	ON = true,   -- (false: off, as until 4.2.0; tests)
	RISES = 3,
	SURE = 35,
	STEP = 15,
	GAP = 45,
	JUMP = 3,
	LATE = 20,
	RIDE = 45,
	AHEAD = 130,
	RUN = 3,
	RUNS = 3,
	APART = 5,
	GAIN = 0.5,
	BURST = 6,
	BACK = 30,
	SERVERS = 3,
	SAME = 2,
	KEEP = 600,
	MOST = 200,
}
local UNSAID = DL.UNSAID
local loadedAt = -math.huge -- when my last loading screen ended
-- "name|server" -> what this client heard of a driver
local work, workN = {}, 0
local rowOf = {}  -- key -> the one of them who was heard last: theirs are the words the row shows

local function recent(at, t) return at ~= nil and t - at < UNSAID.KEEP end

-- (4.2.1) Whether all that was heard under this name (a key) is from one driver: two players on two servers can have one name.
function oneVoice(key)
	local e, t = rowOf[key], BaseMod.now()
	return not e or not recent(e.otherAt, t) and not recent(e.fellAt, t) and not recent(e.mixedAt, t)
end

local function forget(e)
	work[e.id], workN = nil, workN - 1
	if rowOf[e.key] == e then rowOf[e.key] = nil end
end

local function sign(e, t) e.signAt = t end

local function saidNobody(e, t) return e.freeAt ~= nil and t - e.freeAt >= UNSAID.LATE end
local function toldLately(e, t) return e.toldAt ~= nil and t - e.toldAt < GROUP.TELLS end

local function otherServer(e, last, count, t)
	local servers = 0
	for _, x in pairs(work) do if x.key == e.key and recent(x.heard, t) then servers = servers + 1 end end
	if count and last.count and count <= last.count then
		local same = recent(e.sameAt, t) and e.sameAt == last.sameAt and e.same or 0
		if count < last.count or not saidNobody(e, t) or not saidNobody(last, t) then same = 0
		elseif e.count and count > e.count then same = same + 1 end
		e.same, last.same, e.sameAt, last.sameAt = same, same, t, t
		if same >= UNSAID.SAME then
			sign(last, t)
			sign(e, t)
		end
	end
	if servers >= UNSAID.SERVERS and not toldLately(e, t) then sign(e, t) end
end

-- What is kept of who sent this message, and of whom this name was heard just before when that was another server's.
local function workOf(key, server, t)
	local last = rowOf[key]
	if last and not recent(last.heard, t) then last = nil end
	if last and server == "" then server = last.server end -- (it names none: whoever was heard last)
	local id = key .. "|" .. server
	local e = work[id]
	if not e and last and last.server == "" then -- (they named none so far)
		work[last.id], work[id] = nil, last
		last.id, last.server, e = id, server, last
	end
	if not e then
		local spokeAt = nil -- (4.2.1: of the driver of this name who has to make room here)
		if last or workN >= UNSAID.MOST then
			local oldest, n, mate = nil, 0, nil
			for _, x in pairs(work) do
				if not recent(x.heard, t) then forget(x)
				else
					if not oldest or x.heard < oldest.heard then oldest = x end
					if x.key == key then
						n = n + 1
						if not mate or x.heard < mate.heard then mate = x end
					end
				end
			end
			if n >= UNSAID.SERVERS then
				spokeAt = mate.ordinaryAt
				forget(mate)
			elseif workN >= UNSAID.MOST then forget(oldest) end
		end
		e = { id = id, key = key, server = server, rises = 0, runs = 0, changes = 0, ordinaryAt = spokeAt }
		work[id], workN = e, workN + 1
	end
	rowOf[key], e.before, e.heard = e, e.heard, t
	return e, last and last ~= e and last.server ~= "" and last or nil
end

-- The row named `count` rides.
local function countHeard(e, count, t)
	if e.count and count < e.count then e.fellAt = t end -- (4.2.1: for oneVoice)
	if not e.count or count < e.count and t - e.countAt > UNSAID.GAP then
		e.count, e.countAt, e.rises = count, t, 0
		return
	end
	if count > e.count then
		local rides = count - e.count
		if not saidNobody(e, t) then
			e.rises, e.lead, e.hidAt, e.fastAt, e.signAt = math.max(0, e.rises - 1), nil, nil, nil, nil
		elseif rides <= UNSAID.JUMP and t - e.countAt <= UNSAID.GAP and e.countAt > loadedAt then
			local all = {}
			for _, at in ipairs(e.rides or all) do if t - at < UNSAID.RIDE then all[#all + 1] = at end end
			for _ = 1, rides do all[#all + 1] = t end
			e.rides, e.rises, e.hidAt = all, math.min(UNSAID.RISES, e.rises + 1), t
			local sure = e.emptyAt and t - e.emptyAt >= UNSAID.SURE
			if sure or e.rises >= UNSAID.RISES or recent(e.fastAt, t) then sign(e, t) end
		end
	end
	if count >= e.count then e.count, e.countAt = count, t end
end

-- The message was number n.
local function numberHeard(e, n, t)
	local ORDER = W.Mod("Net.Transport").ORDER
	local clock = ORDER.clock() - ORDER.DAY0
	if clock <= 0 then return end -- (no clock to go by)
	local lead = math.max(n - clock, UNSAID.AHEAD)
	local over = lead - t * UNSAID.GAIN
	if not e.lead or lead < e.lead - UNSAID.BACK then
		e.lead, e.leadAt, e.low, e.runs = lead, t, over, 0
	elseif lead >= e.lead + UNSAID.RUN and t - e.leadAt >= UNSAID.APART then
		e.lead, e.leadAt, e.runs = lead, t, e.runs + 1
	end
	e.low = math.min(e.low, over)
	if e.runs >= UNSAID.RUNS and over - e.low >= UNSAID.BURST then
		e.fastAt = t
		if recent(e.hidAt, t) then sign(e, t) end
	end
end

-- Notes when two players are heard under one name.
local function countsOf(e, last, count)
	local before = last or e
	if (count or 0) < (before.said or 0) then
		for _, x in pairs(work) do if x.key == e.key then x.mixedAt = e.heard end end
	elseif last then e.mixedAt = last.mixedAt end
	e.said = count or 0
end
local seatsHeard, paceHeard -- (4.2.1, below)

-- Every D that takes a row, from DL.Heard (d is the row as that D left it, f the D's fields)
function Mod.unsaidHeard(d, f)
	if not UNSAID.ON or type(f) ~= "table" or not ownWord(d) then return end
	local t = BaseMod.now()
	local count, n = W.Int(f[22]), W.Int(f[26])
	local e, last = workOf(d.key, serverIn(f), t)
	if d.state == "busy" or (d.ahead or 0) > 0 then e.toldAt = t end
	if last then
		e.otherAt = last.heard -- (4.2.1: for oneVoice)
		otherServer(e, last, count, t)
	end
	countsOf(e, last, count)
	if d.state ~= "open" or (d.ahead or 0) > 0 then e.freeAt = nil elseif not e.freeAt then e.freeAt = t end
	if not e.freeAt or (d.queue or 0) > 0 then e.emptyAt = nil elseif not e.emptyAt or t - e.before > UNSAID.STEP then e.emptyAt = t end
	if count and count >= 1 then countHeard(e, count, t) end
	if n and n >= 1 then numberHeard(e, n, t) end
	paceHeard(e, n or 0, t)
	seatsHeard(e, d, t)
end

function unsaid(key)
	local e = UNSAID.ON and key and rowOf[key]
	if not e or not e.signAt then return 0 end
	local t = BaseMod.now()
	if not recent(e.signAt, t) then
		e.signAt = nil
		return 0
	end
	if recent(e.mixedAt, t) then return 0 end
	local now = 0
	for _, at in ipairs(e.rides or {}) do if t - at < UNSAID.RIDE then now = now + 1 end end
	return math.max(1, now)
end

function Mod.unsaidOf(key) return unsaid(key), workN, rowOf[key] end -- (tests)

W.On("PLAYER_ENTERING_WORLD", function() loadedAt = BaseMod.now() end)

---------------------------------------------------------------------------
-- (4.2.1) A driver's messages
---------------------------------------------------------------------------
DL.PACE = {
	ON = true,      -- (false: off, as until 4.2.0; tests)
	MORE = 5,
	TIMES = 3,
	ORDINARY = 660,
	KEEP = 600,
}
local PACE = DL.PACE

-- Every D: e is what is kept of who sent it, n its number (0: it has none, an older Wuber's).
function paceHeard(e, n, t)
	local ORDER = W.Mod("Net.Transport").ORDER
	local clock = ORDER.clock() - ORDER.DAY0
	local ahead = clock > 0 and n - clock or 0
	if ahead <= UNSAID.AHEAD then
		e.ordinaryAt, e.top, e.paceAt = t, nil, nil
	elseif not e.top or ahead < e.top - UNSAID.BACK then
		e.top, e.topAt, e.lows = ahead, t, {}
	elseif ahead >= e.top + UNSAID.RUN and t - e.topAt >= UNSAID.APART then
		local over, lows = ahead - t * UNSAID.GAIN, e.lows
		if #lows == PACE.TIMES and over - lows[PACE.TIMES] >= PACE.MORE then e.paceAt = t end
		e.top, e.topAt, lows[#lows + 1] = ahead, t, over
		table.sort(lows)
		lows[PACE.TIMES + 1] = nil
	end
end

-- Whether this rider's Wuber puts this driver (a key) last now.
function DL.GoesLast(key)
	local e = PACE.ON and key and rowOf[key]
	if not e or not e.paceAt then return false end
	local t = BaseMod.now()
	if t - e.paceAt >= PACE.KEEP then
		e.paceAt = nil
		return false
	end
	for _, x in pairs(work) do if x.key == key and x.ordinaryAt and t - x.ordinaryAt < PACE.ORDINARY then return false end end
	return true
end

---------------------------------------------------------------------------
-- (4.2.1) The rows of one group
---------------------------------------------------------------------------
local moved = {}
local pairOf, pairN = {}, 0

local function changedTogether(a, b, t)
	if b.id < a.id then a, b = b, a end
	local id = a.id .. "\n" .. b.id
	local p = pairOf[id]
	if not p then
		if pairN >= GROUP.PAIRS then
			local oldest = nil
			for k, x in pairs(pairOf) do if not oldest or x.at < pairOf[oldest].at then oldest = k end end
			pairOf[oldest], pairN = nil, pairN - 1
		end
		p = { times = 0, at = -math.huge }
		pairOf[id], pairN = p, pairN + 1
	end
	if p.a ~= a or p.b ~= b or p.na ~= a.changes - 1 or p.nb ~= b.changes - 1 then p.times = 0 end
	p.a, p.b, p.na, p.nb = a, b, a.changes, b.changes
	if t - p.at >= GROUP.APART then p.times, p.at = p.times + 1, t end
end

function seatsHeard(e, d, t)
	if d.state ~= "open" or (d.ahead or 0) > 0 or not d.seats then
		e.place, e.changedAt = nil, nil
		return
	end
	local place, seats = quietPlace(d.dest), d.seats
	if e.place == place and e.seats == seats then return end
	local was = e.place == place and e.seats or nil
	e.place, e.seats, e.seatsWas, e.changes = place, seats, was, e.changes + 1
	e.changedAt = was and d.via == "CHANNEL" and t or nil
	if not e.changedAt then return end
	for i = #moved, 1, -1 do
		local o = moved[i]
		if o == e or not o.changedAt or t - o.changedAt > GROUP.WITHIN then table.remove(moved, i)
		elseif o.place == place and o.seats == seats and o.seatsWas == was then changedTogether(e, o, t) end
	end
	moved[#moved + 1] = e
end

local function tellsNothing(e, t) return rowOf[e.key] == e and not toldLately(e, t) end
local function keptStep(e, n, t) return e.changes == n or e.changes == n + 1 and e.changedAt ~= nil and t - e.changedAt <= GROUP.WITHIN end
local function hidSomething(e, t)
	if recent(e.hidAt, t) then return true end
	if not recent(e.fastAt, t) then return false end
	for _, x in pairs(work) do if x.key == e.key and x.ordinaryAt and t - x.ordinaryAt < PACE.ORDINARY then return false end end
	return true
end

-- Puts those rows together (turnWith), for oneGroups.
function rowsOfOneGroup()
	local t = BaseMod.now()
	for id, p in pairs(pairOf) do
		if t - p.at >= GROUP.KEEP then pairOf[id], pairN = nil, pairN - 1
		elseif p.times >= GROUP.TIMES and tellsNothing(p.a, t) and tellsNothing(p.b, t) and keptStep(p.a, p.na, t) and keptStep(p.b, p.nb, t)
			and hidSomething(p.a, t) and hidSomething(p.b, t) and together(p.a.key, p.b.key) then
			leads[p.a.key], leads[p.b.key] = nil, nil
		end
	end
end

function Mod.pairsKept() return pairN end -- (tests)

---------------------------------------------------------------------------
-- (4.2.1) "Open now" never leaves a rider with nobody
---------------------------------------------------------------------------
-- The drivers of a list who are free now (DL.FreeOnly), in the order given, and how many were left out. A driver whose row names no rider stays where
-- nobody else at the place could take this player now.
local function onlyOneThere(d, list)
	if d.state ~= "open" or (d.ahead or 0) > 0 or (d.queue or 0) > 0 or d.seats == 0 or unsaid(d.key) == 0 or W.SeenWaiting(d.key) > 0 then return false end
	local place = quietPlace(d.dest)
	for _, o in ipairs(list) do
		if o.key ~= d.key and o.key ~= W.myKey and o.state == "open" and o.seats ~= 0 and unsaid(o.key) == 0
			and (type(o.raw) == "table" and o.raw or o).told ~= true and quietPlace(o.dest) == place then return false end
	end
	return true
end
-- list: entries of W.drivers, or the screens' rows of them -> the new list, how many were left out
function DL.OpenNow(list)
	local out, left = {}, 0
	for _, d in ipairs(list) do
		if DL.FreeOnly(d) or onlyOneThere(d, list) then out[#out + 1] = d else left = left + 1 end
	end
	return out, left
end

-- The drivers in the order asked: "price" (W.DriversSorted as it is), "ready" (open, then busy by
-- queue, then paused, who let this player down after the others of the same state; WUBER HOUR, the riders ahead or waiting, price, then tieBefore), "best" (above),
-- "list" (the driver list on the screen when the player asked for no other: "best", but a ride on the house stands by its price)
-- or "offer" (2.9.8: "best" with close fares as one, shareCloseFares: whom Wuber offers at ONE place; the lists stay cheapest first).
-- (4.2.1) In "best", "list" and "offer" a driver with few riders ahead stands where a free one with that fare does (DL.SAME_TURN).
-- Whatever Wuber picks or suggests by itself goes by "best" or "offer", never by "list".
-- "price" and "ready" are what the player asked to sort by: a very low fare stands where it belongs.
-- filter: nil, a function(d) -> boolean, or { free = true (DL.OpenNow), match = function(d) }. Returns a new list of the driver tables (read only).
function DL.Sorted(order, filter)
	local best = order == "best" or order == "offer" or order == "list"
	local list = W.DriversSorted(best or order == "ready") -- (3.0.3: these are sorted below, by rules that never leave two alike)
	local fn, free = filter, false
	if type(filter) == "table" then fn, free = filter.match, filter.free == true end
	if fn then
		local kept = {}
		for _, d in ipairs(list) do
			if fn(d) then kept[#kept + 1] = d end
		end
		list = kept
	end
	if free then list = DL.OpenNow(list) end -- (4.2.1)
	if best then refreshQuiet(true) end
	if order == "ready" or best then lookAt(list, best, order == "list") end
	if order == "offer" then shareCloseFares(list) end
	if order == "ready" then
		table.sort(list, function(a, b)
			local own = apart(a, b)
			if own ~= nil then return own end
			local ra, rb = readyRank(a), readyRank(b)
			if ra ~= rb then return ra < rb end
			if down[a] ~= down[b] then return down[b] == true end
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

-- (4.2.1) Who asks for a place gets the drivers in the place itself first, then those at a dungeon entrance in or near it.
-- Why: a rider who asks for a city or a zone wants to land there. Until 4.2.0 both kinds stood in one list, so a driver at an entrance nearby
-- could be asked first, and the rider landed at that entrance instead.
-- What it does: takes a list of drivers (W.drivers entries, the screens' rows of them, or { d = } around one) for who asks for `place`, and puts
-- the ones at an entrance (W.AtEntrance: their riders land there) after every driver in the place itself whom this rider could
-- ask now, so not after one who is busy or paused, let this rider down (no answer, a refusal), goes last (DL.GoesLast), is only told of by others, or asks more than
-- W.USUAL_MOST while somebody open asks less. Who gives this rider the ride on the house keeps their turn, wherever they stand. Nobody
-- leaves the list, and the order inside each of the two sets stays. -> the list as given, or a new one when somebody moved.
function DL.PlaceFirst(list, place)
	local entrance, serves, first, least = {}, {}, nil, nil -- ([a driver's place]: asked once each)
	local function waits(d) return d.dest ~= nil and entrance[d.dest] and not W.GuildRideWith(d) end
	for i, e in ipairs(list) do
		local d = type(e.d) == "table" and e.d or e
		local dest = d.dest
		if dest and entrance[dest] == nil then
			entrance[dest] = W.AtEntrance(dest, place) == true
			serves[dest] = not entrance[dest] and (W.GoesTo(dest, place) or W.InZone(dest, place)) or false
		end
		if not first and waits(d) then first = i end
		if dest and (entrance[dest] or serves[dest]) and d.state == "open" and d.key ~= W.myKey and (type(d.raw) == "table" and d.raw or d).told ~= true then
			least = math.min(least or math.huge, num(d.price) or 0)
		end
	end
	if not first then return list end
	local most, last = math.max(W.USUAL_MOST, least or 0), 0
	for i, e in ipairs(list) do
		local d = type(e.d) == "table" and e.d or e
		if d.dest and serves[d.dest] and d.state == "open" and d.key ~= W.myKey and (type(d.raw) == "table" and d.raw or d).told ~= true
			and (num(d.price) or 0) <= most and not W.LetDown(d.key) and not W.Unchecked(d.key) and not DL.GoesLast(d.key) then last = i end
	end
	if first > last then return list end
	local out, doors = {}, {}
	for i, e in ipairs(list) do
		if i < last and waits(type(e.d) == "table" and e.d or e) then doors[#doors + 1] = e else out[#out + 1] = e end
		if i == last then for _, x in ipairs(doors) do out[#out + 1] = x end end
	end
	return out
end

-- Open drivers for `place` at or under `maxCopper` (optional; by the present price), favourites first (`W.IsFav`), then "offer" (very low
-- fares last); last of all, whoever it is, who let this player down (W.LetDown: no answer, a refusal), so a booking asks the others first.
-- (4.2.1) All this for the drivers in the place itself, then for those at an entrance in or near it: the rider wants to land in the place they asked for
-- (DL.PlaceFirst). DL.GoesLast comes after all the others, but before the drivers who let this player down.
-- Excludes self, hidden drivers (`W.DriversSorted` already drops them), and drivers when the rider is in another group.
-- busyToo: busy drivers stay in (a booking already under way: a busy driver takes new riders into her line).
-- houseMax (3.0.0): who gives this rider the ride on the house counts up to this usual fare instead (the button named the others' alone).
function DL.OpenFor(place, maxCopper, busyToo, houseMax)
	place = W.Str(place)
	if not place or place == "" then return {} end
	local cap = maxCopper ~= nil and num(maxCopper) or nil
	local inOtherGroup = W.InGroup and W.InGroup()
	local goes = {} -- [a driver's place] = whether that is the one asked for (many drivers share a place: asked once each)
	local list = DL.Sorted("offer", function(d)
		if type(d) ~= "table" or not (d.state == "open" or (busyToo and d.state == "busy")) then return false end
		if W.RINGS_ON and W.Mod("Net.RingRider").isTold(d) then return false end -- rings
		if not d.dest then return false end
		if goes[d.dest] == nil then goes[d.dest] = W.GoesTo(d.dest, place) and true or false end
		if not goes[d.dest] then return false end
		if d.key == W.myKey then return false end
		if W.IsHidden and W.IsHidden(d.key) then return false end
		if inOtherGroup and not (W.InGroupWith and W.InGroupWith(d.key)) then return false end
		local fare = num(d.price) or 0
		if cap and fare > cap and not (houseMax and fare <= houseMax and W.GuildRideWith(d)) then return false end
		return true
	end)
	local favs, rest, last, final = {}, {}, {}, {}
	for _, d in ipairs(list) do
		if DL.GoesLast(d.key) then
			final[#final + 1] = d
		elseif down[d] then
			last[#last + 1] = d
		elseif W.IsFav and W.IsFav(d.key) then
			favs[#favs + 1] = d
		else
			rest[#rest + 1] = d
		end
	end
	-- left: only those of the set who let this player down (true), only those who did not (false), or all of them (nil)
	local function add(set, left)
		for _, d in ipairs(set) do if left == nil or W.LetDown(d.key) == left then favs[#favs + 1] = d end end
	end
	add(rest)
	if final[1] then
		add(last, false) -- (not known yet whether a whisper gets there: that is no fault of theirs)
		add(final, false)
		add(last, true)
		add(final, true)
	else
		add(last)
	end
	return DL.PlaceFirst(favs, place)
end

---------------------------------------------------------------------------
-- (3.0.0) The rider's purse against the fare, before anybody is asked. What is in it stays here: these say what a ride costs, never what
-- the rider has, and it is neither sent nor saved nor logged.
---------------------------------------------------------------------------

-- copper, when the purse holds less than that; nil when it is enough, when nothing is due, or when the game doesn't say what is in it
function DL.Needs(copper)
	copper = num(copper)
	if not copper or copper <= 0 or type(GetMoney) ~= "function" then return nil end
	local fine, held = pcall(GetMoney)
	held = fine and num(held) or nil
	return held and held < copper and copper or nil
end

-- Whether driver key drives with this character: the captain of the crew I am in, or one of my crew with Wuber. Such a summon is a crew ride,
-- without a fare (Drive.Queue, DR.CrewRideKey).
local function crewRideWith(key)
	local DR = W.Drive
	if not key or type(DR) ~= "table" or type(DR.TrustKey) ~= "function" then return false end
	local fine, crew = pcall(DR.TrustKey, key)
	return fine and crew == true
end

-- What a ride with driver d would cost the rider now, when the purse can't pay it (else nil): nothing for a guild ride on the house or a crew
-- ride. d: an entry of W.drivers, or a screen's row of one.
function DL.Lacks(d)
	if type(d) == "table" and type(d.raw) == "table" then d = d.raw end
	if type(d) ~= "table" then return nil end
	local due = num(d.price) or 0
	if not DL.Needs(due) then return nil end
	if W.GuildRideWith and W.GuildRideWith(d) or crewRideWith(d.key) then return nil end
	return DL.Needs(due)
end

-- The drivers of the list whom the purse can pay, in the same order; and the least that one of the others would cost (nil: there is none).
-- For whom Wuber picks by itself only: a list on the screen keeps them all.
function DL.WithinPurse(list)
	local out, least = {}, nil
	for _, d in ipairs(list) do
		local need = DL.Lacks(d)
		if need then least = math.min(least or need, need) else out[#out + 1] = d end
	end
	return out, least
end

-- (2.7.0) Open drivers at or near one flight master (a W.TAXI.nodes id): the lookup of the flight map page. Reads only,
-- sends nothing. Returns { at = { drivers }, near = { { d = driver, yards = n }, ... } } or nil (an id W.TAXI does not
-- have, or a flight master of the other faction: never listed). at: drivers whose destination is that flight master's
-- town (W.FlightMasterPlace; DL.OpenFor's rules and order: favourites first, then the offer), then drivers whose beacon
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
	if place then out.at = DL.PlaceFirst(out.at, place.name) end -- (4.2.1: who is in the place itself, then who stands at an entrance in or near it)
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
		local name = W.ValidDest(cleaned)
		if W.Str(name) and name ~= "" and name ~= "Unknown" then out = name end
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
-- only, hidden drivers left out; this character and its crew left out). (2.9.6) Each counts with the price the riders' lists
-- have them at (W.OrderPrice), so a price that comes and goes is not the lowest here either. Nothing is sent or asked for.
-- Which of them count (countedFares): 2.9.6: drivers known only from others' tables only while none is heard first-hand; 3.0.0:
-- very low fares (lowKeys) are not in the numbers, nor in how many: no driver is asked to go under them. Where every fare is
-- very low the numbers are of all of them.
local function fareKind(key, d)
	return (d.told and 3 or 1) + (lowKeys[key] and 1 or 0)
end
local function countedFares(kinds)
	return kinds[1] or kinds[2] or kinds[3] or kinds[4]
end
local function noteFare(kinds, key, d, price)
	local kind = fareKind(key, d)
	local list = kinds[kind]
	if not list then
		list = {}
		kinds[kind] = list
	end
	list[#list + 1] = price
end
local function openPrices(want)
	local kinds, at = {}, want and quietPlace(want)
	for key, d in pairs(W.drivers or {}) do
		if isSummonDriver(d) and d.state == "open" and not mine(key) and not (W.IsHidden and W.IsHidden(key)) then
			local p = W.OrderPrice(d)
			if p > 0 then
				if not want or (d.dest and quietPlace(d.dest) == at) then
					noteFare(kinds, key, d, p)
				end
			end
		end
	end
	return countedFares(kinds)
end
function DL.PriceRange(place)
	local want = W.Str(place)
	if want == "" or want == "Unknown" then want = nil end
	refreshQuiet(true)
	-- (it only reads the driver's settings, for each driver heard: they are looked up once for it, DR.CharOnce)
	local once = type(W.Drive) == "table" and W.Drive.CharOnce
	local prices = type(once) == "function" and once(openPrices, want) or openPrices(want)
	if not prices then return nil end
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
		local at = quietPlace(place) -- (one key for every name of the place, as W.SamePlace answers)
		local e = byKey[at]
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
				_fares = {},
			}
			byKey[at] = e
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
					local p = W.OrderPrice(d) -- (as PriceRange)
					if p > 0 and not mine(key) then noteFare(e._fares, key, d, p) end
				else
					e.busy = e.busy + 1
				end
				e.drivers = e.open + e.busy
				local q = math.max(0, math.floor(tonumber(d.queue) or 0))
				local a = math.max(0, math.floor(tonumber(d.ahead) or 0))
				e.waiting = e.waiting + q + a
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
		local ps = countedFares(e._fares)
		local pn = ps and #ps or 0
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
		if a.drivers ~= b.drivers then return a.drivers < b.drivers end
		return a.place < b.place
	end)

	-- Strip internal scratch fields before exposing
	for _, e in ipairs(list) do
		e._fares = nil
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
--     minPrice = the lowest fare (of the open drivers; of all, when none is open; nil: none to show), always a driver's own fare
--       (whose: W.LowerFare, 2.9.6),
--       never a very low one (DL.Quiet): where every open driver asks very little there is none, and the row says no fare,
--     quietCount = how many of the drivers are quiet,
--     fastest = the driver first in the order "best" among the open (none open: the first given) }
-- in this order: somebody open, WUBER HOUR, more open drivers, the lower fare, the name.
-- fastest is for the words of a row. Whom a request for a place asks is OpenFor's to say: it knows favourites, the limit, the
-- rider's own group and which drivers are only hearsay.
function DL.PlaceGroups(list)
	local byKey, groups = {}, {}
	if type(list) ~= "table" then return groups end
	refreshQuiet(true)
	lookAt({})
	for _, given in ipairs(list) do
		if type(given) == "table" then
			local d = heardOf(given)
			look(d, true)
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
				if d.wuberHour == true and not d.told then g.wuberHour = true end
				if not d.told then g.own = true end
				if not g.fastest or bestBefore(d, heardOf(g.fastest)) then g.fastest = given end
			end
		end
	end
	for _, g in ipairs(groups) do
		local least
		for _, given in ipairs(g.drivers) do
			local d = heardOf(given)
			if d.wuberHour == true and d.state == "open" and not g.own then g.wuberHour = true end
			if quietKeys[d.key] then
				g.quietCount = g.quietCount + 1
			elseif (num(d.price) or 0) > 0 and (d.state == "open" or g.openCount == 0) and W.LowerFare(d, least) then least = d end
		end
		g.own = nil -- (somebody open there was heard first-hand: only for this)
		g.minPrice = least and num(least.price)
		g.fastest = g.fastest or g.drivers[1]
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
function Mod.groupReset() -- (tests: a new session)
	rosterAt, matesAt, mateSince, mateFrom, leader, saidHere, turnWith, leads, maybe, maybeN = nil, nil, {}, {}, nil, {}, {}, {}, {}, 0
	work, workN, rowOf, loadedAt = {}, 0, {}, -math.huge -- (4.2.1)
	moved, pairOf, pairN = {}, {}, 0
end
