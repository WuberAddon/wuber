-- Module: Net.BusyZones
-- Purpose: the busy-zone hint for drivers (2.6.0): the riders this client heard asking for a driver in the last
--   10 minutes (a Q, by whisper or over the channel, and a request R), each rider counted once, grouped by the zone
--   of the place an ask named. Read by the Drive page's line (UI.Driver.Demand's drawBusy).
-- API: W.BusyZones (Heard, Summary, HourByPlace, BucketRev, ZoneOf, Clear, WINDOW, WINDOW_LONG, BUCKET_SECS, BUCKET_MAX_PLACES, MAX)
-- Internals: rows, count, head, tail, droppedAt, unlink, append, zoneOf, destOf, ignored, prune, pruneBuckets, recordBucket, oldestBucket, tick
-- Uses: Net.Base
-- Later: Net.Inbox (Heard on a Q), Net.Requests (Heard on an R), UI.Driver.Demand (Summary), Net.DriverList (HourByPlace)
-- Events: listens OnLogin; fires BUSYZONES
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
-- out when the summary is read, so a later block or a rider who starts driving drops out at once. The reads (Summary,
-- HourByPlace, BucketRev) leave out what is too old and change nothing: the clock (every CLOCK s) drops it.

local _, W = ...
local Mod = W.Module("Net.BusyZones", { "Net.Base" })
local BaseMod = W.Mod("Net.Base")
local myKey, now = BaseMod.myKey, BaseMod.now
local str = W.Str

local BZ = {
	WINDOW = 600,          -- an ask counts for 10 minutes
	WINDOW_LONG = 3600,    -- rolling 60-minute counts-only ring (6 x 10-min buckets)
	BUCKET_SECS = 600,     -- width of one rolling bucket (10 minutes)
	BUCKET_MAX_PLACES = 80, -- max canonical places kept across the 60-min ring
	MAX = 2000,            -- riders kept
	CLOCK = 10,            -- seconds between two looks at what is too old
}
W.BusyZones = BZ

local rows = {}  -- key -> { key, at, place, placeAt, prev, next }
local count = 0
local head, tail = nil, nil
local droppedAt = nil
local bucketSeen = {} -- RAM-only dedupe: bucketId -> { [key .. "\0" .. dest] = true } (never persisted)
local bucketRev = 0
local lastPruneBucket = nil

local function wallTime()
	local t = type(time) == "function" and time() or nil
	if type(t) ~= "number" or t <= 0 then t = now() end
	return math.floor(t)
end

local function bucketId(epoch)
	return math.floor(epoch / BZ.BUCKET_SECS)
end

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
local CACHE_MAX = 256
local zoneCache, zoneCacheN = {}, 0
local function zoneOf(place)
	place = str(place)
	if not place or place == "" then return nil end
	local hit = zoneCache[place]
	if hit ~= nil then return hit or nil end
	local zone = false
	local d = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	local name
	if type(W.ValidDest) == "function" and d ~= "" then name = W.ValidDest(d) end -- (3.0.0: also among other words, in any language)
	if name and type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			if p.name == name then
				if p.kind == "city" or p.kind == "zone" or not p.zone then zone = p.name else zone = p.zone end
				break
			end
		end
	end
	if zoneCacheN >= CACHE_MAX then zoneCache, zoneCacheN = {}, 0 end
	zoneCache[place], zoneCacheN = zone, zoneCacheN + 1
	return zone or nil
end
BZ.ZoneOf = zoneOf

local destCache, destCacheN = {}, 0
local function destOf(place)
	place = str(place)
	if not place or place == "" then return nil end
	local hit = destCache[place]
	if hit ~= nil then return hit or nil end
	local dest = false
	local d = type(W.CleanDest) == "function" and W.CleanDest(place) or place
	local name
	if type(W.ValidDest) == "function" and d ~= "" then name = W.ValidDest(d) end -- (3.0.0: also among other words, in any language)
	if name and type(W.PLACES) == "table" then
		for _, p in ipairs(W.PLACES) do
			if p.name == name then dest = p.name break end
		end
	end
	if destCacheN >= CACHE_MAX then destCache, destCacheN = {}, 0 end
	destCache[place], destCacheN = dest, destCacheN + 1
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
	if dest then
		r.dest, r.destAt = dest, t
		Mod._recordBucket(key, dest, wallTime())
	end
	W.Fire("BUSYZONES")
	return true
end

-- Not counted: a known driver, a hidden or blocked player, one of my own crew,
-- a rider in my own queue, or a rider served in the last WINDOW seconds.
local function ignored(key)
	if W.HeardDriver(key) or W.HiddenByMe(key) then return true end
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
		if t - r.at <= BZ.WINDOW and not ignored(key) then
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

