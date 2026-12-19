local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("PlayThanks returns nil for non-table input or when fx is off", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	c.W.db.fx = "full"
	eq(c.W.FX.PlayThanks(nil), nil, "nil ride returns nil")
	eq(c.W.FX.PlayThanks("not a table"), nil, "non-table ride returns nil")
	c.W.db.fx = "off"
	eq(c.W.FX.PlayThanks({ driver = "Anita Lift", price = 5000 }), nil, "fx off returns nil")
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)

test("PlayThanks distinguishes paid rides from coupon rides and animates cleanly", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	c.W.db.fx, c.W.db.reduceMotion = "full", false

	local paid = c.W.FX.PlayThanks({ driver = "Anita Lift", price = 5000 })
	ok(type(paid) == "table", "paid ride returns a run table")
	eq(paid.coupon, false, "positive price is not a coupon ride")
	eq(paid.still, false, "full fx without reduceMotion is not still")
	ok(paid.book ~= nil and type(paid.info) == "table", "paid ride resolves a book and info")
	w:advance(0.5)

	local free = c.W.FX.PlayThanks({ driver = "Anita Lift", price = 0 })
	ok(type(free) == "table", "zero-price ride returns a run table")
	eq(free.coupon, true, "zero price is a coupon ride")

	local noPrice = c.W.FX.PlayThanks({ driver = "Anita Lift" })
	ok(type(noPrice) == "table", "missing-price ride returns a run table")
	eq(noPrice.coupon, true, "missing price defaults to a coupon ride")

	w:advance(10)
	eq(#w.errors, 0, "no Lua error while animating or finishing")
	T.clean(w)
end)

test("PlayThanks respects still mode, byDriver gold, and missing driver", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)

	c.W.db.fx, c.W.db.reduceMotion = "light", false
	local lightRun = c.W.FX.PlayThanks({ driver = "Anita Lift", price = 5000 })
	ok(type(lightRun) == "table", "light mode returns a run table")
	eq(lightRun.still, true, "light mode plays still")

	c.W.db.fx, c.W.db.reduceMotion = "full", true
	local rmRun = c.W.FX.PlayThanks({ price = 5000 }, nil, true)
	ok(type(rmRun) == "table", "reduceMotion with missing driver returns a run table")
	eq(rmRun.still, true, "reduceMotion plays still")
	eq(rmRun.gold, true, "byDriver true sets gold")

	w:advance(1)
	eq(#w.errors, 0, "no Lua error")
	T.clean(w)
end)
