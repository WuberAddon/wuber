local T = ...
local test, ok = T.test, T.ok

test("v292 pi FX.Living.Motion: onUpdate keeps sibling animation when onDone calls Stop", function()
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.fx = "full"
	W.db.particleIntensity = "medium"

	local M = W.FX.Motion
	local f1 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f1:SetSize(80, 30)
	f1:SetPoint("CENTER", 0, 0)
	f1:Show()

	local f2 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f2:SetSize(80, 30)
	f2:SetPoint("CENTER", 0, -40)
	f2:Show()

	local h1
	local h2Done = false
	h1 = M.SpringIn(f1, {
		duration = 0.05,
		onDone = function()
			if h1 then h1:Stop() end
		end,
	})
	local h2 = M.SpringIn(f2, {
		duration = 0.5,
		fromY = -20,
		onDone = function()
			h2Done = true
		end,
	})

	ok(h1 ~= nil and h2 ~= nil, "both SpringIn animations started")
	w:advance(1.0)
	ok(h2Done, "sibling animation still finishes after h1:Stop() runs inside h1.onDone")
	ok(not h2.active, "sibling animation is no longer stuck active")
	ok(f2.wuberSpring == nil, "sibling animation cleaned up wuberSpring")

	T.clean(w)
end)

test("v292 pi FX.Living.Motion: onUpdate deactivates handle shifted by onDone stopping an earlier handle", function()
	local w = T.newWorld({ frameStep = 1 / 60 })
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.db = W.db or {}
	W.db.reduceMotion = false
	W.db.fx = "full"
	W.db.particleIntensity = "medium"

	local M = W.FX.Motion
	local f1 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f1:SetSize(80, 30)
	f1:SetPoint("CENTER", 0, 0)
	f1:Show()

	local f2 = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f2:SetSize(80, 30)
	f2:SetPoint("CENTER", 0, -40)
	f2:Show()

	local h1 = M.SpringIn(f1, { duration = 0.5, fromY = -20 })
	local h2 = M.SpringIn(f2, {
		duration = 0.05,
		onDone = function()
			if h1 then h1:Stop() end
		end,
	})

	ok(h1 ~= nil and h2 ~= nil, "both SpringIn animations started")
	w:advance(0.2)
	ok(not h1.active, "earlier handle stopped by h2.onDone")
	ok(not h2.active, "h2 is deactivated even though stopping h1 shifted h2 to another activeList slot")

	T.clean(w)
end)
