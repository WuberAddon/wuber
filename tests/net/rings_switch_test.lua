-- Tests of the rings switch (the switch itself; the hook guard and the off = unchanged proof follow).
local T = ...
local test, eq = T.test, T.eq

test("rings switch: W.RINGS_ON is a boolean and false by default", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	eq(type(c.W.RINGS_ON), "boolean", "the switch is a boolean")
	eq(c.W.RINGS_ON, false, "the switch is off by default")
	T.clean(w)
end)
