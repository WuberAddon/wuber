-- (2.6.2 step 10b1) YOU ARE OPEN / RIDERS CANNOT SEE YOU / RIDERS SEE YOU AS BUSY / Closed empty queue.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Rider", "Eve Rider"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function hasVisible(a, text)
	for _, t in ipairs(a:visibleTexts()) do
		if plain(t):find(text, 1, true) then return true end
	end
	return false
end

local function setup(opts)
	opts = opts or {}
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local w = T.newWorld()
	local chars = {
		[key(ANA)] = {
			captain = "",
			wizard = true,
			crew = crew,
			price = 10000,
			dest = SPOT,
		},
	}
	local a = w:addClient(ANA, {
		spot = SPOT,
		class = "WARLOCK",
		crewRule = true,
		saved = { Wuber = { coach = true, chars = chars } },
	})
	w:addBot(BEA, { spot = SPOT, class = "MAGE" })
	w:addBot(CAL, { spot = SPOT, class = "MAGE" })
	T.settle(w)
	if opts.group then w:group(opts.group) end
	w:advance(2)
	local W, DR, D = a.W, a.W.Drive, a.W.Driver
	if opts.onCall then DR.SetOpt("crewOnCall", true) end
	if opts.open then DR.SetOpen(true, opts.waitCrew) end
	w:advance(1)
	T.openDrive(a)
	W.UI.ShowDrive("console")
	w:advance(1)
	D.RefreshNow()
	return w, a, W, DR, D
end

