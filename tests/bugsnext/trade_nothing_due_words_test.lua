-- A trade with nothing due (Wuber/Drive/Plan.lua tradeStep). W.Money(0) is "free", so a trade from someone who owes
-- nothing made the big button say "waiting for free" (or "free is due - accept by hand ..."): a free claim, which
-- the author forbids anywhere in Wuber. Found by the bug hunt (universal.no_banned_words, a crew member who left the
-- crew while a peer opened a trade, 2.4.8). The amount is said only when something is due.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function makeDriver()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = T.driver(w, "Anita Lift", { class = "WARLOCK", zone = "Undercity", price = 5000, shards = 5 })
	T.settle(w)
	return w, c, c.W, c.W.Drive
end

local function words(plan)
	return table.concat({ tostring(plan.title or ""), tostring(plan.sub or ""), tostring(plan.tradeTitle or ""), tostring(plan.tradeSub or "") }, " | ")
end

local function tradePlan(money, due)
	local w, c, W, DR = makeDriver()
	DR.char().drive = true
	local cust = { name = "Dan Miller", key = "dan miller", state = "arrived", price = 5000, paid = 5000 - due }
	DR.customers[cust.key] = cust
	DR.trade = { key = cust.key, name = cust.name, ready = false, mine = 0, money = money, due = due }
	local plan = DR.Plan()
	return w, plan
end

test("trade with nothing due: an empty trade never says 'waiting for free'", function()
	local w, plan = tradePlan(0, 0)
	ok(plan.tradeTitle and plan.tradeTitle:find("Dan is trading", 1, true), "control: the trade line shows: " .. words(plan))
	ok(not words(plan):lower():find("free", 1, true), "no free claim: " .. words(plan))
	T.clean(w)
end)

test("trade with nothing due: money offered with nothing due never says 'free is due'", function()
	local w, plan = tradePlan(100, 0)
	ok(plan.tradeTitle and plan.tradeTitle:find("offers", 1, true), "control: the offer line shows: " .. words(plan))
	ok(not words(plan):lower():find("free", 1, true), "no free claim: " .. words(plan))
	ok(words(plan):find("accept by hand if that is fine", 1, true), "it still says to accept by hand: " .. words(plan))
	T.clean(w)
end)

test("trade with nothing due guard: with money due the line still names it", function()
	local w, plan = tradePlan(0, 5000)
	eq(plan.tradeSub, "waiting for 50s", "the amount due is said")
	T.clean(w)
	local w2, plan2 = tradePlan(100, 5000)
	eq(plan2.tradeSub, "50s is due - accept by hand if that is fine", "the amount due is said beside an offer")
	T.clean(w2)
end)
