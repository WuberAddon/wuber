-- Module: Net.Counts
-- Purpose: how much of another player's summon count (D field 22) or Eats title rank (E field 8) this client shows: never
--   more than an honest player can have reached since this client last heard them. Hides nobody; sends nothing.
-- API: W.CountBelieved
-- Internals: Mod.LIMIT, Mod.MAX, Mod.SINCE, Mod.NOT_SHOWN (tests); Mod.clock, Mod.mostEver (Drive.Rank judges its own saved count with them)
-- Uses: (none)
-- Later: Core.Base (W.RulesetKnown, W.ServerId), Core.Proof (Sha256), Eats.Titles (Eats.TITLE_STEPS, Eats.TitleRank)
-- Events: listens (none); fires (none)
-- Standalone: no
-- Test: tests/net/counts_296_test.lua, tests/v297/counts_not_shown_test.lua
-- From: new in 2.9.6
--
-- An honest count (Drive.Rank) grows by one per rider per day, and only when that rider's own Wuber reports the arrival.
-- So it is bound twice, above what a very busy crew does:
--   by the hour: 120 (a landing every 30 s without a break) and 40 at once. One Warlock's landing takes about half a minute
--     at best (a 5 s cast, two clicks, the rider's own click and loading screen, the next invite) and costs mana and a shard;
--   by the day: 600 different riders and 300 at once: 500 in one evening of 8 hours, one a minute without a break.
-- Eats: 120 an hour and 20 at once; the wire carries only the rank, so its lowest count is judged and its highest kept.
-- A count held back grows with the limit until it meets the one heard: a wrong guess here costs a delay, never the driver.
-- A first count cannot be proven, so it is shown as heard (an honest driver of long standing is new to many riders), unless
-- nobody can have it: more than 300 different confirmed riders on every single day since the count began.
-- (2.9.9) Counts not shown (Mod.NOT_SHOWN): for a character on that list there is no summon count; all else about them is as ever.
-- Saved: W.db.countsHeard["D~<ruleset or server number>~<key>"] = { n = highest believed, at = server time, h, d = the two bounds then }.

local _, W = ...
local Mod = W.Module("Net.Counts", {})

local LIMIT = {
	D = { burst = 40, rate = 120 / 3600 },
	E = { burst = 20, rate = 120 / 3600 },
	day = { burst = 300, rate = 600 / 86400 },
}
Mod.LIMIT = LIMIT
Mod.MAX = 300 -- players remembered; the one not heard for longest goes first
Mod.SINCE = 1795132800 -- 20 Nov 2026: the count was new in 2.4, first given to players after this day
Mod.BACK = 300 -- s the server's time may step back (another server of the same world) and still be the same clock

-- Counts not shown: ["<the first 32 hex digits of the SHA-256 of 'count~<world>~<key>'>"] = true. world is written as in the
-- saved keys: the ruleset ("EU-PvE") or the server's number, so one character has an entry for each form. key is W.Key(name).
Mod.NOT_SHOWN = {
	["1a95edb5a13892b62fc20a94278cd4fb"] = true,
	["4d5fb952650c88a49520e613cebd5b7c"] = true,
	["a1a87a154bfc8977347a1116312753ab"] = true,
	["ce175d9b5cf69576309e39028a060911"] = true,
	["3f4f41e3c279c02071a167c6ca230152"] = true,
	["13745f2ea2341532d2402f38b9578b96"] = true,
	["5a6f4607b7549df346d85cf178dfca6d"] = true,
	["bf5f2a249222971a6926f1b922538866"] = true,
}

local function good(v) return type(v) == "number" and v >= 0 and v < 1e10 end -- (false for nan and inf)
local function goodRow(r) return type(r) == "table" and good(r.n) and good(r.at) and good(r.h) and good(r.d) end

-- the server's time; the PC's clock can be wrong, so it is never used
local function clock()
	local fn = rawget(_G, "GetServerTime")
	local ok, t = pcall(fn)
	t = ok and W.Num(t) or nil
	return (t and t >= Mod.SINCE) and t or nil
end

Mod.clock = clock

-- the most a driver can have at server time t
function Mod.mostEver(t) return math.floor(300 + math.max(0, t - Mod.SINCE) * 300 / 86400) end

-- room for one more row
local function makeRoom(list)
	local n, oldest = 0, nil
	for id, r in pairs(list) do
		if goodRow(r) then
			n = n + 1
			if not oldest or r.at < list[oldest].at then oldest = id end
		else
			list[id] = nil
		end
	end
	if n > Mod.MAX then
		for id in pairs(list) do list[id] = nil end -- more than Wuber ever writes: not its own data
	elseif n == Mod.MAX then
		list[oldest] = nil
	end
end

-- which world this character plays in: its ruleset, else its own server's number (the game names no realm since build 71037)
local function world()
	local id = W.RulesetKnown() or W.ServerId()
	return (id and id ~= "") and tostring(id) or nil
end

-- Whether this character's summon count is not shown. What is saved of it goes too.
local marks, nMarks = {}, 0 -- [world~key] = the hash (worked out once a session)
local function notShown(key)
	if next(Mod.NOT_SHOWN) == nil then return false end
	local forms, listed = {}, false
	for _, id in pairs({ W.RulesetKnown() or false, W.ServerId() or false }) do
		if id and id ~= "" then forms[#forms + 1] = tostring(id) .. "~" .. key end
	end
	for _, form in ipairs(forms) do
		if not marks[form] then
			if nMarks >= Mod.MAX then marks, nMarks = {}, 0 end
			local hex = W.Mod("Core.Proof").Sha256("count~" .. form):sub(1, 16):gsub(".", function(c) return ("%02x"):format(c:byte()) end)
			marks[form], nMarks = hex, nMarks + 1
		end
		listed = listed or Mod.NOT_SHOWN[marks[form]] == true
	end
	if listed and type(W.db) == "table" and type(W.db.countsHeard) == "table" then
		for _, form in ipairs(forms) do W.db.countsHeard["D~" .. form] = nil end
	end
	return listed
end

-- low..high: what the message says the count is. Returns the count believed (low, or the bound below it), or nil.
local function judge(key, low, high, kind)
	local db, t, where = W.db, clock(), world()
	if type(db) ~= "table" or not t then return low end
	-- (one saved file serves every world: two players in two worlds can have one name)
	if not where then
		if low > Mod.mostEver(t) then return nil end
		return low
	end
	local hour, day = LIMIT[kind], LIMIT.day
	if type(db.countsHeard) ~= "table" then db.countsHeard = {} end
	local list, id = db.countsHeard, kind .. "~" .. where .. "~" .. key
	local r = list[id]
	if not goodRow(r) or r.at - t > Mod.BACK then
		if low > Mod.mostEver(t) then return nil end
		if r == nil then makeRoom(list) end
		list[id] = { n = high, at = t, h = high + hour.burst, d = high + day.burst }
		return low
	end
	local gone = math.max(0, t - r.at)
	local h, d = r.h + gone * hour.rate, r.d + gone * day.rate
	local got = math.floor(math.min(low, h, d))
	-- (a lower count, such as the same driver's other PC, never lowers what was believed before)
	r.n = math.max(r.n, got == low and high or got)
	r.at = math.max(r.at, t)
	r.h, r.d = math.min(h, r.n + hour.burst), math.min(d, r.n + day.burst)
	return got
end

local function believed(key, heard, kind)
	if type(key) ~= "string" or key == "" then return heard end
	if kind ~= "E" then
		if notShown(key) then return nil end
		return judge(key, heard, heard, "D")
	end
	local Eats = W.Eats
	local steps = Eats.TITLE_STEPS
	local low, nextAt = steps[heard + 1], steps[heard + 2]
	if not low then return heard end
	local got = judge(key, low, nextAt and nextAt - 1 or low, "E")
	return (got == nil or got >= low) and heard or Eats.TitleRank(got)
end

-- W.CountBelieved(key, heard[, kind]) -> the number to show for this player, or nil (none heard, nobody can have it, or not shown).
-- key: the sender the game named; kind "E": heard is an Eats title rank, else a summon count. Any failure: as heard.
function W.CountBelieved(key, heard, kind)
	if type(heard) ~= "number" or heard < 0 or heard ~= math.floor(heard) then return nil end
	local ok, v = pcall(believed, key, heard, kind)
	if ok then return v end
	return heard
end
