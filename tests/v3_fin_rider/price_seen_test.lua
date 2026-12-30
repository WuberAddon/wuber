-- The pins of the map beside Ride home, and the rows of Explore, say a driver's fare, and a click opens that driver's page. When the fare
-- has changed since the rider saw it, the page says so first, and no quick second click asks at it: as from a row of the driver list
-- (UI.Rider.Cards, Acts.open; tests/v3_home/fare_seen_test.lua has the gold button and the Sorry page). Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local M = assert(loadfile(T.dir .. "/v3_explore/made_up.lua"))()
local SAID, HIGH = "Their price has just changed.", 99900

local function told(S) return table.concat(S.toasts, " / ") end
local function asks(S) return X.C.sent(S).asks end
local function start(S) X.C.mark(S) for i = #S.toasts, 1, -1 do S.toasts[i] = nil end end
local function price(S, copper) S.a.offer.price = copper S.W.drivers[S.akey].price = copper end
local function request(S, wait)
	S.w:advance(wait)
	local b = S.UI.SlotButtons().request or error("control: the page has its button", 0)
	S.r:clickAt(X.middle(b))
	S.w:advance(0.3)
	return asks(S)
end

-- the ways: open(S) -> the button that says the fare, with the mouse on it, and draw(): what redraws it
local WAYS = {}
WAYS["a pin of the map beside Ride home"] = function()
	local S = X.scene({ price = 10000 })
	local HM = S.W.Mod("UI.Rider.HomeMap")
	S.UI.Show("home")
	X.up(S)
	local m = HM.buildMapPanel(S.env.UIParent)
	m:SetPoint("TOPRIGHT", S.env.UIParent, "TOPRIGHT", -10, -10)
	local function draw()
		local d = S.W.drivers[S.akey]
		d.mapID, d.x, d.y = S.env.C_Map.GetBestMapForUnit("player"), 0.5, 0.5
		HM.updateMap(m, S.UI.Drivers())
	end
	draw()
	local pin
	for _, f in ipairs(S.r.widgets) do if H.state[f].otype == "Button" and f.dot and f.key == S.akey and H.visible(f) then pin = f end end
	ok(pin, "control: her pin is on the map")
	S.r:moveMouse(X.middle(pin))
	S.w:advance(1)
	return S, pin, draw
end
-- Explore with her in Ratchet -> the scene, and the row that opens her own page
local function explore(mine)
	local S = X.scene({ price = 10000 })
	M.spots(S.W, {})
	M.flights(S.W, 0)
	S.UI.Show("flightmap")
	X.up(S)
	local row
	for _, f in ipairs(S.r.widgets) do
		if H.state[f].otype == "Button" and type(f.wuberShown) == "table" and f:IsVisible() and mine(f, S) then row = row or f end
	end
	ok(row, "control: the row is on the page")
	local s = S.UI.state.screens.flightmap
	s.column.scroll:ScrollTo(math.max(0, math.min(s.column.scroll.max, s.view:GetTop() - row:GetTop() - 100)), true)
	S.w:advance(1)
	return S, row
end
WAYS["a flight path on Explore"] = function()
	local S, row = explore(function(f, S) return type(f.said) == "table" and f.said.key == S.akey end)
	return S, row, function() S.UI.Refresh(true) S.UI.RefreshNow() end
end

for name, way in pairs(WAYS) do
	for _, wait in ipairs({ 0.2, 0.45 }) do
		test("v3 fare seen: " .. name .. ": dearer than it said: the page says so, and Request asks nobody " .. wait .. " s later", function()
			local S, b = way()
			price(S, HIGH)
			start(S)
			S.r:clickOn(b)
			eq(S.UI.state.screen, "confirm", "her page opens")
			ok(told(S):find(SAID, 1, true), "and says why to read it: " .. told(S))
			eq(#request(S, wait), 0, "nobody is asked at a fare that was not read")
			local a = request(S, 1.5)
			ok(#a == 1 and a[1].price == HIGH, "control: read, and then asked at that fare")
			T.clean(S.w)
		end)
	end
	test("v3 fare seen: " .. name .. ": redrawn dearer just before the click: no quick second click asks", function()
		local S, b, draw = way()
		price(S, HIGH)
		draw()
		S.w:advance(0.1)
		start(S)
		S.r:clickOn(b)
		eq(#request(S, 0.2), 0)
		eq(#request(S, 1.5), 1, "control: read, and then asked")
		T.clean(S.w)
	end)
	test("v3 fare seen: " .. name .. ": unchanged: no word of it, and the first press on Request asks", function()
		local S, b, draw = way()
		draw()
		start(S)
		S.r:clickOn(b)
		eq(told(S), "")
		eq(S.UI.state.screen, "confirm")
		local a = request(S, 0.45)
		ok(#a == 1 and a[1].price == 10000, "asked at the fare that was said: " .. told(S))
		T.clean(S.w)
	end)
end

test("v3 fare seen: the card of a map pin says the new fare under a still mouse", function()
	local S, pin, draw = WAYS["a pin of the map beside Ride home"]()
	local W = S.W
	eq(W.Theme.TipOwner(), pin, "control: its card is up")
	price(S, HIGH)
	draw()
	local card, seen = nil, false
	for _, f in ipairs(S.r.widgets) do if f.owner == pin and f.lines then card = f end end
	for _, fs in ipairs(card and card.lines or {}) do seen = seen or (fs:IsShown() and (fs.words or ""):find("9g 99s", 1, true) ~= nil) end
	ok(seen, "the card's fare is the new one")
	T.clean(S.w)
end)
