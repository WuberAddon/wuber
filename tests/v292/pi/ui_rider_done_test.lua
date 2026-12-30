local T = ...
local test, eq = T.test, T.eq

test("v292 pi the page after a ride has no stars, and rates nothing when it opens (3.0.0)", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Done = c.W.Mod("UI.Rider.Done")
	local body = c.env.CreateFrame("Frame")
	local s = Done.buildDone(body)

	local oldRate = c.W.Rate
	local asked = 0
	c.W.Rate = function() asked = asked + 1 return false end

	s.enter()
	w:advance(5)

	eq(s.stars, nil, "no stars to press")
	eq(asked, 0, "and no rating by itself")

	c.W.Rate = oldRate
	T.clean(w)
end)
