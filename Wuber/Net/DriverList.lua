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
--   W.DriverList.GROUP, W.DriverList.OneGroup (3.0.4: the drivers of one group take one turn)
-- Internals: Mod.groupHeard, Mod.groupReset, turnOf, oneGroups (3.0.4), waiting (2.9.11), readyRank, look, apart, steps, closeTo, shareCloseFares, tieBefore, bestBefore, quietKeys, lowKeys, refreshQuiet, fareKind, countedFares, heardOf, noteOf, mine, isSummonDriver, canonPlace, median; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard
--   (field 23 of a heard D)
-- Uses: Net.Base, Net.Beacons
-- Later: Net.Rides (W.LetDown, W.SeenWaiting, W.GroupKeys), UI.Rider.ListBar (Build B), Settings (Build C), Net.BusyZones (HourByPlace), Net.Bounty (Demand)
-- Events: listens On GROUP_ROSTER_UPDATE (3.0.4), DRIVERS, BUSYZONES, BOUNTY, SETTINGS, WUBER_HOUR_CHANGED; fires (none)
-- Standalone: no
-- Test: tests/driverlist/a_roster_test.lua, tests/net/quiet_price_test.lua, tests/v304/one_group_test.lua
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
	if Mod.groupHeard then W.Safe("one group", Mod.groupHeard, d, f) end -- (3.0.4: below, "One group, one turn")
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

-- driver table -> let this player down (W.LetDown), the price "ready" and "best" compare, and the first things
-- "best" goes by as one number: worked out once for each driver (look, below), not at every comparison of a sort
local down, cost, lead, tie = {}, {}, {}, {} -- (tie: W.TieRank of whom the row takes its turn with)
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

-- The price as "best" compares it (2.9.6; W.OrderPrice: a lowered one settles first). The price is the one thing a driver is held to: it is what the player pays. A
-- complete crew and many summons are shown on the row and decide nothing here; the riders a driver has
-- ahead or waiting do: each makes them 15 % dearer (at most 2 ahead, 4 waiting).
local function steps(d)
	local ahead, queue = waiting(d)
	return W.OrderPrice(d) * (100 + 15 * math.min(2, ahead) + 15 * math.min(4, queue))
end

-- (3.0.4) driver key -> the key this row takes its turn with (turnOf: itself, or the first of its group): worked out once for a
-- sort (oneGroups, below "One group, one turn")
local turnWith = {}
local function turnOf(key)
	local to = turnWith[key]
	while to and to ~= key do key, to = to, turnWith[to] end
	return key
end

-- Works out what a sort compares of one driver. lead, the smaller the better: how the driver stands (W.RowStanding: open, then busy,
-- then paused, each heard first-hand before told), (3.0.0) a very low fare after the others, let down after the others, then the
-- ride on the house and WUBER HOUR (W.VigStanding, 0 to 4). shown: "list", the order of the driver list on the screen.
local function look(d, best, shown)
	if W.LetDown(d.key) or W.Unchecked(d.key) then down[d] = true end -- (2.9.14: or not known yet whether a whisper gets there)
	cost[d], tie[d] = best and steps(d) or W.OrderPrice(d), W.TieRank(turnOf(d.key))
	if best then lead[d] = W.RowStanding(d) * 32 + (quietKeys[d.key] and 16 or 0) + (down[d] and 8 or 0) + W.VigStanding(d, shown) end
end
local oneGroups -- (3.0.4, below "One group, one turn")
local function lookAt(list, best, shown)
	for d in pairs(cost) do down[d], cost[d], lead[d], even[d], tie[d] = nil, nil, nil, nil, nil end -- (the tables stay: no garbage)
	oneGroups() -- (before look: the tie is that of the driver a row takes its turn with)
	for _, d in ipairs(list) do look(d, best, shown) end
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
DL.CloseTo = closeTo
-- Worked out once for a sort, from the cheapest of those bestBefore compares by price (an open driver of the same standing, lead: a
-- driver only named by others, one who let this player down, one in WUBER HOUR never sets the fare for the rest, nor, 3.0.0, does
-- a very low fare: it is last, and what 50 silver counts as close to must not part two drivers at 1g and 1g 40s). Only a
-- driver free now (DL.FreeOnly) comes in; whoever has riders ahead or waiting keeps the cost steps gives, so stays behind them.
local function shareCloseFares(list)
	local low, group = {}, {}
	for _, d in ipairs(list) do
		if d.state == "open" then
			local g = lead[d] + (d.wuberHour == true and 256 or 0) + (W.IsFav and W.IsFav(d.key) and 512 or 0)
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

