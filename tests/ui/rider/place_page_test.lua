-- Tests of 2.6.3 step 03a: Place page, Finding screen, UI.ArmPlaceRequest, and bookMaxGold limit.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA = T.ANA, T.BEA
local function said(part) return part:IsShown() and part.text:GetText() or "" end -- (the words the player sees in it)

-- Helper: click a named global secure button via the client's topmost-frame click helper.
local function clickGlobal(r, name)
	local b = r.env[name]
	ok(b ~= nil, name .. " exists")
	ok(b:IsShown(), name .. " is shown")
	r:clickOn(b)
	return b
end

local function makeDriver(w, name, dest, price)
	local d = T.driver(w, name, { spot = dest, netOnly = true })
	T.goOnline(d, { price = price })
	return d
end

test("ui.rider.place_page: bookMaxGold defaults to 10 on new and old saved files, clamps 1..20", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	eq(W.DEFAULTS.bookMaxGold, 10, "default in W.DEFAULTS is 10")
	eq(W.db.bookMaxGold, 10, "new saved file gets 10")
	-- Old saved file (bookMaxGold missing)
	r.env.WuberDB.bookMaxGold = nil
	W.InitDB()
	eq(W.db.bookMaxGold, 10, "old saved file gets 10")
	-- Clamp low
	r.env.WuberDB.bookMaxGold = 0
	W.InitDB()
	eq(W.db.bookMaxGold, 1, "clamps 0 to 1")
	r.env.WuberDB.bookMaxGold = -5
	W.InitDB()
	eq(W.db.bookMaxGold, 1, "clamps -5 to 1")
	-- Clamp high
	r.env.WuberDB.bookMaxGold = 25
	W.InitDB()
	eq(W.db.bookMaxGold, 20, "clamps 25 to 20")
	-- Rounds fractional
	r.env.WuberDB.bookMaxGold = 7.6
	W.InitDB()
	eq(W.db.bookMaxGold, 8, "rounds 7.6 to 8")
	T.clean(w)
end)

