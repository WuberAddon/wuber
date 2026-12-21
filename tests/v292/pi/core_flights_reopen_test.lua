local T = ...
local test, eq = T.test, T.eq

test("v292 pi Core.Flights: reopening flight map within 1s after close still fires FLIGHTS", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(2)

	local opens = 0
	c.W.Listen("FLIGHTS", function() opens = opens + 1 end)

	-- TAXIMAP_CLOSED resets FlightMapShownAt so a quick reopen still fires FLIGHTS.
	c.W.FlightMapShownAt = c.env.GetTime()
	c:fire("TAXIMAP_CLOSED")
	eq(c.W.FlightMapShownAt, 0, "TAXIMAP_CLOSED clears FlightMapShownAt")

	w:advance(0.5)
	c:fire("TAXIMAP_OPENED")
	eq(opens, 1, "TAXIMAP_OPENED after TAXIMAP_CLOSED runs mapOpened even within 1s")

	-- TaxiFrame OnHide also resets FlightMapShownAt.
	local taxi = c.env.CreateFrame("Frame", "TaxiFrame", c.env.UIParent)
	c:fire("PLAYER_ENTERING_WORLD")
	taxi:Show()
	w:advance(0.1)
	c.W.FlightMapShownAt = c.env.GetTime()
	taxi:Hide()
	eq(c.W.FlightMapShownAt, 0, "TaxiFrame OnHide clears FlightMapShownAt")

	w:advance(0.5)
	c:fire("TAXIMAP_OPENED")
	eq(opens, 2, "TAXIMAP_OPENED after OnHide runs mapOpened even within 1s")

	T.clean(w)
end)
