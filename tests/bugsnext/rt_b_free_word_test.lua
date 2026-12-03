-- Red team (trade and money): the word "free" in a public line is a price of nothing only when the rider asks for a free summon. A rider
-- who says they are free (available) is no zero-price offer: they are skipped as "offering less than my price" today, so a payer is ignored.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("rt b: 'free' that says the rider is available is not an offer of nothing", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	T.settle(w)
	local DR = a.W.Drive
	DR.char().price = 10000
	eq(DR.OfferedPrice("wtb summon to uc free"), 0, "control: a free summon is a price of nothing")
	eq(DR.OfferedPrice("wtb summon to uc for free"), 0, "control: for free")
	for _, line in ipairs({
		"wtb summon to uc, im free now",
		"lf port to uc, free to go anytime",
		"need summon to uc, got a free slot",
		"wtb summon uc, im free after raid",
		"summon to uc please, will be free soon",
	}) do
		eq(DR.OfferedPrice(line), nil, "no price in: " .. line)
		eq((DR.OfferDeal(line, "Undercity")), nil, "not skipped as a low offer: " .. line)
	end
	T.clean(w)
end)
