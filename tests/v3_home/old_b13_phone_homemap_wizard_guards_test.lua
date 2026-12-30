-- Cases taken out of tests/mutation/b13_phone_homemap_wizard_guards_test.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/UI/Rider/HomeMap.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/HomeMap.lua:418 (if cond negated: m.ride shows queue position before summoning)
-- guards Wuber/UI/Rider/HomeMap.lua:419 (swap and->or: m.ride says 'You're next' at position 1 and ordinal at 2+)
-- guards Wuber/UI/Rider/HomeMap.lua:421 (drop statement: m.ride shows 'Your ride' when summoning)
-- guards Wuber/UI/Rider/HomeMap.lua:431 (drop statement: m.net chip shows when network is offline)
-- (3.0.0) the way back to the ride is a button of the page, over the list, and the map stands only in the wide window
test("mutation b13 phone HomeMap ride banner shows queue position and net chip reflects offline state", function()
	local w = T.newWorld()
	local r = T.rider(w)
	r.wide = true
	T.settle(w)
	r.W.SetAdvanced(true) -- (Simple mode and the first tour are always narrow)
	r.W.db.coach, r.W.db.tipsOn = true, false
	local W = r.W
	local UI = W.UI

	W.ride = { id = "hm1", state = "accepted", position = 1, driver = "Anita Lift", driverKey = "anita lift", dest = "Stormwind", price = 50000, at = r.env.GetTime() }
	UI.Toggle(true)
	w:advance(2)
	UI.state.peek = "hm1"
	UI.Show("home")
	w:advance(1)
	local s = UI.state.screens.home
	local function says(words, at)
		UI.Refresh(true)
		w:advance(1)
		ok(s.parts.way:IsVisible() and has(s.parts.way.label:GetText(), words), at .. ": " .. tostring(s.parts.way.label:GetText()))
	end
	says("You're next", "pos 1 shows You're next")
	W.ride.position = 2
	says("You're 2nd in line", "pos 2 shows 2nd in line")
	W.ride.state = "summoning"
	says("Your ride", "summoning shows Your ride")

	W.Mod("UI.Rider.WorldMap").Show("here")
	w:advance(1)
	local m = s.map
	ok(m and m:IsVisible(), "the wide window has the map")
	local origOnNet, origCant = W.OnNetwork, W.net.cantSend
	W.OnNetwork, W.net.cantSend = function() return false end, true -- (2.6.5: offline = out of the channel and can't whisper)
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(m.net:IsShown(), "offline shows the Can't send chip")
	W.OnNetwork, W.net.cantSend = origOnNet, origCant
	T.clean(w)
end)

-- guards Wuber/UI/Rider/HomeMap.lua:236 (cmp ==->~=: clicking ownPin switches to Drive tab)
-- guards Wuber/UI/Rider/HomeMap.lua:239 (drop statement: ownPin saved on m.ownPin)
test("mutation b13 phone HomeMap ownPin appears for active driver beacon and click opens Drive tab", function()
	local w = T.newWorld()
	local d = T.driver(w)
	d.wide = true -- (3.0.0: the map stands in the wide window)
	T.settle(w)
	d.W.SetAdvanced(true) -- (Simple mode and the first tour are always narrow)
	d.W.db.coach, d.W.db.tipsOn = true, false
	local W = d.W
	local UI = W.UI

	local origBeacon = W.DriverBeacon
	W.DriverBeacon = function()
		return {
			dest = "Stormwind", mapID = d.mapID or 1453, x = 0.5, y = 0.5,
			price = 50000, service = "ride", state = "open", team = "solo", seats = 1,
		}
	end
	UI.Toggle(true)
	w:advance(2)
	UI.SelectTab("Ride")
	UI.Show("home")
	w:advance(2)
	W.Mod("UI.Rider.WorldMap").Show("here")
	w:advance(1)
	local m = UI.state.screens.home.map
	ok(m.ownPin and m.ownPin:IsShown(), "ownPin shown when DriverBeacon is on current map")

	d:clickOn(m.ownPin)
	eq(UI.state.tab, "Drive", "clicking ownPin switches to Drive tab")

	W.DriverBeacon = origBeacon
	T.clean(w)
end)

-- guards Wuber/UI/Rider/HomeMap.lua:396 (drop statement: RouteOnMap clears route when no dest)
-- guards Wuber/UI/Rider/HomeMap.lua:398 (cmp ~=->==: RouteOnMap sets m.routed to false when cleared)
-- guards Wuber/UI/Rider/HomeMap.lua:406 (drop statement: RouteOnMap hides destPin when no route)
-- guards Wuber/UI/Rider/HomeMap.lua:437 (drop statement: updateMap hides hero when map art exists)
-- guards Wuber/UI/Rider/HomeMap.lua:521 (drop statement: updateMap hides canvas when map art is nil)
test("mutation b13 phone HomeMap RouteOnMap clears route/destPin and updateMap toggles hero vs canvas", function()
	local w = T.newWorld()
	local r = T.rider(w)
	r.wide = true
	T.settle(w)
	r.W.SetAdvanced(true) -- (Simple mode and the first tour are always narrow)
	r.W.db.coach, r.W.db.tipsOn = true, false
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(2)
	local m = UI.state.screens.home.map
	ok(not m.hero:IsShown(), "hero hidden when map art exists")
	ok(m.canvas:IsShown(), "canvas shown when map art exists")

	local cleared = false
	local origRoute = W.Map.RouteOnPanel
	W.Map.RouteOnPanel = function(_, from)
		if not from then cleared = true end
		return from and { ok = true } or nil
	end
	m.destPin = r.env.CreateFrame("Frame", nil, m)
	m.destPin:Show()
	m.routed = true
	m.route = { ok = true }
	m.routeDest = nil
	UI.RouteOnMap(m, r.mapID or 1453, 0.5, 0.5, 0, 0, 360, 400)
	ok(cleared, "RouteOnMap calls RouteOnPanel(m, nil, nil) when no route")
	eq(m.routed, false, "m.routed cleared to false")
	ok(not m.destPin:IsShown(), "destPin hidden when no route")

	local origGetLayers = r.env.C_Map and r.env.C_Map.GetMapArtLayers
	if r.env.C_Map then r.env.C_Map.GetMapArtLayers = function() return nil end end
	m.artFor, m.art = nil, nil
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(not m.canvas:IsShown(), "canvas hidden when map art is nil")
	ok(m.hero:IsShown(), "hero shown when map art is nil")

	if r.env.C_Map then r.env.C_Map.GetMapArtLayers = origGetLayers end
	W.Map.RouteOnPanel = origRoute
	T.clean(w)
end)
