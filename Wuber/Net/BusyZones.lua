-- Module: Net.BusyZones
-- Purpose: the busy-zone hint for drivers (2.6.0): the riders this client heard asking for a driver in the last
--   10 minutes (a Q, by whisper or over the channel, and a request R), each rider counted once, grouped by the zone
--   of the place an ask named. Read by the Drive page's line (UI.Driver.Demand's drawBusy).
-- API: W.BusyZones (Heard, Summary, ZoneOf, Clear, WINDOW, MAX)
-- Internals: rows, count, head, tail, droppedAt, unlink, append, zoneOf, destOf, ignored, prune
-- Uses: Net.Base
-- Later: Net.Inbox (Heard on a Q), Net.Requests (Heard on an R), UI.Driver.Demand (Summary)
-- Events: listens (none); fires BUSYZONES
-- Standalone: no
-- Test: tests/busyzones/busy_zones_test.lua
-- From: new in Wuber 2.6.0
--
-- What an ask carries: a Q carries no place at all (only the channel flag and the emblem flag), and an R names the
-- place the rider asked to be summoned to (field 2), never where the rider stands. So a rider's zone here is only the
-- zone of the place their own R named; a rider heard only by Q is counted in the total with no zone. Nothing is
-- guessed and nothing new is sent: this file only reads messages Wuber already hears. It keeps one row per rider
-- (the event's sender, never a payload name), in memory only (gone at a /reload), at most MAX rows, each for WINDOW
-- seconds after that rider's last ask. Known drivers, hidden and blocked players and the driver's own crew are left
-- out when the summary is read, so a later block or a rider who starts driving drops out at once.

local _, W = ...
local Mod = W.Module("Net.BusyZones", { "Net.Base" })
local BaseMod = W.Mod("Net.Base")
local myKey, now = BaseMod.myKey, BaseMod.now
local str = W.Str

local BZ = {
	WINDOW = 600, -- an ask counts for 10 minutes
	MAX = 2000,   -- riders kept
}
W.BusyZones = BZ

local rows = {}  -- key -> { key, at, place, placeAt, prev, next }
local count = 0
local head, tail = nil, nil
local droppedAt = nil

local function unlink(r)
	local p, n = r.prev, r.next
	if p then p.next = n else head = n end
	if n then n.prev = p else tail = p end
	r.prev, r.next = nil, nil
end

local function append(r)
	r.prev, r.next = tail, nil
	if tail then tail.next = r else head = r end
	tail = r
end

-- The zone of a known place: a city or a zone is its own, a town or spot the zone it stands in; nil for anything else.
local zoneCache = {}
local function zoneOf(place)
	place = str(place)
	if not place or place == "" then return nil end
	local hit = zoneCache[place]
	if hit ~= nil then return hit or nil end
	local zone = false
	local d = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	local name, ok
	if type(W.ValidDest) == "function" and d ~= "" then name, ok = W.ValidDest(d) end
	if ok and type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			if p.name == name then
				if p.kind == "city" or p.kind == "zone" or not p.zone then zone = p.name else zone = p.zone end
				break
			end
		end
	end
	zoneCache[place] = zone
	return zone or nil
end
BZ.ZoneOf = zoneOf

local destCache = {}
local function destOf(place)
	place = str(place)
	if not place or place == "" then return nil end
	local hit = destCache[place]
	if hit ~= nil then return hit or nil end
	local dest = false
	local d = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	local name, ok
	if type(W.ValidDest) == "function" and d ~= "" then name, ok = W.ValidDest(d) end
	if ok and type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			if p.name == name then dest = p.name break end
		end
	end
	destCache[place] = dest
	return dest or nil
end

local function prune(t)
	while head and t - head.at > BZ.WINDOW do
		local r = head
		unlink(r)
		rows[r.key] = nil
		count = count - 1
	end
end

-- An ask heard from this rider key: a Q (place nil) or an R (place: the R's field 2 as sent). Returns whether it was kept.
function BZ.Heard(key, place)
	key = str(key)
	if not key or key == "" or #key > 80 or key == myKey() then return false end
	local t = now()
	local r = rows[key]
	if r then
		unlink(r)
	else
		if count >= BZ.MAX then prune(t) end
		if count >= BZ.MAX and head then
			local old = head
			unlink(old)
			rows[old.key] = nil
			count = count - 1
			if not droppedAt or old.at > droppedAt then droppedAt = old.at end
		end
		r = { key = key }
		rows[key] = r
		count = count + 1
	end
	r.at = t
	append(r)
	local zone = zoneOf(place)
	if zone then r.place, r.placeAt = zone, t end -- (a later Q keeps the zone the rider's R named)
	local dest = destOf(place)
	if dest then r.dest, r.destAt = dest, t end
	W.Fire("BUSYZONES")
	return true
end

-- Not counted: a known driver, a hidden or blocked player, one of my own crew,
-- a rider in my own queue, or a rider served in the last WINDOW seconds.
local function ignored(key)
	if W.drivers and W.drivers[key] then return true end
	if W.IsHidden and W.IsHidden(key) then return true end
	local d = W.db and W.db.drive
	if type(d) == "table" and type(d.blocklist) == "table" and d.blocklist[key] ~= nil then return true end
	if type(W.incoming) == "table" then
		for _, r in ipairs(W.incoming) do
			if type(r) == "table" and r.buyerKey == key and r.state == "accepted" then return true end
		end
	end
	local DR = W.Drive
	if type(DR) == "table" then
		if type(DR.IsBellKey) == "function" then
			local ok, bell = pcall(DR.IsBellKey, key)
			if ok and bell then return true end
		end
		if type(DR.IsCrewKey) == "function" then
			local ok, crew = pcall(DR.IsCrewKey, key)
			if ok and crew then return true end
		end
		if type(DR.customers) == "table" then
			local c = DR.customers[key]
			if type(c) == "table" and c.state ~= "lead" and c.state ~= "done" then return true end
		end
		if type(DR.CustomerFacts) == "function" then
			local ok, f = pcall(DR.CustomerFacts, key)
			if ok and type(f) == "table" and type(f.last) == "number" then
				local epoch = type(time) == "function" and time() or nil
				if epoch and epoch - f.last <= BZ.WINDOW then return true end
			end
		end
	end
	return false
end

-- The riders who asked in the last WINDOW seconds: { riders = n, asking = a, checking = c, capped = bool,
-- zones = { { zone, riders }, ... } (most riders first, then by name), byKey = { key -> the place asked for, "" for none },
-- ageByKey = { key -> seconds since that rider named the place } }, or nil when nobody asked.
-- only == "asking": for a caller that shows the asking count and nothing else (the driver's "you are open" header, drawn
-- four times a second): { asking = a }, the same a, or nil when it is 0. A rider who only looked is then not checked
-- against the lists at all, and on a busy evening they are hundreds.
local function summary(only)
	local t = now()
	prune(t)
	if only == "asking" then
		local a = 0
		for key, r in pairs(rows) do
			if r.place and r.placeAt and t - r.placeAt <= BZ.WINDOW and not ignored(key) then a = a + 1 end
		end
		if a == 0 then return nil end
		return { asking = a }
	end
	local asking, checking, by, byKey, ageByKey = 0, 0, {}, {}, {}
	for key, r in pairs(rows) do
		if not ignored(key) then
			local dest = (r.dest and r.destAt and t - r.destAt <= BZ.WINDOW) and r.dest or nil
			if r.place and r.placeAt and t - r.placeAt <= BZ.WINDOW then
				asking = asking + 1
				by[r.place] = (by[r.place] or 0) + 1
				byKey[key] = dest or r.place
				ageByKey[key] = math.max(0, t - (dest and r.destAt or r.placeAt))
			else
				checking = checking + 1
				byKey[key] = ""
			end
		end
	end
	local riders = asking + checking
	if riders == 0 then return nil end
	local zones = {}
	for zone, c in pairs(by) do zones[#zones + 1] = { zone = zone, riders = c } end
	table.sort(zones, function(a, b)
		if a.riders ~= b.riders then return a.riders > b.riders end
		return a.zone < b.zone
	end)
	local capped = droppedAt ~= nil and (t - droppedAt <= BZ.WINDOW)
	return { riders = riders, asking = asking, checking = checking, capped = capped, zones = zones, byKey = byKey, ageByKey = ageByKey }
end
-- (one pass over the riders heard asks "is she in my crew?" for each of them: the driver's settings are looked up once
-- for the pass, not twice a rider)
function BZ.Summary(only)
	local DR = W.Drive
	if type(DR) == "table" and type(DR.CharOnce) == "function" then return DR.CharOnce(summary, only) end
	return summary(only)
end

-- Forgets every ask (tests; nothing calls it in play).
function BZ.Clear()
	rows, count, head, tail, droppedAt = {}, 0, nil, nil, nil
end

Mod.rows = function() return rows end
