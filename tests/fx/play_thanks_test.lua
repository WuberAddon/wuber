-- The card "Thanks for riding with Wuber" after a ride (2.6.5) is gone (3.0.0): nothing can play it any more, whatever the ride was and
-- however the effects are set. That nothing comes over the game after a whole ride is asked in fx/after_dark_test.
local T = ...
local test, eq = T.test, T.eq

-- the ride's end as FX hears it, with the effects set like this; answers how many words of thanks stand on the screen
local function thanks(ride, fx, still)
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	c.W.db.fx, c.W.db.reduceMotion = fx, still
	eq(c.W.FX.PlayThanks, nil, "there is no such card")
	ride.id, ride.state, ride.arrivedAt = "PT1", "done", 1
	c.W.ride = ride
	c.W.FX.OnRide(ride)
	w:advance(1)
	local n = #c:findText("Thanks for riding")
	w:advance(10)
	eq(#w.errors, 0, "no Lua error: " .. table.concat(w.errors, "; "))
	c.W.ride = nil
	T.clean(w)
	return n
end

test("PlayThanks is gone: nothing after a ride with the effects on or off", function()
	eq(thanks({ driver = "Anita Lift", price = 5000 }, "full", false), 0, "on")
	eq(thanks({ driver = "Anita Lift", price = 5000 }, "off", false), 0, "off")
end)

test("PlayThanks is gone: nothing after a ride at no charge or one without a price", function()
	eq(thanks({ driver = "Anita Lift", price = 0 }, "full", false), 0, "no charge")
	eq(thanks({ driver = "Anita Lift" }, "full", false), 0, "no price")
end)

test("PlayThanks is gone: nothing in Calm, with Reduce motion or without a driver", function()
	eq(thanks({ driver = "Anita Lift", price = 5000 }, "light", false), 0, "Calm")
	eq(thanks({ price = 5000 }, "full", true), 0, "Reduce motion, no driver")
end)
