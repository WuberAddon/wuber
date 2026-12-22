-- Tests of UI.Bird. Loaded by tests/run.lua with its helper table T.
-- Shown once per flight-map open, still there after 10 s, gone on close; not with the setting off, in
-- combat, during a ride, with no match; anchored beside the map, never over it; the click opens
-- Confirm for that driver.
local T = ...
local said = assert(loadfile(T.dir .. "/v3_bird/said.lua"))() -- (3.0.0) all the words of the card, top to bottom, the fare last
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local NODES = { { name = "Undercity, Tirisfal", type = "CURRENT", cost = 0, x = 0.42, y = 0.31 },
	{ name = "Tarren Mill, Hillsbrad", type = "REACHABLE", cost = 580, x = 0.47, y = 0.44 } }

local function setup(opts)
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	w:advance(15)
	local W = r.W
	local t0 = r.env.GetTime()
	W.drivers = W.drivers or {}
	W.drivers["mia runner"] = { name = "Mia Runner", key = "mia runner", dest = "Tarren Mill", price = 5000, state = "open", team = 3,
		service = "Mia's Rides", heard = t0 }
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 540, "est" end
	return w, r, W
end

local function overlaps(a, b)
	return not (a.l + a.w <= b.l + 0.5 or b.l + b.w <= a.l + 0.5 or a.b + a.h <= b.b + 0.5 or b.b + b.h <= a.b + 0.5)
end

test("ui.bird: contract (registered, deps, header, public names)", function()
	local W, w, r, Mod = T.contract("UI.Bird", "tests/ui/bird_test.lua", {
		["Mod.Pick"] = "function", ["Mod.Show"] = "function", ["Mod.Hide"] = "function", ["Mod.Place"] = "function",
		["Mod.Card"] = "function",
	})
	ok(Mod, "W.Mod(\"UI.Bird\")")
	eq(Mod.Card(), nil, "nothing built at load")
	T.clean(w)
end)

test("ui.bird: once per open beside the map, still there after 10 s, gone on close; the click opens Confirm", function()
	local w, r, W = setup()
	local Mod = W.Mod("UI.Bird")
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "the card shows")
	eq(c.text.wuberText .. ". " .. c.against.wuberText .. ".", "Summon 30 sec. Fly about 9 min.", "its short line")
	eq(c.sub.wuberText .. " · " .. c.fare.wuberText, "Mia · Tarren Mill · 50s", "its second line")
	eq(c.book.label:GetText(), "Book", "the pill")
	local d, info = Mod.Pick()
	eq(Mod.Message(d, info), "Skip the bird: Mia summons to Tarren Mill for 50s. Flying is about 23s and about 9 min. 50s - 23s = really about 27s, and about 9 min back.", "the old sentence is still what Mod.Message says")
	ok(c.wuberShown.tip:find(Mod.Message(d, info), 1, true), "and the tooltip's second paragraph")
	local cr, mr = H.rect(c), H.rect(r.env.TaxiFrame)
	ok(not overlaps(cr, mr), "never over the map")
	ok(cr.l >= mr.l + mr.w - 0.5, "right of the map")
	ok(H.STRATA_RANK(c:GetFrameStrata()) < H.STRATA_RANK(r.env.TaxiFrame:GetFrameStrata()), "a strata below the map's")
	w:advance(11)
	ok(H.visible(c), "still there after 10 s (no timed hide)")
	-- still the same open: not again
	eq(Mod.Show(), false, "once per open")
	w:closeTaxiMap(r)
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(H.visible(c), "shown again on the next open")
	w:closeTaxiMap(r)
	w:advance(0.1)
	ok(not H.visible(c), "hidden on close")
	-- the click opens Confirm for that driver
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	Mod.Open()
	w:advance(1)
	eq(W.UI.state.confirmKey, "mia runner", "Confirm for Mia")
	ok(r.env.TaxiFrame:IsShown(), "the taxi map stays")
	T.clean(w)
end)

