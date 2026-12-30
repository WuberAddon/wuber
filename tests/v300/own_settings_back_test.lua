-- 3.0.0: whoever leaves a crew has their own two raid messages back too ("Whispering raiders when their summon starts", "Asking the raid
-- to click the portal"), like the rest of their settings. And a price typed in a window with a fast clock leaves the captain's as it is.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("v300 own settings back: the two raid messages, on and off", function()
	for _, own in ipairs({ true, false }) do
		local w = H.NewWorld({})
		local cs = {}
		for i, n in ipairs({ ANA, BEA }) do cs[i] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 10 }) end
		w:group({ ANA, BEA })
		w:advance(5)
		local A, B = cs[1].W.Drive, cs[2].W.Drive
		B.SetOpt("raidsum", own) B.SetOpt("raidclick", own)
		ok(A.OfferCrew(BEA)) w:advance(3)
		B.AnswerOffer(ANA, true) w:advance(3)
		A.SetOpt("raidsum", not own) A.SetOpt("raidclick", not own)
		w:advance(6)
		eq(B.opts().raidsum, not own, "control: the captain's in the crew") eq(B.opts().raidclick, not own)
		cs[2] = w:reload(cs[2]) w:advance(5)
		B = cs[2].W.Drive
		B.LeaveCrew() w:advance(3)
		eq(B.opts().raidsum, own, "her own again") eq(B.opts().raidclick, own)
		T.clean(w)
	end
end)

test("v300 own settings back: a price from a window with a fast clock moves neither the captain's price nor its time", function()
	local w = H.NewWorld({})
	local c = {}
	for _, n in ipairs({ ANA, BEA, CAL }) do
		local mates = {}
		for _, m in ipairs({ ANA, BEA, CAL }) do if m ~= n then mates[#mates + 1] = { name = m, role = "lock", app = true } end end
		c[n] = w:addClient(n, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(n)] = {
			crew = mates, captain = n == ANA and "" or ANA, wizard = true, price = 10000 } } } } })
	end
	w:group({ ANA, BEA, CAL })
	w:advance(15)
	local A, B = c[ANA].W.Drive, c[BEA].W.Drive
	A.SetPrice(50000)
	w:advance(6)
	ok(A.PriceClickAt() > 0, "control: typed here")
	local now = c[BEA].env.GetServerTime
	c[BEA].env.GetServerTime = function() return now() + 60 end -- (the furthest ahead that still counts as a click)
	B.char().price, B.char().priceAt = 20000, now() + 60 - 1700000000
	B.SendConfig()
	w:advance(0.3)
	eq(A.char().price, 50000, "the captain's price")
	ok(A.PriceClickAt() > 0, "and it is known when it was typed: " .. tostring(A.char().priceAt))
	T.clean(w)
end)
