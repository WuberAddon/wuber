-- Guard tests for 2.6.5: Wuber Eats couriers listed with the window closed.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("guard270: a delivering Wuber Eats Mage stays in the channel and appears in a buyer's courier list even with her window closed", function()
	local w = T.newWorld()
	local mage = E.mage(w, T.ANA)
	local buyer = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)

	-- Mage signs up and turns Delivering on, then closes her Wuber window completely
	mage:setBag(5350, 20)
	ok(mage.W.Eats.SignUp(), "setup: Mage signs up for Wuber Eats")
	ok(mage.W.Eats.SetDelivering(true), "setup: Mage starts delivering")
	if mage.W.UI and mage.W.UI.Toggle then mage.W.UI.Toggle(false) end
	eq(mage.W.UI.IsShown(), false, "setup: Mage's Wuber window is closed")

	-- Buyer opens Wuber window so buyer joins the channel; advance past beacon interval
	buyer.W.UI.Toggle(true)
	w:advance(150)

	local list = buyer.W.Eats.Couriers()
	ok(#list >= 1, "buyer's courier list includes the delivering Mage even with her window closed")
	local found = false
	for _, c in ipairs(list) do
		if c.key == buyer.W.Key(T.ANA) then found = true end
	end
	ok(found, "delivering Mage is present in buyer's Wuber Eats couriers list")
	T.clean(w)
end)

test("guard270: stopping Wuber Eats delivery removes the Mage from a buyer's courier list", function()
	local w = T.newWorld()
	local mage = E.mage(w, T.ANA)
	local buyer = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)

	mage:setBag(5350, 20)
	ok(mage.W.Eats.SignUp(), "setup: Mage signs up")
	ok(mage.W.Eats.SetDelivering(true), "setup: Mage starts delivering")
	if mage.W.UI and mage.W.UI.Toggle then mage.W.UI.Toggle(false) end
	buyer.W.UI.Toggle(true)
	w:advance(150)
	ok(#buyer.W.Eats.Couriers() >= 1, "setup: Mage is listed while delivering")

	-- Mage stops delivering -> sends off beacon -> removed from buyer's courier list
	ok(mage.W.Eats.SetDelivering(false), "Mage stops delivering")
	w:advance(5)
	eq(#buyer.W.Eats.Couriers(), 0, "buyer's courier list drops the Mage once she stops delivering")
	T.clean(w)
end)
