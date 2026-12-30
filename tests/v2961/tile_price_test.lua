-- 2.9.9, "Where to?": picking a place on its tile agrees to the price that place has had long enough to be read, as its Request
-- button does (tests/v2961/place_price_test.lua). A place whose price rose as its tile was tapped is not booked at that price by
-- a click half a second later: the button says so once, or asks the driver whose price was there before. A price that has been
-- there, and a lower one, book at the first click. Clicks go through the topmost frame.
-- (3.0.0: the lowest fare is 1g, so the fares here are twice those of 2.9.7.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 tile price"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, TESTCHAR = T.ANA, T.BEA, T.CAL, T.TESTCHAR
local PLACE, OTHER = "Booty Bay", "Ratchet"
local CHANGED = "Their price has just changed."

-- a rider on "Where to?" with PLACE picked; drivers: { { name, place, copper }, ... }
local function setup(drivers)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde" })
	local W = r.W
	local c = { w = w, r = r, W = W, toasts = {} }
	for _, o in ipairs(drivers) do T.goOnline(T.driver(w, o[1], { spot = o[2], netOnly = true }), { price = o[3] }) end
	T.settle(w)
	local real = W.UI.Toast
	W.UI.Toast = function(t, ...) c.toasts[#c.toasts + 1] = tostring(t) return real(t, ...) end
	W.db.coach, W.db.advanced = true, false
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(1.5)
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	local where = W.UI.state.screens.home.where
	c.button = where.go
	function c.tile(place)
		for i = 1, 3 do if where.tiles[i].place == place then return where.tiles[i] end end
		error("setup: no tile for " .. place)
	end
	function c.set(who, copper) W.drivers[W.Key(who)].price = copper W.UI.Refresh() end -- (heard; drawn within a quarter of a second)
	function c.pick(place) r:clickOn(c.tile(place)) w:advance(0.5) W.UI.SyncSecure() eq(c.button.place, place, "setup: the button is for " .. place) end
	function c.click() r:clickOn(c.button) end
	function c.asked()
		local n, most = 0, 0
		for _, e in ipairs(T.msgs(w, "R", TESTCHAR)) do n, most = n + 1, math.max(most, tonumber(T.fields(e)[5]) or 0) end
		return n, most
	end
	if c.button.place ~= drivers[1][2] then c.pick(drivers[1][2]) end
	w:advance(3)
	return c
end
local TWO = { { ANA, PLACE, 10000 }, { BEA, OTHER, 10000 } }

for _, late in ipairs({ { "before the tile is drawn again", 0 }, { "a moment after the tile said so", 0.4 } }) do
	test("2961 tile price: a price that rose as the tile was tapped (" .. late[1] .. "): the click asks nobody, says so, and then books", function()
		local c = setup(TWO)
		ok(c.tile(OTHER).sub:GetText():find("1g", 1, true), "setup: the tile says 1g")
		c.set(BEA, 90000)
		if late[2] > 0 then c.w:advance(late[2]) end
		c.pick(OTHER)
		c.click()
		eq((c.asked()), 0, "nobody is asked")
		eq(c.toasts[#c.toasts], CHANGED, "the player is told")
		c.w:advance(0.7)
		c.click()
		local n, most = c.asked()
		eq(n, 1, "the next click books") eq(most, 90000, "at the price the button says")
		T.clean(c.w)
	end)
end

test("2961 tile price: the same where the button had no price before the pick", function()
	local c = setup({ { BEA, OTHER, 10000 } })
	local nobody
	for i = 1, 3 do local t = c.W.UI.state.screens.home.where.tiles[i] if t.place and t.grey then nobody = t end end
	c.r:clickOn(nobody)
	c.w:advance(305) -- (as on a page that never said a price: what a button said is forgotten after five minutes)
	ok(c.button.grey, "setup: nobody goes there")
	c.set(BEA, 90000)
	c.pick(OTHER)
	c.click()
	eq((c.asked()), 0, "nobody is asked")
	eq(c.toasts[#c.toasts], CHANGED, "the player is told")
	T.clean(c.w)
end)

test("2961 tile price: a price that rose while the tile was there to read books at the first click", function()
	local c = setup(TWO)
	c.set(BEA, 18000)
	c.w:advance(2.5)
	c.pick(OTHER)
	c.click()
	local n, most = c.asked()
	eq(n, 1, "one request") eq(most, 18000, "at that price")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)

test("2961 tile price: a price that has just gone down books at the first click", function()
	local c = setup({ { ANA, PLACE, 10000 }, { BEA, OTHER, 18000 } })
	c.set(BEA, 12000)
	c.pick(OTHER)
	c.click()
	local n, most = c.asked()
	eq(n, 1, "one request") eq(most, 12000, "at the lower price")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)

test("2961 tile price: once the button has said the new price for two seconds the first click books", function()
	local c = setup(TWO)
	c.set(BEA, 18000)
	c.pick(OTHER)
	c.w:advance(2)
	c.click()
	local n, most = c.asked()
	eq(n, 1, "one request") eq(most, 18000, "at the price it says")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)

test("2961 tile price: one of two drivers there rose as the tile was tapped: the other is asked, at the price from before", function()
	local c = setup({ { ANA, PLACE, 10000 }, { BEA, OTHER, 10000 }, { CAL, OTHER, 10000 } })
	c.set(BEA, 90000)
	c.pick(OTHER)
	c.click()
	c.w:advance(1)
	local n, most = c.asked()
	eq(n, 1, "one request, with no word about a price") eq(most, 10000, "to the driver whose price was there before")
	eq(c.W.Booking.State().maxCopper, 10000, "and the booking goes no higher")
	eq(#c.toasts, 0, "no toast")
	T.clean(c.w)
end)
