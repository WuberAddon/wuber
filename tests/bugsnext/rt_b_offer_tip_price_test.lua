-- Red team (trade and money): a rider who names a price AND a tip in one public line ("5g, will tip 20s") offers
-- the price; the tip is extra money on top. The line must be read as the price, never as the tip alone, or a
-- generous rider is skipped as "offering less than my price" (or, with a lowest price set, charged the tip as the fare).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver(price)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = price
	return w, a, DR
end

test("rt b: a price with a tip after it reads as the price, not the tip", function()
	local w, a, DR = driver(10000)
	eq(DR.OfferedPrice("wtb port uc 5g, will tip 20s"), 50000, "5g and a 20s tip: the offer is 5g")
	eq(DR.OfferedPrice("lf summon to uc 3g and tip 50s"), 30000, "3g and a 50s tip: the offer is 3g")
	T.clean(w)
end)

test("rt b: a rider offering more than my price plus a tip is not skipped as a low offer", function()
	local w, a, DR = driver(10000)
	local what, offered = DR.OfferDeal("wtb port uc 5g, will tip 20s", "Undercity")
	eq(what, nil, "skip switch on: an offer of 5g against my 1g is the normal price (got " .. tostring(what) .. " at " .. tostring(offered) .. ")")
	T.clean(w)
end)

test("rt b: with a lowest price set, a price plus a tip is never taken as a deal at the tip", function()
	local w, a, DR = driver(100000)
	DR.SetOpt("skipLowOffers", false)
	DR.SetLowestPrice(20000)
	local what, offered = DR.OfferDeal("wtb port uc 20g, will tip 30s", "Undercity")
	eq(what, nil, "an offer of 20g against my 10g is the normal price (got " .. tostring(what) .. " at " .. tostring(offered) .. ")")
	T.clean(w)
end)
