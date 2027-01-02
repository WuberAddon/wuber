-- The highest price a place's Request button said is the limit of the whole booking: a driver who asks more by the time
-- it is her turn is skipped, even when the usual most (10g) would allow her. Clicks through the topmost frame.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL, TESTCHAR = T.ANA, T.BEA, T.CAL, T.TESTCHAR
local P = dofile(T.dir .. "/lib/player.lua")(T) -- what the player sees and presses
local turns = dofile(T.dir .. "/lib/turns.lua")(T) -- whose turn it is for this rider
local PLACE = "Booty Bay"
local CHANGED = "Their price has just changed."

local function asked(w, who)
	local n = 0
	for _, e in ipairs(T.msgs(w, "R", TESTCHAR)) do if e.target == who then n = n + 1 end end
	return n
end

-- the price a driver is heard at from now on; nothing is drawn again by it
local function heardAt(r, who, copper) r.W.drivers[r.W.Key(who)].price = copper end

-- line: whom this rider asks first, second and third. (4.2.1: their fares are close, so that is each rider's own order)
local function setup(home, line)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde" })
	for i, who in ipairs({ ANA, BEA, CAL }) do
		T.goOnline(T.driver(w, who, { spot = PLACE, netOnly = true }), { price = 9500 + 500 * i }) -- 1g, 1g 5s, 1g 10s
	end
	T.settle(w)
	turns(r, unpack(line or { ANA, BEA, CAL }))
	local W = r.W
	local toasts, real = {}, W.UI.Toast
	W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	W.db.coach, W.db.advanced = true, false
	if home then W.UI.Show("home") else W.UI.Show("place", PLACE) end
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(1.5)
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	return w, r, toasts
end

local function onPlace(line)
	local w, r, toasts = setup(false, line)
	local b = P.request(r)
	return w, r, toasts, b, function() return P.words(r, b) end
end

local function onHome()
	local w, r, toasts = setup(true)
	local go = P.request(r)
	ok(P.words(r, go):find(PLACE, 1, true) or P.sees(r, PLACE), "setup: Where to? has the place picked")
	return w, r, toasts, go, function() return P.words(r, go) end
end

local function overlayUp(r, button)
	eq(r:topAt(button), r.env.WuberRequestButton, "setup: the secure button takes the click")
end
local function fightOverlayLeft(w, r, button) -- the lockdown comes first: the secure button stays over the pill
	r.player.combat = true
	r:fire("PLAYER_REGEN_DISABLED")
	overlayUp(r, button)
end
local function fightDrawn(w, r, button) -- the secure button is put away as the fight begins
	w:enterCombat(r)
	ok(r:topAt(button) ~= r.env.WuberRequestButton, "setup: the drawn button takes the click")
end
local function calm(_, r, button) overlayUp(r, button) end

local WAYS = {
	{ "place page, secure button", onPlace, calm },
	{ "place page, in combat, secure button left over it", onPlace, fightOverlayLeft },
	{ "place page, in combat, drawn button", onPlace, fightDrawn },
	{ "Where to?, secure button", onHome, calm },
	{ "Where to?, in combat, secure button left over it", onHome, fightOverlayLeft },
	{ "Where to?, in combat, drawn button", onHome, fightDrawn },
}

for _, way in ipairs(WAYS) do
	local name, open, ready = way[1], way[2], way[3]

	test("booking price cap: " .. name .. ": a later driver dearer than the button said is skipped", function()
		local w, r, _, button, says = open()
		ok(says():find("up to 1g 10s", 1, true), "setup: the button says up to 1g 10s: " .. says())
		ready(w, r, button)
		r:clickOn(button)
		eq(r.W.Booking.State().active, true, "the click starts the booking")
		w:advance(1)
		eq(asked(w, ANA), 1, "the first driver is asked")
		heardAt(r, BEA, 20000)
		w:advance(20)
		eq(asked(w, BEA), 0, "the driver who now asks 2g is not asked")
		eq(asked(w, CAL), 1, "the third driver, still 1g 10s, is asked")
		T.clean(w)
	end)

	test("booking price cap: " .. name .. ": the first driver raises the price before the click", function()
		local w, r, _, button, says = open()
		ready(w, r, button)
		heardAt(r, ANA, 20000)
		ok(says():find("up to 1g 10s", 1, true), "the button still says up to 1g 10s")
		r:clickOn(button)
		w:advance(1)
		eq(asked(w, ANA), 0, "the driver who now asks 2g is not asked")
		eq(asked(w, BEA), 1, "the next one, at 1g 5s, is asked")
		eq(r.W.ride and r.W.ride.price, 10500, "the ride is at her price")
		T.clean(w)
	end)

	test("booking price cap: " .. name .. ": every driver dearer than the button said: told so, then the new price books", function()
		local w, r, toasts, button, says = open()
		ready(w, r, button)
		for _, who in ipairs({ ANA, BEA, CAL }) do heardAt(r, who, 20000) end
		r:clickOn(button)
		eq(toasts[#toasts], CHANGED, "the player is told")
		eq(r.W.Booking.State().active, false, "nothing is booked")
		eq(#T.msgs(w, "R", TESTCHAR), 0, "nobody is asked")
		w:advance(0.7) -- (2.9.6: a click within 0.6 s of the refusal does nothing, tests/v296/card_price_test.lua)
		ok(says():find("2g", 1, true), "the button is drawn again with the new price: " .. says())
		r:clickOn(button)
		eq(r.W.Booking.State().active, true, "a click on the new price books")
		eq(r.W.Booking.State().maxCopper, 20000, "up to the price the button says now")
		T.clean(w)
	end)
end

test("booking price cap: the drawn button out of combat says the price changed, not click again", function()
	local w, r, toasts, button = onPlace()
	r.env.WuberRequestButton:Hide()
	for _, who in ipairs({ ANA, BEA, CAL }) do heardAt(r, who, 20000) end
	r:clickOn(button)
	eq(toasts[#toasts], CHANGED, "the player is told")
	eq(#T.msgs(w, "R", TESTCHAR), 0, "nobody is asked")
	T.clean(w)
end)

test("booking price cap: three drivers at the prices shown are still asked one after the other", function()
	local w, r, _, button = onPlace()
	r:clickOn(button)
	w:advance(1)
	eq(asked(w, ANA), 1, "first")
	w:advance(20)
	eq(asked(w, BEA), 1, "second")
	w:advance(20)
	eq(asked(w, CAL), 1, "third, at the very price the button said")
	T.clean(w)
end)

-- (4.2.1) The dearest of the three may be the first whom a rider asks, and every rider has another order. The limit holds in each of them.
test("booking price cap: whoever comes first for this rider, nobody who asks more than the button said is asked", function()
	for _, line in ipairs({ { ANA, CAL, BEA }, { BEA, ANA, CAL }, { BEA, CAL, ANA }, { CAL, ANA, BEA }, { CAL, BEA, ANA } }) do
		local w, r, _, button, says = onPlace(line)
		local what = table.concat(line, ", ") .. ": "
		ok(says():find("up to 1g 10s", 1, true), what .. "setup: the button says up to 1g 10s: " .. says())
		heardAt(r, line[1], 20000)
		r:clickOn(button)
		w:advance(1)
		eq(asked(w, line[1]), 0, what .. "the first one asks 2g since before the click: not asked")
		eq(asked(w, line[2]), 1, what .. "the second one, within what the button said, is asked")
		heardAt(r, line[3], 20000)
		w:advance(20)
		eq(asked(w, line[3]), 0, what .. "the third one asks 2g by then: not asked")
		eq(asked(w, line[1]), 0, what .. "nor the first one later on")
		T.clean(w)
	end
end)

test("booking price cap: an armed button that says no price keeps the limit from Settings", function()
	local w, r = setup()
	local W = r.W
	W.UI.Toggle(false)
	local ext = r.env.CreateFrame("Button", nil, r.env.UIParent)
	ext:SetSize(140, 36)
	ext:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	W.UI.ArmPlaceRequest(ext, PLACE)
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	r:clickOn(ext)
	eq(W.Booking.State().active, true, "booked")
	eq(W.Booking.State().maxCopper, 100000, "up to 10g")
	T.clean(w)
end)

test("booking price cap: a limit an older Wuber saved is not read: what the button said is what counts", function()
	local w, r, toasts, button = onPlace()
	for _, who in ipairs({ ANA, BEA, CAL }) do heardAt(r, who, 30000) end
	r.W.UI.RefreshNow()
	r.W.UI.SyncSecure()
	w:advance(2.2) -- (2.9.9: long enough to read the 3g, tests/v2961/place_price_test.lua)
	heardAt(r, ANA, 15000)
	r.W.db.bookMaxGold = 2
	r:clickOn(button)
	eq(r.W.Booking.State().maxCopper, 30000, "up to the 3g drawn")
	eq(#toasts, 0, "no warning")
	T.clean(w)
end)