test("ui.bird: not with the setting off, in combat, during a ride, with no match; left of the map near the edge", function()
	local w, r, W = setup()
	local Mod = W.Mod("UI.Bird")
	W.db.birdTip = false
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "setting off")
	w:closeTaxiMap(r)
	W.db.birdTip = nil
	-- in combat
	r.player.combat = true
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "in combat")
	w:closeTaxiMap(r)
	r.player.combat = false
	-- during a ride
	W.ride = { id = "b1", driver = "Bea Jones", driverKey = "bea jones", dest = "Undercity", price = 5000, state = "accepted", at = r.env.GetTime() }
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "during a ride")
	w:closeTaxiMap(r)
	W.ride = nil
	-- no match: flying there is unknown
	W.FlightCost = function() return nil end
	w:openTaxiMap(r, NODES)
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no match")
	w:closeTaxiMap(r)
	-- a short hop (no longer than the summon's 30 s wait; r26 rule): no match either
	W.FlightCost = function() return 2300, 1 end
	W.FlightTime = function() return 25, "own" end
	eq(Mod.Pick(), nil, "not worth it")
	W.FlightTime = function() return 540, "own" end
	-- the map near the right edge: the card goes left of it
	w:openTaxiMap(r, NODES)
	local tf = r.env.TaxiFrame
	tf:ClearAllPoints()
	tf:SetPoint("TOPRIGHT", r.env.UIParent, "TOPRIGHT", -10, -116)
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "shown")
	eq(c.text.wuberText .. ". " .. c.against.wuberText .. ".", "Summon 30 sec. Fly about 9 min.", "its short line")
	local d, info = Mod.Pick()
	eq(Mod.Message(d, info), "Skip the bird: Mia summons to Tarren Mill for 50s. Flying is 23s and 9 min. 50s - 23s = really 27s, and 9 min back.", "a measured flight: no about, in the sentence")
	local cr, mr = H.rect(c), H.rect(tf)
	ok(not overlaps(cr, mr) and cr.l + cr.w <= mr.l + 0.5, "left of the map")
	T.clean(w)
end)

local function dockDriver(r, key, name, dest, price)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers[key] = {
		name = name,
		key = key,
		dest = dest,
		price = price or 10000,
		state = "open",
		team = 3,
		heard = r.env.GetTime(),
	}
end

local function setPos(r, mapID, x, y, subzone, zone)
	r.player.mapID = mapID
	r.player.x = x
	r.player.y = y
	if subzone ~= nil then r.player.subzone = subzone end
	if zone ~= nil then r.player.zone = zone end
end

test("ui.bird dock case 5: walking from Grom'gol tower to Undercity tower shows Undercity card", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	local origBest, origTargets = W.Heading.Best, W.Heading.Targets
	local guidePlace = nil
	W.Heading.Best = function() return guidePlace and { place = guidePlace } or nil end
	W.Heading.Targets = function() return guidePlace and { { place = guidePlace } } or {} end

	-- Start at Grom'gol tower with only Kargath open -> Kargath card shows
	dockDriver(r, "kargath drv", "Kar Gath", "Kargath", 5000)
	setPos(r, 1411, 0.5069, 0.1289, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "Kargath card shows at Grom'gol tower")
	eq(said(c), "Skip the zeppelin? Kar summons to Kargath · 50s", "initial Kargath card text")

	-- Open Undercity driver, set Silverpine guide step, walk to Undercity tower (same subzone, no ZONE_CHANGED)
	dockDriver(r, "uc drv", "Mia Runner", "Undercity", 10000)
	guidePlace = "Silverpine Forest"
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	w:advance(5.5)

	ok(H.visible(c), "Undercity card replaces Kargath card")
	eq(said(c), "Skip the zeppelin? Mia summons to Undercity · 1g", "prefers Undercity card matching guide")

	W.Heading.Best, W.Heading.Targets = origBest, origTargets
	T.clean(w)
end)

