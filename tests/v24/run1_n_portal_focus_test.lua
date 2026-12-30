-- Run 1, item 10 (updated E1-03, 3.0.0): on the live ride page only the portal moves. There is no strip of map on it any more, and so no
-- "you" dot that pulses under the header; Home's map keeps its own.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- the alpha a frame is drawn with: its own times each parent's
local function drawn(f)
	local a = 1
	while f do
		a = a * (f:GetAlpha() or 1)
		f = f:GetParent()
	end
	return a
end

-- (3.0.0) the zone map stands beside the drivers in the wide window: no strip over them any more
local function widen(w, r)
	r.wide = true
	r.W.UI.Fold.Apply()
	if not r.W.UI.Fold.IsUnfolded() then r.W.UI.Fold.Toggle() end
	w:advance(1)
	r.W.Mod("UI.Rider.WorldMap").Show("here")
	w:advance(1)
	r.W.UI.RefreshNow()
	w:advance(0.5)
	return r.W.UI.state.screens.home.map
end

local function portalRide(w, r)
	r.W.ride = { id = "r1n", driver = "Mia Runner", driverKey = "mia runner", dest = "Rut",
		price = 5000, state = "portal", at = r.env.GetTime(), payee = "Mia Runner", payto = "Mia", service = "Mia's Rides" }
	r.W.Fire("RIDE")
	r.W.UI.Toggle(true)
	w:advance(2)
	r.W.UI.Show("found")
	w:advance(3)
	return r.W.UI.state.screens.found
end

-- every map and every pulsing dot that is drawn now
local function mapsAndPulses(r)
	local n = 0
	for _, f in ipairs(r.widgets) do
		if (f.pulse and f.pulse.running or f.routeDest ~= nil and f.canvas) and T.H.visible(f) and drawn(f) > 0.05 then n = n + 1 end
	end
	return n
end

test("run1 n: portal up: the portal shows, and nothing on the page pulses beside it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local s = portalRide(w, r)
	ok(T.H.visible(s.portal), "the portal is up")
	eq(mapsAndPulses(r), 0, "no map, no pulse")
	T.clean(w)
end)

test("run1 n: the page keeps its portal when the summon is over", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local s = portalRide(w, r)
	r.W.ride.state = "arrived"
	r.W.Fire("RIDE")
	w:advance(3)
	ok(T.H.visible(s.portal), "landed: the portal is still the page's picture")
	eq(mapsAndPulses(r), 0, "and no map comes back")
	T.clean(w)
end)

test("e1-03: the live ride page has no pulsing dot while Home map keeps it", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local s = portalRide(w, r)
	ok(T.H.visible(s.portal), "setup: the portal is up on live ride page")
	eq(mapsAndPulses(r), 0, "no dot, no pulse on live ride page")
	r.W.UI.Show("home")
	w:advance(1)
	widen(w, r)
	local home = r.W.UI.state.screens.home
	ok(home and home.map and home.map.me, "home screen has map and m.me")
	ok(home.map.me:IsShown() and drawn(home.map.me) > 0.9, "m.me is shown on Home map")
	ok(home.map.me.pulse.running, "m.me pulse is running on Home map")
	T.clean(w)
end)
