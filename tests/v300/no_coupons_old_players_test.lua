-- 3.0.0: coupons and rainchecks are gone (a gift ride does it), and players on 2.9 still have theirs. The last 2.9 and this tree in one
-- game (tests/lib/twin.lua), each as it was built: what an old window asks, gives or tells about them is not read, the ride has the
-- driver's fare, the rider is told that fare as anybody is, and nobody is shown as owing or blocked because of it.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local test, ok, eq = T.test, T.ok, T.eq
local ID, DAY = "rcmix001", 86400

local function world(sides, script)
	X.withOld(function()
		local w = X.world(sides, { version = "own" })
		script(w)
		T.clean(w)
	end)
end

-- an active raincheck of 1g from this driver in an old rider's saved data
local function holds(r, driver)
	local t = r.env.time()
	r.W.db.rainchecks = { [ID] = { driverKey = P.key(driver), driver = driver, service = driver .. "'s Summons", cover = 10000, expires = t + 6 * DAY,
		state = "active", rideId = "OLDRID", at = t - DAY } }
end
local function clean(c, name)
	local DR, k = c.W.Drive, P.key(name)
	eq(DR.BlockEntry(k), nil, c.player.name .. ": not blocked")
	eq(DR.owing[k], nil, c.player.name .. ": owes nothing")
	eq(DR.leftUnpaid[k], nil, c.player.name .. ": did not leave without paying")
end

