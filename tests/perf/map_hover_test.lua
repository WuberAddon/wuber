-- The world map's hover tag and "Ride here" button (from the garage's search): shown and hidden at the same moments,
-- with fewer game calls (the tick's reads are read once, no Show or Hide that changes nothing, no IsMouseOver whose
-- answer cannot matter).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

local function cityMap()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	local wm = r.env.WorldMapFrame
	wm:SetMapID(1454) wm:Show() w:advance(1)
	r.mouseOver = wm.ScrollContainer
	r.mapCursorX, r.mapCursorY = 0.5, 0.5
	w:advance(1)
	local button, tag
	for _, f in ipairs({ wm.ScrollContainer:GetChildren() }) do
		if f.place then button = f end
	end
	for _, f in ipairs({ wm.ScrollContainer.Child:GetChildren() }) do
		if f.host then tag = f end
	end
	ok(button and tag, "the button and the tag are there over a city")
	return w, r, wm, button, tag
end

test("perf: the map's hover tag and Ride here button show and hide at the same moments", function()
	local w, r, wm, button, tag = cityMap()
	local M = r.W.Map
	local function state(what, tagOn, buttonOn)
		eq(tag:IsShown() == true, tagOn, what .. ": tag")
		eq(button:IsShown() == true, buttonOn, what .. ": button")
	end
	local function away() r.mouseOver, r.mapCursorX = wm.ScrollContainer, 1.5 end -- past the map's edge: no place
	local function back() r.mouseOver, r.mapCursorX = wm.ScrollContainer, 0.5 end
	state("over the city", true, true)
	away() w:advance(1)
	state("just left", false, true)
	r.mouseOver = button
	w:advance(3)
	state("the cursor on the button, past the grace", false, true)
	away() w:advance(1)
	state("gone", false, false)
	eq(button.place, nil, "the place is forgotten")
	r.mouseOver = button
	w:advance(1)
	state("a hidden button does not come back under the cursor", false, false)
	back() w:advance(0.5)
	state("over again", true, true)
	M.SetShown(false) w:advance(0.5)
	state("pins off", false, false)
	M.SetShown(true) w:advance(0.5)
	state("pins on again", true, true)
	wm:Hide() w:advance(0.5)
	state("map shut", false, false)
	wm:Show() w:advance(0.5)
	state("map open again", true, true)
	T.clean(w)
end)

test("perf: one map hover update makes fewer game calls", function()
	local w, r, wm, button, tag = cityMap()
	local M = r.W.Map
	local n = 0
	for _, o in ipairs({ wm, button, tag }) do
		for _, name in ipairs({ "IsShown", "GetMapID", "Show", "Hide", "IsMouseOver" }) do
			local orig = o[name]
			o[name] = function(...)
				n = n + 1
				return orig(...)
			end
		end
	end
	local function calls()
		n = 0
		M.UpdateHover()
		return n
	end
	local over = calls()
	r.mapCursorX = 1.5
	w:advance(3)
	local idle = calls()
	local got = ("over a place=%d, over nothing=%d"):format(over, idle)
	ok(over <= 2 and idle <= 2, "calls: " .. got)
	T.clean(w)
end)