-- Two drivers alike: the founder, then this player's own steady number (W.TieRank; 3.0.4: one number for the drivers of one group).
local function tieBefore(a, b)
	local ca, cb = a.creator == true and not even[a], b.creator == true and not even[b]
	if ca ~= cb then return ca end
	local ta, tb = tie[a], tie[b]
	if ta ~= tb then return ta < tb end
	if a.key ~= b.key then ta, tb = W.TieRank(a.key), W.TieRank(b.key) end -- (3.0.4: of one group: each rider has another of them first)
	if ta ~= tb then return ta < tb end
	return tostring(a.key) < tostring(b.key)
end

-- "Best" (2.6.0, 2.9.6): ready now (open, then busy, then paused), (3.0.0) a very low fare (DL.Quiet) after the others as ready
-- as it is, who let this player down after those, (2.9.8) WUBER HOUR (W.VigStanding;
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

---------------------------------------------------------------------------
-- (3.0.4) One group, one turn
---------------------------------------------------------------------------
-- A group is one driver on the riders' lists: of the Wuber windows in one group only one is open to riders (Drive/Net.lua). The
-- rider's side holds the same. Open drivers at one place who are in one group take ONE turn among equal and close fares, not one
-- each: they stand together where the first of them (by key) stands for this rider (W.TieRank), and among themselves each rider has another first. Nobody is hidden or moved behind a
-- dearer driver, no fare or row changes, a list only has the drivers of one group beside each other where fares are equal, and whoever is cheapest outright is first as ever.
-- That two drivers are in one group is only ever what this client saw itself: I am in a group with both, and each said "open" at
-- that place, in their own word to me (never the community's channel, never what another says of them), after being in my group
-- for GROUP.MATE_FOR s (a word that was on its way while they joined says nothing), GROUP.SAID_KEEP s apart at most, the earlier
-- one's row still open. What a row says of its seats, its spot or its crew is never used: that is only said.
-- Kept GROUP.SEEN_KEEP s for this server (W.db.oneGroup: a rider is in a driver's group for a short while, and may come back days
-- later), GROUP.SEEN_MOST pairs at most. Nothing of it is sent, asked for or told to anybody, and it ends by itself: a pair counts
-- only while both rows are open at the same place.
DL.GROUP = {
	ON = true,        -- false: every row takes its own turn, as until 3.0.3
	READ_GAP = 5,     -- s between two looks at who is in my group while it does not change (a name can come late)
	MATE_FOR = 5,     -- s somebody has been in my group before their "open" counts
	SAID_KEEP = 660,  -- s such a word counts (a row lives that long)
	SEEN_KEEP = 7 * 86400, -- s a pair seen in my own group lasts
	SEEN_MOST = 60,   -- pairs saved at most (the oldest goes first)
}
local GROUP = DL.GROUP
local rosterAt = nil  -- when my group last changed
local matesAt = nil   -- when my group was last read (nil: it changed since)
local mateSince = {}  -- key -> since when they have been in my group at the latest
local saidHere = {}   -- key -> { at, place }: said "open" while in my group

local function pairId(a, b)
	if b < a then a, b = b, a end
	return a .. "|" .. b
end

local function seenTogether(a, b)
	local db = W.db
	if type(db) ~= "table" then return end
	if type(db.oneGroup) ~= "table" then db.oneGroup = {} end
	local list = db.oneGroup
	list[pairId(a, b)] = { at = time(), server = W.ServerId() }
	local n, oldest, oldestAt = 0, nil, nil
	for id, e in pairs(list) do
		local at = type(e) == "table" and tonumber(e.at) or 0
		n = n + 1
		if not oldestAt or at < oldestAt then oldest, oldestAt = id, at end
	end
	if n > GROUP.SEEN_MOST and oldest then list[oldest] = nil end
end

-- Who is in my group now, each with the time since when (nil: I am in none).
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
	return mateSince
end

-- Every D that takes a row, from DL.Heard (the driver's own word; d is the row as that D left it): a driver in my own group who
-- says "open", with another one of my group who does at the same place?
function Mod.groupHeard(d, f)
	if not GROUP.ON or type(d) ~= "table" or type(d.key) ~= "string" or d.viaComm or d.told then return end
	-- (somebody of the same name on another server, heard on the channel, is not the one in my group)
	if W.ServerId() ~= nil and type(f) == "table" and type(f[32]) == "string" and f[32] ~= "" and not BeaconsMod.fromMyServer(f[32]) then return end
	local key, t = d.key, BaseMod.now()
	local since = mates(t)
	since = since and since[key]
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
			local row = W.drivers[other]
			if t - o.at > GROUP.SAID_KEEP then
				saidHere[other] = nil
			elseif o.place == place and row and row.state == "open" and not row.told then
				seenTogether(key, other)
			end
		end
	end
end

-- Puts two drivers together for this sort, if both are open at one place now.
local function together(id)
	local a, b = id:match("^(.-)|(.+)$")
	local da, db = a and W.drivers[a], b and W.drivers[b]
	if not (da and db) or da.state ~= "open" or db.state ~= "open" or da.told or db.told then return end
	if quietPlace(da.dest) ~= quietPlace(db.dest) then return end
	a, b = turnOf(a), turnOf(b)
	if a == b then return end
	if b < a then a, b = b, a end
	turnWith[b] = a
end

-- Works out who takes a turn with whom (turnWith), before a sort.
function oneGroups()
	if next(turnWith) ~= nil then turnWith = {} end
	local saved = GROUP.ON and type(W.db) == "table" and W.db.oneGroup
	if type(saved) ~= "table" or next(saved) == nil then return end
	local wall, server = time(), W.ServerId()
	for id, e in pairs(saved) do
		if type(id) ~= "string" or type(e) ~= "table" or math.abs(wall - (tonumber(e.at) or 0)) > GROUP.SEEN_KEEP then saved[id] = nil
		elseif e.server == server then together(id) end
	end
end

-- Whether these two drivers take one turn now (both open at one place, seen in one group).
function DL.OneGroup(a, b)
	a, b = W.Key(a), W.Key(b)
	if not a or not b then return false end
	oneGroups()
	return a ~= b and turnOf(a) == turnOf(b)
end

W.On("GROUP_ROSTER_UPDATE", function() rosterAt, matesAt = BaseMod.now(), nil end)

-- The drivers in the order asked: "price" (W.DriversSorted as it is), "ready" (open, then busy by
-- queue, then paused, who let this player down after the others of the same state; WUBER HOUR, the riders ahead or waiting, price, then tieBefore), "best" (above),
-- "list" (the driver list on the screen when the player asked for no other: "best", but a ride on the house stands by its price)
-- or "offer" (2.9.8: "best" with close fares as one, shareCloseFares: whom Wuber offers at ONE place; the lists stay cheapest first).
-- Whatever Wuber picks or suggests by itself goes by "best" or "offer", never by "list".
-- "price" and "ready" are what the player asked to sort by: a very low fare stands where it belongs.
-- filter: nil, a function(d) -> boolean, or { free = true, match = function(d) }. Returns a new list of the driver tables (read only).
function DL.Sorted(order, filter)
	local best = order == "best" or order == "offer" or order == "list"
	local list = W.DriversSorted(best or order == "ready") -- (3.0.3: these are sorted below, by rules that never leave two alike)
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

-- (3.0.4) A list of drivers (W.drivers entries, the screens' rows of them, or { d = } around one) for who asks for `place`: the ones at a
-- dungeon entrance in or near it (W.AtEntrance: their riders land there) come after every driver in the place itself whom this rider could
-- ask now, so not after one who is busy or paused, let this rider down (no answer, a refusal), is only told of by others, or asks more than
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
			and (num(d.price) or 0) <= most and not W.LetDown(d.key) and not W.Unchecked(d.key) then last = i end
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
-- (3.0.4) All this for the drivers in the place itself, then for those at an entrance in or near it (DL.PlaceFirst).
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
	if place then out.at = DL.PlaceFirst(out.at, place.name) end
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
function Mod.groupReset() rosterAt, matesAt, mateSince, saidHere, turnWith = nil, nil, {}, {}, {} end -- (tests: a new session)
