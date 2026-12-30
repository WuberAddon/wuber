-- Cases taken out of tests/probes2/b20_button_probes_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...

local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local Lib = assert(loadfile(T.dir .. "/buttons/lib.lua"))(T)

local function isShown(f)
	return f ~= nil and f.IsShown ~= nil and f:IsShown() == true
end

local function isVisible(f)
	return f ~= nil and f.IsVisible ~= nil and f:IsVisible() == true
end

local function hasText(c, needle)
	for _, t in ipairs(c:visibleTexts()) do
		if tostring(t):find(needle, 1, true) then return true end
	end
	return false
end

local function assertTopmost(c, region, label, allowOverlay)
	ok(isVisible(region), label .. ": region is visible")
	local r = H.rect(region)
	ok(r and r.w > 0 and r.h > 0, label .. ": region has positive rect")
	local cx, cy = r.l + r.w / 2, r.b + r.h / 2
	local taker = c:frameAt(cx, cy)
	ok(taker ~= nil, label .. ": frameAt found a topmost frame")
	if allowOverlay and taker == allowOverlay then
		return taker
	end
	ok(taker == region or Lib.isUnder(taker, region),
		label .. ": topmost frame at centre is " .. Lib.describe(taker) .. ", expected " .. Lib.describe(region))
	return taker
end

local function openRiderHome(ctx)
	local W, w = ctx.W, ctx.w
	W.db.coach = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.EndCoach()
	W.UI.SelectTab("Ride")
	W.UI.Show("home")
	w:advance(0.8)
	W.UI.Refresh(true)
	w:advance(0.6)
	return W.UI.state.screens.home
end

---------------------------------------------------------------------------
-- 2. UI/Rider/HeardRows.lua + UI/Secure.lua: Heard in chat Whisper button
---------------------------------------------------------------------------

