-- 2.9.6, summon counts: which of them are judged at all (Net/Beacons.lua, Eats/Mage.lua) and the most a driver's own saved count
-- can be (Drive/Rank.lua). The fake game's date is before the count existed: world() moves the server's clock to 22 December.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 count"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local S = dofile(T.dir .. "/lib/strangers.lua")
local DAY = 86400

local function world()
	local w = T.newWorld()
	w:skipRealClock(35 * DAY)
	w.realm = T.H.FOUNDER_REALM
	return w
end

test("296 count: one heard over the community's channel, which crosses worlds, is neither judged nor saved nor shown", function()
	local w = world()
	w.realm = T.H.FOUNDER_REALM
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W = r.W
	S.online(w, "Bob Stone")
	-- (as Net.Inbox hands on a D of that channel)
	local function far(count)
		local f = {}
		for i = 1, 34 do f[i] = "" end
		f[1], f[2], f[3], f[4], f[5], f[7] = "Ratchet", "1413", "500", "500", "5000", "open"
		f[8], f[9], f[11], f[13], f[16], f[22] = "1", "4", "2.9.6", "0", "1", tostring(count)
		W.Mod("Net.Beacons").heardBeacon("Bob Stone", "Bob Stone", "bob stone", f, "1", "CHANNEL", true)
	end
	local function rank() return W.drivers["bob stone"] and W.drivers["bob stone"].rank end
	far(1)
	ok(W.drivers["bob stone"], "listed")
	eq(rank(), nil, "no count from there")
	eq(next(W.db.countsHeard or {}), nil, "none remembered")
	S.hear(w, r, "Bob Stone", { count = 5000 })
	eq(rank(), 5000, "the count from my own world is a first one: shown as heard")
	far(1)
	eq(rank(), 5000, "and stays beside another one from there")
	far(99999)
	S.hear(w, r, "Bob Stone", { count = 5010 })
	eq(rank(), 5010, "which is judged by what was heard here")
	T.clean(w)
end)

test("296 count: a courier's rank over the community's channel is neither judged nor saved", function()
	local w = world()
	local b = T.rider(w, T.TESTCHAR, { class = "WARRIOR" })
	T.settle(w)
	local W = b.W
	local heard = W.Mod("Eats.Net").heardE
	local function hear(rank, viaComm)
		heard("Ana Smith", "Ana Smith", "ana smith", { W.Eats.PROTO, "1", W.Faction(), "20", "20", "500", "1454", tostring(rank) }, "CHANNEL", viaComm)
		for _, c in ipairs(W.Eats.Couriers()) do if c.key == "ana smith" then return c.rank end end
	end
	eq(hear(3, true), 0, "no title from there")
	eq(next(W.db.countsHeard or {}), nil, "none remembered")
	eq(hear(5, false), 5, "a first one of my own world: as heard")
	eq(hear(0, true), 5, "and it stays")
	T.clean(w)
end)

test("296 count: my own saved count is never more than anybody can have, whatever stands beside it", function()
	local w = world()
	local d = T.driver(w, T.ANITA, {})
	w:advance(3)
	local W = d.W
	local Rank, C = W.Mod("Drive.Rank"), W.Mod("Net.Counts")
	local t = C.clock()
	local function row(n) return { n = n, seen = {}, good = { n = n, at = t, used = 0, seal = Rank.seal(n, t, 0) } } end
	W.Char().rank = row(20000)
	eq(W.Drive.RankCount(), 0, "nobody can have 20,000 by now")
	eq(W.Char().rank.removed, 20000, "the number is kept beside it")
	eq(W.Drive.RankCount(), 0, "and it stays so")
	local most = C.mostEver(t)
	W.Char().rank = row(most)
	eq(W.Drive.RankCount(), most, "the most anybody can have is kept")
	-- no server clock, or one from before the count began: nothing is judged
	W.Char().rank = row(20000)
	d.env.GetServerTime = function() return nil end
	eq(W.Drive.RankCount(), 20000)
	T.clean(w)
end)