test("ui.rider.place_page: the most a place's button says is 10g, or the cheapest fare there when all ask more; a saved limit is not read", function()
	local w = T.newWorld()
	local r = T.rider(w, nil, { money = 5000000 }) -- (enough for all: whom the purse can't pay is left out too)
	local W = r.W
	W.Booking.ON = true
	local d1 = makeDriver(w, ANA, "Booty Bay", 50000)
	makeDriver(w, BEA, "Booty Bay", 150000)
	T.settle(w)
	for _, saved in ipairs({ 1, 10, 20 }) do
		W.db.bookMaxGold = saved
		W.UI.Show("place", "Booty Bay")
		W.UI.RefreshNow()
		local label = W.UI.state.screens.confirm.request.label:GetText() or ""
		ok(label:find("5g", 1, true) and not label:find("15g", 1, true), "5g, with " .. saved .. "g saved: " .. label)
	end
	d1.W.Drive.SetPrice(120000)
	w:advance(6)
	T.settle(w)
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	local label = W.UI.state.screens.confirm.request.label:GetText() or ""
	ok(label:find("12g", 1, true) and not label:find("15g", 1, true), "all ask more: the cheapest of them, " .. label)
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: UI.Show('place') opens place page, Request clicks WuberRequestButton, and drivers over 10g are no dead end", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	local d1 = makeDriver(w, ANA, "Booty Bay", 10000)
	local d2 = makeDriver(w, BEA, "Booty Bay", 20000)
	T.settle(w)

	W.db.bookMaxGold = 10
	ok(W.UI.Show("place", "Booty Bay"), "UI.Show('place', 'Booty Bay') returns true")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "confirm", "screen is confirm in place mode")
	eq(W.UI.state.placeName, "Booty Bay", "placeName is Booty Bay")
	local scr = W.UI.state.screens.confirm
	ok((scr.request.label:GetText() or ""):find("up to 2g", 1, true) ~= nil, "button names highest real price under limit (up to 2g)")
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	clickGlobal(r, "WuberRequestButton")
	local bs = W.Booking.State()
	eq(bs.active, true, "clicking WuberRequestButton started booking")
	eq(bs.place, "Booty Bay", "started for Booty Bay")
	eq(bs.maxCopper, 20000, "up to the 2g the button said")

	-- Cancel; both drivers ask more than 10g (3.0.0: until then the page was a dead end that named a limit)
	W.Booking.Cancel()
	d1.W.Drive.SetPrice(120000)
	d2.W.Drive.SetPrice(150000)
	w:advance(6)
	T.settle(w)
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	local label = scr.request.label:GetText() or ""
	ok(label:find("12g", 1, true) or label:find("You need", 1, true), "the fare, or what is missing: " .. label)
	ok(not scr.help:IsShown(), "nothing to set anywhere")
	ok(#r:findText("limit", false, true) == 0, "and no word about a limit: " .. T.list(r:visibleTexts()):sub(1, 400))
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: UI.ArmPlaceRequest works outside Confirm and on UIParent with window hidden and in combat", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	ok(type(W.UI.ArmPlaceRequest) == "function", "UI.ArmPlaceRequest exists")
	local ext = r.env.CreateFrame("Button", "TestPlaceBtn", r.env.UIParent)
	ext:SetSize(140, 36)
	ext:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	ext:Show()
	if not r.env.WuberRequestButton then W.UI.Show("home") end
	if W.UI.IsShown() then W.UI.Toggle(false) end
	eq(W.UI.IsShown(), false, "Wuber window is hidden")

	W.UI.ArmPlaceRequest(ext, "Booty Bay")
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	clickGlobal(r, "WuberRequestButton")
	eq(W.Booking.State().active, true, "clicking WuberRequestButton over UIParent button starts booking")
	eq(W.Booking.State().place, "Booty Bay", "started for Booty Bay")

	-- Reset and test combat starting while UIParent button is shown
	W.Booking.Cancel()
	W.UI.ArmPlaceRequest(ext, "Booty Bay")
	w:enterCombat(r)
	r:clickOn(ext)
	eq(W.Booking.State().active, true, "in-combat click over UIParent button starts booking")
	w:leaveCombat(r)
	W.Booking.Cancel()
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: Finding screen shows lines, 20s timer restarts, no Sorry between asks, late invite, Cancel", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	makeDriver(w, BEA, "Booty Bay", 20000)
	T.settle(w)

	W.UI.Show("place", "Booty Bay")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.Booking.Start("Booty Bay", 100000)
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "screen is finding")
	local fscr = W.UI.state.screens.finding
	local first = W.Booking.State().asking
	ok(first ~= nil, "asking first driver")
	ok((fscr.sub:GetText() or ""):find("Asking " .. first.name, 1, true) ~= nil, "Finding shows Asking " .. first.name)

	-- Advance 15 s -> 5 s left (20s BOOK_STEP timer, not 40s)
	w:advance(15)
	fscr.frameTick()
	eq(fscr.left:GetText(), "5 s", "timer uses 20s BOOK_STEP, 5 s left after 15 s")

	-- Advance 6 s -> 20s timeout moves to second driver without showing Sorry!
	w:advance(6)
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "no Sorry screen while W.Booking.State().active is true")
	fscr.frameTick()
	eq(fscr.left:GetText(), "19 s", "timer restarted at 20s BOOK_STEP for second driver")
	ok(fscr.tries:IsVisible() and (fscr.tries:GetText() or ""):find("no answer", 1, true) ~= nil, "Finding shows no answer for first driver")

	-- Late invite flag
	eq(fscr.lateInvite:IsShown(), false, "late invite line hidden when false")
	local origState = W.Booking.State
	W.Booking.State = function()
		local st = origState()
		st.lateInvite = true
		return st
	end
	W.UI.RefreshNow()
	eq(fscr.lateInvite:IsShown(), true, "late invite line shown when true")
	eq(fscr.lateInvite:GetText(), "That invite is from a driver who answered too late.", "late invite words match preview")
	W.Booking.State = origState

	-- Cancel via WuberCancelButton
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	clickGlobal(r, "WuberCancelButton")
	eq(W.Booking.State().active, false, "booking is no longer active after WuberCancelButton")

	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: W.Booking.ON = false keeps single-driver Confirm and 40s Finding untouched", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = false
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)
	local key = W.Key(ANA)
	W.UI.Show("confirm", key)
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "confirm", "single-driver confirm opens")
	local scr = W.UI.state.screens.confirm
	ok((scr.request.label:GetText() or ""):find("1g", 1, true) ~= nil, "single-driver button shows 1g")
	W.ride = { id = "r1", state = "requesting", dest = "Booty Bay", driver = ANA, short = "Ana", driverKey = key, at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "finding screen opens")
	local fscr = W.UI.state.screens.finding
	eq(fscr.sub:GetText(), "Waiting for Ana to accept...", "single-driver Finding text untouched")
	fscr.frameTick()
	eq(fscr.left:GetText(), "40 s", "single-driver Finding timer stays 40 s")
	T.clean(w)
