-- Module: Net.Favourites
-- Purpose: Favourites, watched destinations, hidden drivers, "your usual", and the FAV_ONLINE /
--   WATCH_HIT toasts (sets Net.Beacons.noteOnline).
-- API: W.WatchKey, W.WATCH_ANY, W.WatchFits, W.AnyBellRings, W.IsFav, W.ToggleFav, W.IsWatched, W.AnyWatch, W.ToggleWatch, W.WatchEnded, W.HideDriver,
--   W.ShowAllDrivers, W.Usual, NETK.{TOAST_GAP, FAV_GAP, WATCH_QUIET, WATCH_TTL}
-- Internals: db
-- Uses: Net.Base
-- Later: Net.DriverList (W.DriverList.Quiet, run time)
-- Events: listens DRIVERS, RIDE; fires DRIVERS, FAV_ONLINE, SETTINGS, WATCH_HIT; sets
--   Net.Beacons.noteOnline
-- Standalone: no
-- Test: tests/net/favourites_test.lua
-- From: Net.lua 2943-3141 (Wuber 2.2.1)
--
---------------------------------------------------------------------------
-- Favourites, watched destinations, hidden drivers, "your usual"
---------------------------------------------------------------------------
-- Toasts: a favourite coming online (not listed, or paused, before) and an open driver to a
-- watched destination are collected for 4 s and fired as ONE merged event each:
--   W.Fire("FAV_ONLINE", driver, count, list)   "Anita is online" / "3 favourites online"
--   W.Fire("WATCH_HIT", driver, count, list)    "A driver to Ratchet is online"
-- driver: the one a booking would ask first in list (W.PickBefore), then the cheapest (3.0.0: a very low fare only when there is no other). WATCH_HIT fires once per watched place (list holds that place's drivers only), 6 s apart. Only open drivers (riders never hear the other faction),
-- never in combat (held until it ends), a WATCH_HIT 6 s after a FAV_ONLINE (one toast at a
-- time), and each driver (per destination, for watch) at most once per 10 min, kept in
-- W.db.toastAt with time() so a /reload doesn't repeat them.
-- (2.6.0) FAV_ONLINE: at most once per driver every 2 hours (NETK.FAV_GAP), never inside an
-- instance (dropped there, not held: nothing is stamped), and only while Settings > Riding >
-- "Favourite drivers online" is on (W.db.favOnline ~= false, on by default). Built only from
-- the beacons Wuber already hears: nothing new is sent.

local _, W = ...
local Mod = W.Module("Net.Favourites", { "Net.Base" })
local BaseMod = W.Mod("Net.Base")
local BeaconsMod = W.Mod("Net.Beacons")
local NETK, clock, now = BaseMod.NETK, BaseMod.clock, BaseMod.now
local num = W.Num

NETK.TOAST_GAP = 600
NETK.FAV_GAP = 7200 -- (2.6.0) a favourite online: at most once per driver every 2 hours
NETK.WATCH_QUIET = 900 -- (2.6.3) a watched place stays quiet until empty for 15 minutes
NETK.WATCH_TTL = 86400 -- (2.6.3) a watch ends after 24 hours
local pendingFav, pendingWatch = {}, {}
local watchRung, watchEmptyAt, watchEligible, anyFits = {}, {}, {}, {}
-- (3.0.0) The bell for any driver at all, what "Tell me when a driver opens" means while nobody drives: saved beside the watched places, under
-- a key that no place has. W.IsWatched, W.ToggleWatch and W.WatchEnded take it like a place.
local ANY = "*"
W.WATCH_ANY = ANY
local toastTimer, toastCombat = false, false

local function db() return W.db or W.InitDB() end

local function watchAt(d0)
	if type(d0.watchAt) ~= "table" then d0.watchAt = {} end
	return d0.watchAt
end

local function watchEnded(d0)
	if type(d0.watchEnded) ~= "table" then d0.watchEnded = {} end
	return d0.watchEnded
end

local WATCH_MOST = 100000 -- copper: 10 gold

local function inRaid()
	return type(IsInRaid) == "function" and W.Plain(IsInRaid()) == true
end

local function onRide()
	local r = W.ride
	return type(r) == "table" and not (W.RIDE_ENDED and W.RIDE_ENDED[r.state])
end

-- (2.8.2) every battleground is a raid group: with "Alerts in battlegrounds" on (the only instance W.NewsHeldInside lets
-- through) the raid rule does not hold the alert back; a raid outside a battleground still does
local function watchToastsOn()
	if W.NewsHeldInside() or onRide() then return false end
	return W.InInstance() or not inRaid()
end

local function hasOpenAt(wk, skipKey)
	if W.RINGS_ON then return W.Mod("Net.RingRider").hasOpenAt(wk, skipKey, WATCH_MOST) end -- rings
	local cap = WATCH_MOST
	for k, d in pairs(W.drivers) do
		if k ~= skipKey and d and d.state == "open" and not W.IsHidden(k)
			and W.WatchFits(d, wk) and (num(d.price) or 0) <= cap then
			return true
		end
	end
	return false
end

local function hasPendingWatch(wk)
	for _, pwk in pairs(pendingWatch) do
		if pwk == wk then return true end
	end
	return false
end

local function endWatch(wk, silent)
	local d0 = db()
	if not d0.watch[wk] then return end
	d0.watch[wk] = nil
	watchAt(d0)[wk] = nil
	watchEnded(d0)[wk] = true
	watchRung[wk] = nil
	watchEmptyAt[wk] = nil
	if not silent then W.Fire("SETTINGS", "watch") end
end

local function checkWatchExpiry(wk, silent)
	local d0 = db()
	if not d0.watch[wk] then return false end
	local at = watchAt(d0)
	local t = clock()
	local started = num(at[wk])
	if not started then
		at[wk] = t
		return true
	end
	if t - started >= NETK.WATCH_TTL then
		endWatch(wk, silent)
		return false
	end
	return true
end

local function updateWatchEmpty()
	local d0 = db()
	local t = clock()
	for wk in pairs(d0.watch) do
		if watchRung[wk] then
			if hasOpenAt(wk) then
				watchEmptyAt[wk] = nil
			else
				watchEmptyAt[wk] = watchEmptyAt[wk] or t
			end
		end
	end
end

local function recent(what, gap)
	local t = num(db().toastAt[what])
	return t ~= nil and clock() - t < (gap or NETK.TOAST_GAP) and clock() >= t
end

-- (2.6.0) whether a favourite online toast may show now: the setting is on and the player is not in an instance
-- (2.8.2: a battleground lets it through with "Alerts in battlegrounds" on, W.NewsHeldInside)
local function favToastsOn(d0)
	return d0.favOnline ~= false and not W.NewsHeldInside()
end

-- the driver a toast names is the first: as a booking asks (W.PickBefore: a very low fare after the others), then the cheapest
local function byPrice(a, b)
	local first = W.PickBefore(a, b)
	if first ~= nil then return first end
	local pa, pb = W.OrderPrice(a), W.OrderPrice(b)
	if pa ~= pb then return pa < pb end
	return tostring(a.key) < tostring(b.key)
end

-- The key a destination is watched under ("Booty Bay", "bb" -> "booty bay").
function W.WatchKey(dest)
	if dest == ANY then return ANY end
	return W.PlaceKey(dest)
end

-- Whether the bell under this key rings for this driver: one who goes there; for the bell of any driver one the rider can ride with (not to
-- the other faction's town, nor to the place they stand in).
function W.WatchFits(d, wk)
	if wk ~= ANY then return W.WatchKey(d.dest) == wk end
	return W.PlaceUsable(d.dest) ~= false and W.AlreadyAt(d.dest, d) == nil
end

-- Would the bell of any driver ring for this open driver, whether it is on or not: one the rider can ride with, for a fare it still tells of.
function W.AnyBellRings(d) return W.WatchFits(d, ANY) and (num(d.price) or 0) <= WATCH_MOST end

local function flushToasts()
	toastTimer = false
	if W.InCombat() then
		if not toastCombat then
			toastCombat = true
			W.AfterCombat(function()
				toastCombat = false
				flushToasts()
			end)
		end
		return
	end
	local d0 = db()
	local stamp = clock()
	for what, t in pairs(d0.toastAt) do -- forget old ones
		if type(t) ~= "number" or stamp - t > 86400 or t > stamp + 60 then d0.toastAt[what] = nil end
	end
	local favs, seen = {}, {}
	local favOn = favToastsOn(d0)
	for key in pairs(pendingFav) do
		local d = W.drivers[key]
		if favOn and d and d.state == "open" and W.IsFav(key) and not W.IsHidden(key) and not recent("fav:" .. key, NETK.FAV_GAP) then
			favs[#favs + 1] = d
			seen[key] = true
			d0.toastAt["fav:" .. key] = stamp
		end
	end
	pendingFav = {}
	local hits = {}
	local watchOn = watchToastsOn()
	local cap = WATCH_MOST
	for key, wk in pairs(pendingWatch) do
		local d = W.drivers[key]
		local what = "watch:" .. wk .. ":" .. key
		local favToasted = W.IsFav(key) and recent("fav:" .. key) -- told already, as a favourite
		if watchOn and d and d.state == "open" and not seen[key] and not favToasted and not W.IsHidden(key)
			and checkWatchExpiry(wk, true) and (num(d.price) or 0) <= cap and not watchRung[wk]
			and W.WatchFits(d, wk) and not recent(what) then
			hits[#hits + 1] = d
		end
	end
	local bells = pendingWatch
	pendingWatch = {}
	table.sort(favs, byPrice)
	table.sort(hits, byPrice)
	if #favs > 0 then W.Fire("FAV_ONLINE", favs[1], #favs, favs) end
	-- one toast per watched place (each names its own place and counts its own drivers), 6 s apart
	local order, byPlace = {}, {}
	for _, d in ipairs(hits) do
		local wk = bells[d.key]
		if not byPlace[wk] then byPlace[wk] = {}; order[#order + 1] = wk end
		local g = byPlace[wk]
		g[#g + 1] = d
	end
	for i, wk in ipairs(order) do
		local g = byPlace[wk]
		local function fireHits() -- the toast is dropped in combat: hold this one until it ends
			W.AfterCombat(function()
				if not watchToastsOn() then return end
				if not checkWatchExpiry(wk, true) or watchRung[wk] then return end
				local curCap = WATCH_MOST
				local live = {}
				for _, d in ipairs(g) do
					local cur = W.drivers[d.key]
					if cur and cur.state == "open" and not cur.told and not W.IsHidden(d.key)
						and W.WatchFits(cur, wk) and (num(cur.price) or 0) <= curCap then
						live[#live + 1] = cur
					end
				end
				if #live == 0 then return end
				table.sort(live, byPrice)
				if wk == ANY then -- (the toast names one place and counts its drivers: the others are in the list)
					local place = W.WatchKey(live[1].dest)
					for n = #live, 2, -1 do if W.WatchKey(live[n].dest) ~= place then table.remove(live, n) end end
				end
				local t = clock()
				local d1 = db()
				for _, d in ipairs(live) do d1.toastAt["watch:" .. wk .. ":" .. d.key] = t end
				watchRung[wk], watchRung[ANY] = true, true -- (told of a driver to a watched place: the bell for any driver has rung with it)
				watchEmptyAt[wk], watchEmptyAt[ANY] = nil, nil
				W.Fire("WATCH_HIT", live[1], #live, live)
			end)
		end
		local delay = (i - 1 + (#favs > 0 and 1 or 0)) * 6
		if delay > 0 then W.After(delay, fireHits) else fireHits() end
	end
end

-- The bell under wk hears that d is open. before: d counted for it already when last heard. -> true: d waits to be told of
local function noteWatch(d, wk, before)
	if not checkWatchExpiry(wk, true) then return false end
	if watchRung[wk] then
		local emptyAt = watchEmptyAt[wk]
		if emptyAt and clock() - emptyAt >= NETK.WATCH_QUIET then
			watchRung[wk] = nil
			watchEmptyAt[wk] = nil
		else
			watchEmptyAt[wk] = nil
		end
	end
	if before or watchRung[wk] or pendingWatch[d.key] and wk == ANY then return false end
	if not hasPendingWatch(wk) and hasOpenAt(wk, d.key) then return false end
	pendingWatch[d.key] = wk
	return true
end

-- Called for every beacon heard (after the driver list changed). was: the driver's state,
-- dest and whether it was listed before this beacon (nil: not known).
BeaconsMod.noteOnline = function(d, was)
	if d.state ~= "open" then
		watchEligible[d.key], anyFits[d.key] = nil, nil
		return
	end
	local d0 = db()
	local queued = false
	local wasOnline = was and was.listed and was.state ~= "paused"
	if not wasOnline and d0.favs[d.key] and d0.favOnline ~= false then
		pendingFav[d.key] = true
		queued = true
	end
	local wk = W.WatchKey(d.dest)
	local eligible = wk ~= "" and (num(d.price) or 0) <= WATCH_MOST
	local wasEligible = was and was.listed and was.state == "open"
		and W.WatchKey(was.dest) == wk and watchEligible[d.key] == wk
	if eligible then watchEligible[d.key] = wk else watchEligible[d.key] = nil end
	if eligible and noteWatch(d, wk, wasEligible) then queued = true end
	-- (asked only while that bell is on: whether the rider stands in the driver's place is not free)
	local fits = eligible and d0.watch[ANY] ~= nil and W.WatchFits(d, ANY) or nil
	if fits and noteWatch(d, ANY, was and was.listed and was.state == "open" and anyFits[d.key]) then queued = true end
	anyFits[d.key] = fits
	if queued and not toastTimer then
		toastTimer = true
		W.After(4, flushToasts)
	end
end

-- Whether a driver (key or name) is a favourite.
function W.IsFav(key)
	key = W.Key(key)
	return key ~= nil and db().favs[key] == true
end

-- Whether a favourite may be asked on this character: its ruleset, saved beside it in W.db.favRuleset when it
-- was made, passes W.SeenHere. Older favourites have none.
function W.FavHere(key)
	local tags = db().favRuleset
	return W.SeenHere({ ruleset = type(tags) == "table" and tags[key] or nil })
end

-- Makes a driver a favourite or not (heart on cards and pins). Fires "SETTINGS" ("favs").
-- Returns the new state.
function W.ToggleFav(key)
	key = W.Key(key)
	if not key then return false end
	local on = not W.IsFav(key)
	local d0 = db()
	d0.favs[key] = on or nil
	if type(d0.favRuleset) ~= "table" then d0.favRuleset = {} end
	d0.favRuleset[key] = on and W.Ruleset() or nil
	W.Fire("SETTINGS", "favs")
	return on
end

-- Whether the rider asked to be told about drivers to this destination.
function W.IsWatched(dest)
	local wk = W.WatchKey(dest)
	return wk ~= "" and checkWatchExpiry(wk, true)
end

-- Whether the rider has at least one active watch on a place.
function W.AnyWatch()
	local d0 = db()
	if type(d0.watch) ~= "table" then return false end
	for wk in pairs(d0.watch) do
		if checkWatchExpiry(wk, true) then return true end
	end
	return false
end

-- Whether a watch on this destination has ended (after riding there or after 24 hours).
function W.WatchEnded(dest)
	local wk = W.WatchKey(dest)
	if wk == "" then return false end
	checkWatchExpiry(wk, true)
	return watchEnded(db())[wk] == true
end

-- "Tell me when a driver to X comes online": on or off (stays on until it ends or is turned off).
-- Fires "SETTINGS" ("watch"). Returns the new state.
function W.ToggleWatch(dest)
	local wk = W.WatchKey(dest)
	if wk == "" then return false end
	local d0 = db()
	local on = not W.IsWatched(dest)
	d0.watch[wk] = on or nil
	watchEnded(d0)[wk] = nil
	if on then
		watchAt(d0)[wk] = clock()
		watchEmptyAt[wk] = nil
		watchRung[wk] = hasOpenAt(wk) or nil
	else
		watchAt(d0)[wk] = nil
		watchRung[wk] = nil
		watchEmptyAt[wk] = nil
	end
	W.Fire("SETTINGS", "watch")
	return on
end

-- Hides a driver (on = true, the default) or shows them again (on = false): W.db.hidden[key].
-- A hidden driver has no card, pin, toast or nameplate badge. Fires "SETTINGS" ("hidden")
-- and "DRIVERS". Returns the new state.
function W.HideDriver(key, on)
	key = W.Key(key)
	if not key then return false end
	if on == nil then on = true end
	on = on and true or false
	local d0 = db()
	if type(d0.hidden) ~= "table" then d0.hidden = {} end
	d0.hidden[key] = on or nil
	W.Log("driver.hidden", on and "by-my-click" or "shown-again", key)
	if on then
		local d = W.drivers[key]
		if d then
			W.hiddenDrivers[key] = d
			W.drivers[key] = nil
		end
		pendingFav[key], pendingWatch[key], watchEligible[key], anyFits[key] = nil, nil, nil, nil
	else
		local d = W.hiddenDrivers[key]
		W.hiddenDrivers[key] = nil
		local t = now()
		if d and (t - (d.heard or 0) <= NETK.DRIVER_TTL or (d.whisperAt ~= nil and t - d.whisperAt <= NETK.DRIVER_TTL_WHISPER)) then
			W.Mod("Net.Beacons").list(key, d)
		end
	end
	W.Fire("SETTINGS", "hidden")
	W.Fire("DRIVERS")
	return on
end

-- Settings' "Hidden drivers: show all again". Returns how many were hidden.
function W.ShowAllDrivers()
	local n = 0
	for key in pairs(db().hidden) do
		n = n + 1
		W.HideDriver(key, false)
	end
	return n
end

-- The rider's most frequent trip (driver and destination; the latest wins a tie), or nil
-- with no trips: { driverKey, driver (name), dest, count, online (the driver table when
-- that driver is listed and open now, else nil) }. Only trips of this ruleset (W.SeenHere) can suggest a
-- driver, and none with a driver the rider has blocked; anyRuleset counts every trip, for callers that want only the usual place.
function W.Usual(anyRuleset)
	local counts, best, bestN, bestAt = {}, nil, 0, 0
	for i, t in ipairs(db().rides) do
		local key = type(t) == "table" and (t.driverKey or W.Key(t.driver))
		if key and t.dest and not t.unpaid and (anyRuleset or W.SeenHere(t) and not W.IsHidden(key)) then -- an ended-unpaid ride is no usual, a blocked driver's neither
			local id = key .. "|" .. W.PlaceKey(t.dest)
			local c = counts[id] or { driverKey = key, driver = t.driver, dest = t.dest, count = 0 }
			c.count = c.count + 1
			c.driver, c.dest = t.driver or c.driver, t.dest
			counts[id] = c
			if c.count > bestN or (c.count == bestN and i >= bestAt) then best, bestN, bestAt = c, c.count, i end
		end
	end
	if not best then return nil end
	local d = W.drivers[best.driverKey]
	local out = { driverKey = best.driverKey, driver = best.driver, dest = best.dest, count = best.count }
	if d and d.state == "open" and not W.IsHidden(best.driverKey) then out.online = d end
	return out
end

W.Listen("DRIVERS", updateWatchEmpty)
W.Listen("RIDE", function(r)
	if type(r) ~= "table" then return end
	if r.state ~= "arrived" and r.state ~= "done" then return end
	local wk = W.WatchKey(r.dest)
	if wk ~= "" and db().watch[wk] then endWatch(wk) end
	if db().watch[ANY] then endWatch(ANY) end -- (the player had a ride)
end)

-- for the Net modules that load after this one (REFACTOR-MAP section 2)
Mod.db = db