test("v300 no coupons: a rider on 2.9 books with a raincheck: the usual fare, told as to anybody, paid, never blocked", function()
	world({ [P.DRIVER] = "new", [P.RIDER] = "old" }, function(w)
		local d, r = P.driver(w), P.rider(w)
		holds(r, P.DRIVER)
		T.settle(w)
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		local id = r.W.ride.id
		eq(r.W.ride.voucher, ID, "control: their Wuber named it")
		local asked = T.fields(X.sent(w, P.RIDER, "WUBER", "R")[1])
		eq(asked[9], ID, "control: in field 7 of the request")
		P.reach(w, r, "ingroup")
		local yes = X.sent(w, P.DRIVER, "WUBER", "A")
		eq(#yes, 1, "one yes")
		local f = T.fields(yes[1])
		eq(f[3] .. " " .. f[4], id .. " 10000", "it says the fare")
		eq(f[6] or "", "", "and nothing about the raincheck")
		eq(r.W.ride.price, 10000, "their window: the fare")
		ok(not r.W.ride.voucherTaken, "their window: the raincheck is not taken")
		eq(d.W.Drive.Due(P.row(d, P.RIDER)), 10000, "the driver's window: the fare")
		P.finish(w, d, r, 10000)
		eq(P.state(r), "done", "the ride is over")
		eq(r.W.db.rainchecks[ID].state, "active", "and their raincheck is as it was")
		w:leave(P.RIDER)
		P.idle(w, 60)
		clean(d, P.RIDER)
		eq(d.W.Drive.Stats().copper, 10000, "1g in the books")
	end)
end)

test("v300 no coupons: a rider on 2.9 asks for a raincheck after a paid ride that failed: nothing happens, and the next ride works", function()
	world({ [P.DRIVER] = "new", [P.RIDER] = "old" }, function(w)
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		local id = r.W.ride.id
		w:move(P.RIDER, P.SPOT)
		w:advance(1)
		w:move(P.RIDER, "Orgrimmar")
		r.W.CancelRide()
		w:leave(P.RIDER)
		w:advance(5)
		local toasts = #T.msgs(w, "V", P.DRIVER)
		for _, words in ipairs({ { "ask", id }, { "ok", ID }, { "no", ID }, { "void", ID, "used" }, { "give", id, ID, "99999999", "10000", "X" } }) do
			r.W.SendTo(P.DRIVER, "V", unpack(words))
			w:advance(2)
		end
		eq(#X.sent(w, P.RIDER, "WUBER", "V") >= 5, true, "control: all five words were sent")
		eq(#T.msgs(w, "V", P.DRIVER), toasts, "no answer")
		eq(#d:findText("raincheck", false, true), 0, "and nothing on the driver's screen")
		clean(d, P.RIDER)
		P.over(w, d, r)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.finish(w, d, r, 10000)
		eq(P.state(r), "done", "the next ride")
	end)
end)

test("v300 no coupons: a driver on 2.9 gives this tree's rider a raincheck: no card, nothing kept, the next ride has its fare", function()
	local TOWN = "Gus Helper" -- (a crew member where the rider is takes the fare, and then the summon never comes)
	world({ [P.DRIVER] = "old", [TOWN] = "old", [P.CLICK1] = "old", [P.CLICK2] = "old", [P.RIDER] = "new" }, function(w)
		local crew = P.crew(w, { P.DRIVER }, { P.CLICK1, P.CLICK2, TOWN })
		local d, r = crew[1], P.rider(w)
		d.clickers = { P.CLICK1, P.CLICK2 }
		d.W.Drive.SetBookOwn(P.key(TOWN), true)
		w:move(TOWN, "Orgrimmar")
		T.settle(w)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(3)
		local id = r.W.ride.id
		P.pay(w, crew[4], r, 10000, true)
		eq(r.player.money, 490000, "control: paid")
		ok(r.W.CancelRide(), "the rider gives up")
		w:leave(P.RIDER)
		w:advance(5)
		ok(d.W.Drive.GiveRaincheck(id), "control: their Wuber gives one")
		w:advance(5)
		eq(#X.sent(w, P.DRIVER, "WUBER", "V"), 1, "control: it was sent")
		eq(#r:findText("raincheck", false, true), 0, "nothing on the rider's screen")
		eq(r.W.db.rainchecks, nil, "nothing kept")
		P.over(w, d, r)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		eq(T.fields(X.sent(w, P.RIDER, "WUBER", "R")[2])[9] or "", "", "the request names none")
		P.finish(w, d, r, 10000)
		eq(P.state(r), "done", "the ride is over")
		eq(r.player.money, 480000, "with its fare")
	end)
end)

-- a 2.9 driver's coupon is a yes that says 0: that is what the driver asks for, so it is what the rider is told
test("v300 no coupons: a driver on 2.9 with a coupon for this tree's rider says 0 in the yes, and nobody asks the rider for gold", function()
	world({ [P.DRIVER] = "old", [P.RIDER] = "new" }, function(w)
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		P.open(w, d)
		ok(d.W.Drive.IssueCoupon(P.RIDER), "the coupon")
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.finish(w, d, r)
		eq(r.W.ride.price, 0, "nothing to pay")
		w:advance(20)
		eq(P.state(r), "done", "the ride ends by itself")
		eq(r.player.money, 500000, "nothing paid")
	end)
end)

-- a crew with one window of each: the old one tells of a coupon (ST flag v) and of its rainchecks (IOU)
for _, by in ipairs({ 1, 2 }) do
	test("v300 no coupons: a crew led by 2.9 whose captain covers a chat rider with a coupon, " .. (by == 1 and "the captain" or "this tree's Warlock") .. " summons: free in both windows, nobody blocked", function()
		world({ [P.DRIVER] = "old", [P.SECOND] = "new", [P.CLICK1] = "new", [P.CLICK2] = "old" }, function(w)
			local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })
			local cap, lock = cs[1], cs[2]
			ok(cap.W.Drive.IssueCoupon(P.RIDER2), "the coupon")
			w:addBot(P.RIDER2, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
			w:botWhisper(P.RIDER2, cap, "summon to ratchet pls")
			P.wait(w, 40, "they join", function() return P.rowState(cap, P.RIDER2) == "joined" and P.rowState(lock, P.RIDER2) == "joined" end)
			w:advance(3)
			P.cast(w, cs[by], P.RIDER2)
			P.portal(w, cs[3], cs[4])
			P.wait(w, 40, "they land", function() return w:player(P.RIDER2).zone ~= "Orgrimmar" end)
			w:advance(15) -- (2.9 tells its crew that nothing is left to pay when it has seen them land)
			for _, c in ipairs({ cap, lock }) do
				local s = P.rowState(c, P.RIDER2)
				ok(s == nil or s == "paid" or s == "done", c.player.name .. " (" .. c.side .. "): nothing is left to pay: " .. tostring(s))
			end
			w:leave(P.RIDER2)
			P.idle(w, 60)
			for _, c in ipairs({ cap, lock }) do clean(c, P.RIDER2) end
		end)
	end)
end

test("v300 no coupons: a crew window on 2.9 tells of its rainchecks: this tree's window keeps none, and the fare is due in it", function()
	world({ [P.DRIVER] = "new", [P.SECOND] = "old", [P.CLICK1] = "new", [P.CLICK2] = "old", [P.RIDER] = "old" }, function(w)
		local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 }, { extra = { caster = "-" } })
		local cap, lock = cs[1], cs[2]
		local r = P.rider(w)
		holds(r, P.DRIVER)
		T.settle(w)
		local t = lock.env.time()
		for _, op in ipairs({ "i", "a", "u", "v" }) do
			lock.W.Drive.Send("IOU", op, ID, P.key(P.RIDER), 10000, ("%d"):format(t + 5 * DAY), "OLDRID")
			w:advance(1)
		end
		eq(#X.sent(w, P.SECOND, "WUBERT", "IOU"), 4, "control: told")
		eq(cap.W.db.drive.iou, nil, "nothing kept")
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(3)
		for _, c in ipairs({ cap, lock }) do eq(c.W.Drive.Due(P.row(c, P.RIDER)), 10000, c.player.name .. " (" .. c.side .. "): the fare") end
		for _, e in ipairs(X.sent(w, P.DRIVER, "WUBERT", "ST")) do
			local f = T.fields(e)
			ok(not (f[7] or ""):find("v", 1, true), "no state says covered: " .. table.concat(f, "~"))
			ok(#f <= 11, "nor names a raincheck: " .. table.concat(f, "~"))
		end
		P.cast(w, lock, P.RIDER)
		P.portal(w, cs[3], cs[4])
		P.takeSummon(w, r)
		P.pay(w, lock, r, 10000)
		eq(P.state(r), "done", "paid to the Warlock on 2.9")
		w:leave(P.RIDER)
		P.idle(w, 60)
		for _, c in ipairs({ cap, lock }) do clean(c, P.RIDER) end
	end)
end)
