-- Module: Drive.Rank
-- Purpose: a driver's rank count from VERIFIED summons (W.Char().rank = { n, seen, good, removed }):
--   the rider's own Wuber reports the arrival (kind L, Net.Rides), and it counts only for an app ride this Wuber ran with a summon, never for crew,
--   once per rider per day. (2.9.6) A saved count changed by hand is put back (settle).
--   Nothing here is shown or sent: the beacon (Drive.Net) carries the count, UI draws it.
-- API: DR.RankCount, DR.RankInfo
-- Internals: heard, seal
-- Uses: (none)
-- Later: Net.Counts (clock, mostEver), Drive.Core (DR.IsCrewKey), Drive.Queue (DR.NeverRider, DR.customers), Core.Stats (W.RankOf, W.DayInfo) (all through the W / DR tables at run time)
-- Events: listens login; fires DRIVE_RANK
-- Standalone: no
-- Test: tests/v24/rem_rank_test.lua, tests/drive/rank_seal_296_test.lua
-- From: new in 2.4
--
local _, W = ...
local Mod = W.Module("Drive.Rank", {})
W.Drive = W.Drive or {}
local DR = W.Drive

local str, num = W.Str, W.Num

-- (2.9.6) rank.good = { n, at, used, seal }: the count after the last landing, the server's time, and a small hash over them.
-- A saved count that is another one (an older version counted on, an older file was restored, a file was damaged) is judged in
-- settle: what an honest driver can have stays, anything else goes back to the last good count.
-- rank.removed: the highest count taken away, never sent or shown, kept so that a mistake can be put right by hand.
local MAX_IDS = 100
local SPARE = { day = 60, most = 300, times = 2 }
local countedIds, countedOrder = {}, {}

local function callDR(name, ...)
	local fn = DR[name]
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok then
		W.Error("drive " .. name, v)
		return nil
	end
	return v
end

local function readRank()
	local ch = W.Char()
	return type(ch) == "table" and type(ch.rank) == "table" and ch.rank or nil
end

local function ensureRank()
	local ch = W.Char()
	if type(ch.rank) ~= "table" then ch.rank = { n = 0, seen = {} } end
	if type(ch.rank.seen) ~= "table" then ch.rank.seen = {} end
	return ch.rank
end

local function whole(v)
	v = num(v)
	return (v and v >= 0 and v < 1e10) and math.floor(v) or nil -- (nil for nan and inf)
end

local function seal(n, at, used)
	local h = 5381
	local s = string.format("wuber-count:1:%.0f:%.0f:%.0f", n, at, used)
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
	return string.format("%.0f", h)
end
Mod.seal = seal

local fit = {} -- the last row found in order (read often: compared, not hashed again)

local function noteFit(r, g)
	fit.r, fit.n, fit.at, fit.used, fit.seal = r, g.n, g.at, g.used, g.seal
end

local function keep(r, n, at, used)
	r.n = n
	r.good = { n = n, at = at, used = used, seal = seal(n, at, used) }
	noteFit(r, r.good)
end

-- the server's time (nil: none yet, or one that cannot be right), and Net.Counts
local function clock()
	local C = W.modules["Net.Counts"] and W.Mod("Net.Counts")
	return C and C.clock(), C
end

-- the row's sealed count, its time and the times spare was used; nil without a fitting seal
local function sealed(r)
	local g = type(r.good) == "table" and r.good or nil
	if not g then return nil end
	if r == fit.r and g.n == fit.n and g.at == fit.at and g.used == fit.used and g.seal == fit.seal then return g.n, g.at, g.used end
	local n, at, used = whole(g.n), whole(g.at), whole(g.used)
	if not (n and at and used and g.seal == seal(n, at, used)) then return nil end
	noteFit(r, g)
	return n, at, used
end

