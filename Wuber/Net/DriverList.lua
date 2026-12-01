-- Module: Net.DriverList
-- Purpose: the data side of the rider's driver list: the driver's note (D field 23, opt-in), the rider's
--   sorted and filtered roster (price, ready now, free only) and the per-place counts of drivers seen in
--   the last 48 hours (from this PC's own seenDrivers; nothing is sent or asked for).
-- API: W.DriverList, W.DriverList.NOTE_MAX, W.DriverList.CleanNote, W.DriverList.Note, W.DriverList.NoteWire,
--   W.DriverList.Full, W.DriverList.Heard, W.DriverList.Sorted, W.DriverList.FreeOnly, W.DriverList.RecentPlaces
-- Internals: readyRank, noteOf; hook slots set on Net.Beacons: noteWire (our note for beaconArgs), noteHeard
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

-- Free to take a rider now: open, nobody waiting, seats left.
function DL.FreeOnly(d)
	if type(d) ~= "table" then return false end
	if d.state ~= "open" then return false end
	if (d.queue or 0) > 0 then return false end
	if d.seats == 0 then return false end
	return true
end

local function readyRank(d)
	if d.state == "open" then return 0 end
	if d.state == "busy" then return 1 end
	return 2
end

-- The drivers in the order asked: "price" (W.DriversSorted as it is) or "ready" (open, then busy by
-- queue, then paused; price, founder, name, key break ties). filter: nil, a function(d) -> boolean, or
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
			local ra, rb = readyRank(a), readyRank(b)
			if ra ~= rb then return ra < rb end
			if ra == 1 and (a.queue or 0) ~= (b.queue or 0) then return (a.queue or 0) < (b.queue or 0) end
			local pa, pb = a.price or 0, b.price or 0
			if pa ~= pb then return pa < pb end
			local ca, cb = a.creator == true, b.creator == true
			if ca ~= cb then return ca end
			local na, nb = tostring(a.name):lower(), tostring(b.name):lower()
			if na ~= nb then return na < nb end
			return tostring(a.key) < tostring(b.key)
		end)
	end
	return list
end

-- Up to 3 { place, count }: places where 2 or more different drivers were heard in the last 48 hours,
-- most first (then by name). From this PC's own seenDrivers: drivers who opted out of the starter list
-- (field 16 "0"), hidden drivers and entries without a known place are not counted. No names, no times.
function DL.RecentPlaces(at)
	at = num(at) or num(call(time)) or 0
	local counts = {}
	for key, s in pairs(BaseMod.seenList()) do
		if type(s) == "table" and not s.unlisted and type(s.place) == "string" and s.place ~= "" then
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

BeaconsMod.noteWire = DL.NoteWire
BeaconsMod.noteHeard = DL.Heard
Mod.NOTE_MAX = DL.NOTE_MAX