test("ui.bird dock case 5: guide change re-evaluates dock card and prefers guide match", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	local origBest, origTargets = W.Heading.Best, W.Heading.Targets
	local guidePlace = "Kargath"
	W.Heading.Best = function() return guidePlace and { place = guidePlace } or nil end
	W.Heading.Targets = function() return guidePlace and { { place = guidePlace } } or {} end

	dockDriver(r, "kargath drv", "Kar Gath", "Kargath", 5000)
	dockDriver(r, "uc drv", "Mia Runner", "Undercity", 20000)
	setPos(r, 1411, 0.5069, 0.1289, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "card shows")
	eq(said(c), "Skip the zeppelin? Kar summons to Kargath · 50s", "guide-matched Kargath beats Undercity")

	-- Switch guide destination to Silverpine Forest and fire real Heading.OnChange via USER_WAYPOINT_UPDATED
	guidePlace = "Silverpine Forest"
	r:setUserWaypoint(1421, 0.5, 0.5)
	w:advance(1.0)
	eq(said(c), "Skip the zeppelin? Mia summons to Undercity · 2g", "Heading.OnChange switches to Undercity card")

	W.Heading.Best, W.Heading.Targets = origBest, origTargets
	T.clean(w)
end)

test("ui.bird dock case 5: dismissing a card with X keeps that crossing+place dismissed", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	dockDriver(r, "kargath drv", "Kar Gath", "Kargath", 5000)
	setPos(r, 1411, 0.5069, 0.1289, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "Kargath card shows")
	r:clickOn(c.x)
	w:advance(0.5)
	ok(not H.visible(c), "X hides the Kargath card")

	-- Stays dismissed on next poll and even after leaving to another subzone and returning
	w:advance(5.5)
	ok(not H.visible(c), "dismissed Kargath stays dismissed on poll")
	setPos(r, 1411, 0.50, 0.50, "Valley of Strength", "Orgrimmar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1411, 0.5069, 0.1289, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(5.5)
	ok(not H.visible(c), "dismissed Kargath stays dismissed on new visit")

	-- Different crossing+place (Undercity tower) still shows
	dockDriver(r, "uc drv", "Mia Runner", "Undercity", 10000)
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	w:advance(5.5)
	ok(H.visible(c), "Undercity card is not blocked by Kargath dismissal")
	eq(said(c), "Skip the zeppelin? Mia summons to Undercity · 1g", "shows Undercity card")
	T.clean(w)
end)

test("ui.bird dock case 5b: arrival at Tirisfal tower from Orgrimmar suppresses Orgrimmar card for 60s", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	dockDriver(r, "org drv", "Mia Runner", "Orgrimmar", 10000)
	-- Stand on Orgrimmar tower first so lastDockState records Kalimdor / crossing 1 side 1
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	-- Arrive at Tirisfal tower from Orgrimmar
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("PLAYER_ENTERING_WORLD")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "no Orgrimmar card right on arrival at Tirisfal tower")

	-- Follow-up ZONE_CHANGED_NEW_AREA and waiting < 60s stay silent
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(30)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "still suppressed within 60s arrival window")

	-- Once > 60s elapse, the card may show normally
	w:advance(35)
	local c = Mod.Card()
	ok(c and H.visible(c), "Orgrimmar card shows after >60s cooldown")
	eq(said(c), "Skip the zeppelin? Mia summons to Orgrimmar · 1g", "Orgrimmar card text after cooldown")
	T.clean(w)
end)

