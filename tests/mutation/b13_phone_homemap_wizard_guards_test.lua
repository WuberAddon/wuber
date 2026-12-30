-- Guard tests for Wuber/UI/Phone.lua, Wuber/UI/Rider/HomeMap.lua, and Wuber/UI/Driver/Wizard.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function has(text, part) return type(text) == "string" and text:find(part, 1, true) ~= nil end

---------------------------------------------------------------------------
-- Wuber/UI/Phone.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Phone.lua:525 (cmp ==->~=: pillWords uses Portal opening when tapped < need)
-- guards Wuber/UI/Phone.lua:530 (swap and->or: pillWords shows money on Arrived when due > 0)
test("mutation b13 phone pillWords formats portal opening, portal open, and arrived price", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local PhoneMod = W.Mod("UI.Phone")

	local st1, step1 = PhoneMod.pillWords({ id = "p1", state = "summoning", raw = { ritual = { tapped = 1, need = 2 } } })
	eq(st1, "Portal opening", "tapped < need shows Portal opening")
	eq(step1, "1 of 2", "step shows tapped of need")

	local st2, step2 = PhoneMod.pillWords({ id = "p1", state = "summoning", portalUp = true, raw = { ritual = { tapped = 2, need = 2 } } })
	eq(st2, "Portal open", "portalUp with tapped == need shows Portal open")
	eq(step2, "2 of 2", "step shows 2 of 2")

	local st3, step3 = PhoneMod.pillWords({ id = "p1", state = "arrived", price = 50000 })
	eq(st3, "Arrived", "arrived state")
	ok(has(step3, "5g"), "arrived step shows fare")

	local st4, step4 = PhoneMod.pillWords({ id = "p1", state = "arrived", price = 0 })
	eq(st4, "Arrived", "free arrived state")
	eq(step4, nil, "free ride has nil step")
	T.clean(w)
end)

-- guards Wuber/UI/Phone.lua:541 (cmp ~=->==: openRide selects Ride tab)
-- guards Wuber/UI/Phone.lua:570 (swap or->and: pillClickShows allows click on non-Ride tab or Settings or peek)
test("mutation b13 phone openRide switches from Settings/Home to Ride tab and disables pill mouse", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI
	local PhoneMod = W.Mod("UI.Phone")

	UI.Toggle(true)
	w:advance(2)
	W.ride = { id = "pr1", state = "accepted", driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	W.Fire("RIDE", W.ride)
	UI.SelectTab("Trips")
	UI.UpdateStatusBar()
	ok(UI.state.phone.island:IsMouseEnabled(), "pill is clickable on Trips tab even with settings closed")
	UI.OpenSettings()
	UI.UpdateStatusBar()
	ok(UI.state.settingsOpen, "settings is open")
	ok(UI.state.phone.island:IsMouseEnabled(), "pill is clickable while settings open")

	PhoneMod.openRide()
	eq(UI.state.tab, "Ride", "openRide selects Ride tab")
	eq(UI.state.settingsOpen, false, "openRide closes settings")
	ok(not UI.state.phone.island:IsMouseEnabled(), "pill mouse disabled once on Ride screen")
	T.clean(w)
end)

-- guards Wuber/UI/Phone.lua:648 (cmp <=->>: UpdateStatusBar hides signal.lit when bars == 0)
-- guards Wuber/UI/Phone.lua:653 (drop statement: UpdateStatusBar shows signal.lit when bars > 0)
-- guards Wuber/UI/Phone.lua:658 (drop statement: UpdateStatusBar shows island.live only during active ride)
-- guards Wuber/UI/Phone.lua:660 (swap and->or: UpdateStatusBar shows sheetEnd only on Ride home without settings)
test("mutation b13 phone UpdateStatusBar toggles signal bars, live dot, and sheetEnd", function()
	local w = T.newWorld()
	local r = T.rider(w)
	r.W.Theme.PICTURES = nil -- the 2.9 handset (a /reload straight after the update); the glass: tests/v3_shell
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(2)
	local ph = UI.state.phone

	local origBars = UI.SignalBars
	UI.SignalBars = function() return 0 end
	UI.UpdateStatusBar()
	ok(not ph.signal.lit:IsShown(), "signal.lit hidden at 0 bars")

	UI.SignalBars = function() return 3 end
	UI.UpdateStatusBar()
	ok(ph.signal.lit:IsShown(), "signal.lit shown at 3 bars")
	ok(not ph.island.live:IsShown(), "island.live hidden with no active ride")

	W.ride = { id = "ps1", state = "accepted", driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	W.Fire("RIDE", W.ride)
	UI.SelectTab("Ride")
	UI.state.screen = "home"
	UI.UpdateStatusBar()
	ok(ph.island.live:IsShown(), "island.live shown during active ride")
	local _, sheetPart = next(ph.sheetEnd.parts)
	ok(sheetPart and sheetPart:IsShown(), "sheetEnd shown on Ride home")

	UI.SelectTab("Trips")
	UI.UpdateStatusBar()
	ok(sheetPart and not sheetPart:IsShown(), "sheetEnd hidden on Trips tab")

	UI.SignalBars = origBars
	T.clean(w)
end)
