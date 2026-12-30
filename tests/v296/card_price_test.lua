-- 2.9.6, one driver's card: the price it opened with is the price a click books. A driver who asks more by then: the click asks nobody
-- and says so once, the card shows the new price, and the next click books that. A lower price books at once.
-- (The same promise for a place's button: tests/bugsnext/booking_price_cap_test.lua.) Clicks go through the topmost frame.
-- Version 3 draws these pages anew: the button is the one its Request slot lies on (UI.SlotButtons), and what it says is read off it.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 card price"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, TESTCHAR = T.ANA, T.BEA, T.TESTCHAR
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local PLACE = "Booty Bay"
local CHANGED = "Their price has just changed."

local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- a rider and two open drivers (Ana 1g, Bea 1g 20s: version 3's lowest fare is 1g, so all fares here are twice those of 2.9.6); the card of the one asked for is open and settled
local function setup(open)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde" })
	local d = {}
	for i, who in ipairs({ ANA, BEA }) do
		d[who] = T.driver(w, who, { spot = PLACE, netOnly = true })
		T.goOnline(d[who], { price = 8000 + 2000 * i })
	end
	T.settle(w)
	local W = r.W
	local toasts, real = {}, W.UI.Toast
	W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	W.db.coach, W.db.advanced = true, false
	local c = { w = w, r = r, W = W, d = d, toasts = toasts }
	function c.price(who, copper) W.drivers[W.Key(who)].price = copper end -- heard from now on; nothing is drawn again by it
	function c.settle()
		if W.UI.state.splashing then W.UI.EndSplash() end
		W.UI.RefreshNow()
		w:advance(1.5)
		W.UI.state.animUntil = 0
		W.UI.SyncSecure()
	end
	function c.show(who) W.UI.Show("confirm", W.Key(who)) c.settle() end
	function c.asks(who)
		local n, last = 0, nil
		for _, e in ipairs(T.msgs(w, "R", TESTCHAR)) do if e.target == (who or ANA) then n, last = n + 1, tonumber(T.fields(e)[5]) end end
		return n, last
	end
	function c.whispers()
		local out = {}
		for _, x in ipairs(w.whispers) do if x.from == TESTCHAR then out[#out + 1] = x.text end end
		return out
	end
	if open then open(c) else c.show(ANA) end
	function c.button() return P.request(r) end
	function c.says() return P.words(r, c.button()) end
	return c
end

-- After a refused click the secure button has no line to send: version 3 empties it at the start of each click, and in combat nobody
-- can write to it, so it has what it had.
local function silent(c, macro)
	local has = c.r.env.WuberRequestButton:GetAttribute("macrotext")
	ok(has == macro or not c.r.player.combat and (has or "") == "", "the secure button carries no new line: " .. tostring(has))
end
local function overlayUp(c) eq(c.r:topAt(c.button()), c.r.env.WuberRequestButton, "setup: the secure button takes the click") end
local WAYS = {
	{ "secure button", overlayUp },
	{ "in combat, secure button left over it", function(c)
		c.r.player.combat = true
		c.r:fire("PLAYER_REGEN_DISABLED")
		overlayUp(c)
	end },
	{ "in combat, drawn button", function(c)
		c.w:enterCombat(c.r)
		ok(c.r:topAt(c.button()) ~= c.r.env.WuberRequestButton, "setup: the drawn button takes the click")
	end },
}

for _, way in ipairs(WAYS) do
	local name, ready = way[1], way[2]
	local calm = way == WAYS[1]

	test("296 card price: " .. name .. ": dearer than the card opened with: told so, then the new price books", function()
		local c = setup()
		ok(c.says():find("1g", 1, true), "setup: the button says 1g: " .. c.says())
		ready(c)
		c.price(ANA, 20000)
		local macro = c.r.env.WuberRequestButton:GetAttribute("macrotext")
		c.r:clickOn(c.button())
		eq(c.toasts[#c.toasts], CHANGED, "the player is told")
		eq(#c.toasts, 1, "once")
		eq((c.asks()), 0, "nobody is asked")
		eq(#c.whispers(), 0, "nobody is whispered")
		eq(c.W.ride, nil, "no ride")
		silent(c, macro)
		c.w:advance(0.7) -- (a click before that: the double-click tests below)
		ok(c.says():find("2g", 1, true), "the button is drawn again with the new price: " .. c.says())
		ok(not P.words(c.r, P.page(c.r)):find("1g", 1, true), "and so is the page: " .. P.words(c.r, P.page(c.r)))
		c.r:clickOn(c.button())
		eq(c.W.ride and c.W.ride.price, 20000, "a click on the new price books it")
		local n, asked = c.asks()
		eq(n, 1, "one request") eq(asked, 20000, "at the price the button says now")
		local said = c.whispers()
		eq(#said, calm and 1 or 0, "one whisper, none in combat")
		if calm then ok(said[1]:find("2g", 1, true) and not said[1]:find("1g", 1, true), "with the new price: " .. said[1]) end
		T.clean(c.w)
	end)

	test("296 card price: " .. name .. ": the price of the card, or a lower one, books at the first click", function()
		for _, copper in ipairs({ 10000, 5000 }) do
			local c = setup()
			c.price(ANA, 20000) -- (dearer when this card opens again: that is then the price it opened with)
			c.show(ANA)
			ready(c)
			c.price(ANA, copper * 2)
			c.r:clickOn(c.button())
			eq(#c.toasts > 0 and c.toasts[1] or nil, not calm and "Request sent. No whisper in combat." or nil, "no word about the price")
			eq(c.W.ride and c.W.ride.price, copper * 2, "booked at the driver's price")
			local n, asked = c.asks()
			eq(n, 1, "one request") eq(asked, copper * 2, "with that price")
			if calm then ok((c.whispers()[1] or ""):find(plain(c.W.Money(copper * 2)), 1, true), "and the whisper says it: " .. tostring(c.whispers()[1])) end
			T.clean(c.w)
		end
	end)
end

-- clicks within 0.6 s of the refusal: nothing at all happens; after it one click books the price then shown
local function doubleClick(c, macroStays)
	local b = c.r.env.WuberRequestButton
	c.r:clickOn(c.button())
	eq(#c.toasts, 1, "told once") eq(c.toasts[1], CHANGED, "that the price changed")
	local macro, kind = b:GetAttribute("macrotext"), b:GetAttribute("type")
	for _ = 1, 3 do
		c.w:advance(0.18)
		c.r:clickOn(c.button())
		eq((c.asks()), 0, "nobody is asked by the second click")
		eq(c.W.ride, nil, "no ride")
		eq(c.W.Booking.State().active, false, "no booking")
		eq(#c.whispers(), 0, "no whisper")
		eq(#c.toasts, 1, "no words either")
		if macroStays then
			silent(c, macro)
			eq(b:GetAttribute("type"), kind, "and is what it was")
		end
	end
	c.w:advance(0.1)
end

for _, way in ipairs(WAYS) do
	test("296 card price: " .. way[1] .. ": the second click of a double-click does nothing after the refusal", function()
		local c = setup()
		way[2](c)
		c.price(ANA, 20000)
		doubleClick(c, true)
		c.r:clickOn(c.button())
		eq(select(2, c.asks()), 20000, "a click after 0.6 s books the price shown")
		T.clean(c.w)
	end)

	test("296 card price: a place's page, " .. way[1] .. ": the second click of a double-click does nothing after the refusal", function()
		local c = setup(function(c) c.W.UI.Show("place", PLACE) c.settle() end)
		way[2](c)
		c.price(ANA, 20000) c.price(BEA, 20000)
		doubleClick(c, true)
		c.r:clickOn(c.button())
		eq(c.W.Booking.State().active, true, "a click after 0.6 s books")
		eq(c.W.Booking.State().maxCopper, 20000, "up to the price shown")
		T.clean(c.w)
	end)
end

test("296 card price: Where to?: the second click of a double-click does nothing after the refusal", function()
	for _, way in ipairs(WAYS) do
		local c = setup(function(c) c.W.UI.Show("home") c.settle() end)
		eq(c.button(), c.W.UI.state.screens.home.where.go, "setup: the page's gold button")
		eq(c.button().place, PLACE, "setup: the place is picked")
		way[2](c)
		c.price(ANA, 20000) c.price(BEA, 20000)
		doubleClick(c, true)
		c.r:clickOn(c.button())
		eq(c.W.Booking.State().maxCopper, 20000, way[1] .. ": a click after 0.6 s books up to the price shown")
		T.clean(c.w)
	end
end)

test("296 card price: the hold is for that page only: another driver's card opened at once books at the first click", function()
	local c = setup()
	c.price(ANA, 20000)
	c.r:clickOn(c.button())
	eq(c.toasts[1], CHANGED, "setup: refused")
	c.W.UI.Show("confirm", c.W.Key(BEA))
	c.w:advance(0.5) -- (version 3: a page that has just opened takes no click in its first 0.4 s; the hold lasts 0.6 s)
	c.W.UI.state.animUntil = 0
	c.W.UI.SyncSecure()
	c.r:clickOn(c.button())
	eq(select(2, c.asks(BEA)), 12000, "her card books")
	T.clean(c.w)
end)

test("296 card price: the drawn button out of combat says the price changed, not click again", function()
	local c = setup()
	c.r.env.WuberRequestButton:Hide()
	c.price(ANA, 20000)
	c.r:clickOn(c.button())
	eq(c.toasts[#c.toasts], CHANGED, "the player is told")
	c.w:advance(0.1)
	c.r.env.WuberRequestButton:Hide()
	c.r:clickOn(c.button())
	eq(#c.toasts, 1, "a second click at once says nothing")
	eq((c.asks()), 0, "nobody is asked")
	T.clean(c.w)
end)

test("296 card price: a driver's own new price, heard and drawn before the click, is still said once", function()
	local c = setup()
	c.d[ANA].W.Char().price = 20000
	c.d[ANA].W.SendBeacon()
	c.w:advance(3)
	eq(c.W.drivers[c.W.Key(ANA)].price, 20000, "setup: heard")
	ok(c.says():find("2g", 1, true), "setup: drawn: " .. c.says())
	c.W.UI.SyncSecure()
	c.r:clickOn(c.button())
	eq((c.asks()), 0, "the first click asks nobody")
	eq(c.toasts[#c.toasts], CHANGED, "and says why")
	c.w:advance(0.7)
	c.r:clickOn(c.button())
	eq(select(2, c.asks()), 20000, "the second books the price it says")
	T.clean(c.w)
end)

test("296 card price: a lower price that was shown counts from then on", function()
	local c = setup()
	c.price(ANA, 6000)
	c.W.UI.RefreshNow()
	ok(c.says():find("60s", 1, true), "setup: drawn: " .. c.says())
	c.price(ANA, 10000)
	c.r:clickOn(c.button())
	eq((c.asks()), 0, "back at 1g: the card said 60s")
	c.w:advance(0.7)
	c.r:clickOn(c.button())
	eq(select(2, c.asks()), 10000, "then booked")
	T.clean(c.w)
end)

test("296 card price: every price rise is said, and another driver's card has its own price", function()
	local c = setup()
	for _, copper in ipairs({ 12000, 14000 }) do
		c.price(ANA, copper)
		c.r:clickOn(c.button())
		c.w:advance(0.7)
	end
	eq((c.asks()), 0, "two rises, two clicks: nobody is asked")
	eq(#c.toasts, 2, "said each time")
	c.price(BEA, 18000)
	c.show(BEA) -- 1g 80s when her card opens
	c.r:clickOn(c.button())
	eq(select(2, c.asks(BEA)), 18000, "the other card books at once")
	T.clean(c.w)
end)

test("296 card price: a card opened from the list of drivers keeps its price too", function()
	local c = setup(function(c)
		c.W.UI.Show("book", PLACE)
		c.settle()
		local row
		for _, card in pairs(c.W.UI.state.cards) do if card.key == c.W.Key(ANA) and H.visible(card) then row = card end end
		ok(row, "setup: Ana's row is drawn")
		c.r:clickOn(row.ride or row)
		c.settle()
		eq(c.W.UI.state.confirmKey, c.W.Key(ANA), "setup: her card is open")
	end)
	c.price(ANA, 20000)
	c.r:clickOn(c.button())
	eq((c.asks()), 0, "nobody is asked")
	eq(c.toasts[#c.toasts], CHANGED, "the player is told")
	T.clean(c.w)
end)

test("296 card price: a ride on the house that costs a fare by the click is said first", function()
	local house = true
	local c = setup(function(c)
		c.W.GuildRideWith = function(d) return house and type(d) == "table" and c.W.Key(d.name or "") == c.W.Key(ANA) end
		c.show(ANA)
	end)
	ok(c.says():find("On the house", 1, true), "setup: " .. c.says())
	house = false
	c.r:clickOn(c.button())
	eq((c.asks()), 0, "nobody is asked")
	eq(c.toasts[#c.toasts], CHANGED, "the player is told")
	c.w:advance(0.7)
	ok(c.says():find("1g", 1, true), "the fare is shown: " .. c.says())
	c.r:clickOn(c.button())
	eq(select(2, c.asks()), 10000, "then booked")
	T.clean(c.w)
end)
