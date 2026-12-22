-- The second summon costs what the first did. A rider whose ride fell off asks again while the driver's row still says "summoning"
-- (Wuber/Drive/Net.lua, resummon): the new ride must carry the driver's price on both sides, not nothing and not the least fare.
-- The price is 2g here on purpose: at the 50s minimum a lost price looks right.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER, PRICE = T.ANITA, "Whoopsy Daisy", 20000

-- live: the driver's ritual is running as the rider asks again; else the driver's window never saw it end
local function again(live)
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	for _, name in ipairs({ "Hayley Clicks", "Farra Clicks" }) do w:addBot(name, { spot = "Orgrimmar" }) end
	T.settle(w)
	T.goOnline(d, { price = PRICE })
	local DR = d.W.Drive
	local function book()
		ok(r.W.RequestRide("anita lift"), "the rider asks")
		w:advance(1)
		T.take(d)
		w:advance(5)
	end
	w:group({ ANITA, "Hayley Clicks", "Farra Clicks" })
	book()
	local c = DR.Find(RIDER)
	eq(c and c.state, "joined", "the rider is in the group")
	local first = r.W.ride
	eq(first.price, PRICE, "the first ride: the rider's side")
	eq(DR.Due(c), PRICE, "the first ride: the driver's side")
	if live then
		d:setTarget(w:player(RIDER))
		w:cast(d, w.ritualName)
		w:advance(1)
	else
		DR.Do("CAST", c.name)
		w:advance(2)
	end
	eq(c.state, "summoning")
	r.W.ride = nil -- (the rider's window lost the ride)
	book()
	local second = r.W.ride
	ok(second and second.id ~= first.id, "a new ride")
	eq(c.wuberRide, second.id, "the same row serves it")
	eq(second.price, PRICE, "the second ride: what the rider is told to pay")
	eq(DR.Due(c), PRICE, "the second ride: what the driver waits for")
	T.clean(w)
end

test("gaps 300: a rider who asks again while the row still says summoning is booked at the same price", function() again(false) end)
test("gaps 300: a rider who asks again during the driver's ritual is booked at the same price", function() again(true) end)
