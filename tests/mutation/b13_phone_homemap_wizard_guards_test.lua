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

---------------------------------------------------------------------------
-- Wuber/UI/Rider/HomeMap.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Rider/HomeMap.lua:418 (if cond negated: m.ride shows queue position before summoning)
-- guards Wuber/UI/Rider/HomeMap.lua:419 (swap and->or: m.ride says 'You're next' at position 1 and ordinal at 2+)
-- guards Wuber/UI/Rider/HomeMap.lua:421 (drop statement: m.ride shows 'Your ride' when summoning)
-- guards Wuber/UI/Rider/HomeMap.lua:431 (drop statement: m.net chip shows when network is offline)
test("mutation b13 phone HomeMap ride banner shows queue position and net chip reflects offline state", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(2)
	local m = UI.state.screens.home.map

	W.ride = { id = "hm1", state = "accepted", position = 1, driver = "Anita Lift", dest = "Stormwind", price = 50000 }
	UI.state.peek = "hm1"
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(has(m.ride.label:GetText(), "You're next"), "pos 1 shows You're next")

	W.ride.position = 2
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(has(m.ride.label:GetText(), "You're 2nd in line"), "pos 2 shows 2nd in line")

	W.ride.state = "summoning"
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(has(m.ride.label:GetText(), "Your ride"), "summoning shows Your ride")

	local origOnNet, origCant = W.OnNetwork, W.net.cantSend
	W.OnNetwork, W.net.cantSend = function() return false end, true -- (2.6.5: offline = out of the channel and can't whisper)
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(m.net:IsShown(), "offline shows the Can't send chip")
	W.OnNetwork, W.net.cantSend = origOnNet, origCant
	T.clean(w)
end)

-- guards Wuber/UI/Rider/HomeMap.lua:236 (cmp ==->~=: clicking ownPin switches to Drive tab)
-- guards Wuber/UI/Rider/HomeMap.lua:239 (drop statement: ownPin saved on m.ownPin)
test("mutation b13 phone HomeMap ownPin appears for active driver beacon and click opens Drive tab", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local UI = W.UI

	local origBeacon = W.DriverBeacon
	W.DriverBeacon = function()
		return {
			dest = "Stormwind", mapID = d.mapID or 1453, x = 0.5, y = 0.5,
			price = 50000, service = "ride", state = "open", team = "solo", seats = 1,
		}
	end
	UI.Toggle(true)
	w:advance(2)
	local m = UI.state.screens.home.map
	ok(m.ownPin and m.ownPin:IsShown(), "ownPin shown when DriverBeacon is on current map")

	d:clickOn(m.ownPin)
	eq(UI.state.tab, "Drive", "clicking ownPin switches to Drive tab")

	W.DriverBeacon = origBeacon
	T.clean(w)
end)

-- guards Wuber/UI/Rider/HomeMap.lua:396 (drop statement: RouteOnMap clears route when no dest)
-- guards Wuber/UI/Rider/HomeMap.lua:398 (cmp ~=->==: RouteOnMap sets m.routed to false when cleared)
-- guards Wuber/UI/Rider/HomeMap.lua:406 (drop statement: RouteOnMap hides destPin when no route)
-- guards Wuber/UI/Rider/HomeMap.lua:437 (drop statement: updateMap hides hero when map art exists)
-- guards Wuber/UI/Rider/HomeMap.lua:521 (drop statement: updateMap hides canvas when map art is nil)
test("mutation b13 phone HomeMap RouteOnMap clears route/destPin and updateMap toggles hero vs canvas", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local W = r.W
	local UI = W.UI

	UI.Toggle(true)
	w:advance(2)
	local m = UI.state.screens.home.map
	ok(not m.hero:IsShown(), "hero hidden when map art exists")
	ok(m.canvas:IsShown(), "canvas shown when map art exists")

	local cleared = false
	local origRoute = W.Map.RouteOnPanel
	W.Map.RouteOnPanel = function(_, from)
		if not from then cleared = true end
		return from and { ok = true } or nil
	end
	m.destPin = r.env.CreateFrame("Frame", nil, m)
	m.destPin:Show()
	m.routed = true
	m.route = { ok = true }
	m.routeDest = nil
	UI.RouteOnMap(m, r.mapID or 1453, 0.5, 0.5, 0, 0, 360, 400)
	ok(cleared, "RouteOnMap calls RouteOnPanel(m, nil, nil) when no route")
	eq(m.routed, false, "m.routed cleared to false")
	ok(not m.destPin:IsShown(), "destPin hidden when no route")

	local origGetLayers = r.env.C_Map and r.env.C_Map.GetMapArtLayers
	if r.env.C_Map then r.env.C_Map.GetMapArtLayers = function() return nil end end
	m.artFor, m.art = nil, nil
	W.Mod("UI.Rider.HomeMap").updateMap(m, {})
	ok(not m.canvas:IsShown(), "canvas hidden when map art is nil")
	ok(m.hero:IsShown(), "hero shown when map art is nil")

	if r.env.C_Map then r.env.C_Map.GetMapArtLayers = origGetLayers end
	W.Map.RouteOnPanel = origRoute
	T.clean(w)
end)

---------------------------------------------------------------------------
-- Wuber/UI/Driver/Wizard.lua guards
---------------------------------------------------------------------------

-- guards Wuber/UI/Driver/Wizard.lua:464 (cmp ==->~=: SaveSummoners calls DR.SetSummoners when present)
-- guards Wuber/UI/Driver/Wizard.lua:467 (local value -> nil: SaveSummoners writes Char().summoners when SetSummoners absent)
test("mutation b13 phone Wizard SaveSummoners persists via DR.SetSummoners or Char().summoners fallback", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	D.ShowScreen("wizard")
	local calledWith
	local origSet = DR.SetSummoners
	DR.SetSummoners = function(list) calledWith = list end
	D.SaveSummoners({ "a", "b" })
	ok(type(calledWith) == "table" and calledWith[1] == "a" and calledWith[2] == "b", "DR.SetSummoners called with copy")

	DR.SetSummoners = nil
	D.SaveSummoners({ "x", "y" })
	local ch = W.Char()
	ok(type(ch.summoners) == "table" and ch.summoners[1] == "x" and ch.summoners[2] == "y", "falls back to Char().summoners")

	DR.SetSummoners = origSet
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Wizard.lua:779 (cmp ==->~=: onBack from step 3 returns to step 1 for solo and step 2 for friends)
-- guards Wuber/UI/Driver/Wizard.lua:788 (cmp ==->~=: Next on step 1 skips step 2 for solo)
-- guards Wuber/UI/Driver/Wizard.lua:792 (local value -> nil: Done sets Char().wizard = true)
-- guards Wuber/UI/Driver/Wizard.lua:794 (cmp ==->~=: Done clears caster when choice is solo)
-- guards Wuber/UI/Driver/Wizard.lua:800 (drop statement: Done switches to console screen)
test("mutation b13 phone Wizard solo skips step 2, backs to step 1, and Done saves wizard and opens console", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	D.ShowScreen("wizard")
	w:advance(1)
	local wiz = D.ui.subs.wizard

	-- Pick "friends" -> Next goes to step 2 -> Skip goes to step 3 -> onBack goes to step 2
	d:clickOn(wiz.choices[2])
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 2, "friends goes to step 2")
	d:clickOn(wiz.skip)
	w:advance(1)
	eq(wiz.step, 3, "step 2 Skip goes to step 3")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 2, "onBack from step 3 with friends returns to step 2")

	-- Back to step 1, pick "solo" -> Next opens Find two clickers (step 2) -> Next goes to step 3 -> onBack returns to step 2 -> step 1
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 1, "onBack from step 2 returns to step 1")
	d:clickOn(wiz.choices[1])
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 2, "solo opens Find two clickers on step 2")
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 3, "step 2 Next goes to step 3")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 2, "onBack from step 3 with solo returns to step 2")
	wiz.onBack()
	w:advance(1)
	eq(wiz.step, 1, "onBack from step 2 with solo returns to step 1")

	-- Finish wizard as solo
	d:clickOn(wiz.next)
	w:advance(1)
	d:clickOn(wiz.next)
	w:advance(1)
	eq(wiz.step, 3, "back to step 3")
	local clearedCaster = false
	local origSetCaster = DR.SetCaster
	DR.SetCaster = function(v) if v == "" then clearedCaster = true end end
	d:clickOn(wiz.next)
	w:advance(1)
	eq(W.Char().wizard, true, "Char().wizard marked true")
	ok(clearedCaster, "solo clears caster on Done")
	eq(D.sub, nil, "Done returns from wizard to console")

	DR.SetCaster = origSetCaster
	T.clean(w)
end)

-- guards Wuber/UI/Driver/Wizard.lua:440 (cmp ==->~=: step 3 lists Warlock crew members and excludes non-Warlock helpers)
test("mutation b13 phone Wizard step 3 summoner list includes Warlock crew and excludes non-Warlocks", function()
	local w = T.newWorld()
	local d = T.driver(w)
	T.settle(w)
	local W = d.W
	local D, DR = W.Driver, W.Drive

	local origCrew = DR.Crew
	DR.Crew = function()
		return {
			{ key = "lockbuddy", name = "LockBuddy", role = "lock", app = true },
			{ key = "magehelper", name = "MageHelper", role = "helper", app = true },
		}
	end
	W.UI.Toggle(true)
	w:advance(2)
	W.UI.SelectTab("Drive")
	D.ShowScreen("wizard", 3)
	w:advance(1)
	local wiz = D.ui.subs.wizard

	local names = {}
	for _, r in ipairs(wiz.summoners and wiz.summoners.list or {}) do
		if r:IsShown() then names[r.name:GetText()] = true end
	end
	ok(names["LockBuddy"], "Warlock crew member listed")
	ok(not names["MageHelper"], "non-Warlock helper excluded")

	DR.Crew = origCrew
	T.clean(w)
end)
