-- The discount for regulars left version 3, but drivers on 2.9.x still have it: a rider with this Wuber sees and pays the lower fare that
-- such a driver tells them. lua5.1 tests/run.lua --files=v3_gift/old_driver_test
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, ok, eq = T.test, T.ok, T.eq

for _, side in ipairs({ "old", "new" }) do
	test("v3 gift: a version 3 rider and a driver with a rule for regulars, " .. side .. " Wuber: the fare the driver tells is the fare", function()
		X.withOld(function()
			local w = X.world({ [P.DRIVER] = side, [P.RIDER] = "new" }, { version = { old = "own", new = "3.0.0-rc1" } })
			local d, r = P.driver(w), P.rider(w)
			T.settle(w)
			local DR = d.W.Drive
			eq(DR.SetRegulars ~= nil, side == "old", "control: who still has the rule")
			DR.char().regulars = { after = 3, off = 10 }
			for i = 1, 5 do DR.Log().rides[i] = table.concat({ d.env.time() - i * 86400, 10000, P.RIDER, P.SPOT, "t", 10000 }, ",") end
			P.open(w, d)
			P.knows(w, r, P.DRIVER)
			P.request(w, r, P.DRIVER)
			P.reach(w, r, "ingroup")
			w:advance(3)
			local fare = side == "old" and 9000 or 10000
			eq(P.row(d, P.RIDER).price, fare, "the driver's window")
			eq(r.W.ride.price, fare, "the rider's window")
			P.cast(w, d, P.RIDER)
			P.portal(w, d.clickers[1], d.clickers[2])
			P.takeSummon(w, r, true)
			P.reach(w, r, "arrived")
			local had = r.player.money
			P.pay(w, d, r, fare)
			eq(had - r.player.money, fare, "paid")
			eq(P.state(r), "done", "and nothing is left to pay")
			T.clean(w)
		end)
	end)
end