-- Rolling 6 x 10-min counts-only buckets in W.db.bzBuckets (< 4 KB, zero player names/keys, survives /reload).
local function capBucketPlaces(buckets)
	local totals, newest, nPlaces = {}, {}, 0
	for bId, tbl in pairs(buckets) do
		for p, c in pairs(tbl) do
			if not totals[p] then
				nPlaces = nPlaces + 1
				totals[p] = c
				newest[p] = bId
			else
				totals[p] = totals[p] + c
				if bId > newest[p] then newest[p] = bId end
			end
		end
	end
	if nPlaces <= BZ.BUCKET_MAX_PLACES then return false end
	local order = {}
	for p in pairs(totals) do order[#order + 1] = p end
	table.sort(order, function(a, b)
		if totals[a] ~= totals[b] then return totals[a] < totals[b] end
		if newest[a] ~= newest[b] then return newest[a] < newest[b] end
		return a > b
	end)
	local drop = {}
	for i = 1, nPlaces - BZ.BUCKET_MAX_PLACES do drop[order[i]] = true end
	for bId, tbl in pairs(buckets) do
		local kept = false
		for p in pairs(tbl) do
			if drop[p] then tbl[p] = nil else kept = true end
		end
		if not kept then buckets[bId] = nil end
	end
	return true
end

-- the oldest bucket of the last hour while cur is the one being filled
local function oldestBucket(cur) return cur - math.floor(BZ.WINDOW_LONG / BZ.BUCKET_SECS) + 1 end

local function pruneBuckets(epoch)
	local cur = bucketId(epoch)
	local oldest = oldestBucket(cur)
	for bId in pairs(bucketSeen) do
		if type(bId) ~= "number" or bId < oldest or bId > cur + 1 then bucketSeen[bId] = nil end
	end
	local db = W.db
	if type(db) ~= "table" or type(db.bzBuckets) ~= "table" then
		lastPruneBucket = cur
		return
	end
	local buckets = db.bzBuckets
	local changed = false
	for bId, tbl in pairs(buckets) do
		if type(bId) ~= "number" or bId < oldest or bId > cur + 1 or type(tbl) ~= "table" then
			buckets[bId] = nil
			changed = true
		else
			local kept = false
			for p, c in pairs(tbl) do
				local n = type(c) == "number" and math.min(999, math.floor(c)) or 0
				if type(p) ~= "string" or p == "" or #p > 40 or destOf(p) ~= p or n < 1 then
					tbl[p] = nil
					changed = true
				else
					if n ~= c then tbl[p] = n; changed = true end
					kept = true
				end
			end
			if not kept then
				buckets[bId] = nil
				changed = true
			end
		end
	end
	if capBucketPlaces(buckets) then changed = true end
	if changed then bucketRev = bucketRev + 1 end
	lastPruneBucket = cur
end

local function recordBucket(key, dest, epoch)
	if not dest or dest == "" or ignored(key) then return end
	local db = W.db
	if type(db) ~= "table" then return end
	local cur = bucketId(epoch)
	if lastPruneBucket ~= cur then pruneBuckets(epoch) end
	local seen = bucketSeen[cur]
	if not seen then seen = {}; bucketSeen[cur] = seen end
	local tag = key .. "\0" .. dest
	if seen[tag] then return end
	seen[tag] = true
	if type(db.bzBuckets) ~= "table" then db.bzBuckets = {} end
	local buckets = db.bzBuckets
	local b = type(buckets[cur]) == "table" and buckets[cur] or nil
	if not b then b = {}; buckets[cur] = b end
	local wasNil = b[dest] == nil
	local nextCount = (type(b[dest]) == "number" and b[dest] or 0) + 1
	b[dest] = nextCount > 999 and 999 or nextCount
	if wasNil then capBucketPlaces(buckets) end
	bucketRev = bucketRev + 1
end
Mod._recordBucket = recordBucket

-- Rolling 60-minute counts-only ask totals per canonical place: { [place] = count }. Zero player names/keys.
local cachedHourRev, cachedHourCur, cachedHourOut = -1, nil, nil
function BZ.HourByPlace()
	local cur = bucketId(wallTime())
	if cachedHourRev == bucketRev and cachedHourCur == cur and cachedHourOut then return cachedHourOut end
	local out, oldest = {}, oldestBucket(cur)
	local db = W.db
	local buckets = type(db) == "table" and type(db.bzBuckets) == "table" and db.bzBuckets or nil
	if not buckets then cachedHourRev, cachedHourCur, cachedHourOut = bucketRev, cur, out; return out end
	for bId, tbl in pairs(buckets) do
		if type(tbl) == "table" and type(bId) == "number" and bId >= oldest and bId <= cur + 1 then
			for p, c in pairs(tbl) do
				if type(p) == "string" and type(c) == "number" and c > 0 then
					out[p] = (out[p] or 0) + c
				end
			end
		end
	end
	cachedHourRev, cachedHourCur, cachedHourOut = bucketRev, cur, out
	return out
end

-- Monotonic revision of the 60-min counts-only buckets (0 allocations, for memoization). The clock below follows a
-- rollover.
function BZ.BucketRev() return bucketRev end

-- The clock: what is too old goes, from memory and from the saved counts.
local function tick()
	prune(now())
	local epoch = wallTime()
	if lastPruneBucket ~= bucketId(epoch) then pruneBuckets(epoch) end
end

-- Forgets every ask (tests; nothing calls it in play).
function BZ.Clear()
	rows, count, head, tail, droppedAt = {}, 0, nil, nil, nil
	zoneCache, zoneCacheN, destCache, destCacheN = {}, 0, {}, 0
	bucketSeen, lastPruneBucket = {}, nil
	if type(W.db) == "table" then W.db.bzBuckets = nil end
	bucketRev = bucketRev + 1
end

W.OnLogin(function()
	pruneBuckets(wallTime())
	W.Every(BZ.CLOCK, tick)
end)

Mod.rows = function() return rows end