test("probes2 b20 HeardRows: Whisper button clicks through WuberHeardButton, sends whisper, updates row, and blocks in combat", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	w:addBot("Cal Seller", { class = "WARLOCK" })
	w:addBot("Bea Seller", { class = "WARLOCK" })
	W.db.heardSellers = true

	local s = openRiderHome(ctx)
	w:chatFrom("Cal Seller", "WTS summons to Undercity 2g", "CHANNEL", "Trade")
	w:advance(0.2)
	w:chatFrom("Bea Seller", "WTS summons to Stratholme", "CHANNEL", "Trade")
	w:advance(2.5)

	ok(hasText(c, "Heard in chat"), "Heard in chat heading is visible")
	ok(hasText(c, "Not Wuber drivers. Wuber can't check what they wrote in public chat."), "non-driver warning is visible")
	ok(hasText(c, "Cal Seller") and hasText(c, "Bea Seller"), "both sellers listed")

	-- Most recently heard seller (Bea Seller) is row 1; Cal Seller is row 2
	local row1 = s.heardPool and s.heardPool[1]
	local row2 = s.heardPool and s.heardPool[2]
	ok(row1 and row1.button and row2 and row2.button, "both heard rows have Whisper buttons")
	c:scrollIntoView(row1.button)
	w:advance(1.2)
	W.UI.SyncSecure()

	local heardOverlay = c.env.WuberHeardButton
	ok(heardOverlay ~= nil and isVisible(heardOverlay), "WuberHeardButton secure overlay is placed over Whisper")
	assertTopmost(c, row1.button, "Heard row 1 Whisper button", heardOverlay)

	local whispers0 = #w.whispers
	c:clickOn(row1.button)
	w:advance(0.8)
	eq(#w.whispers - whispers0, 1, "clicking Whisper sent exactly 1 whisper")
	eq(w.whispers[#w.whispers].to, "Bea Seller", "whisper sent to newest seller Bea Seller")
	eq(w.whispers[#w.whispers].text, "WTB summon to Stratholme", "no-price seller gets plain WTB line")
	ok(hasText(c, "Whispered. Watch your chat for the answer."), "row updated to Whispered confirmation")
	eq(row1.button.inactive, true, "row 1 Whisper button greyed out after click")
	eq(heardOverlay:GetAttribute("macrotext") or "", "", "WuberHeardButton macrotext cleared after click")

	-- In combat, clicking the second unwhispered row sends nothing and warns
	c:scrollIntoView(row2.button)
	w:advance(0.8)
	w:enterCombat(c)
	w:advance(0.4)
	local whispers1 = #w.whispers
	pcall(function() c:clickOn(row2.button) end)
	w:advance(0.5)
	eq(#w.whispers, whispers1, "no whisper sent in combat")
	ok(hasText(c, "Not in combat."), "combat click shows Not in combat toast")
	w:leaveCombat(c)
	w:advance(0.6)

	-- Out of combat again, scroll row 2 (Cal Seller) fully inside s.clip so WuberHeardButton sits on top of it
	c:wheelOn(s.clip, -4)
	w:advance(1.5)
	W.UI.SyncSecure()
	local taker2 = assertTopmost(c, row2.button, "Heard row 2 Whisper button", heardOverlay)
	eq(taker2, heardOverlay, "WuberHeardButton is topmost over row 2 Whisper button")
	c:clickOn(row2.button)
	w:advance(0.8)
	eq(#w.whispers, whispers1 + 1, "clicking row 2 Whisper out of combat sent 1 whisper")
	eq(w.whispers[#w.whispers].to, "Cal Seller", "whisper sent to Cal Seller")
	eq(w.whispers[#w.whispers].text, "WTB summon to Undercity for 2g", "priced seller gets WTB with price")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 3. UI/Driver/Mini.lua: WuberDriveMini Main window pill and crew-short Open pill
---------------------------------------------------------------------------

test("probes2 b20 Mini: Main window pill opens Drive tab, and refuses in combat or cinematic", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Drive.Button.KeepClosed(true)
	W.Drive.SetOpen(true)
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(0.8)
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)

	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.main), "WuberDriveMini and Main window pill are visible")
	assertTopmost(c, mini.main, "WuberDriveMini Main window pill")

	-- In combat: refuses to open window and toasts Not in combat.
	w:enterCombat(c)
	w:advance(0.2)
	c:clickOn(mini.main)
	w:advance(0.4)
	eq(W.UI.IsShown(), false, "window stays closed when Main window clicked in combat")
	ok(hasText(c, "Not in combat."), "combat toast shown")
	w:leaveCombat(c)
	w:advance(0.4)

	-- During cinematic: refuses to open window and toasts Not during a cinematic.
	local origMayOpen = W.UI.MayOpen
	W.UI.MayOpen = function(which)
		if which == "mini" then return false, "cinematic" end
		return origMayOpen(which)
	end
	c:clickOn(mini.main)
	w:advance(0.4)
	W.UI.MayOpen = origMayOpen
	eq(W.UI.IsShown(), false, "window stays closed during cinematic")
	ok(hasText(c, "Not during a cinematic."), "cinematic toast shown")

	-- Normal out-of-combat click: opens full Wuber window on Drive tab
	c:clickOn(mini.main)
	w:advance(1.2)
	W.UI.SyncSecure()
	W.Driver.UpdateMini()
	eq(W.UI.IsShown(), true, "clicking Main window opened Wuber window")
	eq(W.UI.state.tab, "Drive", "Main window opened Drive tab")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Mini: the grip left of Main window moves the big button when dragged, and its first-time tip goes", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Drive.Button.KeepClosed(true)
	W.Drive.SetOpen(true)
	if W.UI.IsShown() then W.UI.Toggle(false) end
	w:advance(0.8)
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)
	-- (as tests/youdecide/you_decide_test.lua puts the console on screen: floating, the big button shown)
	W.Drive.Button.Floating = function() return true end -- stub: the real Floating() is true while the big button is shown and not docked in the Drive tab; the walk's world has it docked
	H.state[W.Drive.button].shown = true
	W.Drive.button:Show()
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(1)
	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.grip), "the console and its grip are visible")
	assertTopmost(c, mini.grip, "WuberDriveMini grip")
	local before = H.rect(W.Drive.button)
	c:drag(mini.grip, 60, -40)
	w:advance(1)
	local after = H.rect(W.Drive.button)
	ok(after.l - before.l > 20 and before.b - after.b > 10, "the big button moved right and down with the drag (" .. (after.l - before.l) .. ", " .. (after.b - before.b) .. ")")
	eq(W.db.dragTipSeen, true, "the first-time tip is marked seen")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

test("probes2 b20 Mini: closed mini console has the button that brings the crew in place of Open", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	c.crewRule = true
	W.Char().wizard = true
	W.Char().welcomed = true
	W.Char().crew = {
		{ name = "Ana Helper", key = "ana helper", role = "helper", app = false },
		{ name = "Bea Helper", key = "bea helper", role = "helper", app = false },
	}
	if W.UI.IsShown() then W.UI.Toggle(false) end
	W.Drive.Button.Floating = function() return true end
	W.Drive.Button.KeepClosed(true)
	w:advance(0.8)
	W.Drive.button = W.Drive.button or c.env.WuberDriveButton
	if W.UI.drive and W.UI.drive.mini then W.UI.drive.mini.dirty = true end
	W.Driver.UpdateMini()
	w:advance(0.4)

	local mini = c.env.WuberDriveMini
	ok(isShown(mini) and isVisible(mini.close), "closed WuberDriveMini Open pill is visible")
	eq(mini.close.label:GetText(), "Invite my crew", "the pill brings the crew while it is short")
	ok(not mini.close.inactive, "and is not greyed")
	assertTopmost(c, mini.close, "WuberDriveMini Open pill")
	c:clickOn(mini.close)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), false, "driver stays closed when crew is short")
	eq(#w.invites, 2, "a click invites the two who are missing")
	ok(w.invites[1].to == "Ana Helper" and w.invites[2].to == "Bea Helper", "Ana and Bea")
	eq(W.Drive.Plan().sub, W.Drive.CREW_LINE, "the big button says what is missing")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)

---------------------------------------------------------------------------
-- 4. UI/Driver/Build.lua + Draw.lua: crew-short Open & Advertise, plus owing card Block & Dismiss
---------------------------------------------------------------------------

local function openDriveConsole(ctx)
	local W = ctx.W
	W.Char().wizard = true
	W.Char().welcomed = true
	W.UI.Toggle(true)
	W.UI.EndSplash()
	W.UI.SelectTab("Drive")
	W.UI.ShowDrive("console")
	ctx.w:advance(0.6)
	if W.Driver and W.Driver.RefreshNow then W.Driver.RefreshNow() end
	return W.Driver.ui.console
end

test("probes2 b20 Driver Build: Open and Advertise pills grey out and toast when crew is incomplete", function()
	local ctx = Lib.newWorld()
	local w, c, W = ctx.w, ctx.c, ctx.W
	c.crewRule = true
	W.Char().crew = {
		{ name = "Ana Helper", key = "ana helper", role = "helper", app = false },
		{ name = "Bea Helper", key = "bea helper", role = "helper", app = false },
	}
	w:addBot("Ana Helper", { spot = "Undercity", class = "MAGE" })
	w:addBot("Bea Helper", { spot = "Undercity", class = "PRIEST" })
	w:joinChannel(c, "Trade - City")
	w:advance(0.5)

	-- Solo Warlock (closed, crew short): Open is greyed, uncovered by WuberGoButton, and toasts why
	local v = openDriveConsole(ctx)
	eq(W.Drive.IsOpen(), false, "starts closed")
	eq(v.open.inactive, true, "Open pill is greyed when crew is short")
	assertTopmost(c, v.open, "Drive console crew-short Open pill")
	c:clickOn(v.open)
	w:advance(0.4)
	eq(W.Drive.IsOpen(), false, "stays closed after clicking greyed Open")
	ok(hasText(c, "2 others in your group"), "clicking greyed Open toasts crew requirement")

	-- Group both helpers, open console, then have one helper leave -> auto-paused for crew, Advertise is greyed (#371)
	w:group({ "Anita Lift", "Ana Helper", "Bea Helper" })
	w:advance(1.5)
	W.Driver.RefreshNow()
	w:advance(0.3)
	eq(v.open.inactive, false, "Open pill is active once 2 helpers are in group")
	ok(W.Drive.SetOpen(true), "driver opens once crew is complete")
	w:advance(0.8)
	W.Driver.RefreshNow()

	w:leave("Bea Helper")
	w:advance(1.5)
	eq(W.Drive.AutoPauseReason(), "crew", "leaving crew member triggers auto-pause for crew")
	eq(v.advert.inactive, true, "Advertise pill is greyed while paused for incomplete crew")
	eq(W.Driver.AdvertTarget("advert"), nil, "no secure advert button covers greyed Advertise pill")
	assertTopmost(c, v.advert, "Drive console crew-paused Advertise pill")

	local posts0 = #(w.chatPosts or {})
	c:clickOn(v.advert)
	w:advance(0.4)
	eq(#(w.chatPosts or {}), posts0, "no public advert posted while crew is incomplete")
	ok(hasText(c, "No adverts while your crew is not complete."), "clicking greyed Advertise toasts crew reason")
	eq(#w.errors, ctx.errors0, "no Lua errors")
end)
