-- (3.0.0) Nobody is invited at more than they offered or saw before they were told the price: offers in chat under a 1g driver's
-- price, with and without a "Lowest price I accept"; offers in WUBER HOUR; Wuber's own whisper at a fare that is no longer true;
-- a raincheck from before the lowest fare went up; and the three drivers a place request asks.
-- Loaded by tests/run.lua with its table T.
local T = ...
local test, ok, eq = T.test, T.ok, T.eq
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ANITA = T.ANITA
local HOUR = 1797783540 + 660 -- (inside the hour, tests/wuberhour/)

local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

-- a driver at Undercity whose data was saved by 2.9: o.price, o.lowest (as saved), o.skip (the skip switch), o.public (Invite public
-- chat riders), o.reply = false (Whisper back off), o.hour
local function driver(o)
	local w = T.newWorld()
	local a = T.driver(w, ANITA, { spot = "Undercity", saved = { Wuber = { chars = { [key(ANITA)] = { wizard = true, price = o.price or 10000, lowestPrice = o.lowest } } } } })
	if o.hour then
		a.env.GetGameTime = function() return 16, 30 end
		a.env.GetServerTime = function() return HOUR end
	end
	T.settle(w)
	local DR = a.W.Drive
	DR.opts().autoInvite, DR.opts().watchPublic, DR.opts().autoPublic = true, true, o.public ~= false
	DR.SetOpt("skipLowOffers", o.skip == true)
	if o.reply == false then DR.SetOpt("autoReply", false) end
	if o.hour then DR.WuberHourSetAuto(true) end
	ok(DR.SetOpen(true), "open")
	w:advance(3)
	return w, a, DR
end

local function said(w, a, how, text, name)
	name = name or "Pat Rider"
	if not w:player(name) then w:addBot(name, { spot = "Ratchet", acceptsInvites = false, faction = a.player.faction }) end
	if how == "whisper" then w:botWhisper(name, a, text) else w:chatFrom(name, text, "CHANNEL", "Trade", a.player.faction) end
	w:advance(3)
	return a.W.Drive.customers[key(name)]
end
local function invites(w, name)
	local n = 0
	for _, x in ipairs(w.invites) do if key(x.to) == key(name or "Pat Rider") then n = n + 1 end end
	return n
