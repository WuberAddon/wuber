local T = ...
local test, eq = T.test, T.eq

test("v292 pi failed rating does not stick chosen stars", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Done = c.W.Mod("UI.Rider.Done")
	local body = c.env.CreateFrame("Frame")
	local s = Done.buildDone(body)

	local oldRate = c.W.Rate
	c.W.Rate = function() return false end

	s.enter()
	local st = s.stars[4]
	st:GetScript("OnClick")(st) -- direct-click: detached frame built directly by Done.buildDone

	eq(s.rated, false, "rating did not succeed")
	eq(s.stars.chosen, nil, "chosen stars should stay unset when W.Rate returns false")
	eq(s.stars[1].fill:IsShown(), false, "stars should not stay filled when W.Rate returns false")

	c.W.Rate = oldRate
	T.clean(w)
end)
