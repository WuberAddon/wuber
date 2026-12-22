-- tests/v3_foundation/kit_places_test.lua: UI.RiderPlaces (UI/Kit.lua), the one answer to "which places is the rider looking at".
-- Ring discovery asks it, so it must say exactly what is on screen, never build anything and never go quiet when a page moved.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a rider with one driver open to Ratchet; the window is not opened yet
local function rider()
	local w = T.newWorld()
	local d = T.driver(w, "Mia Runner", { spot = "Ratchet", netOnly = true })
	T.goOnline(d, { price = 5000 })
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	T.settle(w)
	return w, c, c.W.UI
end

local function whereTo(w, c, UI)
	c.W.SetAdvanced(false)
	UI.Show("home")
	if UI.state.splashing then UI.EndSplash() end
	UI.RefreshNow()
	w:advance(2)
	ok(#c:findText("^Where to%?$") > 0, "control: Where to? is on screen")
end

test("v3 kit places: before the window is ever opened there is an answer, with nothing in it, and asking builds nothing", function()
	local w, c, UI = rider()
	local p = UI.RiderPlaces()
	eq(type(p), "table", "always a table")
	eq(p.picked, nil, "no place picked") eq(p.tiles, nil, "no tiles") eq(p.open, nil, "no count")
	ok(not UI.state.winBuilt, "the window was not built for the question")
	ok(not (UI.state.screens and rawget(UI.state.screens, "home")), "nor the page")
	T.clean(w)
end)

test("v3 kit places: Where to? gives its tiles and the drivers it counted, and a chosen tile is not a picked place", function()
	local w, c, UI = rider()
	whereTo(w, c, UI)
	local p = UI.RiderPlaces()
	eq(p.picked, nil, "all places at once: nothing picked")
	eq(p.open, 1, "one open driver counted")
	ok(type(p.tiles) == "table" and #p.tiles >= 1 and #p.tiles <= 3, "one to three tiles")
	local served = {}
	for _, tile in ipairs(p.tiles) do
		eq(type(tile.place), "string", "a tile names its place")
		served[tile.place] = tile.served
	end
	eq(served.Ratchet, true, "Ratchet has a driver")
	for place, yes in pairs(served) do if place ~= "Ratchet" then eq(yes, false, place .. " has none") end end
	T.clean(w)
end)

test("v3 kit places: no tiles while the list, a search, Advanced or another tab is up, or the window is closed", function()
	local w, c, UI = rider()
	whereTo(w, c, UI)
	local ui = UI.state
	ui.homeList = true
	UI.RefreshNow()
	eq(UI.RiderPlaces().tiles, nil, "the driver list")
	eq(UI.RiderPlaces().open, nil, "and no count")
	ui.homeList = false
	UI.SetSearch("Ratchet")
	UI.RefreshNow()
	eq(UI.RiderPlaces().picked, "Ratchet", "a searched place is picked")
	eq(UI.RiderPlaces().tiles, nil, "a search")
	UI.SetSearch("Mia")
	eq(UI.RiderPlaces().picked, nil, "a search for a name picks no place")
	UI.SetSearch("")
	UI.RefreshNow()
	ok(UI.RiderPlaces().tiles, "control: back on Where to?")
	c.W.SetAdvanced(true)
	eq(UI.RiderPlaces().tiles, nil, "Advanced")
	c.W.SetAdvanced(false)
	UI.RefreshNow()
	UI.SelectTab("Trips")
	w:advance(1)
	eq(UI.RiderPlaces().tiles, nil, "another tab")
	UI.SelectTab("Ride")
	UI.RefreshNow()
	w:advance(1)
	ok(UI.RiderPlaces().tiles, "control: and back")
	UI.Toggle(false)
	w:advance(2)
	eq(UI.RiderPlaces().tiles, nil, "the window closed")
	T.clean(w)
end)

test("v3 kit places: a page whose view moved or that keeps its places to itself is an error that is seen, not silence", function()
	local w, c, UI = rider()
	whereTo(w, c, UI)
	local home = UI.state.screens.home
	local view, tiles = home.where, UI.state.whereTiles
	eq(c.W.lastError, nil, "control: no error so far")
	home.where = nil
	local p = UI.RiderPlaces()
	eq(type(p), "table", "still an answer") eq(p.tiles, nil, "without tiles")
	ok(tostring(c.W.lastError):find("UI.RiderPlaces", 1, true), "the moved view is reported: " .. tostring(c.W.lastError))
	home.where, c.W.lastError = view, nil
	UI.state.whereTiles = nil
	eq(UI.RiderPlaces().tiles, nil, "no tiles to give")
	ok(tostring(c.W.lastError):find("UI.RiderPlaces", 1, true), "the missing places are reported: " .. tostring(c.W.lastError))
	UI.state.whereTiles, c.W.lastError = tiles, nil
	ok(UI.RiderPlaces().tiles, "whole again") eq(c.W.lastError, nil, "and quiet")
end)

test("v3 kit places: asking again makes no new table", function()
	local w, c, UI = rider()
	whereTo(w, c, UI)
	ok(rawequal(UI.RiderPlaces(), UI.RiderPlaces()), "one table, filled again")
	T.clean(w)
end)
