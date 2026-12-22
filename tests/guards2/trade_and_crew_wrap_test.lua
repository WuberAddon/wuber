-- Guard and mutation tests for tradeStep nothing-due wording, Crew page wrapping, and row menu scrolling.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, BEA, CAL, BOB = T.ANITA, T.ANA, T.BEA, T.CAL, T.BOB

local function key(name)
	return (name:lower():gsub("[%s%-]+", " "))
end

-- guards Wuber/Drive/Plan.lua:165, Wuber/Drive/Plan.lua:166, Wuber/Drive/Plan.lua:168, Wuber/Drive/Plan.lua:170
test("guards2 b20 trade 1: tradeStep says the amount due only when due > 0 and never says free", function()
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().drive = true
	local k = key(BOB)
	DR.customers[k] = { name = BOB, key = k, state = "arrived", price = 5000, paid = 5000 }

	local function checkTrade(money, due)
		DR.trade = { key = k, name = BOB, ready = false, mine = 0, money = money, due = due }
		return DR.Plan()
	end

	-- Empty trade, nothing due (due = 0 and due < 0)
	for _, d in ipairs({ 0, -500 }) do
		local p = checkTrade(0, d)
		eq(p.tradeTitle, "Bob is trading", "empty trade title (due " .. d .. ")")
		eq(p.tradeSub, nil, "empty trade with due <= 0 has nil tradeSub (never 'waiting for free')")
	end

	-- Money offered, nothing due (due = 0 and due < 0)
	for _, d in ipairs({ 0, -500 }) do
		local p = checkTrade(200, d)
		eq(p.tradeTitle, "Bob offers 2s", "offer title (due " .. d .. ")")
		eq(p.tradeSub, "accept by hand if that is fine", "offer with due <= 0 says accept by hand without 'free is due'")
	end

	-- Empty trade, 50s due
	DR.customers[k].paid = 0
	local pDue0 = checkTrade(0, 5000)
	eq(pDue0.tradeTitle, "Bob is trading", "empty trade title when 50s due")
	eq(pDue0.tradeSub, "waiting for 50s", "empty trade names 50s due")

	-- Money offered (2s), 50s due
	local pDueOffer = checkTrade(200, 5000)
	eq(pDueOffer.tradeTitle, "Bob offers 2s", "partial offer title")
	eq(pDueOffer.tradeSub, "50s is due - accept by hand if that is fine", "partial offer names 50s due and accept by hand")
	T.clean(w)
end)