test("you are open 1: open and listed shows green header with place and price, and Heard by riders when > 0", function()
	local w, a, W, DR, D = setup({ group = { ANA, BEA, CAL }, open = true })
	local v = D.ui.console
	local hdr = v.openHeader
	ok(hdr and hdr:IsShown(), "open header is shown on console")
	ok(hasVisible(a, "YOU ARE OPEN"), "console shows YOU ARE OPEN")
	ok(hasVisible(a, "YOU ARE OPEN in Undercity for 1g"), "console shows place and price")
	ok(not hasVisible(a, "riders see you"), "no claim that riders see the driver: Wuber cannot know it")

	local tr, tg, tb = hdr.title:GetTextColor()
	ok(tg > tr and tg > tb, "YOU ARE OPEN title is green")

	-- Heard by riders hidden at 0 asking (Q-only checking with nil place stays hidden)
	W.BusyZones.Clear()
	W.BusyZones.Heard(key(EVE), nil)
	D.RefreshNow()
	ok(not hasVisible(a, "asked for a ride"), "the asking line is hidden when only Q checking (asking == 0)")

	-- Heard by riders shown when R with a place increments asking
	W.BusyZones.Heard(key(DAN), SPOT)
	D.RefreshNow()
	ok(hasVisible(a, "1 rider asked for a ride in the last 10 minutes"), "the asking line shows 1 asked")
	ok(not hasVisible(a, "Heard by riders"), "no claim that the riders who asked heard this driver")

	-- Also shown on the mini console
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	local m0 = W.UI.drive and W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	local m = W.UI.drive.mini
	ok(m and m:IsShown() and m.openHeader and m.openHeader:IsShown(), "mini console shows open header")
	eq(plain(m.openHeader.title:GetText()), "YOU ARE OPEN in Undercity for 1g", "mini header text")
	eq(plain(m.openHeader.sub:GetText()), "1 rider asked for a ride in the last 10 minutes", "mini asking line text")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("you are open 2: paused for crew shows red line with Invite my crew and Crew", function()
	local w, a, W, DR, D = setup({ group = { ANA, BEA }, open = true, waitCrew = true })
	eq(DR.AutoPauseReason(), "crew", "paused for crew")
	D.RefreshNow()
	local v = D.ui.console
	local hdr = v.openHeader
	ok(hdr and hdr:IsShown(), "header is shown when paused for crew")
	-- (3.0.0) the red card right over it says what is wrong: the line is not said again, its two buttons stand under that card
	ok(v.reach and v.reach:IsShown(), "the red card is up")
	ok(not hasVisible(a, "RIDERS CANNOT SEE YOU: crew not complete."), "not said a second time under it")
	ok(hdr.invite and hdr.invite:IsShown(), "Invite my crew button is shown")
	ok(hdr.find and hdr.find:IsShown(), "Crew button is shown")
	ok(not hdr.sub:IsShown(), "Heard by riders is hidden while paused for crew")

	-- Clicking Crew opens the Crew page (24 Dec: it looked for strangers on a board before)
	local screen
	local origShow = W.UI.ShowDrive
	W.UI.ShowDrive = function(s) screen = s end
	a:clickOn(hdr.find)
	eq(screen, "crew", "Crew opens the Crew page")
	W.UI.ShowDrive = origShow

	-- Clicking Invite my crew invokes InviteMissingCrew
	local invited = false
	local origInv = DR.InviteMissingCrew
	DR.InviteMissingCrew = function() invited = true return true end
	a:clickOn(hdr.invite)
	eq(invited, true, "Invite my crew calls DR.InviteMissingCrew")
	DR.InviteMissingCrew = origInv

	-- Mini console also shows red header + buttons
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	local m0 = W.UI.drive and W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	local m = W.UI.drive.mini
	ok(m and m:IsShown() and m.openHeader and m.openHeader:IsShown(), "mini console shows crew pause header")
	eq(plain(m.openHeader.title:GetText()), "RIDERS CANNOT SEE YOU: crew not complete.", "mini red text")
	ok(m.openHeader.invite:IsShown(), "mini Invite my crew shown")
	ok(m.openHeader.find:IsShown(), "mini Crew shown")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("you are open 3: crew on call shows busy line with Invite my crew", function()
	local w, a, W, DR, D = setup({ onCall = true, open = true })
	eq(DR.CrewOnCall(), true, "crew is on call")
	D.RefreshNow()
	local v = D.ui.console
	local hdr = v.openHeader
	ok(hdr and hdr:IsShown(), "header is shown when crew on call")
	ok(hasVisible(a, "RIDERS SEE YOU AS BUSY: crew on call"), "on-call busy line shown")
	ok(hdr.invite and hdr.invite:IsShown(), "Invite my crew button is shown")
	ok(not hdr.find:IsShown(), "Crew button is hidden on call")

	-- Mini console also shows on-call header + Invite my crew
	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	local m0 = W.UI.drive and W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	local m = W.UI.drive.mini
	ok(m and m:IsShown() and m.openHeader and m.openHeader:IsShown(), "mini console shows on-call header")
	eq(plain(m.openHeader.title:GetText()), "RIDERS SEE YOU AS BUSY: crew on call", "mini on-call text")
	ok(m.openHeader.invite:IsShown(), "mini Invite my crew shown")
	ok(not m.openHeader.find:IsShown(), "mini Crew hidden")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("you are open 4: closed is said once, by the big button, with no second line and no open header", function()
	local w, a, W, DR, D = setup({ group = { ANA, BEA, CAL }, open = false })
	local v = D.ui.console
	ok(not (v.openHeader and v.openHeader:IsShown()), "open header is hidden when closed")
	local said = 0
	for _, t in ipairs(a:visibleTexts()) do if plain(t) == "Closed" then said = said + 1 end end
	eq(said, 1, "Closed is said once")
	eq(plain(v.slot.title:GetText()), "Closed", "by the big button")
	ok(not hasVisible(a, "Riders who ask show up here"), "no second line 'Riders who ask show up here' when closed")
	ok(not v.empty.sub:IsShown(), "empty sub line is hidden when closed")

	-- When manually paused while open, open header is hidden (not open and listed)
	DR.SetOpen(true)
	DR.SetPaused(true)
	D.RefreshNow()
	ok(not (v.openHeader and v.openHeader:IsShown()), "open header is hidden when manually paused")

	-- In raid mode while open, open header is hidden
	DR.SetPaused(false)
	DR.SetMode("raid")
	D.RefreshNow()
	ok(not (v.openHeader and v.openHeader:IsShown()), "open header is hidden in raid mode")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("you are open 5: mini console Crew opens main window on the Crew page when main window is closed", function()
	local w, a, W, DR, D = setup({ group = { ANA, BEA }, open = true, waitCrew = true })
	eq(DR.AutoPauseReason(), "crew", "paused for crew")
	-- Close the main window so only the floating mini console is visible
	W.UI.Toggle(false)
	w:advance(1)
	ok(not W.UI.IsShown(), "main window is closed")

	DR.Button.Floating = function() return true end
	DR.button = DR.button or a.env.WuberDriveButton
	H.state[DR.button].shown = true
	local m0 = W.UI.drive and W.UI.drive.mini
	if m0 then m0.dirty = true end
	D.UpdateMini()
	local m = W.UI.drive.mini
	ok(m and m:IsShown() and m.openHeader and m.openHeader:IsShown(), "mini console shows crew pause header")
	ok(m.openHeader.find and m.openHeader.find:IsShown(), "mini Crew is shown")

	a:clickOn(m.openHeader.find)
	w:advance(1)
	ok(W.UI.IsShown(), "clicking Crew on mini console opens the main window")
	eq(W.UI.state and W.UI.state.tab, "Drive", "clicking Crew on mini console selects the Drive tab")
	eq(D.CurrentScreen(), "crew", "and there the Crew page")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
