-- Offers in the app, step 1: the driver's price rule on a number. DR.OfferVerdict(offered, place) is the rule
-- DR.OfferDeal applies to a public line, on a price already read; DR.OfferDeal(text, place) gives what it always gave.
-- Also the small pieces the next step uses: DR.AppDeal, DR.OFFER_GAP and DR.offerRefused (pruned by DR.QueueTick).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local GOLD = 20000

-- a driver at Undercity, price 2g; skip switch and lowest price as asked
local function driver(skip, lowest)
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = GOLD
	DR.SetOpt("skipLowOffers", skip)
	DR.SetLowestPrice(lowest)
	return w, a, DR
end

local function verdict(DR, offered)
	local what, p, limit = DR.OfferVerdict(offered, "Undercity")
	return what, p, limit
end

test("offers rule: OfferVerdict gives skip / deal / nil for the cases of the table", function()
	-- skip switch on (the default): below my price is skipped, whatever the lowest price says
	local w, a, DR = driver(true, 16000)
	local what, p, limit = verdict(DR, 17000)
	eq(what, "skip", "skip on, below my price") eq(p, 17000, "the offer") eq(limit, GOLD, "against my price")
	eq(verdict(DR, GOLD), nil, "skip on, at my price: the normal price")
	eq(verdict(DR, 2 * GOLD), nil, "skip on, above my price: the normal price")
	eq(verdict(DR, nil), nil, "no offer: the normal price")
	eq(verdict(DR, "abc"), nil, "not a number: no offer")
	T.clean(w)
	-- skip switch off, lowest 1g 60s
	w, a, DR = driver(false, 16000)
	what, p, limit = verdict(DR, 17000)
	eq(what, "deal", "between lowest and mine: a deal") eq(p, 17000, "at their price") eq(limit, GOLD, "mine named")
	what, p = verdict(DR, 16000)
	eq(what, "deal", "at the lowest: a deal") eq(p, 16000, "at their price")
	what, p, limit = verdict(DR, 15999)
	eq(what, "skip", "under the lowest: skipped") eq(limit, 16000, "against the lowest")
	eq(verdict(DR, GOLD), nil, "at my price: the normal price")
	eq(verdict(DR, 30000), nil, "above my price: the normal price")
	T.clean(w)
	-- skip switch off, no lowest price: (3.0.0) they hear the price before any invite (the app declines it in a later step)
	w, a, DR = driver(false, nil)
	what, p, limit = verdict(DR, 17000)
	eq(what, "tell", "skip off, no lowest: told first") eq(p, 17000, "the offer") eq(limit, GOLD, "my price named")
	eq(verdict(DR, GOLD), nil, "at my price: the normal price")
	-- (3.0.0) a price of 0 cannot be: it counts as the lowest fare
	DR.char().price = 0
	eq(verdict(DR, 100), "tell", "my price 0 counts as 1g: told first")
	T.clean(w)
end)

test("offers rule: OfferDeal on a line gives what it gave, and the same as OfferVerdict on its price", function()
	local lines = { "wtb summon to uc 1g 50s", "wtb summon to uc free", "wtb summon to uc 1g 60s", "wtb summon to uc 1g 70s",
		"wtb summon to uc 2g", "wtb summon to uc 3g", "wtb summon to uc", "wtb summon to uc 5s or 2g", "wtb summon to uc 70",
		"wtb summon to uc 50c" }
	local expect = { skip = { "wtb summon to uc 1g 50s", "wtb summon to uc free", "wtb summon to uc 50c" },
		deal = { "wtb summon to uc 1g 60s", "wtb summon to uc 1g 70s" } }
	for _, skip in ipairs({ true, false }) do
		local w, a, DR = driver(skip, 16000)
		for _, line in ipairs(lines) do
			local a1, b1, c1 = DR.OfferDeal(line, "Undercity")
			local a2, b2, c2 = DR.OfferVerdict(DR.OfferedPrice(line), "Undercity")
			ok(a1 == a2 and b1 == b2 and c1 == c2, "same answer for: " .. line)
		end
		T.clean(w)
	end
	local w, a, DR = driver(false, 16000)
	for _, line in ipairs(expect.skip) do eq(DR.OfferDeal(line, "Undercity"), "skip", line) end
	for _, line in ipairs(expect.deal) do eq(DR.OfferDeal(line, "Undercity"), "deal", line) end
	eq(DR.OfferDeal("wtb summon to uc 2g", "Undercity"), nil, "my price")
	eq(DR.OfferDeal("wtb summon to uc", "Undercity"), nil, "no price")
	T.clean(w)
end)

test("offers rule: AppDeal keeps an offer like a chat deal, once; the refusal gap is kept 900 s and then dropped", function()
	local w, a, DR = driver(false, 16000)
	eq(DR.OFFER_GAP, 900, "the gap")
	ok(type(DR.AppDeal) == "function", "AppDeal is public")
	local c = DR.Create("Pat Rider", "joined", "group")
	ok(c ~= nil, "a row")
	if c then
		c.station = "Undercity"
		DR.AppDeal(c, 17000)
		eq(c.agreed, 17000, "the agreed price") eq(c.price, 17000, "the ride's price") eq(c.agreedFor, "Undercity", "for its place")
		DR.AppDeal(c, 16000)
		eq(c.agreed, 17000, "the first price holds")
		local d = DR.Create("Sam Rider", "joined", "group")
		if d then
			d.station = "Undercity"
			DR.AppDeal(d, GOLD)
			eq(d.agreed, nil, "not below my price: no deal")
			DR.AppDeal(d, 100)
			eq(d.agreed, nil, "under the lowest fare: no deal")
		end
	end
	DR.offerRefused["pat rider"] = 1000
	DR.QueueTick(1899)
	ok(DR.offerRefused["pat rider"] ~= nil, "kept inside the gap")
	DR.QueueTick(1900)
	eq(DR.offerRefused["pat rider"], nil, "dropped at the gap")
	T.clean(w)
end)
