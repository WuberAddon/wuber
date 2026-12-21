local T = ...
local test, ok, H = T.test, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("pitrickle drinking conjured water does not pop up a food offer card", function()
	local w = T.newWorld()
	local m = E.mage(w, "Anita Lift")
	local b = T.rider(w, "Testchar", { class = "PRIEST" })
	for _, c in ipairs({ m, b }) do
		if c.W.db then c.W.db.helperNudgeOff = true end
	end
	local d = b.W.Char()
	d.eatsOffer = d.eatsOffer or {}
	d.eatsOffer.bought = true
	T.settle(w)
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	b:setBag(5350, 20)
	w:advance(8)

	b:setBuffs({ { name = "Drink", spellId = 430 } })
	w:advance(5)

	local c = b.W.Mod("UI.Eats.Offer").Card()
	ok(not (c and H.visible(c)), "drinking conjured water must not show a food offer card")
	T.clean(w)
end)