end)

-- Fix Round 1 proof tests (findings 1-6)

test("ui.rider.place_page: [proof 1] unfolded Mod.sideUpdate keeps place routeDest on UI.Show('place')", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	W.db.pos = { "TOPLEFT", "TOPLEFT", 200, -60 }
	W.UI.Toggle(true)
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.state.coaching = false
	W.UI.state.splashed = true
	W.UI.Show("confirm", W.Key(ANA))
	W.UI.RefreshNow()
	W.UI.Fold.Fits = function() return true end
	if not W.UI.Fold.IsUnfolded() then W.UI.Fold.Toggle(); w:advance(3) end
	ok(W.UI.Fold.IsUnfolded(), "window is unfolded")

	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	local scr = W.UI.state.screens.confirm
	eq(scr.map.routeDest, "Booty Bay", "sideUpdate keeps routeDest as Booty Bay in place mode")
	eq(W.Mod("UI.Rider.Confirm").side.dest, "Booty Bay", "side.dest is Booty Bay in place mode")
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: [proof 2] single-driver Confirm wins over armed UIParent button in overlayTarget('request')", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	makeDriver(w, BEA, "Ratchet", 10000)
	T.settle(w)

	local ext = r.env.CreateFrame("Button", "TestPlaceBtn2", r.env.UIParent)
	ext:SetSize(140, 36)
	ext:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	ext:Show()
	W.db.pos = { "TOPLEFT", "TOPLEFT", 200, -60 }
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.ArmPlaceRequest(ext, "Booty Bay")

	local beaKey = W.Key(BEA)
	W.UI.Show("confirm", beaKey)
	W.UI.RefreshNow()
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	local scr = W.UI.state.screens.confirm
	eq(r.env.WuberRequestButton.pill, scr.request, "WuberRequestButton sits on Confirm's request pill, not armed UIParent button")
	w:advance(0.5) -- (3.0.0: Request takes no click in its first 0.4 s on the screen)
	clickGlobal(r, "WuberRequestButton")
	eq(W.Booking.State().active, false, "single-driver Confirm click did not start Booking")
	ok(W.ride ~= nil and W.ride.driverKey == beaKey, "single-driver Confirm click requested BEA")
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: [proof 3] blocked armed UIParent button outside Confirm toasts placeBlock reason, not offline driver", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	local d1 = makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	local ext = r.env.CreateFrame("Button", "TestPlaceBtn3", r.env.UIParent)
	ext:SetSize(140, 36)
	ext:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	ext:Show()
	W.db.pos = { "TOPLEFT", "TOPLEFT", 200, -60 }
	W.UI.Show("home")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.Toggle(false)
	W.UI.ArmPlaceRequest(ext, "Booty Bay")
	eq(r.env.WuberRequestButton.pill, ext, "WuberRequestButton sits on armed UIParent button")

	-- Raise driver price over limit so placeBlock("Booty Bay") == "nobody"
	d1.W.Drive.SetPrice(200000)
	w:advance(6)
	T.settle(w)

	local lastToast
	local origToast = W.UI.Toast
	W.UI.Toast = function(msg, ...) lastToast = msg; return origToast(msg, ...) end
	clickGlobal(r, "WuberRequestButton")
	W.UI.Toast = origToast
	-- (3.0.0: a button that said no price asks nobody over 10g, and says what is in the way)
	eq(W.Booking.State().active == true, false, "nobody is asked for 20g")
	ok(lastToast == W.L["You don't have enough gold for this ride."] or lastToast == W.L["Their price has just changed."], "blocked armed button toasts placeBlock reason, not offline driver: " .. tostring(lastToast))
	W.Booking.ON = false
	T.clean(w)
end)

