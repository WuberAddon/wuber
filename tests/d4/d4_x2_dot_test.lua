-- Design round 4, group X2: what stands at the top of the live ride page is clear of the header row. It was the rider's "you" dot on the
-- strip of map; 3.0.0 has no map on this page, and the portal stands there.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function look(state, extra)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	r.W.ride = { id = "d4x2", driver = "Mia Runner", driverKey = "mia runner", dest = "Rut",
		price = 5000, state = state, at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("found")
	w:advance(3)
	return w, r, r.W.UI.state.screens.found
end

-- never half under the header row: the portal, whole, under Back and the route
local function whole(s, what)
	ok(H.visible(s.portal), what .. ": the portal shows")
	ok(s.map == nil and s.hero == nil, what .. ": no strip of map and no dot behind it")
	for name, part in pairs({ Back = s.back, ["the route"] = s.route, Share = s.share }) do
		if H.visible(part) then ok(s.portal:GetTop() <= part:GetBottom() + 0.01, what .. ": the portal is not partly under " .. name) end
	end
end

test("d4 x2: pay look: the portal shows, whole and under the header row", function()
	local w, r, s = look("arrived")
	ok(s.data.pay ~= nil, "the pay look")
	whole(s, "arrived")
	T.clean(w)
end)

test("d4 x2: the portal is never partly under the header row in any live state", function()
	for _, st in ipairs({ "arrived", "paying", "portal", "summoning", "invited", "accepted" }) do
		local w, r, s = look(st)
		whole(s, st)
		T.clean(w)
	end
end)

test("d4 x2: nor when the page is scrolled: it goes under the header's edge and is cut there, words and all", function()
	for _, st in ipairs({ "portal", "arrived" }) do
		local w, r, s = look(st)
		local scroll = s.column.scroll
		ok(scroll:DoesClipChildren(), st .. ": the page is cut at its edge")
		ok(scroll:GetTop() <= s.back:GetTop(), st .. ": which starts under the top of the header row")
		local low = math.min(s.back:GetBottom(), H.visible(s.route) and s.route:GetBottom() or 1e9)
		ok(scroll:GetTop() <= low + 8.01, st .. ": and under its words")
		T.clean(w)
	end
end)
