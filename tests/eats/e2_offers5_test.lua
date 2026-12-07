-- E2 (job 4909): a Mage with 4 accepted orders; a 5th waiting offer must still appear on the console
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE = T.ANA

test("zz4909 offers: the fifth live offer is invisible on the Mage console", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local names = { T.BEA, T.CAL, "Dorna", "Elsbet", "Fenna" }
	local buyers = {}
	for i, name in ipairs(names) do buyers[i] = T.rider(w, name, { class = "WARRIOR" }) end
	T.settle(w)
	m:setBag(5350, 400)
	m:setBag(5349, 400)
	local Em = m.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
	local ids = {}
	for i = 1, 4 do
		ids[i] = buyers[i].W.Eats.PlaceOrder(buyers[i].W.Key(MAGE), { { item = "w", stacks = 1 } })
		w:advance(1)
		ok(Em.AcceptOrder(ids[i]), "accepted " .. i)
		w:advance(1)
	end
	local id5 = buyers[5].W.Eats.PlaceOrder(buyers[5].W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(#Em.Offers(), 5, "five live offers on the Mage")
	local con = E.console(m, 340)
	m.W.Eats.RefreshConsole()
	local seen = false
	for _, s in ipairs(E.words(con)) do if s:find("Fenna", 1, true) then seen = true end end
	ok(seen, "the fifth buyer's offer (Fenna) is on the console so the Mage can answer it")
	T.clean(w)
end)
