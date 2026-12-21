local T = ...
local test, ok, eq = T.test, T.ok, T.eq

-- (2.9.5, a player's report) Ctrl-click on the world map is the game's own "place a pin" shortcut. Wuber used to open on the
-- place under the cursor; now it leaves the map's clicks alone, and only its own Ride here button books from the map.
test("r47 d3: Ctrl-click on Gadgetzan on the Kalimdor map (a pin) books nothing and Wuber stays shut", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local M = r.W.Map
	local wm = r.env.WorldMapFrame
	wm:SetMapID(1414) wm:Show() w:advance(1)
	r.mouseOver = wm.ScrollContainer -- the cursor is over the map
	local spot
	for ix = 0, 100 do
		for iy = 0, 100 do
			r.mapCursorX, r.mapCursorY = ix / 100, iy / 100
			local p = M.PlaceUnderCursor(false)
			if p and p.name == "Gadgetzan" then spot = { ix / 100, iy / 100 } break end
		end
		if spot then break end
	end
	ok(spot, "control: Gadgetzan can be pointed at on the continent map")
	r.mapCursorX, r.mapCursorY = spot[1], spot[2]
	local booked
	M.BookPlace = function(place) booked = place and place.name or "(nothing)" return true end
	local sc = wm.ScrollContainer
	r.mods.ctrl = true
	for _, script in ipairs({ "OnMouseDown", "OnMouseUp" }) do
		local fn = sc:GetScript(script)
		if fn then fn(sc, "LeftButton") end
	end
	r:fire("GLOBAL_MOUSE_DOWN", "LeftButton") r:fire("GLOBAL_MOUSE_UP", "LeftButton")
	r.mods.ctrl = false
	w:advance(1)
	eq(booked, nil, "a Ctrl-click books nothing")
	local f = r.env.WuberFrame
	ok(not (f and f:IsShown()), "Wuber stays shut")
	T.clean(w)
end)
