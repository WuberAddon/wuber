-- "Where to?" on Ride home: the big button asks for the place the player tapped, or the one it has named, and for no other. That
-- place stays: its tile stays where it was, "no driver yet" once its last driver has gone, and the button then offers what it
-- offers for any place without a driver (the bell). A tapped place stays until another is tapped, one that nobody tapped (since 3.0.0 only
-- the player's usual place, or the only one with a driver: tests/v3_home/pick_a_place_test.lua) until the window is opened anew.
-- The mouse is a player's: it moves to a point, goes down and comes up there, and the frame on top takes the click (outside of a
-- fight that is the invisible WuberRequestButton of UI/Secure.lua).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "picked place"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, TESTCHAR = T.ANA, T.BEA, T.CAL, T.TESTCHAR
local PICK, OTHER, CAPITAL = "Everlook", "Dire Maul", "Orgrimmar" -- (the capital: the first tile when nobody is open)
local SPOTS = {
	[PICK] = "Everlook", [CAPITAL] = { mapID = 1454, x = 0.5, y = 0.5, zone = "Orgrimmar", sub = "" },
	[OTHER] = { mapID = 1444, x = 0.590, y = 0.450, zone = "Feralas", sub = "Dire Maul" },
}
local BELL, GO = "Tell me when a driver opens", "Summon me"
local BELL_ON = "We'll tell you when one's online" -- (the same button once it was pressed)
local FEW = { { ANA, PICK }, { BEA, OTHER }, { CAL, OTHER } }

