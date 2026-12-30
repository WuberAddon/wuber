-- 20261220-055905-H-Wuber-Net-Bounty-lua
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pitrickle cancel is not dropped by pin and cancel within send gap", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local d = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	T.settle(w)

	eq(r.W.Bounty.Pin("Gadgetzan", 15000), true, "pin Gadgetzan")
	w:advance(5)
	ok(d.W.bounties.Gadgetzan ~= nil, "driver heard Gadgetzan bounty")

	eq(r.W.Bounty.Cancel(), true, "cancel Gadgetzan inside send gap")
	w:advance(2)
	eq(r.W.Bounty.Pin("Booty Bay", 16000), true, "pin Booty Bay inside send gap")
	w:advance(2)
	eq(r.W.Bounty.Cancel(), true, "cancel unsent Booty Bay inside send gap")

	w:advance(70)
	eq(d.W.bounties.Gadgetzan, nil, "driver cleared cancelled Gadgetzan bounty")
	T.clean(w)
end)
