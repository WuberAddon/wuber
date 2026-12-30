-- Fix round 2.4, group k: the booking card (Booking.lua) and the finding screen's pill (Ride.lua)
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

-- (3.0.0) a part of the page measures its words itself: more than one line of them
local function wraps(fs) return fs.wuberMeasure.height > fs.wuberPx * 2 end

-- (the words wrap as in the game)
local function inRealWords(fn) return function() dofile(T.dir .. "/v3_riderparts/realwords.lua")(T, fn) end end

test("fr.k: HUNT-139 the dial's grey line wraps (never cut) and the dial grows for it", inRealWords(function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Mod = r.W.Mod("UI.Rider.Booking")
	local dial = Mod.Dial(r.env.UIParent, 324, 88)
	dial:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 10, -10)
	local info = { timeSaved = 180, fare = 9000, flySecs = 600, wait = 120, rate = 1,
		line = "Summon is 3 min faster \194\183 worth about 12g 34s 56c of your time, which is a lot of money to you indeed" }
	dial:Set(info)
	ok(wraps(dial.line), "the long line wrapped")
	ok(dial.line:IsTruncated() ~= true, "and is not cut")
	-- (3.0.0) no fare for the flight known, so the line says more than the verdict and stays on the short card; the dial grows for it
	local grown = dial.extra
	ok(grown > 0, "the dial grew: " .. tostring(grown))
	local _, _, _, _, under = dial.line:GetPoint(1)
	ok(dial.line:IsShown() and -under + dial.line.wuberMeasure.height <= dial:GetHeight() + 0.5, "all its lines stand inside the dial: " .. -under .. " + " .. dial.line.wuberMeasure.height .. " vs " .. dial:GetHeight())
	local tall = dial:Fit(324)
	dial:SetSize(324, 88)
	dial:Set({ timeSaved = 180, fare = 9000, flySecs = 600, wait = 120, rate = 1, line = "Short line" })
	ok(not wraps(dial.line), "a short line stays one line")
	ok((dial.extra or 0) < grown, "less height for it")
	ok(tall - dial:Fit(324) >= dial.line.wuberPx, "and the long one had made the dial taller by a line")
	T.clean(w)
end))

test("fr.k: HUNT-143 the finding screen's Leave group button has a tooltip", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local Confirm = r.W.Mod("UI.Rider.Confirm")
	local Booking = r.W.Mod("UI.Rider.Booking")
	ok(Confirm and Booking, "modules")
	-- (3.0.0: looked at on the page itself, which gives its buttons their tips when it draws them)
	r.W.ride = { id = "frk", driver = "Mia Runner", driverKey = "mia runner", dest = "Undercity", price = 5000, state = "requesting", at = r.env.GetTime() }
	r.W.InGroup = function() return true end
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(3)
	local s = r.W.UI.state.screens.finding
	ok(s and T.H.visible(s.action), "control: the pill shows")
	local function say(b, what) local v = b.wuberTip and b.wuberTip[what] if type(v) == "function" then v = v(b) end return v end
	eq(say(s.action, "title"), "Leave group", "its tooltip's title")
	eq(say(s.action, "text"), "Leave your group so the driver can invite you.", "and its words")
	T.clean(w)
end)