-- a rider on "Where to?"; drivers: { { name, place }, ... }, all at 3g, all open. before(c): done before the window opens
local function setup(drivers, before)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde", spot = "Booty Bay" })
	local W = r.W
	local c = { w = w, r = r, W = W, toasts = {}, gone = {}, client = {} }
	for _, o in ipairs(drivers) do
		c.client[o[1]] = T.driver(w, o[1], { spot = SPOTS[o[2]], netOnly = true })
		T.goOnline(c.client[o[1]], { price = 30000 })
	end
	T.settle(w)
	for _, o in ipairs(drivers) do
		eq((W.drivers[W.Key(o[1])] or {}).dest, o[2], "setup: " .. o[1] .. " drives to " .. o[2])
	end
	local toast = W.UI.Toast
	-- stub: the real one still shows it; the words are kept as well
	W.UI.Toast = function(t, ...) c.toasts[#c.toasts + 1] = tostring(t) return toast(t, ...) end
	W.db.coach, W.db.advanced, W.db.sizeAsked, W.db.suggestions = true, false, true, false
	-- a driver takes a rider, takes a break, leaves, or is there again; heard at once, in no time (one who left sends nothing more)
	function c.set(name, state)
		local d = c.client[name]
		if state == "gone" then
			local kept = {}
			for k, v in pairs(W.drivers[W.Key(name)]) do kept[k] = v end
			c.gone[W.Key(name)] = kept
			T.goOffline(d)
		elseif not c.gone[W.Key(name)] then d.W.Drive.SetPaused(state ~= "open") end
		local key = W.Key(name)
		local seen = W.drivers[key] or c.gone[key]
		if state == "gone" then W.drivers[key] = nil else W.drivers[key], seen.state, seen.heard = seen, state, r.env.GetTime() end
		W.Fire("DRIVERS")
	end
	if before then before(c) end
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	w:advance(1.5)
	c.where = W.UI.state.screens.home.where
	ok(c.where and c.where:IsVisible(), "setup: the page is up")
	function c.tile(place)
		for i = 1, 3 do local t = c.where.tiles[i] if t:IsVisible() and t.place == place then return t, i end end
	end
	function c.says() return c.where.go.title:GetText() .. (c.where.go.sub:IsVisible() and " " .. c.where.go.sub:GetText() or "") end
	-- the mouse goes to the middle of a button, down and up; during: between the two
	local function hold(f, during)
		local rc = H.rect(f)
		return r:hold(rc.l + rc.w / 2, rc.b + rc.h / 2, 0.08, "LeftButton", during)
	end
	function c.press(during) return hold(c.where.go, during) end
	function c.tap(place, during)
		local t = c.tile(place)
		ok(t, "there is a tile for " .. place)
		return hold(t, during)
	end
	function c.asked()
		local out = {}
		for _, e in ipairs(T.msgs(w, "R", TESTCHAR)) do out[#out + 1] = tostring(T.fields(e)[4]) end
		return table.concat(out, ", ")
	end
	function c.nobody(why)
		eq(c.asked(), "", why .. ": nobody is asked")
		eq(#w.macros, 0, why .. ": no whisper goes")
		eq(W.ride, nil, why .. ": no ride")
	end
	return c
end

for _, how in ipairs({ "busy", "gone", "paused" }) do
	test("picked place: a tapped place keeps its tile and the button when its only driver is " .. how, function()
		local c = setup(FEW)
		c.tap(PICK)
		c.w:advance(0.5)
		ok(c.says():find(GO .. " to " .. PICK, 1, true), "the button is for the place tapped: " .. c.says())
		local _, slot = c.tile(PICK)
		c.set(ANA, how)
		c.w:advance(3)
		local tile, now = c.tile(PICK)
		ok(tile, "its tile is still there")
		eq(now, slot, "where it was tapped")
		eq(tile.sub:GetText(), "no driver yet", "and says that nobody goes there")
		eq(c.says(), BELL, "the button offers the bell")
		eq(c.where.go.place, PICK, "for that place")
		c.press()
		c.w:advance(1)
		c.nobody("no driver there")
		eq(c.W.UI.IsWatching(PICK), true, "the press set the bell for the place tapped")
		eq(c.W.UI.IsWatching(OTHER), false, "and for no other")
		-- its driver is there again
		c.set(ANA, "open")
		c.w:advance(3)
		ok(c.says():find(GO .. " to " .. PICK, 1, true), "the button asks for it again: " .. c.says())
		eq(c.press(), c.r.env.WuberRequestButton, "the press lands on the secure button")
		c.w:advance(0.5)
		eq(c.asked(), PICK, "and that driver is asked")
		eq(#c.w.macros, 1, "with one whisper")
		T.clean(c.w)
	end)
end

test("picked place: the driver goes in the very moment of the tap, before the page is drawn again", function()
	local c = setup(FEW)
	c.tap(PICK, function() T.goOffline(c.client[ANA]) c.W.drivers[c.W.Key(ANA)] = nil end)
	c.w:advance(0.3)
	eq(c.where.go.place, PICK, "the button is for the place tapped")
	eq(c.says(), BELL, "which has no driver")
	c.press()
	c.w:advance(1)
	c.nobody("the driver went")
	T.clean(c.w)
end)

test("picked place: it stays while the window is shut and opened again, and goes when another tile is tapped", function()
	local c = setup(FEW)
	c.tap(PICK)
	c.w:advance(0.5)
	c.set(ANA, "gone")
	c.w:advance(0.5)
	c.W.UI.Toggle(false)
	c.w:advance(5)
	c.W.UI.Toggle(true)
	c.w:advance(3)
	eq(c.where.go.place, PICK, "still the place tapped")
	c.press()
	c.w:advance(0.5)
	c.nobody("opened again")
	c.tap(OTHER)
	c.w:advance(0.5)
	ok(c.says():find(GO .. " to " .. OTHER, 1, true), "the other place, once tapped: " .. c.says())
	eq(c.tile(PICK), nil, "and the place without a driver keeps no tile")
	c.press()
	c.w:advance(0.5)
	eq(c.asked(), OTHER, "the first press asks for the place tapped last")
	T.clean(c.w)
end)

-- "the game locks first": the lockdown is on before Wuber hears of the fight, so the invisible button stays, with nothing in it
for _, fight in ipairs({ { "Wuber hears of it first", function(c) c.w:enterCombat(c.r) end },
	{ "the game locks first", function(c) c.r.player.combat = true c.r:fire("PLAYER_REGEN_DISABLED") end } }) do
	test("picked place: in a fight (" .. fight[1] .. ") the place tapped stays too, and nothing protected is touched", function()
		local c = setup(FEW)
		c.tap(PICK)
		c.w:advance(3)
		local v = #c.w.violations
		fight[2](c)
		c.set(ANA, "gone")
		c.w:advance(3)
		eq(c.where.go.place, PICK, "the place tapped")
		c.press()
		c.w:advance(0.5)
		c.nobody("in a fight")
		c.w:leaveCombat(c.r)
		c.w:advance(1)
		c.nobody("after the fight")
		eq(c.r.env.WuberRequestButton:IsShown(), false, "the invisible button is off the bell once it may move")
		eq(#c.w.violations, v, "nothing protected was touched")
		T.clean(c.w)
	end)
end

-- Nobody tapped a tile: the button names the player's usual place by itself (3.0.0; until then the first tile's), and stays with it for as
-- long as the window is open.
local LIT = { { ANA, PICK }, { CAL, PICK }, { BEA, OTHER } }
local function usual(place) return function(c) c.W.Usual = function() return { dest = place, driverKey = "old friend" } end end end

test("picked place: a place the button named without a tap stays too when its drivers go; the window opened anew names one with a driver", function()
	local c = setup(LIT, usual(PICK))
	ok(c.says():find(GO .. " to " .. PICK, 1, true), "setup: the usual place: " .. c.says())
	c.w:advance(3)
	c.set(ANA, "gone") c.set(CAL, "gone")
	for _, wait in ipairs({ 0.4, 3 }) do -- (at once, and long after a new price would count)
		local bell = wait == 3 and BELL_ON or BELL
		c.w:advance(wait)
		eq(c.where.go.place, PICK, wait .. " s: the button is for the same place")
		eq(c.says(), bell, wait .. " s: and offers the bell")
		c.press()
		c.w:advance(0.3)
		c.nobody(wait .. " s")
	end
	c.W.UI.Toggle(false)
	c.w:advance(2)
	c.W.UI.Toggle(true)
	c.w:advance(1.5)
	ok(c.says():find(GO .. " to " .. OTHER, 1, true), "opened anew: a place with a driver: " .. c.says())
	eq(c.press(), c.r.env.WuberRequestButton, "the press lands on the secure button")
	c.w:advance(0.5)
	eq(c.asked(), OTHER, "and asks for it")
	T.clean(c.w)
end)

test("picked place: the drivers go between the mouse down and the mouse up, in a fight and out of one", function()
	for _, fight in ipairs({ false, true }) do
		local c = setup(LIT, usual(PICK))
		c.w:advance(3)
		local v = #c.w.violations
		if fight then c.w:enterCombat(c.r) c.w:advance(0.5) end
		c.press(function() c.set(ANA, "gone") c.set(CAL, "gone") c.w:advance(0.4) end)
		c.w:advance(0.1)
		c.nobody(fight and "in a fight" or "no fight")
		eq(#c.w.violations, v, "nothing protected was touched")
		if fight then c.w:leaveCombat(c.r) end
		T.clean(c.w)
	end
end)

-- The bell becomes a request by itself: a click that was meant for the bell asks nobody, and says that the button has changed.
local LOOK = "That has just changed. Look again."
local function wakes(c, place, why)
	eq(c.says(), BELL, why .. ": setup: the bell")
	c.set(place == PICK and ANA or BEA, "open")
	-- (3.0.3: the page follows the drivers it hears once a second)
	for _ = 1, 12 do if not c.says():find(GO .. " to " .. place, 1, true) then c.w:advance(0.1) end end
	ok(c.says():find(GO .. " to " .. place, 1, true), why .. ": setup: a request now: " .. c.says())
	c.press()
	c.w:advance(0.05)
	c.nobody(why)
	for _, words in ipairs(c.toasts) do eq(words, LOOK, why .. ": what is said") end
	c.w:advance(0.7)
	eq(c.press() == c.r.env.WuberRequestButton, not c.r.player.combat, why .. ": the press lands on the secure button, but in a fight")
	c.w:advance(0.5)
	eq(c.asked(), place, why .. ": the next click asks for the place on the button")
end

test("picked place: nobody is open, and the bell becomes a request under the mouse", function()
	local c = setup({ { BEA, CAPITAL } }, function(c) c.set(BEA, "paused") end)
	c.w:advance(10)
	wakes(c, CAPITAL, "nobody was open")
	T.clean(c.w)
end)

test("picked place: the tapped place gets its driver back under the mouse, in a fight and out of one", function()
	for _, fight in ipairs({ false, true }) do
		local c = setup(FEW)
		c.tap(PICK)
		c.w:advance(0.5)
		c.set(ANA, "gone")
		c.w:advance(3)
		local v = #c.w.violations
		if fight then c.w:enterCombat(c.r) c.w:advance(0.5) end
		wakes(c, PICK, fight and "in a fight" or "no fight")
		eq(#c.w.macros, fight and 0 or 1, "one whisper, none in a fight")
		eq(#c.w.violations, v, "nothing protected was touched")
		if fight then c.w:leaveCombat(c.r) end
		T.clean(c.w)
	end
end)

test("picked place: a window opened, a tile tapped, or other drivers' news: the first press books, by the secure button and its whisper", function()
	for _, how in ipairs({ "opened", "tapped", "news", "bell, then a tap", "bell, then opened again" }) do
		local want = (how == "tapped" or how == "bell, then opened again") and PICK or OTHER
		local c = setup(FEW, usual(OTHER))
		if want == PICK or how == "bell, then a tap" then c.tap(PICK) c.w:advance(0.4) end
		if how == "news" then c.set(CAL, "busy") c.w:advance(0.3) end
		if how:find("^bell") then c.set(ANA, "gone") c.w:advance(3) eq(c.says(), BELL, how .. ": setup: the bell") end
		if how == "bell, then a tap" then c.tap(OTHER) c.w:advance(0.3) end
		if how == "bell, then opened again" then c.W.UI.Toggle(false) c.w:advance(1) c.set(ANA, "open") c.w:advance(1) c.W.UI.Toggle(true) c.w:advance(0.55) end
		eq(c.where.go.place, want, how .. ": setup: the place")
		eq(c.press(), c.r.env.WuberRequestButton, how .. ": the press lands on the secure button")
		eq(#c.toasts, 0, how .. ": nothing is said: " .. table.concat(c.toasts, " | "))
		c.w:advance(0.3)
		eq(c.asked(), want, how .. ": the first press asks")
		eq(#c.w.macros, 1, how .. ": one whisper")
		T.clean(c.w)
	end
end)

-- The tiles change places as drivers come and go: a tap picks the place the player saw there.
local FAR = "Gadgetzan" -- (not the town the player stands in: drivers to there are none for them)
local MANY = { { "Far One", FAR }, { "Far Two", FAR }, { "Far Three", FAR }, { ANA, PICK }, { CAL, PICK }, { BEA, OTHER } }
SPOTS[FAR] = "Gadgetzan"
local function swapped(when)
	local c = setup(MANY)
	c.w:advance(3)
	local tile, slot = c.tile(PICK)
	eq(slot, 2, when .. ": setup: the second tile")
	eq(c.tile(OTHER) ~= nil, true, when .. ": setup: the other place has a tile too")
	local rc = H.rect(tile)
	local x, y = rc.l + rc.w / 2, rc.b + rc.h / 2
	c.r:moveMouse(x, y)
	c.w:advance(0.3)
	local function change() c.set(ANA, "gone") c.set(CAL, "gone") c.w:advance(0.3) end
	if when == "down, then up" then
		c.r:hold(x, y, 0.08, "LeftButton", change)
	else
		change()
		c.r:hold(x, y, 0.08)
	end
	c.w:advance(0.3)
	local on = c.where.go.place
	eq(on, PICK, when .. ": the tap picks the place that was seen there, not " .. OTHER)
	eq(c.says(), BELL, when .. ": which has no driver now")
	eq(select(2, c.tile(PICK)), slot, when .. ": and its tile is where it was tapped")
	c.press()
	c.w:advance(0.5)
	c.nobody(when)
	c.tap(OTHER)
	c.w:advance(0.3)
	eq(c.where.go.place, OTHER, when .. ": the other place, once its own tile is tapped")
	T.clean(c.w)
end
for _, when in ipairs({ "down, then up", "just before the tap" }) do
	test("picked place: the tiles change places under the mouse (" .. when .. "): the tap picks the place that was seen", function() swapped(when) end)
end

test("picked place: the window opened anew has other tiles: a quick tap picks what stands there now", function()
	local c = setup(MANY)
	c.w:advance(3)
	local tile = c.tile(PICK)
	c.W.UI.Toggle(false)
	c.w:advance(3)
	c.set(ANA, "gone") c.set(CAL, "gone")
	c.w:advance(3)
	c.W.UI.Toggle(true)
	c.w:advance(0.4)
	eq(tile.place, OTHER, "setup: the tile stands for another place now")
	local rc = H.rect(tile)
	c.r:hold(rc.l + rc.w / 2, rc.b + rc.h / 2, 0.08)
	c.w:advance(0.3)
	eq(c.where.go.place, OTHER, "the place on the tile")
	T.clean(c.w)
end)

test("picked place: a double-click on a tile that has just changed picks what was seen there, both times", function()
	local c = setup(MANY)
	c.w:advance(3)
	local tile = c.tile(PICK)
	local rc = H.rect(tile)
	local x, y = rc.l + rc.w / 2, rc.b + rc.h / 2
	c.r:moveMouse(x, y)
	c.w:advance(0.3)
	c.set(ANA, "gone") c.set(CAL, "gone")
	c.w:advance(0.3)
	c.r:hold(x, y, 0.05)
	c.w:advance(0.1)
	c.r:hold(x, y, 0.05)
	c.w:advance(0.3)
	eq(c.where.go.place, PICK, "the place that was seen there")
	T.clean(c.w)
end)
