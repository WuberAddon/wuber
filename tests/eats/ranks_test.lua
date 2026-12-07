-- Wuber Eats A1, the rank rules (Wuber/Eats/Items.lua): RankOf, MinLevel, MyLevel, CanMake, RankChoices, BestRank.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats ranks"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local WATER = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 }
local FOOD = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 }
local MIN_LV = { 1, 5, 15, 25, 35, 45, 55 }

local function one(opts)
	local w = T.newWorld()
	local m = E.mage(w, T.ANA, opts)
	T.settle(w)
	return w, m
end

test("eats ranks: RankOf and table test over buyer levels 1..60 against Mage maxima 0..7 and unknown", function()
	local w, m = one()
	local Eats = m.W.Eats
	ok(type(Eats) == "table" and type(Eats.RankOf) == "function", "RankOf exists")
	ok(type(Eats) == "table" and type(Eats.RankChoices) == "function", "RankChoices exists")
	ok(type(Eats) == "table" and type(Eats.BestRank) == "function", "BestRank exists")
	if type(Eats.RankChoices) ~= "function" then T.clean(w) return end

	for r = 1, 7 do
		local rw, kw = Eats.RankOf(WATER[r])
		eq(rw, r, "water rank " .. r)
		eq(kw, "water", "water kind " .. r)
		local rf, kf = Eats.RankOf(FOOD[r])
		eq(rf, r, "food rank " .. r)
		eq(kf, "food", "food kind " .. r)
	end
	eq(Eats.RankOf(12345), nil, "unknown id")

	local levels = { 1, 4, 5, 14, 15, 37, 54, 55, 60 }
	local expectedCap = { [1] = 1, [4] = 1, [5] = 2, [14] = 2, [15] = 3, [37] = 5, [54] = 6, [55] = 7, [60] = 7 }
	local mages = { 0, 1, 2, 3, 4, 5, 6, 7, "unknown" }

	for _, kind in ipairs({ "water", "food" }) do
		local ids = kind == "water" and WATER or FOOD
		for _, lv in ipairs(levels) do
			local lvCap = expectedCap[lv]
			for _, mg in ipairs(mages) do
				local mageArg = mg == "unknown" and nil or mg
				local wantTop = mg == "unknown" and lvCap or math.min(lvCap, mg)
				local list = Eats.RankChoices(kind, lv, mageArg)
				eq(#list, wantTop, kind .. " lv=" .. lv .. " mage=" .. tostring(mg) .. " count")
				for idx, entry in ipairs(list) do
					local r = wantTop - idx + 1
					eq(entry.rank, r, "rank order")
					eq(entry.id, ids[r], "id")
					eq(entry.minLevel, MIN_LV[r], "minLevel")
					eq(entry.best, idx == 1, "best flag")
				end
				local best = Eats.BestRank(kind, lv, mageArg)
				if wantTop == 0 then
					eq(best, nil, "BestRank nil when mageMax 0")
				else
					ok(best ~= nil and best.rank == wantTop and best.id == ids[wantTop] and best.best == true, "BestRank")
				end
			end
		end
	end
	T.clean(w)
end)

test("eats ranks: the game's level for an item beats the table", function()
	local w, m = one()
	local Eats = m.W.Eats
	if type(Eats.MinLevel) ~= "function" then ok(false, "MinLevel exists") T.clean(w) return end
	-- Override GetItemInfo for 2288 (rank 2 water, table says 5) to say minLevel = 12
	local orig = m.env.C_Item.GetItemInfo
	m.env.C_Item.GetItemInfo = function(id)
		if tonumber(id) == 2288 then
			return "Conjured Fresh Water", "|cffffffff|Hitem:2288::::::::60:::::|h[Conjured Fresh Water]|h|r", 1, 1, 12, "Consumable", "Food & Drink", 20, "", 132794, 0
		end
		return orig(id)
	end
	m.env.GetItemInfo = m.env.C_Item.GetItemInfo
	eq(Eats.MinLevel(2288), 12, "game minLevel 12 beats table 5")
	local list10 = Eats.RankChoices("water", 10, 7)
	eq(#list10, 1, "level 10 cannot use rank 2 when game says 12")
	eq(list10[1].rank, 1, "only rank 1")
	local list12 = Eats.RankChoices("water", 12, 7)
	eq(#list12, 2, "level 12 can use rank 2")
	eq(list12[1].rank, 2, "rank 2 is best")
	T.clean(w)
end)

test("eats ranks: nil, secret or erroring UnitLevel gives no choices (2.6.0 fallback)", function()
	local w, m = one()
	local Eats = m.W.Eats
	if type(Eats.MyLevel) ~= "function" then ok(false, "MyLevel exists") T.clean(w) return end
	m.env.UnitLevel = function() return nil end
	eq(Eats.MyLevel(), nil, "nil UnitLevel")
	eq(#Eats.RankChoices("water", Eats.MyLevel(), 7), 0, "no choices on nil level")
	m.env.UnitLevel = function() return H.SECRET end
	eq(Eats.MyLevel(), nil, "secret UnitLevel")
	eq(#Eats.RankChoices("food", Eats.MyLevel(), 7), 0, "no choices on secret level")
	m.env.UnitLevel = function() error("boom") end
	eq(Eats.MyLevel(), nil, "erroring UnitLevel")
	eq(#Eats.RankChoices("water", Eats.MyLevel(), 7), 0, "no choices on erroring level")
	eq(Eats.errors, 0, "no Eats error budget spent")
	T.clean(w)
end)

test("eats ranks: CanMake from fake spellbook, level fallback, bags, and login doubt", function()
	-- 1. Login doubt: spellbook blank for 5s after login
	local w1 = T.newWorld()
	local m1 = E.mage(w1, T.ANA, { level = 60, spellbookLate = 5, spells = { 5504, 5505, 5506 } })
	w1:advance(0.2) -- after PLAYER_LOGIN, while spellbook is still loading (< 5s)
	local Eats1 = m1.W.Eats
	if type(Eats1.CanMake) ~= "function" then ok(false, "CanMake exists") T.clean(w1) return end
	local r0, doubt0 = Eats1.CanMake("water")
	eq(doubt0, true, "not sure yet in first seconds after login")
	ok(r0 ~= 0, "never 'you can make nothing' while book is loading")
	w1:advance(6)
	local r1, doubt1 = Eats1.CanMake("water")
	eq(r1, 3, "rank 3 from fake spellbook once loaded")
	ok(not doubt1, "no doubt once book is readable")
	T.clean(w1)

	-- 2. Level fallback when IsPlayerSpell/IsSpellKnown are missing or secret
	local w2, m2 = one({ level = 35 })
	local Eats2 = m2.W.Eats
	m2.api.IsPlayerSpell = nil
	m2.api.IsSpellKnown = nil
	eq((Eats2.CanMake("water")), 4, "level 35 Mage learns water rank 4 at 30 (rank 5 at 40)")
	eq((Eats2.CanMake("food")), 4, "level 35 Mage learns food rank 4 at 32 (rank 5 at 42)")
	m2:setBag(8078, 5) -- rank 6 water in bags
	eq((Eats2.CanMake("water")), 6, "rank found in bags also counts")
	T.clean(w2)
end)

test("eats ranks: level 55 buyer is offered rank 7 from a level 60 Mage (never capped by buyer's own Mage level)", function()
	local w = T.newWorld()
	local b = E.mage(w, T.BEA, { level = 55, spells = { 5504, 5505, 5506, 6127, 10138, 10139 } }) -- level 55 Mage only makes rank 6
	T.settle(w)
	local Eats = b.W.Eats
	if type(Eats.BestRank) ~= "function" then ok(false, "BestRank exists") T.clean(w) return end
	local best = Eats.BestRank("water", Eats.MyLevel(), 7) -- level 60 Mage can make rank 7
	ok(best ~= nil and best.rank == 7 and best.id == 8079, "level 55 buyer gets rank 7 from level 60 Mage")
	T.clean(w)
end)

test("eats ranks: table mage argument keeps water/food max and ready separate", function()
	local w, m = one()
	local Eats = m.W.Eats
	local mage = { maxWater = nil, maxFood = 3, readyWater = nil, readyFood = { [3] = true } }
	local wc = Eats.RankChoices("water", 60, mage)
	eq(#wc, 7, "water offers all 7 when maxWater is nil even if maxFood is 3")
	for _, entry in ipairs(wc) do
		eq(entry.ready, false, "water ready is false when readyWater is nil")
	end
	local fc = Eats.RankChoices("food", 60, mage)
	eq(#fc, 3, "food capped at maxFood 3")
	eq(fc[1].rank, 3, "food best is rank 3")
	eq(fc[1].ready, true, "food rank 3 is ready")
	eq(fc[2].ready, false, "food rank 2 is not ready")
	local bitMage = { maxWater = 4, readyWater = 10 } -- bits 1 and 3 -> ranks 2 and 4
	local bc = Eats.RankChoices("water", 60, bitMage)
	eq(#bc, 4, "4 water ranks")
	eq(bc[1].ready, true, "rank 4 bit set")
	eq(bc[2].ready, false, "rank 3 bit clear")
	eq(bc[3].ready, true, "rank 2 bit set")
	eq(bc[4].ready, false, "rank 1 bit clear")
	T.clean(w)
end)

test("eats ranks: non-Mage CanMake is 0 with no doubt and no spurious EATS stock event", function()
	local w = T.newWorld()
	local r = T.rider(w, T.BEA, { class = "WARRIOR", level = 60 })
	w:advance(0.2)
	local Eats = r.W.Eats
	local rank0, doubt0 = Eats.CanMake("water")
	eq(rank0, 0, "non-Mage CanMake water is 0 at login")
	ok(not doubt0, "non-Mage has no login spellbook doubt")
	local before = E.fired(r, "EATS")
	w:advance(11)
	local rank1, doubt1 = Eats.CanMake("food")
	eq(rank1, 0, "non-Mage CanMake food is 0 after 11s")
	ok(not doubt1, "non-Mage still has no doubt")
	eq(E.fired(r, "EATS"), before, "no spurious EATS event fired on non-Mage")
	T.clean(w)
end)
