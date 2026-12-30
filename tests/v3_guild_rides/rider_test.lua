-- (3.0.0) "Guild rides on the house" on the guild member's own screens: from the first look at Ride to the trip in the list, no page, no
-- tooltip and no whisper names the fare, and a fare that goes up in the meantime refuses nobody. Where another driver could take the
-- ride, the place's page says what that one costs. The last tests are about drivers and riders before 3.0.0.
-- lua5.1 tests/run.lua --files=v3_guild_rides/rider_test
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local DAN, LOCK, HOME = G.DAN, G.LOCK, G.HOME

-- every word on Dan's screen: none is the fare
local function dear(text) return text:find("3g 37s", 1, true) ~= nil or text:find("33700", 1, true) ~= nil end
local function look(s, what)
	local all = s.r:visibleTexts()
	for _, text in ipairs(all) do ok(not dear(text), what .. ": the page names the fare: " .. text .. " (" .. tostring(s.r.W.ride and s.r.W.ride.state) .. "): " .. table.concat(all, " | ")) end
	return table.concat(all, " | ")
end
local function page(s, name, arg)
	s.r.W.UI.Show(name, arg)
	s.w:advance(2.5)
	s.r.W.UI.RefreshNow()
	s.w:advance(0.6)
	return look(s, name)
end