test("ui.bird dock case 5b: walking out of arrival spot and back in clears suppression", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	dockDriver(r, "org drv", "Mia Runner", "Orgrimmar", 10000)
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	-- Land at Tirisfal tower -> suppressed
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED_NEW_AREA")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "suppressed on arrival")

	-- Walk out of spot, then walk back in without riding (well under 60s)
	setPos(r, 1420, 0.50, 0.50, "Tirisfal Glades", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	local c = Mod.Card()
	ok(c and H.visible(c), "card shows after leaving and returning to tower without riding")
	eq(said(c), "Skip the zeppelin? Mia summons to Orgrimmar · 1g", "Orgrimmar card text after walk-back")
	T.clean(w)
end)

test("ui.bird dock case 5b: arrival from Orgrimmar never offers Orgrimmar even via overlapping Tirisfal tower", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	dockDriver(r, "org drv", "Mia Runner", "Orgrimmar", 10000)
	setPos(r, 1411, 0.5082, 0.1354, "Zeppelin Tower", "Durotar")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)

	-- Land at Tirisfal tower (overlapping Undercity->Grom'gol spot at 0.6178, 0.5918)
	setPos(r, 1420, 0.6178, 0.5918, "Brill", "Tirisfal Glades")
	r:fire("PLAYER_ENTERING_WORLD")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "Orgrimmar is never offered on arrival from Orgrimmar")

	-- Same-continent opposite-end crossing arrival (Undercity->Grom'gol) also suppresses Undercity
	local w2 = T.newWorld()
	local r2 = T.rider(w2, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w2)
	local Mod2 = r2.W.Mod("UI.Bird")
	dockDriver(r2, "uc drv", "Bob Stone", "Undercity", 10000)
	setPos(r2, 1420, 0.6178, 0.5918, "Brill", "Tirisfal Glades")
	r2:fire("ZONE_CHANGED")
	w2:advance(0.5)
	setPos(r2, 1434, 0.3154, 0.2936, "Grom'gol Base Camp", "Stranglethorn Vale")
	r2:fire("PLAYER_ENTERING_WORLD")
	w2:advance(0.5)
	ok(not (Mod2.Card() and H.visible(Mod2.Card())), "opposite-end arrival on same continent suppresses Undercity card")
	T.clean(w2)
	T.clean(w)
end)

test("ui.bird dock case 5b: W.Heading.Arriving guard (safe on throw) and same-continent pollDock departure", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Undercity", faction = "Horde", screenW = 1365, screenH = 768 })
	T.settle(w)
	local W = r.W
	local Mod = W.Mod("UI.Bird")

	-- Walk onto Tirisfal->Grom'gol tower without firing ZONE_CHANGED (pollDock records departure crossing)
	dockDriver(r, "uc drv", "Bob Stone", "Undercity", 10000)
	setPos(r, 1420, 0.50, 0.50, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1420, 0.6178, 0.5918, "Brill", "Tirisfal Glades")
	w:advance(5.5) -- pollDock runs and records crossingIdx/side
	-- Step slightly outside spot before loading screen (zeppelin deck): must not erase lastDockState.crossingIdx
	setPos(r, 1420, 0.625, 0.598, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	-- Arrive at Grom'gol (same continent EK -> EK)
	setPos(r, 1434, 0.3154, 0.2936, "Grom'gol Base Camp", "Stranglethorn Vale")
	r:fire("PLAYER_ENTERING_WORLD")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "pollDock-recorded same-continent crossing suppresses Undercity on arrival at Grom'gol")

	-- W.Heading.Arriving guard suppresses card, and throwing W.Heading.Arriving is safely ignored
	local origHeading = W.Heading
	dockDriver(r, "org drv", "Mia Runner", "Orgrimmar", 10000)
	setPos(r, 1420, 0.50, 0.50, "Trade Quarter", "Undercity")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	W.Heading = { Arriving = function() return true, "Orgrimmar" end }
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	ok(not (Mod.Card() and H.visible(Mod.Card())), "W.Heading.Arriving suppresses dock card")

	W.Heading = { Arriving = function() error("arriving boom") end }
	setPos(r, 1420, 0.50, 0.50, "Trade Quarter", "Undercity")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	setPos(r, 1420, 0.6074, 0.5887, "Brill", "Tirisfal Glades")
	r:fire("ZONE_CHANGED")
	w:advance(0.5)
	local c = Mod.Card()
	ok(c and H.visible(c), "throwing W.Heading.Arriving is safely ignored")
	eq(said(c), "Skip the zeppelin? Mia summons to Orgrimmar · 1g", "Orgrimmar card shows when Arriving throws")

	W.Heading = origHeading
	T.clean(w)
end)
