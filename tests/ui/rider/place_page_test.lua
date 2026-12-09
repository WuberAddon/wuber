-- Tests of 2.6.3 step 03a: Place page, Finding screen, UI.ArmPlaceRequest, and bookMaxGold limit.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- Helper: click a named global secure button via the client's topmost-frame click helper.
local function clickGlobal(r, name)
	local b = r.env[name]
	ok(b ~= nil, name .. " exists")
	ok(b:IsShown(), name .. " is shown")
	r:clickOn(b)
	return b
end

-- Helper: install a minimal W.Booking stub if step 02 has not merged onto this branch yet.
-- Once 02 merges, W.Booking is real and this helper is a no-op.
local function ensureBookingStub(r, W, drivers)
	if W.Booking then
		local orig = W.Booking.ON
		W.Booking.ON = true
		return function() W.Booking.ON = orig end, nil
	end
	local state = {
		active = false, place = nil, maxCopper = nil, list = {},
		asking = nil, declined = {}, accepted = nil, lateInvite = false, status = nil,
	}
	local calls = { start = {}, cancel = 0 }
	W.NETK = W.NETK or {}
	W.NETK.BOOK_STEP = W.NETK.BOOK_STEP or 20
	W.NETK.BOOK_MAX = W.NETK.BOOK_MAX or 3
	W.Booking = {
		ON = true,
		Plan = function(place, maxCopper)
			local picks = {}
			local all = {}
			for _, d in ipairs(drivers or {}) do
				if d.dest == place and d.state == "open" and (not maxCopper or d.price <= maxCopper) then
					all[#all + 1] = d
					if #picks < 3 then
						picks[#picks + 1] = { key = d.key, name = d.name, price = d.price, addr = d.addr or d.name, driver = d }
					end
				end
			end
			return { place = place, maxCopper = maxCopper, drivers = picks, count = #all }
		end,
		Start = function(place, maxCopper)
			calls.start[#calls.start + 1] = { place = place, maxCopper = maxCopper }
			local plan = W.Booking.Plan(place, maxCopper)
			if #plan.drivers == 0 then return nil, "nobody" end
			state.active = true
			state.place = place
			state.maxCopper = maxCopper
			state.list = plan.drivers
			state.asking = plan.drivers[1]
			state.declined = {}
			state.accepted = nil
			state.lateInvite = false
			state.status = "asking"
			W.ride = {
				id = "book-1", state = "requesting", dest = place,
				driver = plan.drivers[1].name, short = plan.drivers[1].name,
				driverKey = plan.drivers[1].key, price = plan.drivers[1].price,
				at = r.env.GetTime(),
			}
			W.Fire("RIDE")
			return W.ride
		end,
		Cancel = function()
			calls.cancel = calls.cancel + 1
			local was = state.active
			state.active = false
			state.status = "cancelled"
			W.ride = nil
			W.Fire("RIDE")
			return was
		end,
		State = function() return state end,
	}
	return function() W.Booking = nil end, calls, state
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
	local drivers = {
		{ key = "vex", name = "Vex", dest = "Booty Bay", price = 50000, state = "open", team = 3 },
		{ key = "mia", name = "Mia", dest = "Booty Bay", price = 150000, state = "open", team = 3 },
	}
	local restore = ensureBookingStub(r, W, drivers)
	W.UI.Show("settings")
	local ctl = W.UI.settings and W.UI.settings.controls and W.UI.settings.controls.bookMaxGold
	ok(ctl ~= nil, "bookMaxGold slider exists in Settings")
	eq(ctl.value, 10, "slider starts at 10")
	-- At 10g, only Vex (5g) is under limit; Mia (15g) is excluded
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	local scr = W.UI.state.screens.confirm
	eq(#w.errors, 0, "no errors: " .. tostring(w.errors[1]))
	ok((scr.request.label:GetText() or ""):find("5g", 1, true) ~= nil, "at 10g limit, button shows highest under-limit price 5g (got: " .. tostring(scr.request.label:GetText()) .. ")")
	-- Change slider to 15g: Mia (15g) is now included
	ctl:SetValue(15)
	w:advance(0.1)
	eq(W.db.bookMaxGold, 15, "slider updated W.db.bookMaxGold to 15")
	W.UI.RefreshNow()
	ok((scr.request.label:GetText() or ""):find("15g", 1, true) ~= nil, "at 15g limit, button now shows 15g")
	restore()
	T.clean(w)
end)

test("ui.rider.place_page: UI.Show('place') opens place page, Request clicks WuberRequestButton, under-limit message links to Settings", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local drivers = {
		{ key = "vex", name = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3 },
		{ key = "mia", name = "Mia", dest = "Booty Bay", price = 20000, state = "open", team = 3 },
		{ key = "lux", name = "Lux", dest = "Booty Bay", price = 150000, state = "open", team = 3 },
	}
	for _, d in ipairs(drivers) do W.drivers[d.key] = d end
	local restore, calls = ensureBookingStub(r, W, drivers)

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
	eq(#calls.start, 1, "clicking WuberRequestButton called W.Booking.Start once")
	eq(calls.start[1].place, "Booty Bay", "started for Booty Bay")
	eq(calls.start[1].maxCopper, 100000, "started with maxCopper 10g (100000)")

	-- Cancel so we can test no-driver-under-limit
	W.Booking.Cancel()
	drivers[1].price = 120000
	drivers[2].price = 150000
	W.UI.Show("place", "Booty Bay")
	W.UI.RefreshNow()
	eq(scr.request.inactive, true, "request button inactive when no open driver under limit")
	ok(scr.warn:IsShown() and (scr.warn:GetText() or ""):find("10g", 1, true) ~= nil, "warn names the 10g limit")
	ok(scr.limitLink and scr.limitLink:IsShown(), "limit link to Settings is shown")
	scr.limitLink:Click()
	eq(W.UI.state.settingsOpen, true, "limit link opens Settings")
	restore()
	T.clean(w)
end)

test("ui.rider.place_page: UI.ArmPlaceRequest works outside Confirm and on UIParent with window hidden and in combat", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local drivers = {
		{ key = "vex", name = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3, at = r.env.GetTime() },
	}
	W.drivers.vex = drivers[1]
	local restore, calls = ensureBookingStub(r, W, drivers)

	ok(type(W.UI.ArmPlaceRequest) == "function", "UI.ArmPlaceRequest exists")
	local ext = r.env.CreateFrame("Button", "TestPlaceBtn", r.env.UIParent)
	ext:SetSize(140, 36)
	ext:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	ext:Show()
	-- Ensure Wuber's main window is hidden
	if not r.env.WuberRequestButton then
		W.UI.Show("home")
	end
	if W.UI.IsShown() then W.UI.Toggle(false) end
	eq(W.UI.IsShown(), false, "Wuber window is hidden")

	W.UI.ArmPlaceRequest(ext, "Booty Bay")
	clickGlobal(r, "WuberRequestButton")
	eq(#calls.start, 1, "clicking WuberRequestButton over UIParent button starts booking")
	eq(calls.start[1].place, "Booty Bay", "started for Booty Bay")

	-- Reset and test combat starting while UIParent button is shown
	W.Booking.Cancel()
	W.UI.ArmPlaceRequest(ext, "Booty Bay")
	w:enterCombat(r)
	-- Combat starting while shown blocks nothing: clicking still starts booking
	r:clickOn(ext)
	eq(#calls.start, 2, "in-combat click over UIParent button starts booking")
	w:leaveCombat(r)

	restore()
	T.clean(w)
end)

test("ui.rider.place_page: Finding screen shows lines, 20s timer restarts, no Sorry between asks, late invite, Cancel", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	local drivers = {
		{ key = "vex", name = "Vex", dest = "Orgrimmar", price = 10000, state = "open", team = 3 },
		{ key = "mia", name = "Mia", dest = "Orgrimmar", price = 20000, state = "open", team = 3 },
	}
	for _, d in ipairs(drivers) do W.drivers[d.key] = d end
	local restore, calls, state = ensureBookingStub(r, W, drivers)

	W.UI.Show("place", "Orgrimmar")
	W.Booking.Start("Orgrimmar", 100000)
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "screen is finding")
	local fscr = W.UI.state.screens.finding
	ok((fscr.sub:GetText() or ""):find("Asking Vex", 1, true) ~= nil, "Finding shows Asking Vex")

	-- Advance 15 s -> 5 s left (20s BOOK_STEP timer, not 40s)
	w:advance(15)
	fscr.frameTick()
	eq(fscr.left:GetText(), "5 s", "timer uses 20s BOOK_STEP, 5 s left after 15 s")

	-- Simulate Vex no answer, moving to Mia: W.ride briefly nil or declined while active == true -> NO Sorry screen!
	state.declined = { { key = "vex", name = "Vex", reason = "timeout" } }
	state.asking = drivers[2]
	W.ride = { id = "book-1", state = "timeout", dest = "Orgrimmar", driver = "Vex", short = "Vex" }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "no Sorry screen while W.Booking.State().active is true")

	-- Start Mia's ride -> timer restarts to 20 s
	local tNow = r.env.GetTime()
	W.ride = { id = "book-2", state = "requesting", dest = "Orgrimmar", driver = "Mia", short = "Mia", driverKey = "mia", at = tNow }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	fscr.frameTick()
	eq(fscr.left:GetText(), "20 s", "timer restarts to 20 s for second driver")
	ok((fscr.sub:GetText() or ""):find("no answer", 1, true) ~= nil, "Finding shows no answer for Vex")
	ok((fscr.sub:GetText() or ""):find("Asking Mia", 1, true) ~= nil, "Finding shows Asking Mia")

	-- Late invite flag
	eq(fscr.lateInvite:IsShown(), false, "late invite line hidden when false")
	state.lateInvite = true
	W.UI.RefreshNow()
	eq(fscr.lateInvite:IsShown(), true, "late invite line shown when true")
	eq(fscr.lateInvite:GetText(), "That invite is from a driver who answered too late.", "late invite words match preview")

	-- Cancel via WuberCancelButton
	W.UI.state.animUntil = 0
	W.UI.SyncSecure()
	clickGlobal(r, "WuberCancelButton")
	eq(calls.cancel, 1, "clicking WuberCancelButton calls W.Booking.Cancel")
	eq(state.active, false, "booking is no longer active")

	restore()
	T.clean(w)
end)

test("ui.rider.place_page: W.Booking.ON = false keeps single-driver Confirm and 40s Finding untouched", function()
	local w = T.newWorld()
	local r = T.rider(w)
	local W = r.W
	if W.Booking then W.Booking.ON = false end
	W.drivers.vex = { key = "vex", name = "Vex", dest = "Booty Bay", price = 10000, state = "open", team = 3, service = "Vex's Portal", at = r.env.GetTime() }
	W.UI.Show("confirm", "vex")
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "confirm", "single-driver confirm opens")
	local scr = W.UI.state.screens.confirm
	ok((scr.request.label:GetText() or ""):find("1g", 1, true) ~= nil, "single-driver button shows 1g")
	W.ride = { id = "r1", state = "requesting", dest = "Booty Bay", driver = "Vex", short = "Vex", driverKey = "vex", at = r.env.GetTime() }
	W.Fire("RIDE")
	W.UI.RefreshNow()
	eq(W.UI.state.screen, "finding", "finding screen opens")
	local fscr = W.UI.state.screens.finding
	eq(fscr.sub:GetText(), "Waiting for Vex to accept...", "single-driver Finding text untouched")
	fscr.frameTick()
	eq(fscr.left:GetText(), "40 s", "single-driver Finding timer stays 40 s")
	T.clean(w)
end)
