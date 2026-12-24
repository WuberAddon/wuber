-- "Where to?" on Ride home: the big button asks for the place the player tapped, and for no other. A tapped place stays picked until
-- another is tapped: its tile stays where it was tapped, "no driver yet" once its last driver has gone, and the button then offers
-- what it offers for any place without a driver (the bell).
-- The mouse is a player's: it moves to a point, goes down and comes up there, and the frame on top takes the click (outside of a
-- fight that is the invisible WuberRequestButton of UI/Secure.lua).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "picked place"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, TESTCHAR = T.ANA, T.BEA, T.CAL, T.TESTCHAR
local PICK, OTHER = "Everlook", "Dire Maul"
local SPOTS = {
	[PICK] = "Everlook",
	[OTHER] = { mapID = 1444, x = 0.590, y = 0.450, zone = "Feralas", sub = "Dire Maul" },
}
local BELL, GO = "Tell me when a driver opens", "Summon me"
local FEW = { { ANA, PICK }, { BEA, OTHER }, { CAL, OTHER } }

-- a rider on "Where to?"; drivers: { { name, place }, ... }, all at 3g, all open. before(c): done before the window opens
local function setup(drivers, before)
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, { faction = "Horde", spot = "Orgrimmar" })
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
	W.UI.Toast = function(t, ...) c.toasts[#c.toasts + 1] = tostring(t) return toast(t, ...) end
	W.db.coach, W.db.advanced, W.db.sizeAsked, W.db.suggestions = true, false, true, false
	-- a driver takes a rider, takes a break, leaves, or is there again; heard at once (their own messages say the same later)
	function c.set(name, state)
		local d = c.client[name]
		if state == "gone" then T.goOffline(d) elseif state == "open" and c.gone[W.Key(name)] then T.goOnline(d, { price = 30000 })
		else d.W.Drive.SetPaused(state ~= "open") end
		local key = W.Key(name)
		local seen = W.drivers[key] or c.gone[key]
		if state == "gone" then c.gone[key], W.drivers[key] = seen, nil else W.drivers[key], seen.state, seen.heard = seen, state, r.env.GetTime() end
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
