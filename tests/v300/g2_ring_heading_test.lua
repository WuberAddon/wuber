-- 3.0.0: another addon's next stop with a number missing for a moment is no stop just now; the reader goes on and has it again after.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq = T.test, T.eq

test("v300 heading: a next stop whose place is missing for a moment comes back", function()
	for _, missing in ipairs({ "map", "x", "y" }) do
		local w = T.newWorld()
		local r = T.rider(w)
		T.settle(w)
		r.env.C_AddOns.IsAddOnLoaded = function(name) local y = name == "Wuber" or name == "ShortestPathForever" return y, y end
		local gone, left = true, 0
		r.env.ShortestPathForever = { API = { version = 2,
			Journey = function()
				local goal = { map = 1446, x = 0.515, y = 0.285 }
				if gone then goal[missing] = nil end
				return { guided = true, secondsLeft = 600, goal = goal }
			end,
			Subscribe = function() return function() left = left + 1 end end } }
		r.W.Heading.OnChange(function() end)
		eq(#r.W.Heading.Targets(), 0, "no " .. missing .. ": no stop")
		eq(left, 0, "still listening")
		gone = false
		w:advance(15)
		eq(#r.W.Heading.Targets(), 1, "the stop is back")
		T.clean(w)
	end
end)
