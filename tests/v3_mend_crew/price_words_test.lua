-- 3.0.0: where the saved fare is raised to the lowest one, the old amount typed into the driver's own advert and price whisper goes with it.
local T = ...
local test, eq = T.test, T.eq

-- the words as they stand after the first login with this version
local function after(price, templates, chr)
	local w = T.newWorld()
	local c = { captain = "", wizard = true, price = price }
	for k, v in pairs(chr or {}) do c[k] = v end
	local a = w:addClient(T.ANITA, { spot = "Undercity", class = "WARLOCK",
		saved = { Wuber = { chars = { [T.ANITA:lower()] = c }, drive = { v = 1, templates = templates } } } })
	T.settle(w)
	return w, a, a.W.db.drive.templates
end

test("mend crew: the old fare in the driver's own advert and price whisper becomes the fare of today, and follows it", function()
	local w, a, own = after(5000, { advert = "Summons to {dest} only 50s, whisper me inv", price = "Hi {name}, it is 50s to {dest}", busy = "back in 50s" })
	eq(a.W.Char().price, 10000, "control: the fare was raised")
	eq(own.advert, "Summons to {dest} only {price}, whisper me inv")
	eq(own.price, "Hi {name}, it is {price} to {dest}")
	eq(own.busy, "back in 50s", "another message stays as it was written")
	eq(a.W.Drive.AdvertText(), "Summons to Undercity only 1g, whisper me inv")
	a.W.Drive.SetPrice(20000)
	w:advance(1)
	eq(a.W.Drive.AdvertText(), "Summons to Undercity only 2g, whisper me inv")
	T.clean(w)
end)

test("mend crew: only the very amount standing alone: no other number is touched", function()
	for text, want in pairs({
		["50s"] = "{price}", ["(50s!) 50s."] = "({price}!) {price}.", ["\230\157\16550s\229\144\167"] = "\230\157\165{price}\229\144\167",
		["150s"] = "150s", ["1g 50s"] = "1g 50s", ["1g50s"] = "1g50s", ["1 gold 50s"] = "1 gold 50s", ["1.50s"] = "1.50s", ["50s 20c"] = "50s 20c", ["50sec"] = "50sec", ["75s"] = "75s",
	}) do
		local w, a, own = after(5000, { advert = text })
		eq(own.advert, want)
		T.clean(w)
	end
	local w, a, own = after(7550, { advert = "75s 50c a ride, not 75s" })
	eq(own.advert, "{price} a ride, not 75s")
	T.clean(w)
end)

test("mend crew: a fare that is not raised leaves the words alone, and damaged ones do no harm", function()
	local w, a, own = after(10000, { advert = "only 1g or 50s" })
	eq(own.advert, "only 1g or 50s")
	T.clean(w)
	w, a, own = after(5000, { advert = 7, price = false })
	eq(a.W.Char().price, 10000)
	T.clean(w)
	-- a clicker's own fare, kept aside while the captain's counts, is raised: the words are for that one
	w, a, own = after(5000, { advert = "only 50s" }, { captain = "Bea Jones", crewOwn = { price = 5000 } })
	eq(own.advert, "only {price}")
	T.clean(w)
end)