-- the count of this saved row; one changed by hand is put back
local function settle(r)
	local gn, at, used = sealed(r)
	local n = whole(r.n)
	local t, C = clock()
	if gn and t and gn > C.mostEver(t) then gn, at, used = nil, nil, nil end -- (nobody can have it: as if without a seal)
	if gn and n == gn then return n end
	if gn and (not n or n < gn) then
		r.n = gn
		return gn
	end
	n = n or 0
	if not t then return n end
	local most
	if gn then
		-- (a seal from the future: the server's clock was wrong once, the days are not known)
		local spare = at > t + C.BACK and SPARE.most or math.min(SPARE.most, math.max(0, math.floor((t - at) / 86400)) * SPARE.day)
		most = used < SPARE.times and gn + spare or gn
	else
		most = C.mostEver(t)
	end
	if n > most then
		r.removed = math.max(whole(r.removed) or 0, n)
		n = gn and most or 0
	end
	keep(r, n, t, (used or 0) + (gn and n > gn and 1 or 0))
	return n
end

local function todayDay()
	local stamp = 0
	if type(time) == "function" then
		local ok, v = pcall(time)
		if ok and type(v) == "number" then stamp = v end
	end
	if type(W.DayInfo) ~= "function" then return math.floor(stamp / 86400) end
	local ok, day = pcall(W.DayInfo, stamp)
	return ok and num(day) or math.floor(stamp / 86400)
end

local function rememberId(id)
	if countedIds[id] then return end
	countedIds[id] = true
	countedOrder[#countedOrder + 1] = id
	if #countedOrder > MAX_IDS then
		countedIds[table.remove(countedOrder, 1)] = nil
	end
end

-- Verified summon count for this character (0 when none).
function DR.RankCount()
	local r = readRank()
	if not r then return 0 end
	local ok, n = pcall(settle, r)
	return ok and n or whole(r.n) or 0
end

-- Rank summary for this character: { n, rung, title, nextAt, toNext }.
function DR.RankInfo()
	local n = DR.RankCount()
	local rung, title, nextAt = W.RankOf(n)
	return {
		n = n,
		rung = rung,
		title = title,
		nextAt = nextAt,
		toNext = nextAt and math.max(0, nextAt - n) or nil,
	}
end

-- Arrival report (kind L, 1 field: rideId) from a rider's own Wuber.
-- Counts only when all five rules hold: app ride (c.wuberRide == id), row present with a summon
-- started (c.tries >= 1) and not walked (not c.walked), real sender matches row's rider, not crew
-- or never-rider, and at most once per rider per day (and once per ride id per session).
function Mod.heard(addr, name, key, fields)
	key = W.Key(str(key))
	if not key or key == "" or key == W.myKey then return false end
	if type(fields) ~= "table" then return false end
	local id = str(fields[1])
	if not id or id == "" or #id > 24 then return false end
	if countedIds[id] then return false end
	local list = DR.customers
	local c = type(list) == "table" and list[key] or nil
	if type(c) ~= "table" then return false end
	if c.key and W.Key(c.key) ~= key then return false end
	if not c.wuberRide or c.wuberRide ~= id then return false end
	if (num(c.tries) or 0) < 1 then return false end
	if c.walked == true then return false end
	if c.crewRide then return false end
	if callDR("IsCrewKey", key) then return false end
	if callDR("NeverRider", key) then return false end
	local today = todayDay()
	if not today then return false end
	local r = ensureRank()
	if r.seen[key] == today then return false end
	local oldN = DR.RankCount()
	local oldRung = W.RankOf(oldN)
	local newN = oldN + 1
	r.n = newN
	local gn, at, used = sealed(r)
	at = clock() or (gn == oldN and at) -- (no server clock: under the time of the last seal, when the count before was in order)
	if at then keep(r, newN, at, gn and used or 0) end
	for k, d in pairs(r.seen) do
		if type(d) ~= "number" or d < today then r.seen[k] = nil end
	end
	r.seen[key] = today
	rememberId(id)
	local rung, title = W.RankOf(newN)
	local rungChanged = oldRung ~= nil and rung ~= nil and rung > oldRung
	W.Fire("DRIVE_RANK", newN, rung, title, rungChanged)
	return true
end

W.OnLogin(function() DR.RankCount() end)
