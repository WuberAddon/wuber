local T = ...
local test, eq = T.test, T.eq

test("FlightQuote: returns nil when no ride is active", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local cost, exact = c.W.UI.FlightQuote(nil)
	eq(cost, nil, "nil ride view returns nil cost")
	eq(exact, nil, "nil ride view returns nil exact flag")
	T.clean(w)
end)

test("FlightQuote: rounds positive exact flightCost from ride raw data", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local cost, exact = c.W.UI.FlightQuote({
		id = "ride-1",
		state = "ingroup",
		raw = { flightCost = 1234.6, flightExact = true },
	})
	eq(cost, 1235, "exact flightCost is rounded to nearest integer")
	eq(exact, true, "exact flag is true")
	T.clean(w)
end)

test("FlightQuote: rejects non-exact or non-positive flightCost", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local cost1 = c.W.UI.FlightQuote({
		id = "ride-2",
		state = "ingroup",
		raw = { flightCost = 500, flightExact = false },
	})
	eq(cost1, nil, "non-exact flightCost returns nil")

	local cost2 = c.W.UI.FlightQuote({
		id = "ride-3",
		state = "ingroup",
		raw = { flightCost = 0, flightExact = true },
	})
	eq(cost2, nil, "zero flightCost with no destination returns nil")

	local cost3 = c.W.UI.FlightQuote({
		id = "ride-4",
		state = "ingroup",
		raw = { flightCost = -50, flightExact = true },
	})
	eq(cost3, nil, "negative flightCost with no destination returns nil")
	T.clean(w)
end)
