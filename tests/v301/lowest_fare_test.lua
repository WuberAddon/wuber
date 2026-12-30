-- (3.0.1) The lowest fare is 1g for everybody: a driver who asks less is not offered to a rider, but in WUBER HOUR.
-- Net.Beacons Mod.tooLow, W.IsHidden. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local LOW, FAIR = "Low Lock", "Fair Lock"

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, r.W
end
-- a D of that driver on the channel
local function hear(w, r, name, price, o)
	o = o or {}
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(price), "Svc", o.state or "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.33", "0", "1", "1"
	f[29] = ({ ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D" })[r.W.Ruleset() or ""] or ""
	f[33] = o.hour or ""
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end
local function has(list, key)
	for _, d in ipairs(list or {}) do if (d.key or d.d and d.d.key) == key then return true end end
	return false
end
-- where the driver is offered
local function offered(W, key)
	return table.concat({ tostring(has(W.DriversSorted(), key)), tostring(has(W.DriverList.OpenFor("Ratchet"), key)),
		tostring(has(W.UI.Drivers(), key)), tostring(has(W.Booking.Plan("Ratchet").drivers, key)) }, " ")
end
local YES, NO = "true true true true", "false false false false"

test("301 lowest fare: under 1g is offered nowhere, 1g is, and a fare put right counts at once", function()
	local w, r, W = rider()
	local low, fair = W.Key(LOW), W.Key(FAIR)
	hear(w, r, FAIR, 10000)
	hear(w, r, LOW, 9999)
	eq(offered(W, fair), YES, "exactly 1g")
	eq(offered(W, low), NO, "one copper less")
	eq(W.IsHidden(low), true)
	eq(W.HiddenByMe(low), false, "not the player's own doing")
	eq(next(W.db.hidden or {}), nil, "nothing is saved")
	hear(w, r, LOW, 5000)
	eq(offered(W, low), NO, "50s")
	hear(w, r, LOW, 10000)
	eq(offered(W, low), YES, "1g now: listed with that very message")
	eq(W.IsHidden(low), false)
	hear(w, r, LOW, 5000)
	eq(offered(W, low), NO, "and gone again with the next low one")
	eq(offered(W, fair), YES, "nobody else is touched")
	T.clean(w)
end)

test("301 lowest fare: with only a cheap driver there the place is empty, a favourite is no exception", function()
	local w, r, W = rider()
	local low = W.Key(LOW)
	hear(w, r, LOW, 5000)
	eq(offered(W, low), NO)
	W.ToggleFav(low)
	hear(w, r, LOW, 5000)
	w:advance(3)
	eq(offered(W, low), NO, "a favourite")
	for _, e in ipairs(W.DriverList.PlaceSummary() or {}) do ok(e.place ~= "Ratchet" or (e.open or 0) == 0, "no open driver counted there") end
	T.clean(w)
end)

test("301 lowest fare: WUBER HOUR's fare is offered in the hour and not after it", function()
	local w, r, W = rider()
	local low, on = W.Key(LOW), true
	W.WuberHourHeard = function() return on end
	hear(w, r, LOW, W.WUBER_HOUR_PRICE, { hour = "1" })
	eq(W.drivers[low] and W.drivers[low].wuberHour, true, "setup")
	eq(offered(W, low), YES, "in the hour")
	on = false
	w:advance(12)
	eq(offered(W, low), NO, "the hour is over")
	hear(w, r, LOW, 20000)
	eq(offered(W, low), YES, "their usual fare again")
	T.clean(w)
end)

test("301 lowest fare: my ride with them goes on, and they are not offered once it is cleared", function()
	local w, r, W = rider()
	local low = W.Key(LOW)
	hear(w, r, LOW, 20000)
	W.ride = { id = "x1", driver = LOW, driverKey = low, addr = LOW, state = "accepted", price = 20000, dest = "Ratchet" }
	hear(w, r, LOW, 5000)
	eq(W.IsHidden(low), false, "the driver of my ride")
	ok(W.drivers[low], "still among the drivers")
	W.ride = nil
	eq(W.IsHidden(low), true, "cleared")
	eq(offered(W, low), NO)
	T.clean(w)
end)

test("301 lowest fare: the one rule, row by row", function()
	local w, _, W = rider()
	local low, on = W.Mod("Net.Beacons").tooLow, false
	W.WuberHourHeard = function() return on end
	eq(low({ price = 9999 }), true)
	eq(low({ price = 10000 }), false)
	eq(low({}), false, "no fare known")
	eq(low({ price = 6700, wuberHour = true }), false)
	eq(low({ price = 6700, told = true }), true, "told of, outside the hour")
	on = true
	eq(low({ price = 6700, told = true }), false, "told of, in the hour")
	eq(low({ price = 9000, told = true }), true, "above the hour's fare and under 1g")
	T.clean(w)
end)
