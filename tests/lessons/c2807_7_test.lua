-- c2807 #7: the empty Ride screen had a quiet "Get OpenMap to see drivers on your world map" line under "Why can't I see anyone?". (3.0.0:
-- it is gone from the Ride page: with nobody online the player wants a ride, no other addon; the Map page of Settings names it.)
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local parts = assert(loadfile(H.root .. "/tests/v3_home/parts.lua"))(H) -- (3.0.0: Home's parts by their old names)

local LINE = "Get OpenMap to see drivers on your world map"

local function setup(opts)
	opts = opts or {}
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = opts.sw or 1920, screenH = opts.sh or 1080, simple = opts.simple,
		saved = { Wuber = { coach = true } } })
	w:advance(15)
	local UI = c.W.UI
	if opts.openMap then UI.HasOpenMap = function() return true end end
	UI.Toggle(true)
	w:advance(3)
	c.W.db.fold = { v = 1, pages = {}, narrow = true }
	UI.Fold.Apply()
	w:advance(2)
	UI.Show("home")
	UI.state.homeList = true
	w:advance(2)
	UI.Refresh(true)
	w:advance(1)
	local s = UI.state.screens.home
	return w, c, UI, parts(c.env)(s), s
end

local function lineShown(c)
	return #c:findText(LINE, false, true) > 0
end

for _, mode in ipairs({ "Simple", "Advanced" }) do
	test("c2807 #7 empty Ride screen without OpenMap names no other addon (" .. mode .. ")", function()
		local w, c, UI, e, s = setup({ simple = (mode == "Simple") })
		c.W.SetAdvanced(mode == "Advanced")
		w:advance(1)
		UI.Refresh(true)
		w:advance(1)
		ok(H.visible(e.page), "the empty Ride screen shows")
		ok(H.visible(e.more), "More link shows")
		ok(not lineShown(c), "no OpenMap line")
		eq(s.parts.openmap, nil)
		T.clean(w)
	end)

	test("c2807 #7 empty Ride screen with OpenMap does not show the OpenMap line (" .. mode .. ")", function()
		local w, c, UI, e = setup({ simple = (mode == "Simple"), openMap = true })
		c.W.SetAdvanced(mode == "Advanced")
		w:advance(1)
		UI.Refresh(true)
		w:advance(1)
		ok(H.visible(e.page), "the empty Ride screen shows")
		ok(not lineShown(c), "no OpenMap line")
		T.clean(w)
	end)
end

test("c2807 #7 when the page needs the room the portal gives way first", function()
	for _, sh in ipairs({ 1080, 768, 600, 480 }) do
		local w, c, UI, e, s = setup({ sw = 1365, sh = sh })
		local at = " at height " .. sh
		local spot, portal = s.parts.empty.spot, s.parts.empty.portal
		ok(H.visible(portal), "the portal stands over the words while there is room" .. at)
		local before = spot:GetHeight()
		s.empty.moreOpen = true -- (three more rows)
		UI.Refresh(true)
		w:advance(1)
		ok(H.visible(s.parts.more.list), "More is open" .. at)
		ok(spot:GetHeight() < before - 20, ("the portal's room gives way: %.0f, it was %.0f"):format(spot:GetHeight(), before) .. at)
		ok(H.visible(e.more), "and More stays" .. at)
		T.clean(w)
	end
end)
