-- Mutation run guards for Wuber/UI/WhatsNew.lua, Wuber/UI/Minimap.lua,
-- Wuber/UI/Bug.lua, Wuber/Drive/Rank.lua, and Wuber/Drive/Log.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	opts = opts or {}
	local c = w:addClient(opts.name or "Ana Smith", {
		spot = opts.spot or "Orgrimmar",
		class = opts.class or "WARLOCK",
		faction = opts.faction or "Horde",
		saved = opts.saved,
	})
	w:advance(2)
	return w, c, c.W, c.W.Drive, c.W.UI
end

---------------------------------------------------------------------------
-- UI.Bug
---------------------------------------------------------------------------

-- guards Wuber/UI/Bug.lua:51 (cmp <->>=: plain ignores 1-char names and keeps 2+ char names)
test("mutation b17 bug anonymises known two-char name and ignores one-char name", function()
	local w, c, W, _, UI = setupClient()
	W.drivers = W.drivers or {}
	W.drivers["al"] = { name = "Al" }
	W.drivers["x"] = { name = "X" }
	W.Error("test", "Al and X tested this")
	W.lastError = nil
	local rep = UI.Bug.Report()
	ok(rep:find("driver1 and X tested", 1, true) ~= nil, "two-char name Al is anonymised")
	ok(rep:find(" X ", 1, true) ~= nil, "one-char name X is not treated as a player name")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Rank
---------------------------------------------------------------------------

-- guards Wuber/Drive/Rank.lua:45 (cmp <->>=: ensureRank floors fractional rank count on increment)
test("mutation b17 rank floors fractional rank count when recording verified arrival", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	W.Char().rank = { n = 4.9, seen = {} }
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-floor", tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-floor" }), true, "valid arrival counted")
	eq(DR.RankCount(), 5, "4.9 floored to 4 then incremented to 5")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:97 (cmp ==->~=: heard rejects self-report and accepts other riders)