end
local function heard(w, name)
	local out = {}
	for _, x in ipairs(w:whispersTo(name or "Pat Rider")) do out[#out + 1] = tostring(x.text) end
	return table.concat(out, "\n")
end

for _, how in ipairs({ "chat", "whisper" }) do
	test("price offer: a 1g driver whose lowest price was saved as 70s skips 80s and 60s, by " .. how, function()
		for _, line in ipairs({ "wtb summon to uc 80s", "wtb summon to uc 60s", "wtb summon to uc 99s" }) do
			local w, a, DR = driver({ lowest = 7000 })
			eq(a.W.Char().lowestPrice, 10000, "the saved 70s counts as 1g")
			eq(said(w, a, how, line), nil, line .. ": not on the list")
			eq(invites(w), 0, line .. ": no invite")
			eq(heard(w), "", line .. ": no whisper")
			eq(DR.lastLowSkip and DR.lastLowSkip.price, 10000, line .. ": skipped, below 1g")
			eq(DR.WouldDo(line, how == "chat" and "public" or how).action, "skip", "and the line tester says so")
			T.clean(w)
		end
		for _, line in ipairs({ "wtb summon to uc 1g", "wtb summon to uc 2g", "wtb summon to uc" }) do
			local w, a = driver({ lowest = 7000 })
			local c = said(w, a, how, line)
			eq(c and c.price, 10000, line .. ": at 1g")
			eq(invites(w), 1, line .. ": invited")
			T.clean(w)
		end
	end)

	test("price offer: a 2g driver whose lowest price was saved as 70s takes 1g 20s, never 80s, by " .. how, function()
		local w, a = driver({ price = 20000, lowest = 7000 })
		eq(said(w, a, how, "wtb summon to uc 80s", "Low Rider"), nil, "80s: skipped")
		local c = said(w, a, how, "wtb summon to uc 1g 20s")
		eq(c and c.price, 12000, "1g 20s: at their price")
		eq(invites(w), 1, "invited")
		eq(invites(w, "Low Rider"), 0, "the other one is not")
		T.clean(w)
	end)

	test("price offer: in WUBER HOUR the hour's price counts: 67s is taken, 60s is not, by " .. how, function()
		for _, o in ipairs({ { skip = true }, { skip = false, lowest = 7000 }, { skip = true, price = 20000 } }) do
			o.hour = true
			local w, a, DR = driver(o)
			eq(DR.EffectivePrice(), 6700, "the hour's fare")
			for i, line in ipairs({ "wtb summon to uc 67s", "wtb summon to uc 80s" }) do
				local c = said(w, a, how, line, i == 1 and "Pat Rider" or "Gil Rider")
				eq(c and c.price, 6700, line .. ": at 67s")
			end
			eq(invites(w), 1, "invited")
			eq(said(w, a, how, "wtb summon to uc 60s", "Low Rider"), nil, "60s: skipped")
			eq(DR.lastLowSkip and DR.lastLowSkip.price, 6700, "below 67s")
			T.clean(w)
		end
	end)
end

test("price offer: a lowest price under 1g is kept as 1g, and the driver reads why", function()
	local w, a, DR = driver({ price = 20000 })
	local news = {}
	a.W.Listen("DRIVE_ALERT", function(text) news[#news + 1] = text end)
	eq(DR.SetLowestPrice(7000), 10000, "1g")
	eq(news[1], a.W.Lf("The lowest fare on Wuber is %s. A driver's time is worth it.", a.W.Money(10000)), "told")
	eq(DR.SetLowestPrice(15000), 15000, "1g 50s as it is")
	eq(#news, 1, "nothing to tell")
	T.clean(w)
end)

test("price offer: skip switch off and no lowest price: a lower offer in chat hears the price before any invite", function()
	local w, a, DR = driver({})
	local c = said(w, a, "chat", "wtb summon to uc 60s")
	eq(c and c.state, "lead", "waits as a lead")
	eq(invites(w), 0, "no invite yet")
	ok(heard(w):find("1g", 1, true), "the whisper back names 1g: " .. heard(w))
	eq(DR.HeldForPrice(c), nil, "so they know")
	said(w, a, "whisper", "summon uc pls")
	eq(invites(w), 1, "they ask again: invited")
	eq(c.price, 10000, "at 1g")
	eq(c.lowOffer, nil, "nothing left of the offer on the ride")
	T.clean(w)
end)

test("price offer: no whisper back: the next click of the big button tells them, and a rider's own whisper waits for it", function()
	local w, a, DR = driver({ reply = false, public = false })
	local c = said(w, a, "chat", "wtb summon to uc 60s")
	eq(c and c.state, "lead", "a lead")
	eq(heard(w), "", "nothing was said")
	said(w, a, "whisper", "summon uc pls")
	eq(c.state, "lead", "still a lead: they do not know the price")
	eq(invites(w), 0, "no invite")
	local owed = DR.Pending()
	eq(owed[1] and owed[1].kind, "price", "the button has the price for them")
	ok(DR.Text("price", c):find("1g", 1, true), "with 1g in it: " .. DR.Text("price", c))
	DR.MarkSent(c, "price")
	said(w, a, "whisper", "summon uc pls")
	eq(invites(w), 1, "told and asking again: invited")
	T.clean(w)
end)

test("price offer: a lower offer by whisper, and a driver who adds them by hand", function()
	local w, a, DR = driver({})
	local news = {}
	a.W.Listen("DRIVE_ALERT", function(text) news[#news + 1] = text end)
	local c = said(w, a, "whisper", "wtb summon to uc 60s")
	eq(c and c.state, "lead", "a lead")
	eq(invites(w), 0, "no invite")
	eq(DR.Pending()[1] and DR.Pending()[1].kind, "price", "the button tells them the price")
	DR.Invite(c)
	w:advance(3)
	eq(invites(w), 0, "a click on the row does not invite them either")
	eq(news[#news], a.W.Lf("%s offers %s", a.W.ShowName(c.name, "rider"), "60s"), "and says why")
	w:whisper(a, "Pat Rider", "its 1g ok?", "user") -- (the driver tells them in their own words)
	w:advance(1)
	eq(DR.HeldForPrice(c), nil, "they know")
	DR.Invite(c)
	w:advance(3)
	eq(invites(w), 1, "now the click invites")
	T.clean(w)
	-- or the rider names the price
	w, a, DR = driver({})
	said(w, a, "whisper", "wtb summon to uc 60s")
	c = said(w, a, "whisper", "ok wtb summon to uc 1g")
	eq(invites(w), 1, "1g named: invited")
	eq(c and c.price, 10000, "at 1g")
	T.clean(w)
end)

-- Wuber's own whisper ("WTB summon to Undercity for 50s") and the request beside it, from a rider whose window is behind
local function stale(first, o)
	local w, a, DR = driver(o or {})
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	w:advance(20)
	r.W.drivers[key(ANITA)].price = 5000
	local text = r.W.RequestWhisper(key(ANITA))
	ok(text and text:find("for 50s", 1, true), "control: the button still says 50s: " .. tostring(text))
	if first == "whisper" then w:botWhisper(T.TESTCHAR, a, text) w:advance(0.5) end
	ok(r.W.RequestRide(key(ANITA)), "asked")
	w:advance(0.5)
	if first ~= "whisper" then w:botWhisper(T.TESTCHAR, a, text) end
	w:advance(8)
	return w, a, DR, r, DR.customers[key(T.TESTCHAR)]
end
for _, first in ipairs({ "whisper", "request" }) do
	test("price offer: a rider who still saw 50s is refused on both sides, the " .. first .. " first", function()
		for _, o in ipairs({ { skip = true }, { lowest = 7000 } }) do
			local w, _, _, r, c = stale(first, o)
			eq(r.W.ride and r.W.ride.state, "declined", "the rider's window: no")
			eq(r.W.ride and r.W.ride.reason, "price", "because of the price")
			eq(c, nil, "the driver's list: nobody")
			eq(invites(w, T.TESTCHAR), 0, "no invite")
			T.clean(w)
		end
		local w, _, _, _, c = stale(first, {})
		ok(not c or c.state == "lead", "the skip switch off: a lead at most (" .. tostring(c and c.state) .. ")")
		eq(invites(w, T.TESTCHAR), 0, "no invite")
		T.clean(w)
	end)
end

test("price offer: a fare riders were shown a moment ago holds for the whisper alone too", function()
	local w, a, DR = driver({ price = 12000, skip = true })
	w:advance(5)
	DR.SetPrice(20000)
	w:advance(1)
	local c = said(w, a, "whisper", "WTB summon to Undercity for 1g 20s")
	eq(c and c.price, 12000, "at the 1g 20s they saw")
	eq(invites(w), 1, "invited")
	T.clean(w)
end)

-- the driver's book and the rider's copy as 2.9 saved them, a raincheck for a whole ride at `cover`
local function raincheck(side, cover, price, days)
	X.withOld(function()
		local ID, id = "Ani00001", key(P.RIDER)
		local w = X.world({ [P.DRIVER] = "new", [P.RIDER] = side }, { version = { old = "own", new = "3.0.0-rc1" } })
		local d, r = P.driver(w, P.DRIVER, { price = price }), P.rider(w)
		T.settle(w)
		local t = d.env.time()
		d.W.db.drive.iou = { [ID] = { rider = id, name = P.RIDER, rideId = "QQQQQQ", cover = cover, issued = t - days * 86400,
			expires = t + (7 - days) * 86400, state = "active", by = d.W.myKey, at = t - days * 86400 } }
		r.W.db.rainchecks = { [ID] = { driverKey = key(P.DRIVER), driver = P.DRIVER, service = P.DRIVER, cover = cover,
			expires = t + (7 - days) * 86400, state = "active", rideId = "QQQQQQ", at = t - days * 86400 } }
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		ok(r.W.RequestRide(key(P.DRIVER)), "asked")
		w:advance(5)
		local c = d.W.Drive.customers[id]
		ok(c and c.voucher == ID, "the driver took the raincheck")
		eq(r.W.ride.voucherTaken, true, "and the rider knows")
		side = { d.W.Drive.Due(c), r.W.ride.price }
		T.clean(w)
	end)
	return side[1], side[2]
end
for _, side in ipairs({ "old", "new" }) do
	test("price offer: a raincheck of 50s from before the update covers a whole ride (" .. (side == "old" and "2.9" or "version 3") .. " rider)", function()
		local function both(what, want, ...)
			local driverSays, riderSays = raincheck(side, ...)
			eq(driverSays, want, what .. ": the driver's window")
			eq(riderSays, want, what .. ": the rider's window")
		end
		both("1g ride", 0, 5000, 10000, 2)
		both("2g 50s ride", 15000, 5000, 25000, 2)
		both("a cover of 1g is 1g", 10000, 10000, 20000, 2)
		both("given today, by version 3", 5000, 5000, 10000, 0)
	end)
end

test("price offer: a place request asks a very low driver after the others, and always when fewer than three others are open", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local function hears(name, copper)
		w:inject(name, "D~1~Ratchet~1413~627~370~" .. copper .. "~Svc~open~3~4~H~2.9.5", "CHANNEL")
		w:advance(0.5)
	end
	local function asked()
		local out = {}
		for _, e in ipairs(r.W.Booking.Plan("Ratchet").drivers) do out[#out + 1] = e.name end
		return table.concat(out, ",")
	end
	hears("Low Lock", 5000)
	eq(asked(), "Low Lock", "alone")
	hears("Ann Lock", 10000)
	eq(asked(), "Ann Lock,Low Lock", "one other")
	hears("Bea Lock", 11000)
	eq(asked(), "Ann Lock,Bea Lock,Low Lock", "two others")
	hears("Cal Lock", 12000)
	eq(asked(), "Ann Lock,Bea Lock,Cal Lock", "three others: they fill the three places")
	eq(r.W.Booking.Plan("Ratchet").count, 4, "and all four are counted")
	T.clean(w)
end)
