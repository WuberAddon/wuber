-- 3.0.0: this tree's driver and a rider with main's Wuber (tests/lib/twin.lua): a ride with nothing to pay hears each step, and the rest of a
-- fare paid in part before is no reason to turn the ride down.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function scene(guild, go)
	X.withOld(function()
		local w = X.world({ [P.DRIVER] = "new", [P.RIDER] = "old" }, { version = "own" })
		local d, r = P.driver(w), P.rider(w)
		if guild then w:setGuild(d.player.name, "Night Owls") w:setGuild(r.player.name, "Night Owls") end
		T.settle(w)
		if guild then d.W.Drive.SetOpt("guildHouse", true) end
		P.open(w, d)
		P.knows(w, r, P.DRIVER)
		go(w, d, r)
		T.clean(w)
	end)
end

test("v300 mends mixed: a guild ride: main's rider reads both casts, with nothing to pay", function()
	scene(true, function(w, d, r)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		for i = 1, 2 do
			P.cast(w, d, P.RIDER)
			w:advance(12)
			eq(P.state(r), "summoning", "cast " .. i)
			w:cancelRitual(P.DRIVER)
			w:advance(12)
			eq(P.state(r), "ingroup", "broke off " .. i)
		end
		eq(r.W.ride.gifted, true, "a gift") eq(r.W.ride.price, 0, "nothing to pay")
	end)
end)

test("v300 mends mixed: 20s of 1g left: main's rider takes the ride", function()
	scene(false, function(w, d, r)
		d.W.Drive.EarlyPaid = function() return 8000 end -- stub: 80s given for a ride that never came
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(2)
		eq(P.rowState(d, P.RIDER), "joined", "on the driver's list")
		eq(r.W.ride.price, r.W.MIN_PRICE, "asks for the lowest fare it knows, as before")
	end)
end)
