local T = ...
local test, eq = T.test, T.eq

test("pitrickle ShowService does not replace role word inside its own alias", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(1)
	c.W.db.streamHide = true
	local got = c.W.ShowService("Driver Smith's Rides", "Driver Smith", "driver")
	eq(got, "Driver 1's Rides", "alias 'Driver 1' is not matched again by W.Short('Driver Smith')")
	T.clean(w)
end)
