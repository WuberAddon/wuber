-- Cases taken out of tests/round6_ui.lua when version 3 was split up: they look at the screens of the part "home" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local newWorld, clean = T.newWorld, T.clean
local function texts(c) return list(c:visibleTexts(), " | ") end
local function has(c, pattern, plain) return #c:findText(pattern, false, plain) > 0 end

---------------------------------------------------------------------------
-- openmap (#22): the hint stays until dismissed; the OpenMap row in Settings
---------------------------------------------------------------------------

test("r6 ui: openmap - the OpenMap hint stays across reloads until its x; Settings has the OpenMap row", function()
	local w = newWorld()
	local r = T.rider(w, T.TESTCHAR)
	-- (design 2) the hint is the last row of the drivers list: a driver is listed
	local d = T.driver(w, "Bob Stone")
	w:advance(15)
	T.goOnline(d)
	w:advance(5)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	ok(has(r, "Get OpenMap to see drivers on your world map", true), "shown")
	local r2 = w:reload(r)
	w:advance(15)
	r2.W.UI.Toggle(true)
	w:advance(3)
	ok(has(r2, "Get OpenMap to see drivers on your world map", true), "still there after a reload (never dismissed)")
	r2.W.UI.OpenSettings("map") -- (round 9, G1: one section at a time)
	w:advance(1)
	ok(has(r2, "Best with OpenMap: not installed", true), "the Settings row: " .. texts(r2))
	r2.W.UI.CloseSettings(true)
	w:advance(1)
	r2:click(r2.W.UI.state.screens.home.mapHint.close)
	w:advance(1)
	ok(not has(r2, "Get OpenMap to see drivers on your world map", true), "dismissed")
	local r3 = w:reload(r2)
	w:advance(15)
	r3.W.UI.Toggle(true)
	w:advance(3)
	ok(not has(r3, "Get OpenMap to see drivers on your world map", true), "and gone for good")
	-- with OpenMap: the row says Installed
	local o = T.rider(w, "Map Fan", { openMap = { stitched = true } })
	w:advance(15)
	o.W.db.coach = true
	o.W.UI.Toggle(true)
	w:advance(2)
	o.W.UI.OpenSettings("map")
	w:advance(1)
	ok(has(o, "Best with OpenMap: installed", true), texts(o))
	clean(w)
end)
