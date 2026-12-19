-- Review of 2.8.1, note 4: Net.RingList's heldPool (Wuber/Net/RingList.lua, step) kept one entry per driver key ever
-- held while driving and never let one go. Now it holds only the drivers held this step and is emptied when not
-- driving; telling a driver who said X as closed (S.closed) works as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local R = dofile(T.dir .. "/lib/rings.lua")(T)

local function setup()
	local w = T.newWorld()
	local a = R.driver(w, T.ANITA, { netOnly = true, rewrite = R.onLists })
	w:advance(2)
	local W = a.W
	local RL = W.Mod("Net.RingList")
	ok(RL.ensure(), "the rings lists are on in this client")
	return w, a, W, RL
end

local function hold(W, names)
	for k in pairs(W.drivers) do W.drivers[k] = nil end
	for _, n in ipairs(names) do
		W.drivers[W.Key(n)] = { name = n, heard = true, dest = "Undercity", state = "open" }
	end
end

test("review281 heldPool: many drivers come and go, the pool stays at the current count", function()
	local w, a, W, RL = setup()
	eq(type(RL.HeldPoolSize), "function", "a read-only count for the test")
	for round = 1, 20 do
		local names = {}
		for i = 1, 5 do names[i] = ("Driver R%dN%d"):format(round, i) end
		hold(W, names)
		RL.tick(true)
		eq(RL.HeldPoolSize(), 5, "round " .. round .. ": only the five held now")
	end
	hold(W, { "Driver Last" })
	RL.tick(true)
	eq(RL.HeldPoolSize(), 1, "one held, one kept")
	RL.tick(false)
	eq(RL.HeldPoolSize(), 0, "not driving: the pool is empty")
	T.clean(w)
end)

test("review281 heldPool: a driver who said X and went is still told as closed", function()
	local w, a, W, RL = setup()
	hold(W, { "Mia Open", "Vex Open" })
	RL.tick(true)
	eq(RL.stats().closedTold, 0, "nobody closed yet")
	RL.saidX(W.Key("Mia Open"))
	hold(W, { "Vex Open" })
	RL.tick(true)
	eq(RL.stats().closedTold, 1, "Mia said X and went: told as closed")
	eq(RL.HeldPoolSize(), 1, "only Vex held")
	-- a row that merely lapsed (no X) is not told as gone
	hold(W, {})
	RL.tick(true)
	eq(RL.stats().closedTold, 1, "Vex lapsed without X: not told")
	eq(RL.HeldPoolSize(), 0, "nobody held")
	-- Mia back: her closed entry goes
	hold(W, { "Mia Open" })
	RL.tick(true)
	eq(RL.stats().closedTold, 0, "back: no longer told as closed")
	T.clean(w)
end)