-- (3.0.0) The only driver went in the moment before the click: the warning spoke of a price limit the player never set.
test("ui.rider.place_page: the only driver goes just before the click: told that it has just changed, and nobody is asked", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)
	W.UI.Show("place", "Booty Bay")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	w:advance(0.5)
	local toast, real
	real, W.UI.Toast = W.UI.Toast, function(msg, ...) toast = msg return real(msg, ...) end
	W.drivers = {}
	clickGlobal(r, "WuberRequestButton")
	W.UI.Toast = real
	eq(toast, "That has just changed. Look again.")
	eq(W.Booking.State().active == true, false, "nobody is asked")
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: [proof 4] placeBlock uses W.SamePlace and skips hidden drivers", function()
	local w = T.newWorld()
	-- (Stormwind is an Alliance town: the rider is Alliance, since the one side rule refuses another faction's own town)
	local r = T.rider(w, nil, { faction = "Alliance", spot = "Ironforge" })
	local W = r.W
	W.Booking.ON = true
	-- Driver at "Stormwind" while place is alias "sw"; rider in a group not with driver
	local d1 = T.driver(w, ANA, { spot = "Stormwind", netOnly = true, faction = "Alliance" })
	T.goOnline(d1, { price = 10000 })
	T.settle(w)
	local other = w:addClient("OtherGuy", { spot = "Ironforge", faction = "Alliance" })
	w:group({ W.myName, "OtherGuy" })

	W.UI.Show("place", "sw")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.UI.RefreshNow()
	local scr = W.UI.state.screens.confirm
	ok(said(scr.stop):find("group", 1, true) ~= nil, "placeBlock matches Stormwind alias 'sw' and returns group warning")

	-- Hide ANA: hidden driver must NOT trigger group warning
	W.HideDriver(W.Key(ANA), true)
	W.UI.RefreshNow()
	ok(not said(scr.stop):find("group", 1, true), "hidden driver does not trigger group warning")
	W.HideDriver(W.Key(ANA), false)
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: [proof 5] Finding screen group warning does not overlap wrapped multi-driver sub text", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, "Alexandrina", "Booty Bay", 10000)
	makeDriver(w, "Bartholome", "Booty Bay", 20000)
	makeDriver(w, "Chrysanthe", "Booty Bay", 30000)
	makeDriver(w, "Demetriusx", "Booty Bay", 40000)
	T.settle(w)
	W.UI.Show("place", "Booty Bay")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.Booking.Start("Booty Bay", 100000)
	local other = w:addClient("OtherGuy", { spot = "Orgrimmar" })
	w:group({ W.myName, "OtherGuy" })
	-- Long localized text so 3 drivers wrap s.sub to 4 lines
	local origAsk = W.L["%s · no answer"]
	W.L["%s · no answer"] = "%s · leider keine Antwort erhalten im Moment (Zeit abgelaufen, naechster Fahrer wird gefragt)"
	-- Advance past 2 drivers so findingLines wraps to 3+ lines
	w:advance(21)
	w:advance(21)
	W.UI.RefreshNow()
	W.L["%s · no answer"] = origAsk
	local fscr = W.UI.state.screens.finding
	ok(fscr.group:IsShown(), "group warning is shown on Finding")
	ok(fscr.group:GetTop() < fscr.left:GetBottom(), "group warning sits below s.left (top=" .. tostring(fscr.group:GetTop()) .. ", leftBottom=" .. tostring(fscr.left:GetBottom()) .. ")")
	W.Booking.Cancel()
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: [proof 6] Finding frameTick does not call W.Mod('Net.Base') or W.Booking.State() per frame", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 10000)
	T.settle(w)

	W.UI.Show("place", "Booty Bay")
	if W.UI.state.splashing then W.UI.EndSplash() end
	W.Booking.Start("Booty Bay", 100000)
	W.UI.RefreshNow()
	local fscr = W.UI.state.screens.finding

	local modCalls, stateCalls = 0, 0
	local origMod, origState = W.Mod, W.Booking.State
	W.Mod = function(...) modCalls = modCalls + 1; return origMod(...) end
	W.Booking.State = function(...) stateCalls = stateCalls + 1; return origState(...) end
	for _ = 1, 5 do fscr.frameTick() end
	W.Mod, W.Booking.State = origMod, origState

	eq(modCalls, 0, "frameTick makes 0 W.Mod calls")
	eq(stateCalls, 0, "frameTick makes 0 W.Booking.State calls")
	W.Booking.Cancel()
	W.Booking.ON = false
	T.clean(w)
end)
