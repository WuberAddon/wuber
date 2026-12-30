-- 2.9.9, a place's Request button (the place's page and "Where to?"): it asks at most a price it has shown long enough to be
-- read. A price that has only just risen under the player's hand asks nobody dearer: the click says so once, and the next one
-- books the price then shown. A rise that has been there to read, a lower price and a place the player has just picked book at
-- the first click. (One driver's card: tests/v296/card_price_test.lua. The whole booking keeps the limit:
-- tests/bugsnext/booking_price_cap_test.lua.) Clicks go through the topmost frame.
-- (3.0.0: the lowest fare is 1g, so the fares here are twice those of 2.9.7.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 place price"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, TESTCHAR = T.ANA, T.BEA, T.TESTCHAR
local PLACE, OTHER = "Booty Bay", "Ratchet"
local CHANGED = "Their price has just changed."
local READ = 2.2 -- s: long enough to be read, and a little more

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a rider with the page open and settled; drivers: { { name, place, copper }, ... } (default: Ana, 1g)
local function setup(home, drivers)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde" })
	local c = { w = w, r = r, W = r.W, d = {}, toasts = {} }
	for _, o in ipairs(drivers or { { ANA, PLACE, 10000 } }) do
		c.d[o[1]] = T.driver(w, o[1], { spot = o[2], netOnly = true })
		T.goOnline(c.d[o[1]], { price = o[3] })
	end
	T.settle(w)
	local W = r.W
	local real = W.UI.Toast
	W.UI.Toast = function(t, ...) c.toasts[#c.toasts + 1] = tostring(t) return real(t, ...) end
	W.db.coach, W.db.advanced = true, false
	function c.settle()
		if W.UI.state.splashing then W.UI.EndSplash() end
		W.UI.RefreshNow()
		w:advance(1.5)
		W.UI.state.animUntil = 0
		W.UI.SyncSecure()
	end
	if home then W.UI.Show("home") else W.UI.Show("place", PLACE) end
	c.settle()
	local screens = W.UI.state.screens
	c.button = home and screens.home.where.go or screens.confirm.request
	function c.says() return plain(home and c.button.sub:GetText() or c.button.label:GetText()) end
	-- a driver's own new price, heard and drawn: the button says `text` from this moment on
	function c.now(who, copper, text)
		local d = c.d[who]
		w:advance(6) -- (her last beacon is 5 s old: this one goes at once)
		d.W.Char().price = copper
		d.W.SendBeacon()
		return c.drawn(text)
	end
	function c.drawn(text)
		for _ = 1, 200 do
			if c.says():find(text, 1, true) then return end
			w:advance(0.05)
		end
		error("setup: the button never said " .. text .. ": " .. c.says())
	end
	-- the row changes and the page is drawn again: what a beacon does, without its way there
	function c.set(who, copper) W.drivers[W.Key(who)].price = copper W.UI.RefreshNow() end
	function c.click() c.r:clickOn(c.button) end
	function c.asked()
		local n, most = 0, 0
		for _, e in ipairs(T.msgs(w, "R", TESTCHAR)) do n, most = n + 1, math.max(most, tonumber(T.fields(e)[5]) or 0) end
		return n, most
	end
	return c
end

local PAGES = { { "the place's page", false }, { "Where to?", true } }
local FIGHT = { { "", function() end }, { ", in combat", function(c) c.w:enterCombat(c.r) end } }

for _, page in ipairs(PAGES) do
	for _, fight in ipairs(FIGHT) do
		local name, home = page[1] .. fight[1], page[2]

		test("2961 place price: " .. name .. ": a price that has just risen on the button asks nobody, says so, and then books", function()
			local c = setup(home)
			ok(c.says():find("1g", 1, true), "setup: the button says 1g: " .. c.says())
			fight[2](c)
			c.now(ANA, 20000, "2g")
			c.click()
			eq((c.asked()), 0, "nobody is asked")
			eq(c.W.Booking.State().active, false, "nothing is booked")
			eq(c.toasts[#c.toasts], CHANGED, "the player is told")
			eq(#c.toasts, 1, "once")
			c.w:advance(0.7)
			c.click()
			local n, most = c.asked()
			eq(n, 1, "the second look books") eq(most, 20000, "at the price the button says")
			T.clean(c.w)
		end)

		test("2961 place price: " .. name .. ": a rise that has been there to read books at the first click", function()
			local c = setup(home)
			fight[2](c)
			c.now(ANA, 20000, "2g")
			c.w:advance(READ)
			c.click()
			local n, most = c.asked()
			eq(n, 1, "one request") eq(most, 20000, "at the price the button says")
			T.clean(c.w)
		end)

		test("2961 place price: " .. name .. ": a price that has just gone down books at the first click", function()
			local c = setup(home, { { ANA, PLACE, 18000 } })
			fight[2](c)
			c.now(ANA, 12000, "1g 20s")
			c.click()
			local n, most = c.asked()
			eq(n, 1, "one request") eq(most, 12000, "at the lower price")
			T.clean(c.w)
		end)
	end

	test("2961 place price: " .. page[1] .. ": a price that goes up and down: a click never books more than what stayed to be read", function()
		local c = setup(page[2])
		for i = 1, 12 do
			c.set(ANA, i % 2 == 1 and 90000 or 10000)
			c.w:advance(0.5 + (i % 3) * 0.4)
		end
		c.set(ANA, 90000)
		c.w:advance(1)
		c.click()
		eq((c.asked()), 0, "nobody is asked at 9g")
		eq(c.toasts[#c.toasts], CHANGED, "the player is told")
		T.clean(c.w)
	end)

	test("2961 place price: " .. page[1] .. ": two rises one after the other: the first one counts once it was there to read, not the second", function()
		local c = setup(page[2])
		c.set(ANA, 12000)
		c.w:advance(READ)
		c.set(ANA, 90000)
		c.w:advance(0.4)
		c.set(ANA, 12000)
		c.w:advance(0.3)
		c.click()
		local n, most = c.asked()
		eq(n, 1, "one request") eq(most, 12000, "at the price that had stayed")
		T.clean(c.w)
	end)

	test("2961 place price: " .. page[1] .. ": one of two drivers has just raised: the other, at the price shown before, is asked", function()
		local c = setup(page[2], { { ANA, PLACE, 10000 }, { BEA, PLACE, 12000 } })
		c.now(ANA, 20000, "2g")
		c.click()
		local n, most = c.asked()
		eq(n, 1, "one request, with no word about a price") eq(most, 12000, "to the driver whose price was there before")
		eq(#c.toasts, 0, "no toast")
		eq(c.W.Booking.State().maxCopper, 12000, "and the booking goes no higher")
		T.clean(c.w)
	end)

	test("2961 place price: " .. page[1] .. ": a driver who joins at a higher price is one of those asked once the button has said it a moment", function()
		local c = setup(page[2])
		c.d[BEA] = T.driver(c.w, BEA, { spot = PLACE, netOnly = true })
		T.goOnline(c.d[BEA], { price = 18000 })
		c.drawn("1g 80s")
		c.w:advance(READ)
		c.click()
		eq(c.W.Booking.State().maxCopper, 18000, "the booking may ask both")
		T.clean(c.w)
	end)

	test("2961 place price: " .. page[1] .. ": the price rises while the window is shut: the first click on opening it says so", function()
		local c = setup(page[2])
		c.W.UI.Toggle(false)
		c.w:advance(6)
		c.d[ANA].W.Char().price = 20000
		c.d[ANA].W.SendBeacon()
		c.w:advance(5)
		if page[2] then c.W.UI.Toggle(true) else c.W.UI.Show("place", PLACE) end
		c.W.UI.RefreshNow()
		c.W.UI.state.animUntil = 0
		c.W.UI.SyncSecure()
		c.drawn("2g")
		c.click()
		eq((c.asked()), 0, "nobody is asked")
		eq(c.toasts[#c.toasts], CHANGED, "the player is told")
		T.clean(c.w)
	end)
end

test("2961 place price: back from a ride that was declined, a higher price is said before it is asked", function()
	local c = setup(true)
	c.click()
	eq((c.asked()), 1, "setup: asked at 1g")
	c.w:advance(1)
	c.w:inject(ANA, c.W.Encode("N", c.W.ride.id, "busy"), "WHISPER", c.r)
	c.w:advance(1)
	c.d[ANA].W.Char().price = 20000
	c.d[ANA].W.SendBeacon()
	c.w:advance(8)
	c.W.ClearRide()
	c.W.UI.Show("home")
	c.W.UI.RefreshNow()
	c.w:advance(0.5)
	c.W.UI.state.animUntil = 0
	c.W.UI.SyncSecure()
	c.drawn("2g")
	c.click()
	eq((c.asked()), 1, "no second request")
	eq(c.toasts[#c.toasts], CHANGED, "the player is told")
	c.w:advance(0.7)
	c.click()
	eq(select(2, c.asked()), 20000, "the next click books")
	T.clean(c.w)
end)

test("2961 place price: Where to?: a dearer place the player picks books at the first click", function()
	local c = setup(true, { { ANA, PLACE, 10000 }, { BEA, OTHER, 18000 } })
	local w = c.W.UI.state.screens.home.where
	local from = c.button.place
	local tile
	for i = 1, 3 do local t = w.tiles[i] if t.place and t.place ~= from and not t.grey then tile = t end end
	ok(tile, "setup: a tile for the other driver's place")
	if from ~= PLACE then c.r:clickOn(tile) c.w:advance(3) for i = 1, 3 do if w.tiles[i].place == OTHER then tile = w.tiles[i] end end end
	c.r:clickOn(tile)
	c.drawn("1g 80s")
	c.W.UI.SyncSecure()
	c.click()
	local n, most = c.asked()
	eq(n, 1, "one request") eq(most, 18000, "at that place's price")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)

test("2961 place price: a place's page opened from another one books at the first click", function()
	local c = setup(false, { { ANA, PLACE, 10000 }, { BEA, OTHER, 18000 } })
	c.W.UI.Show("place", OTHER)
	c.W.UI.RefreshNow()
	c.w:advance(0.4)
	c.W.UI.state.animUntil = 0
	c.W.UI.SyncSecure()
	c.drawn("1g 80s")
	c.click()
	eq(select(2, c.asked()), 18000, "booked")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)

test("2961 place price: Where to?: the only driver goes elsewhere: the button stays with its place and asks nobody", function()
	local c = setup(true)
	eq(c.button.place, PLACE, "setup: the place is picked")
	local d = c.W.drivers[c.W.Key(ANA)]
	d.dest = OTHER
	c.W.UI.RefreshNow()
	eq(c.button.place, PLACE, "the only driver goes elsewhere now, the button does not")
	eq(c.button.grey, true, "nobody goes there")
	c.W.UI.SyncSecure()
	for _ = 1, 2 do
		c.click()
		eq((c.asked()), 0, "nobody is asked")
		c.w:advance(3)
	end
	for i = 1, 3 do local t = c.W.UI.state.screens.home.where.tiles[i] if t.place == OTHER then c.r:clickOn(t) end end
	c.w:advance(0.5)
	c.click()
	eq((c.W.Booking.State() or {}).place, OTHER, "the other place is booked once its tile was tapped")
	T.clean(c.w)
end)

test("2961 place price: Where to?: the first driver to open is asked by the first click", function()
	local c = setup(true, {})
	local w = c.W.UI.state.screens.home.where
	local tile
	for i = 1, 3 do if w.tiles[i].place == "Undercity" then tile = w.tiles[i] end end
	ok(tile and tile.grey, "setup: a place nobody goes to yet")
	c.r:clickOn(tile)
	c.w:advance(1)
	ok(c.button.place == "Undercity" and c.button.grey, "setup: picked, nobody goes there: " .. tostring(c.button.place))
	c.d[ANA] = T.driver(c.w, ANA, { spot = "Undercity", netOnly = true })
	c.w:advance(15)
	c.d[ANA].W.Char().price = 18000
	c.d[ANA].W.SetDriving(true)
	for _ = 1, 400 do
		if c.button.sub:IsShown() then break end
		c.w:advance(0.05)
	end
	c.drawn("1g 80s")
	c.W.UI.SyncSecure()
	c.w:advance(0.6) -- (3.0.0: the button said "Tell me when a driver opens" until now: half a second to read that it asks somebody)
	c.click()
	eq((c.asked()), 1, "asked at the first click")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)
