local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi route animation starts when ReduceMotion is turned off", function()
	local w = T.newWorld()
	local r = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local f = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	f:SetSize(400, 200)
	f:SetPoint("CENTER")

	local plays, stops = 0, 0
	local origCreateFrame = r.env.CreateFrame
	r.env.CreateFrame = function(...)
		local frame = origCreateFrame(...)
		if type(frame) == "table" and type(frame.CreateAnimationGroup) == "function" then
			local origCAG = frame.CreateAnimationGroup
			frame.CreateAnimationGroup = function(self, ...)
				local ag = origCAG(self, ...)
				local origPlay, origStop = ag.Play, ag.Stop
				ag.Play = function(s, ...) plays = plays + 1; return origPlay(s, ...) end
				ag.Stop = function(s, ...) stops = stops + 1; return origStop(s, ...) end
				return ag
			end
		end
		return frame
	end

	local origTheme = r.W.Theme
	local reduce = true
	r.W.Theme = setmetatable({ ReduceMotion = function() return reduce end }, { __index = origTheme })

	local M = r.W.Map
	local h = M.RouteOnPanel(f, { 0.1, 0.5 }, { 0.9, 0.5 })
	r.env.CreateFrame = origCreateFrame
	ok(h and h.frame:IsShown(), "route is shown")
	eq(plays, 0, "does not play while ReduceMotion is on")

	reduce = false
	M.RouteOnPanel(f, { 0.1, 0.5 }, { 0.9, 0.5 })
	eq(plays, 1, "starts playing when ReduceMotion is turned off")

	local stopsBefore = stops
	reduce = true
	M.RouteOnPanel(f, { 0.1, 0.5 }, { 0.9, 0.5 })
	eq(stops, stopsBefore + 1, "stops playing when ReduceMotion is turned back on")

	r.W.Theme = origTheme
	T.clean(w)
end)
