-- Cases taken out of tests/mutants270/driver_customers_test.lua when version 3 was split up: they look at the screens of the part "customers" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driverWorld()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar", screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, d
end

test("m270 driver.customers: Customers list draws book entry, gift stamp, date text, and coupon decide", function()
	local w, d = driverWorld()
	local DR = d.W.Drive

	-- Seed a customer with a ride, a note, and a Gifted stamp so entry(), giftOf(), dayText(), and CP.decide() run
	DR.LogRide(10000, T.BOB, "t", 10000)
	DR.SetNote(T.BOB, "Friendly rider")
	DR.SetGifted(T.BOB)

	local D = d.W.Driver
	-- L61, L71, L76: CustomerTip reads book entry, gift stamp, and formats dayText(rec.gift)
	local lines = {}
	D.CustomerTip({ name = T.BOB }, lines)
	local joined = table.concat(lines, "\n")
	ok(joined:find("Friendly rider", 1, true) ~= nil, "CustomerTip includes book note")
	ok(joined:find("Gifted on ", 1, true) ~= nil, "CustomerTip includes Gifted date from dayText")
	ok(not joined:find("Gifted on ?", 1, true), "dayText formatted a real date, not '?'")

	-- L76: CustomerMarks sees gifted stamp via giftOf()
	if type(D.CustomerMarks) == "function" then
		local hasNote, hasGift = D.CustomerMarks({ name = T.BOB })
		ok(hasNote, "CustomerMarks reports note")
		ok(hasGift, "CustomerMarks reports gift")
	end

	-- L92: Customer screen opens and handles missing CouponDecide without error
	T.openDrive(d)
	d.W.UI.ShowDrive("customers")
	local oldDecide = DR.CouponDecide
	DR.CouponDecide = nil
	d.W.Fire("DRIVE_STATE")
	w:advance(0.1)
	DR.CouponDecide = oldDecide

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
