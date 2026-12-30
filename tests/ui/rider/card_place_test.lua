-- 2.9.12, one driver's card: the place it opened with is the place a click books. A driver who goes to another place by then: the
-- click asks nobody and says the new place once, the card shows it, and the next click books that. Two names of one place, or the
-- same place at a lower price, book at once. (The same promise for the price: tests/v296/card_price_test.lua.)
-- Clicks go through the topmost frame. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "ui.rider.card_place"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, TESTCHAR = T.ANA, T.TESTCHAR
local PLACE, OTHER = "Booty Bay", "Ratchet"
local SAID = "They have just moved to another place." -- (3.0.0: the page behind it shows which one)

-- a rider with the card of one open driver (50s) open and settled
local function setup()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde" })
	T.goOnline(T.driver(w, ANA, { spot = PLACE, netOnly = true }), { price = 5000 })
	T.settle(w)
	local W = r.W
	local toasts, real = {}, W.UI.Toast
	W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	W.db.coach, W.db.advanced = true, false
	local c = { w = w, r = r, W = W, toasts = toasts }
	-- heard from now on; nothing is drawn again by it
	function c.hear(dest, copper)
		local d = W.drivers[W.Key(ANA)]
		d.dest, d.destWire, d.price = dest or d.dest, dest or d.destWire, copper or d.price
	end
	function c.show()
		W.UI.Show("confirm", W.Key(ANA))
		if W.UI.state.splashing then W.UI.EndSplash() end
		W.UI.RefreshNow()
		w:advance(1.5)
		W.UI.state.animUntil = 0
		W.UI.SyncSecure()
	end
	-- the requests sent, and the place and the price of the last one
	function c.asks()
		local list = T.msgs(w, "R", TESTCHAR)
		local f = list[#list] and T.fields(list[#list])
		return #list, f and f[4], f and tonumber(f[5])
	end
	function c.whispers()
		local out = {}
		for _, x in ipairs(w.whispers) do if x.from == TESTCHAR then out[#out + 1] = x.text end end
		return out
	end
	-- the place the page books now, in its own words ("" when it says none of the two, or both)
	function c.headline()
		local said = " " .. table.concat(T.H.visibleTexts and T.H.visibleTexts(W.UI.state.screens.confirm) or r:visibleTexts(), " | ")
		local a, b = said:find(PLACE, 1, true) ~= nil, said:find(OTHER, 1, true) ~= nil
		return a ~= b and (a and PLACE or OTHER) or said
	end
	c.show()
	c.button = W.UI.state.screens.confirm.request
	return c
end

local function overlayUp(c) eq(c.r:topAt(c.button), c.r.env.WuberRequestButton, "setup: the secure button takes the click") end
local WAYS = {
	{ "secure button", overlayUp },
	{ "in combat, secure button left over it", function(c)
		c.r.player.combat = true
		c.r:fire("PLAYER_REGEN_DISABLED")
		overlayUp(c)
	end },
	{ "in combat, drawn button", function(c)
		c.w:enterCombat(c.r)
		ok(c.r:topAt(c.button) ~= c.r.env.WuberRequestButton, "setup: the drawn button takes the click")
	end },
}

for _, way in ipairs(WAYS) do
	local name, ready = way[1], way[2]
	local calm = way == WAYS[1]

	test("ui.rider.card_place: " .. name .. ": the driver goes elsewhere: told so, a double-click does nothing, then the new place books", function()
		local c = setup()
		ok(c.headline():find(PLACE, 1, true), "setup: the card says the place: " .. c.headline())
		ready(c)
		c.hear(OTHER)
		local b = c.r.env.WuberRequestButton
		local macro, kind = b:GetAttribute("macrotext"), b:GetAttribute("type")
		c.r:clickOn(c.button)
		eq((c.asks()), 0, "nobody is asked")
		eq(c.W.ride, nil, "no ride")
		eq(c.toasts[1], SAID, "the player is told the new place")
		for _ = 1, 3 do
			c.w:advance(0.18)
			c.r:clickOn(c.button)
			eq((c.asks()), 0, "nobody is asked by the second click")
			eq(#c.toasts, 1, "told once")
		end
		eq(#c.whispers(), 0, "nobody is whispered")
		eq(b:GetAttribute("macrotext"), macro, "the secure button carries what it carried before")
		eq(b:GetAttribute("type"), kind, "and is what it was")
		c.w:advance(0.1)
		eq(c.headline(), OTHER, "the card is drawn again with the new place")
		c.r:clickOn(c.button)
		local n, dest = c.asks()
		eq(n, 1, "one request")
		eq(c.W.ride and c.W.ride.dest, OTHER, "a click on the new place books it")
		eq(dest, OTHER, "and asks for it")
		local said = c.whispers()
		eq(#said, calm and 1 or 0, "one whisper, none in combat")
		if calm then ok(said[1]:find(OTHER, 1, true), "with the new place: " .. said[1]) end
		T.clean(c.w)
	end)

	test("ui.rider.card_place: " .. name .. ": another name of the same place, or a lower price there, books at the first click", function()
		local c = setup()
		c.hear("Stormwind") c.show()
		local alias = "Stormwind City"
		eq(c.W.SamePlace("Stormwind", alias), true, "setup: two names of one place")
		ready(c)
		c.hear(alias, 2500)
		c.r:clickOn(c.button)
		local n, _, copper = c.asks()
		eq(n, 1, "one request") eq(copper, 2500, "at the lower price")
		T.clean(c.w)
	end)
end

test("ui.rider.card_place: heard and drawn before the click: the first click still says it once", function()
	local c = setup()
	c.hear(OTHER)
	c.W.UI.RefreshNow()
	eq(c.headline(), OTHER, "setup: drawn")
	c.r:clickOn(c.button)
	eq((c.asks()), 0, "nobody is asked") eq(c.toasts[1], SAID, "told")
	c.w:advance(0.7)
	c.r:clickOn(c.button)
	eq((c.asks()), 1, "the next click books")
	T.clean(c.w)
end)

test("ui.rider.card_place: a lower price drawn after the driver left does not agree to the new place", function()
	local c = setup()
	c.hear(OTHER, 2500)
	c.W.UI.RefreshNow()
	c.r:clickOn(c.button)
	eq((c.asks()), 0, "nobody is asked") eq(c.toasts[1], SAID, "told")
	T.clean(c.w)
end)

test("ui.rider.card_place: away and back before the click: books at the first click", function()
	local c = setup()
	c.hear(OTHER) c.W.UI.RefreshNow()
	c.hear(PLACE) c.W.UI.RefreshNow()
	c.r:clickOn(c.button)
	eq(c.W.ride and c.W.ride.dest, PLACE, "booked for the place the card opened with")
	T.clean(c.w)
end)

test("ui.rider.card_place: a place name Wuber cannot read is still the same place to itself", function()
	local c = setup()
	local name = "\230\156\170\231\159\165"
	eq(c.W.SamePlace(name, name), false, "setup: W.SamePlace has no words to compare")
	c.hear(name) c.show()
	c.r:clickOn(c.button)
	eq((c.asks()), 1, "books at the first click")
	T.clean(c.w)
end)