-- what the mouse finds: the driver's row, the pin on Ride, the one on the world map with its price tag, the flight map's row
local function tips(s)
	local W, out = s.r.W, {}
	local function text(lines)
		local all = {}
		for _, l in ipairs(lines) do all[#all + 1] = tostring(type(l) == "table" and l[1] or l) end
		return table.concat(all, " | ")
	end
	out["the row's tooltip"] = W.Mod("UI.Rider.Cards").RowInto({}, W.UI.Driver(G.key(LOCK))).tip()
	local _, lines = W.Mod("UI.Rider.HomeMap").PinTip(G.key(LOCK))
	out["the pin's tooltip"] = text(lines)
	local pin = W.Mod("UI.Rider.WorldMap").Data({ mode = "world" }).drivers[1]
	eq(pin and pin.key, G.key(LOCK), "control: on the world map")
	out["the world map's price tag"], out["the world map's tooltip"] = tostring(pin.tag), pin.offer and tostring(pin.offer.tip or pin.offer.text) or tostring(pin.tip)
	W.Char().fly = { side = "H", known = {}, seen = { [0] = W.Now() } } -- (Dan has read the flight map there, and has none of its paths)
	for _, it in ipairs(W.Mod("UI.Rider.FlightMap").Data().open) do
		if it.driver and it.driver.key == G.key(LOCK) then out["the flight map's row"], out["the flight map's tooltip"] = tostring(it.price), it.tip end
	end
	ok(out["the flight map's row"], "control: on the flight map")
	return out
end

test("v3 guild rides: Ride, the driver's page and the place's say \"On the house\", in Simple and in Advanced, and never the fare", function()
	for _, adv in ipairs({ true, false }) do
		local s = G.scene({ wuber = true })
		local W, UI = s.r.W, s.r.W.UI
		W.SetAdvanced(adv)
		for _, p in ipairs({ { "home" }, { "confirm", G.key(LOCK) }, { "place", HOME } }) do
			local all = page(s, p[1], p[2])
			ok(all:find(W.L["On the house"], 1, true), p[1] .. " says that it is on the house: " .. all)
		end
		for _, view in ipairs({ { view = "driver", key = G.key(LOCK) }, { view = "place", place = HOME }, { view = "where" } }) do
			local d = W.Mod("UI.Rider.Confirm").Data(view)
			eq(d.slot and d.slot.key, G.key(LOCK), view.view .. ": the button asks the guild's driver")
			eq(d.slot.house, true, view.view .. ": for a ride on the house")
			local pay = type(d.pay) == "table" and (d.pay.text or d.pay[2]) or ""
			eq(pay, W.L["On the house (guild): nothing to pay, no trade."], view.view .. ": how it is paid")
			for _, t in ipairs(d.tiles or {}) do ok(not dear(t.sub), "a tile: " .. t.sub) end
		end
		for where, text in pairs(tips(s)) do ok(not dear(text) and text:find(W.L["On the house"], 1, true), where .. ": " .. text) end
		T.clean(s.w)
	end
end)

test("v3 guild rides: a stranger reads the fare on the same pages", function()
	local s = G.scene({ wuber = true, guild = G.OTHER })
	local W = s.r.W
	for _, view in ipairs({ { view = "driver", key = G.key(LOCK) }, { view = "place", place = HOME }, { view = "where" } }) do
		local d = W.Mod("UI.Rider.Confirm").Data(view)
		ok((d.ask.label .. (d.ask.foot or "")):find("3g 37s", 1, true), view.view .. ": the button")
		ok(not (d.slot and d.slot.house), view.view)
	end
	local it = W.Mod("UI.Rider.Cards").RowInto({}, W.UI.Driver(G.key(LOCK)))
	ok(dear(it.tip()), "the row's tooltip")
	local text = W.RequestWhisper(G.key(LOCK))
	eq(text, "WTB summon to Undercity for 3g 37s")
	T.clean(s.w)
end)

-- Bea, of no guild, drives to the same place as Ana
local function bea(s, price)
	local b = s.w:addClient(G.BEA, { spot = HOME, class = "WARLOCK", shards = 10 })
	b.W.Char().frontDoor = true
	b.W.Char().price = price
	s.w:advance(12)
	b.W.Drive.SetOpen(true)
	s.w:advance(10)
	return b
end

test("v3 guild rides: with another driver there the place's page says what that one costs as well, and nobody is promised a free ride by them", function()
	for _, price in ipairs({ 12000, 50000 }) do -- (cheaper than Ana's fare for others, and dearer)
		local s = G.scene({ wuber = true })
		local W, UI = s.r.W, s.r.W.UI
		page(s, "place", HOME)
		local d = W.Mod("UI.Rider.Confirm").Data({ view = "place", place = HOME })
		local slot = d.slot
		bea(s, price)
		local plan = W.Booking.Plan(HOME)
		eq(#plan.drivers, 2, "control: Bea is heard")
		eq(plan.drivers[1].key, G.key(LOCK), "control: who is asked first")
		local most = W.Money(price) -- (Bea's: Ana's own usual fare is no number for this rider)
		for _, view in ipairs({ { view = "place", place = HOME }, { view = "where" } }) do
			d = W.Mod("UI.Rider.Confirm").Data(view)
			eq(d.slot.key, nil, view.view .. ": now the button asks any driver")
			eq(d.slot.max, price, view.view .. ": up to Bea's fare")
			ok((d.ask.label .. (d.ask.foot or "")):find(W.Lf("Free, or up to %s", most), 1, true), view.view .. ": free, or the highest fare of the others: " .. d.ask.label .. (d.ask.foot or ""))
			for _, t in ipairs(d.tiles or {}) do if t.place == HOME then eq(t.sub, W.L["On the house"], "the tile: who is asked first") end end
		end
		-- the words from before are still about Ana alone
		eq(UI.StillTrue("request", slot, true), true, "what the button said before still holds")
		s.d.W.Drive.SetOpen(false)
		s.w:advance(6)
		eq(UI.StillTrue("request", slot, true), false, "Ana has closed: the promise is not Bea's")
		T.clean(s.w)
	end
end)

test("v3 guild rides: the whole ride in Wuber: the whisper, every page, the trade that never opens and the trip", function()
	local s = G.scene({ wuber = true })
	local W, w = s.r.W, s.w
	page(s, "confirm", G.key(LOCK))
	eq((W.RequestWhisper(G.key(LOCK))), "WTB summon to Undercity for 0g", "the rider's own whisper")
	local b = W.UI.SlotButtons().request
	ok(b, "the button")
	s.r:clickOn(b)
	for i = 1, 20 do look(s, "asking, " .. i) w:advance(0.1) end
	ok(W.ride, "asked")
	for _, e in ipairs(w.whispers) do if e.from == DAN then ok(not dear(e.text), "Dan's whisper: " .. e.text) end end
	w:advance(4)
	if not W.InGroup() then s.r.env.AcceptGroup() w:advance(2) end
	local c = G.row(s)
	eq(c.guildHouse, true, "a guild ride")
	look(s, "in the group")
	G.cast(s)
	look(s, "summoned")
	w:move(DAN, HOME)
	for i = 1, 12 do w:advance(1) look(s, "landed, " .. i) end
	eq(G.row(s) and G.row(s).state, "arrived", "landed")
	G.free(s, "landed")
	eq(W.ride.unpaid, nil, "not an unpaid ride")
	w:advance(90) -- (the page waits a minute and a half for a tip they may want to give)
	look(s, "after it")
	eq(W.ride and W.ride.state or "done", "done", "the ride is over by itself")
	eq(W.db.rides[1].price, 0, "the trip cost nothing")
	eq(W.db.rides[1].guild, true, "and says why")
	G.leave(s)
	G.clean(s, "left")
	eq(#G.lines(s), 1, "one line in the driver's log")
	eq(s.DR.Stats().rides, 1, "one ride")
	eq(s.r.player.money, 1000000, "Dan has all his gold")
	T.clean(w)
end)

test("v3 guild rides: an empty purse stops no guild member, on any of the pages, and still stops a stranger", function()
	for _, guild in ipairs({ G.OURS, G.OTHER }) do
		local s = G.scene({ wuber = true, guild = guild })
		local W, free = s.r.W, guild == G.OURS
		s.w:player(DAN).money = 0
		s.r:fire("PLAYER_MONEY")
		s.w:advance(2)
		for _, view in ipairs({ { view = "driver", key = G.key(LOCK) }, { view = "place", place = HOME }, { view = "where" } }) do
			local d = W.Mod("UI.Rider.Confirm").Data(view)
			eq(d.slot ~= nil, free, guild .. ", " .. view.view .. ": the button asks")
		end
		eq(W.RequestRide(G.key(LOCK)) ~= nil, free, guild .. ": the request")
		s.w:advance(6)
		eq(G.row(s) ~= nil, free, guild .. ": on the driver's list")
		T.clean(s.w)
	end
end)

test("v3 guild rides: a driver who takes a while: the page says \"On the house\" while it waits, too", function()
	local s = G.scene({ wuber = true })
	s.d.W.Drive.SetOpt("autoInvite", false)
	s.d.W.AcceptRequest, s.d.W.SendGift = function() end, function() end -- stub: the driver's answer is on its way
	page(s, "confirm", G.key(LOCK))
	ok(s.r.W.RequestRide(G.key(LOCK)), "asked")
	s.w:advance(1)
	eq(s.r.W.ride.guildRide, nil, "control: no answer yet (" .. s.r.W.ride.state .. ")")
	local d = s.r.W.Mod("UI.Rider.Ride").Data({}).driver
	eq(d and d.price, s.r.W.L["On the house"], "beside the driver's name")
	look(s, "asking")
end)

test("v3 guild rides: the fare went up while the rider looked: the button still counts, and the driver takes them", function()
	for _, guild in ipairs({ G.OURS, G.OTHER }) do
		local s = G.scene({ wuber = true, guild = guild })
		local W, free = s.r.W, guild == G.OURS
		local d = W.drivers[G.key(LOCK)]
		eq(W.UI.StillTrue("request", { key = d.key, price = 20000, place = d.dest, house = free or nil }, true), free, "what the button said: 2g then")
		d.price = 20000 -- stub: a rider who has not heard the new fare for longer than an old one counts
		ok(W.RequestRide(G.key(LOCK)), "asked")
		s.w:advance(8)
		local c = G.row(s)
		if free then
			eq(c and s.DR.Due(c), 0, "taken, for nothing")
			eq(W.ride.price, 0)
		else
			ok(not c, "a stranger is told the new fare first")
		end
		T.clean(s.w)
	end
end)

---------------------------------------------------------------------------
-- Who is promised a ride on the house: only a driver on 3.0.0 or later keeps the promise in every case
---------------------------------------------------------------------------

-- An older one asks its game once, as it takes the ride, and never asks for the guild list. So before their yes the rider reads the
-- ordinary fare, and what they need in the purse is that fare. Once taken, their yes says whether the ride is free.
local function ordinary(s, what)
	local W, UI = s.r.W, s.r.W.UI
	eq(W.drivers[G.key(LOCK)].guildHouse, true, what .. ", control: the driver says that guild rides are on the house")
	for _, p in ipairs({ { "home" }, { "confirm", G.key(LOCK) }, { "place", HOME } }) do
		UI.Show(p[1], p[2])
		s.w:advance(2.5)
		UI.RefreshNow()
		s.w:advance(0.6)
		local all = table.concat(s.r:visibleTexts(), " | ")
		ok(not all:find(W.L["On the house"], 1, true) and dear(all), what .. ", " .. p[1] .. " says the fare, and promises nothing: " .. all)
	end
	for _, view in ipairs({ { view = "driver", key = G.key(LOCK) }, { view = "place", place = HOME }, { view = "where" } }) do
		local d = W.Mod("UI.Rider.Confirm").Data(view)
		ok(d.slot and not d.slot.house, what .. ", " .. view.view .. ": the button asks for no ride on the house")
		ok(dear(d.ask.label .. (d.ask.foot or "")), what .. ", " .. view.view .. ": it says the fare: " .. d.ask.label)
		local pay = type(d.pay) == "table" and (d.pay.text or d.pay[2]) or ""
		ok(pay ~= W.L["On the house (guild): nothing to pay, no trade."] and (dear(pay) or view.view ~= "driver"), what .. ", " .. view.view .. ": how it is paid: " .. pay)
		for _, t in ipairs(d.tiles or {}) do if t.place == HOME then ok(t.sub ~= W.L["On the house"], what .. ", the tile: " .. t.sub) end end
	end
	for where, text in pairs(tips(s)) do ok(dear(text) and not text:find(W.L["On the house"], 1, true), what .. ", " .. where .. ": " .. text) end
	eq((W.RequestWhisper(G.key(LOCK))), "WTB summon to Undercity for 3g 37s", what .. ": the rider's whisper")
end

test("v3 guild rides: a driver before 3.0.0: every page, map, tooltip and the whisper name the ordinary fare, never \"On the house\"", function()
	for _, ver in ipairs({ "2.9.14", "2.9.15", "2.9.99", "2.10.0" }) do
		for _, adv in ipairs({ true, false }) do
			local s = G.scene({ wuber = true, version = ver })
			s.r.W.SetAdvanced(adv)
			ordinary(s, ver)
			T.clean(s.w)
		end
	end
end)

test("v3 guild rides: 3.0.0, a test build of it and everything later is promised, and a driver who says no version is not", function()
	for ver, free in pairs({ ["3.0.0"] = true, ["3.0.0-rc2"] = true, ["3.0.1"] = true, ["3.1"] = true, ["10.0.0"] = true, ["?"] = false }) do
		local s = G.scene({ wuber = true, version = ver })
		eq(s.r.W.GuildRideWith(s.r.W.drivers[G.key(LOCK)]), free, ver)
		eq((s.r.W.RequestWhisper(G.key(LOCK))), "WTB summon to Undercity for " .. (free and "0g" or "3g 37s"), ver)
		T.clean(s.w)
	end
end)

test("v3 guild rides: a test install of 3.0.0, which says \"3.0.0-dev\" to the others, is promised, and one of 2.9.15 is not", function()
	for ver, free in pairs({ ["3.0.0"] = true, ["2.9.15"] = false }) do
		local s = G.scene({ wuber = true, version = ver, testBuild = true })
		local sent = T.msgs(s.w, "D", LOCK, "CHANNEL")
		eq(#sent > 0 and T.fields(sent[#sent])[13], ver .. "-dev", "control: what Ana's Wuber says")
		if free then
			eq(s.r.W.GuildRideWith(s.r.W.drivers[G.key(LOCK)]), true, ver)
			ok(page(s, "place", HOME):find(s.r.W.L["On the house"], 1, true), "the place's page")
			G.ride(s)
			G.free(s, ver)
			eq(s.r.W.ride.price, 0, "nothing to pay")
		else
			ordinary(s, ver .. "-dev")
		end
		T.clean(s.w)
	end
end)

test("v3 guild rides: two drivers of the guild at one place, one before 3.0.0: the place's page promises nothing, the newer one's own page does", function()
	local s = G.scene({ wuber = true })
	local W = s.r.W
	local b = s.w:addClient(G.BEA, { spot = HOME, class = "WARLOCK", shards = 10, version = "2.9.15" })
	b.W.Char().frontDoor = true
	b.W.Char().price = G.FARE
	s.w:player(G.BEA).guild = G.OURS
	s.w:advance(12)
	b.W.Drive.SetOpt("guildHouse", true)
	b.W.Drive.SetOpen(true)
	s.w:advance(10)
	eq(W.drivers[G.key(G.BEA)].guildHouse, true, "control: Bea says it, too")
	local d = W.Mod("UI.Rider.Confirm").Data({ view = "place", place = HOME })
	ok(d.slot and not d.slot.house and dear(d.ask.label .. (d.ask.foot or "")), "the place: " .. d.ask.label)
	eq(W.Mod("UI.Rider.Confirm").Data({ view = "driver", key = G.key(LOCK) }).slot.house, true, "Ana's page")
	ok(not W.Mod("UI.Rider.Confirm").Data({ view = "driver", key = G.key(G.BEA) }).slot.house, "Bea's page")
	T.clean(s.w)
end)

test("v3 guild rides: an empty purse asks no driver before 3.0.0 of the guild: a ride they could not pay for is not asked for", function()
	local s = G.scene({ wuber = true, version = "2.9.15" })
	s.w:player(DAN).money = 0
	s.r:fire("PLAYER_MONEY")
	s.w:advance(2)
	for _, view in ipairs({ { view = "driver", key = G.key(LOCK) }, { view = "place", place = HOME }, { view = "where" } }) do
		eq(s.r.W.Mod("UI.Rider.Confirm").Data(view).slot, nil, view.view .. ": the button does not ask")
	end
	eq(s.r.W.RequestRide(G.key(LOCK)), nil, "nor does the request go out")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- A place's button asks the next driver when the first one says no or doesn't answer, on the house as at a fare
---------------------------------------------------------------------------

-- another driver at the same place; o: guild, house (the setting), version, price, open (default true)
local function another(s, name, o)
	local c = s.w:addClient(name, { spot = HOME, class = "WARLOCK", shards = 10, version = o.version or G.VER })
	c.W.Char().frontDoor = true
	c.W.Char().price = o.price
	s.w:player(name).guild = o.guild
	s.w:advance(12)
	c.W.Drive.SetOpt("guildHouse", o.house == true)
	if o.open ~= false then
		c.W.Drive.SetOpen(true)
		s.w:advance(10)
	end
	return c
end
-- this driver's window gives no answer by itself
local function silent(c)
	c.W.Drive.SetOpt("autoInvite", false)
	c.W.AcceptRequest, c.W.SendGift = function() end, function() end -- stub: the driver is not at the keyboard
end
-- how many rides Dan asked this driver for, or (kind "C") took back (each may be sent again)
local function asked(s, name, kind)
	local n, seen = 0, {}
	for _, e in ipairs(T.msgs(s.w, kind or "R", DAN)) do
		local id = T.fields(e)[1]
		if e.target == name and not seen[id] then n, seen[id] = n + 1, true end
	end
	return n
end
-- Dan presses the big button of the place's page or of "Where to?"; no: how the first driver answers
local function press(s, view, before)
	local W = s.r.W
	if view == "where" then
		W.SetAdvanced(false)
		W.UI.state.wherePlace = HOME
		W.UI.Show("home")
	else
		W.UI.Show("place", HOME)
	end
	s.w:advance(2.5)
	W.UI.RefreshNow()
	s.w:advance(3)
	local b = W.UI.SlotButtons().request
	ok(b, view .. ": the button")
	if before then before() end
	s.r:clickOn(b)
	s.w:advance(1)
	ok(before or W.ride and W.ride.state == "requesting", view .. ": asked")
end
local function answer(s, c, no)
	if no == "no" then
		ok(c.W.DeclineRequest(s.r.W.ride.id, "full", DAN), "says no")
		s.w:advance(1)
	else
		s.w:advance(s.r.W.Mod("Net.Base").NETK.BOOK_STEP + 1)
	end
end
-- Ana and Bea, both of Dan's guild and both with guild rides on the house (paid: Dan is in another guild): first, second = who is asked
local function both(paid)
	local s = G.scene({ wuber = true, guild = paid and G.OTHER or nil })
	local b = another(s, G.BEA, { guild = G.OURS, house = true, price = G.FARE + 20000 })
	local plan = s.r.W.Booking.Plan(HOME)
	eq(#plan.drivers, 2, "control: both are heard")
	eq(plan.drivers[1].key, G.key(LOCK), "control: Ana is asked first")
	return s, b
end

test("v3 guild rides: the first driver at a place says no or doesn't answer: the next one of the guild is asked and it stays on the house", function()
	for _, view in ipairs({ "place", "where" }) do for _, no in ipairs({ "no", "silence" }) do for _, paid in ipairs({ true, false }) do
		local what = view .. ", " .. no .. (paid and ", at a fare" or ", on the house")
		local s, b = both(paid)
		local W = s.r.W
		silent(s.d)
		press(s, view)
		eq(W.ride.driverKey, G.key(LOCK), what .. ": Ana first")
		if paid then eq(W.Booking.State().active, true, "control: a booking of the place") end
		if not paid then look(s, what .. ", asking Ana") end
		answer(s, s.d, no)
		eq(asked(s, G.BEA), 1, what .. ": then Bea")
		eq(asked(s, LOCK), 1, what .. ": Ana once")
		if no == "silence" then eq(asked(s, LOCK, "C"), 1, what .. ": Ana hears that it is off") end
		if not paid then look(s, what .. ", asking Bea") end
		s.w:advance(5)
		if not W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		local s2 = { w = s.w, d = b, r = s.r, DR = b.W.Drive }
		local c = G.row(s2)
		eq(c and c.state, "joined", what .. ": in Bea's group")
		eq(s2.DR.Due(c), paid and G.FARE + 20000 or 0, what .. ": what is due")
		eq(W.ride.price, paid and G.FARE + 20000 or 0, what .. ": what the rider reads")
		if not paid then
			G.cast(s2)
			s.w:move(DAN, HOME)
			for i = 1, 6 do s.w:advance(1) look(s, what .. ", landed, " .. i) end
			G.free(s2, what)
			G.leave(s2)
			G.clean(s2, what)
			eq(#G.lines(s2), 1, what .. ": one line in Bea's log")
			eq(s.r.player.money, 1000000, what .. ": Dan has all their gold")
		end
		T.clean(s.w)
	end end end
end)

test("v3 guild rides: who charges is never asked by a click on \"On the house\", whoever comes and whatever changes while they wait", function()
	local EVE = G.EVE
	for what, o in pairs({
		["a stranger at a low fare"] = { guild = G.OTHER, price = 12000 },
		["a guild driver before 3.0.0"] = { guild = G.OURS, house = true, version = "2.9.15", price = 12000 },
		["a guild driver who charges"] = { guild = G.OURS, price = 12000 },
	}) do
		for _, no in ipairs({ "no", "silence" }) do
			local s, b = both()
			local W = s.r.W
			o.open = false
			local e = another(s, EVE, o)
			silent(s.d)
			silent(b)
			press(s, "place")
			e.W.Drive.SetOpen(true)
			s.w:advance(6)
			eq(W.drivers[G.key(EVE)] and W.drivers[G.key(EVE)].state, "open", what .. ", control: heard while Ana is asked")
			answer(s, s.d, no)
			eq(asked(s, G.BEA), 1, what .. ": Bea is asked")
			answer(s, b, no)
			s.w:advance(3)
			eq(asked(s, EVE), 0, what .. ": not asked")
			eq(W.Booking.State().status, "nobody", what .. ": it ends there")
			ok(not W.RideActive(), what .. ": no ride")
			-- the page after it says what is true now: Eve's own fare, to be asked by another click
			local d = W.Mod("UI.Rider.Confirm").Data({ view = "place", place = HOME })
			ok(d.slot and not d.slot.house and not d.ask.label:find(W.L["On the house"], 1, true) and not d.ask.label:find("Free", 1, true), what .. ": the place's page: " .. d.ask.label)
			T.clean(s.w)
		end
	end
end)

test("v3 guild rides: the next driver of the guild switched guild rides off in the meantime: not asked", function()
	local s, b = both()
	silent(s.d)
	press(s, "place")
	b.W.Drive.SetOpt("guildHouse", false)
	s.w:advance(8)
	eq(s.r.W.drivers[G.key(G.BEA)].guildHouse, nil, "control: heard")
	answer(s, s.d, "no")
	eq(asked(s, G.BEA), 0, "she would charge")
	ok(not s.r.W.RideActive(), "no ride")
	T.clean(s.w)
end)

test("v3 guild rides: the next driver switched it off as they were asked: their yes at a fare is not taken", function()
	local s, b = both()
	local W = s.r.W
	silent(s.d)
	press(s, "place")
	b.W.Drive.SetOpt("guildHouse", false) -- (Dan has not heard it when Ana says no)
	local yes = b.W.AcceptRequest
	b.W.AcceptRequest = function(...) -- stub: the yes takes a moment, and the news is there before it
		local all, n = { ... }, select("#", ...)
		b.W.After(8, function() yes(unpack(all, 1, n)) end)
	end
	b.W.Drive.SetOpt("autoInvite", false)
	answer(s, s.d, "no")
	eq(asked(s, G.BEA), 1, "control: asked")
	eq(W.drivers[G.key(G.BEA)].guildHouse, true, "control: by what she said last")
	s.w:advance(12)
	ok(not W.RideActive(), "no ride at a fare that Dan never read: " .. tostring(W.ride and W.ride.price))
	eq(asked(s, G.BEA, "C"), 1, "and Bea hears that it is off")
	T.clean(s.w)
end)

-- Bea, of no guild, with a proven mark and a low fare: first of all who charge
local function marked(s)
	local b = bea(s, 12000)
	s.r.W.IsVig = function(k) return k == G.key(G.BEA) end -- stub: a proven mark
	s.r.W.Fire("DRIVERS")
	return b
end
local function firstOne(s) return s.r.W.Booking.Plan(HOME).drivers[1].key end

test("v3 guild rides: a ride on the house is asked for before any that costs something; after a no or no answer the others are asked in their order", function()
	for _, view in ipairs({ "place", "where" }) do for _, no in ipairs({ "no", "silence" }) do
		local what = view .. ", " .. no
		local s = G.scene({ wuber = true })
		local W, b = s.r.W, marked(s)
		eq(firstOne(s), G.key(LOCK), what .. ": Ana is first")
		eq(W.DriverList.Sorted("list")[1].key, G.key(G.BEA), what .. ": the list on the screen keeps its order")
		eq(W.UI.Drivers()[1].key, G.key(G.BEA), what .. ": and the screen shows that order")
		silent(s.d)
		press(s, view)
		eq(W.ride.driverKey, G.key(LOCK), what .. ": Ana is asked")
		answer(s, s.d, no)
		eq(asked(s, G.BEA), 1, what .. ": then Bea")
		eq(asked(s, LOCK), 1, what .. ": Ana once")
		s.w:advance(5)
		if not W.InGroup() and s.w:player(DAN).pendingInvite then s.r.env.AcceptGroup() s.w:advance(2) end
		eq(b.W.Drive.Due(G.row({ DR = b.W.Drive })), 12000, what .. ": Bea's fare is due")
		eq(W.ride.price, 12000, what .. ": and the rider reads it")
		T.clean(s.w)
	end end
end)

test("v3 guild rides: only a driver of the guild who is free now, gives the ride for nothing and goes there is asked before the others", function()
	for what, o in pairs({
		["guild rides switched off"] = { scene = { set = false } },
		["of another guild"] = { scene = { guild = G.OTHER } },
		["before 3.0.0"] = { scene = { version = "2.9.15" } },
		["somebody waits"] = { row = { queue = 1 } },
		["somebody is on the way"] = { row = { ahead = 1 } },
		["the group is full"] = { row = { seats = 0 } },
		["busy"] = { row = { state = "busy" } },
		["at another place"] = { row = { dest = "Ratchet" } },
	}) do
		o.scene = o.scene or {}
		o.scene.wuber = true
		local s = G.scene(o.scene)
		marked(s)
		local row = s.r.W.drivers[G.key(LOCK)]
		if o.row then eq(firstOne(s), G.key(LOCK), what .. ", control: first before that") end
		for k, v in pairs(o.row or {}) do row[k] = v end
		eq(firstOne(s), G.key(G.BEA), what .. ": Bea is first")
		local d = s.r.W.Mod("UI.Rider.Confirm").Data({ view = "place", place = HOME })
		ok(not d.ask.label:find(s.r.W.L["On the house"], 1, true) and not d.ask.label:find("Free", 1, true), what .. ": the button: " .. d.ask.label)
		T.clean(s.w)
	end
end)

test("v3 guild rides: the button said \"Free, or up to 1g 20s\": who has no guild ride any more is not taken at more than that", function()
	local s = G.scene({ wuber = true })
	local W = s.r.W
	marked(s)
	press(s, "place", function() -- (the news has not come to Dan when they click)
		s.d.W.Drive.SetOpt("guildHouse", false)
	end)
	s.w:advance(4)
	eq(W.Booking.State().maxCopper, 12000, "control: the button's number")
	ok(#T.msgs(s.w, "A", LOCK) > 0, "control: Ana says yes, at a fare")
	ok(not (W.ride and W.ride.driverKey == G.key(LOCK) and W.RideActive()), "Ana's fare was never read: " .. tostring(W.ride and W.ride.price))
	eq(asked(s, LOCK), 1, "control: Ana was asked first")
	eq(asked(s, G.BEA), 1, "then Bea")
	T.clean(s.w)
end)

test("v3 guild rides: a driver's own page asks that driver only", function()
	for _, no in ipairs({ "no", "silence" }) do
		local s = both()
		silent(s.d)
		page(s, "confirm", G.key(LOCK))
		s.r:clickOn(s.r.W.UI.SlotButtons().request)
		s.w:advance(1)
		eq(asked(s, LOCK), 1, "control: asked")
		answer(s, s.d, no)
		s.w:advance(45)
		eq(asked(s, G.BEA), 0, no .. ": nobody else")
		T.clean(s.w)
	end
end)

test("v3 guild rides: after a guild ride's click the next booking of a place at a fare asks everybody again", function()
	local s, b = both()
	local W = s.r.W
	silent(s.d)
	silent(b)
	press(s, "place")
	W.Booking.Cancel()
	s.w:advance(2)
	another(s, G.EVE, { guild = G.OTHER, price = 12000 })
	ok(W.Booking.Start(HOME, 100000), "asked")
	eq(W.ride.driverKey, G.key(LOCK), "first Ana, whose ride costs nothing")
	answer(s, s.d, "no")
	eq(W.ride.driverKey, G.key(G.BEA), "then Bea, the same")
	answer(s, b, "no")
	eq(W.ride and W.ride.driverKey, G.key(G.EVE), "then Eve, at her fare")
	T.clean(s.w)
end)

---------------------------------------------------------------------------
-- 3.0.0 and the releases before it
---------------------------------------------------------------------------

for _, tag in ipairs({ "v2.9.14", "v2.9.15" }) do for _, old in ipairs({ "rider", "driver" }) do
	test("v3 guild rides: with " .. tag:sub(2) .. " as the " .. old .. " the ride is free from the driver's yes to the end", function()
		local dir, why = release(tag)
		if not dir then return ok(false, why) end
		local s = G.scene({ wuber = true, dirs = old == "rider" and { Wuber = dir } or nil, driver = old == "driver" and { Wuber = dir } or nil })
		local W, w = s.r.W, s.w
		eq((old == "rider" and s.r or s.d).W.VERSION:match("^[%d%.]+"), tag:sub(2), "control: the old one")
		if old == "driver" then ordinary(s, tag) else eq(W.GuildRideWith(W.drivers[G.key(LOCK)]), true, "the rider's list says so") end
		-- as the button does: the request, and the whisper beside it
		w:whisper(s.r, LOCK, (W.RequestWhisper(G.key(LOCK))), "user")
		local c = G.join(s)
		eq(s.DR.Due(c), 0, "nothing due")
		w:advance(2)
		eq(W.ride.price, 0, "nothing to pay")
		eq(W.ride.guildRide, true, "and the rider knows why")
		if old == "driver" then
			W.UI.Show("ride")
			w:advance(2)
			local all = look(s, "the ride's page")
			ok(all:find(W.L["On the house"], 1, true), "from their yes on it says that it is on the house: " .. all)
		end
		G.cast(s)
		w:move(DAN, HOME)
		w:advance(30)
		eq(w.tradeOpens or 0, 0, "no trade")
		G.leave(s)
		eq(G.blocked(s), nil, "not blocked")
		eq(#G.lines(s), 1, "one line in the driver's log")
		eq(s.r.player.money, 1000000, "no gold went")
		T.clean(w)
	end)
end end

test("v3 guild rides: 2.9.15 drives and its game has not loaded the guild list: the rider was told the fare they are asked for", function()
	local dir, why = release("v2.9.15")
	if not dir then return ok(false, why) end
	local s = G.scene({ wuber = true, driver = { Wuber = dir }, roster = "late" })
	ordinary(s, "2.9.15")
	local c = G.join(s)
	eq(s.DR.Due(c), G.FARE, "control: it does not know them")
	s.w:advance(2)
	eq(s.r.W.ride.price, G.FARE, "the ride's page says the same fare")
	T.clean(s.w)
end)