test("mutation b17 rank heard rejects self-report matching myKey", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	local me = W.myKey
	DR.customers = {
		[me] = { key = me, wuberRide = "r-self", tries = 1 },
		["bob"] = { key = "bob", wuberRide = "r-other-ok", tries = 1 },
	}
	eq(Mod.heard("Ana Smith", "Ana Smith", me, { "r-self" }), false, "self-report rejected")
	eq(Mod.heard("Bob", "Bob", "bob", { "r-other-ok" }), true, "other rider accepted")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:100 (cmp >-><=: heard rejects ride id longer than 24 characters)
test("mutation b17 rank heard rejects ride id longer than 24 chars", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	local longId = string.rep("x", 25)
	DR.customers = { ["bob"] = { key = "bob", wuberRide = longId, tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { longId }), false, "overlong ride id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:101 (if cond negated: heard rejects duplicate ride id in same session)
test("mutation b17 rank heard rejects duplicate ride id across riders in same session", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = {
		["bob"] = { key = "bob", wuberRide = "r-dup", tries = 1 },
		["cal"] = { key = "cal", wuberRide = "r-dup", tries = 1 },
	}
	eq(Mod.heard("Bob", "Bob", "bob", { "r-dup" }), true, "first arrival with id accepted")
	eq(Mod.heard("Cal", "Cal", "cal", { "r-dup" }), false, "second arrival with same id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:106 (cmp ~=->==: heard rejects mismatched wuberRide id)
test("mutation b17 rank heard rejects mismatched wuberRide id", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-expected", tries = 1 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-other" }), false, "mismatched ride id rejected")
	T.clean(w)
end)

-- guards Wuber/Drive/Rank.lua:107 (cmp <->>=: heard rejects customer with zero summon tries)
test("mutation b17 rank heard rejects customer with zero summon tries", function()
	local w, c, W, DR = setupClient()
	local Mod = W.Mod("Drive.Rank")
	DR.customers = { ["bob"] = { key = "bob", wuberRide = "r-zero", tries = 0 } }
	eq(Mod.heard("Bob", "Bob", "bob", { "r-zero" }), false, "zero tries rejected")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Drive.Log
---------------------------------------------------------------------------

-- guards Wuber/Drive/Log.lua:140 (cmp <=->>: trim does not drop rides when under cap)
test("mutation b17 log LogRide keeps entries when under cap", function()
	local w, c, W, DR = setupClient()
	DR.LogRide(10000, "Bob", "t", 10000)
	eq(#DR.Log().rides, 1, "ride entry kept when under cap")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:211 (cmp >=-><: RaidCount includes only hours at or after since)
test("mutation b17 log RaidCount counts only hours from since onward", function()
	local w, c, W, DR = setupClient()
	local l = DR.Log()
	local now = c.env.time()
	local oldHk = c.env.date("%Y%m%d%H", now - 10 * 3600)
	local curHk = c.env.date("%Y%m%d%H", now)
	l.raid[oldHk] = 5
	l.raid[curHk] = 2
	eq(DR.RaidCount(now - 2 * 3600), 2, "only recent raid hour counted")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:231 (swap and->or: LogNet accepts both wreq and wdec)
test("mutation b17 log LogNet records both wreq and wdec", function()
	local w, c, W, DR = setupClient()
	DR.LogNet("wreq")
	DR.LogNet("wdec")
	local tot = DR.LogTotals(0)
	eq(tot.wreq, 1, "wreq incremented")
	eq(tot.wdec, 1, "wdec incremented")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:296 (cmp ~=->==: Rivals excludes self and counts other drivers)
test("mutation b17 log Rivals excludes self and counts other drivers", function()
	local w, c, W, DR = setupClient()
	local me = W.Key(W.Me())
	W.drivers = {
		[me] = { name = W.Me(), state = "open" },
		["rival one"] = { name = "Rival One", state = "open" },
		["rival two"] = { name = "Rival Two", state = "open" },
	}
	eq(DR.Rivals(), 2, "counts two rivals and excludes self")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:423 (cmp ~=->==: RestoreStats rejects non-table and restores table)
test("mutation b17 log RestoreStats rejects non-table and restores removed stats", function()
	local w, c, W, DR = setupClient()
	eq(DR.RestoreStats(nil), false, "nil returns false")
	W.db.drive.stats = { rides = 3, copper = 5000, tips = 500 }
	local removed = DR.ResetStats()
	local ever = DR.Stats()
	eq(ever.rides, 0, "reset cleared rides")
	eq(DR.RestoreStats(removed), true, "RestoreStats returns true")
	ever = DR.Stats()
	eq(ever.rides, 3, "rides restored")
	eq(ever.copper, 5000, "copper restored")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:600 (cmp <=->>: tipOf returns 0 when price is 0 and copper-price when price > 0)
test("mutation b17 log LogTotals computes tips only when price is positive", function()
	local w, c, W, DR = setupClient()
	DR.LogRide(15000, "Bob", "t", 10000)
	DR.LogRide(10000, "Cal", "t", 0)
	local tot = DR.LogTotals(0)
	eq(tot.tips, 5000, "tip is 5000 from priced ride and 0 from unpriced ride")
	T.clean(w)
end)

-- guards Wuber/Drive/Log.lua:953 (cmp <->>=: LogPrune drops hours older than 120 days and keeps current hour)
test("mutation b17 log LogPrune removes expired hour keys and keeps current hour", function()
	local w, c, W, DR = setupClient()
	local l = DR.Log()
	local now = c.env.time()
	local curHk = c.env.date("%Y%m%d%H", now)
	l.open["2020010100"] = 10
	l.open[curHk] = 15
	DR.LogPrune()
	eq(l.open["2020010100"], nil, "expired hour key pruned")
	eq(l.open[curHk], 15, "current hour key kept")
	T.clean(w)
end)
