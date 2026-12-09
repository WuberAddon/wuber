-- Tests of 2.6.3 step 03a: Place page, Finding screen, UI.ArmPlaceRequest, and bookMaxGold limit.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA = T.ANA, T.BEA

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

test("ui.rider.place_page: price limit slider on Riding page updates bookMaxGold and filters drivers", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	W.Booking.ON = true
	makeDriver(w, ANA, "Booty Bay", 50000)
	makeDriver(w, BEA, "Booty Bay", 150000)
	T.settle(w)

	W.UI.Show("settings")
	local ctl = W.UI.settings and W.UI.settings.controls and W.UI.settings.controls.bookMaxGold
	ok(ctl ~= nil, "bookMaxGold slider exists in Settings")
	eq(ctl.value, 10, "slider starts at 10")
	-- At 10g, only ANA (5g) is under limit; BEA (15g) is excluded
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	local scr = W.UI.state.screens.confirm
	ok((scr.request.label:GetText() or ""):find("5g", 1, true) ~= nil, "at 10g limit, button shows highest under-limit price 5g (got: " .. tostring(scr.request.label:GetText()) .. ")")
	-- Change slider to 15g: BEA (15g) is now included
	ctl:SetValue(15)
	w:advance(0.1)
	eq(W.db.bookMaxGold, 15, "slider updated W.db.bookMaxGold to 15")
	W.UI.RefreshNow()
	ok((scr.request.label:GetText() or ""):find("15g", 1, true) ~= nil, "at 15g limit, button now shows 15g (got: " .. tostring(scr.request.label:GetText()) .. ")")
	W.Booking.ON = false
	T.clean(w)
end)

test("ui.rider.place_page: UI.Show('place') opens place page, Request clicks WuberRequestButton, under-limit message links to Settings", function()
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
	clickGlobal(r, "WuberRequestButton")
	local bs = W.Booking.State()
	eq(bs.active, true, "clicking WuberRequestButton started booking")
	eq(bs.place, "Booty Bay", "started for Booty Bay")
	eq(bs.maxCopper, 100000, "started with maxCopper 10g (100000)")

	-- Cancel and set limit to 1g when drivers are 12g/15g -> nobody under limit
	W.Booking.Cancel()
	d1.W.Drive.SetPrice(120000)
	d2.W.Drive.SetPrice(150000)
	w:advance(6)
	T.settle(w)
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	eq(scr.request.inactive, true, "request button inactive when no open driver under limit")
	ok(scr.warn:IsShown() and (scr.warn:GetText() or ""):find("10g", 1, true) ~= nil, "warn names the 10g limit")
	ok(scr.limitLink and scr.limitLink:IsShown(), "limit link to Settings is shown")
	r:clickOn(scr.limitLink)
	eq(W.UI.state.settingsOpen, true, "limit link opens Settings")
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
	ok((fscr.sub:GetText() or ""):find("no answer", 1, true) ~= nil, "Finding shows no answer for first driver")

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
