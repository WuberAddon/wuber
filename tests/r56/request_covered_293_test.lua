-- (2.9.3) GOOGLE-REQUEST-COVERED: "One moment - click Request again" on the first click, with /wuber status saying:
--   "Request button: ready. Last missed click: covered WuberFrame > Button."
-- Root causes proved here before fixing Wuber/UI/Secure.lua and Wuber/UI/Window.lua:
--   1. WuberFrame:SetToplevel(true) raises WuberFrame (and its subtree, including the Request pill) on Raise / Show /
--      mouse-down above every peer in its strata. When WuberFrame enters FULLSCREEN_DIALOG (WorldMapFrame open,
--      overOptions, overPaused / DRIVE_BUTTON_STALE), placeOverlay kept overlays in FULLSCREEN_DIALOG too, so any raise
--      put WuberFrame > Button above WuberRequestButton.
--   2. placeOverlay cached b.level / b.strata in Lua instead of reading live GetFrameLevel() / GetFrameStrata(),
--      hardcoded "FULLSCREEN_DIALOG" without checking pill's / top-level ancestor's strata and level, and clamped at
--      10000 where a tie loses to the raised pill.
--   3. Missing re-sync hooks on window raise (win:Raise, OnShow, OnMouseDown, GLOBAL_MOUSE_DOWN), SETTINGS (theme /
--      Glass / scale / height), popup close (Weekly, WhatsNew, HourCard, ThemeTestFrame, Decide, Raincheck), floating
--      bar / second window shown (WuberDriveMini, WuberCrewOffer), and Request pill OnEnter (out of combat).
--   4. UI.RequestButtonState only checked win:GetFrameStrata() == b:GetFrameStrata() instead of comparing strata rank
--      against pill and pill's top-level ancestor (so a higher strata missed "covered").
local T = ...
local H, test, ok, eq = T.H, T.test, T.ok, T.eq
local AKEY = "anita lift"
local AGAIN = "One moment - click Request again"

local function offsetUIParent(c, ox, oy)
	local s = H.state[c.env.UIParent]
	s.ox, s.oy = ox, oy or 0
end

local function setup(prep)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	local toasts = {}
	local real = r.W.UI.Toast
	r.W.UI.Toast = function(t, ...)
		toasts[#toasts + 1] = tostring(t)
		return real(t, ...)
	end
	if prep then prep(r, w, d) end
	T.openConfirm(r, AKEY)
	w:advance(1.5)
	return w, r, d, toasts
end

local function said(toasts, text)
	for _, t in ipairs(toasts) do if t == text then return true end end
	return false
end

local function assertFirstClickBooks(w, r, toasts, label)
	local b = r.env.WuberRequestButton
	local pill = r.W.UI.state.screens.confirm.request
	ok(b and b:IsShown(), label .. ": WuberRequestButton is shown")
	eq(b:GetParent(), r.env.UIParent, label .. ": overlay stays parented to UIParent")
	local st0, why0 = r.W.UI.RequestButtonState()
	eq(st0, "ready", label .. ": RequestButtonState is ready before hover (got " .. tostring(st0) .. " " .. tostring(why0) .. ")")
	eq(r:topAt(pill), b, label .. ": top frame at Request pill is WuberRequestButton before hover")
	r:hoverOn(pill)
	eq(r:topAt(pill), b, label .. ": top frame at Request pill is WuberRequestButton")
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "ready", label .. ": RequestButtonState is ready (got " .. tostring(st) .. " " .. tostring(why) .. ")")
	local hit = r:clickOn(pill)
	eq(hit, b, label .. ": first click lands on WuberRequestButton")
	w:advance(1)
	ok(not said(toasts, AGAIN), label .. ": no \"" .. AGAIN .. "\" (toasts: " .. table.concat(toasts, " | ") .. ")")
	eq(#T.msgs(w, "R", T.TESTCHAR), 1, label .. ": first click sent the request")
end

-- Check an overlay sits strictly above its pill and its pill's top-level ancestor, stays parented to UIParent,
-- and is the frame that receives a click at the pill's center.
local function assertOverlayAbove(r, overlayName, pill, label)
	local b = r.env[overlayName]
	ok(b and b:IsShown(), label .. ": " .. overlayName .. " is shown")
	eq(b:GetParent(), r.env.UIParent, label .. ": " .. overlayName .. " stays parented to UIParent")
	eq(r:topAt(pill), b, label .. ": topAt(pill) is " .. overlayName)
	local br = H.STRATA_RANK(b:GetFrameStrata())
	local pr = H.STRATA_RANK(pill:GetFrameStrata())
	ok(br > pr or (br == pr and b:GetFrameLevel() > pill:GetFrameLevel()),
		label .. ": " .. overlayName .. " (" .. b:GetFrameStrata() .. "/" .. b:GetFrameLevel()
		.. ") above pill (" .. pill:GetFrameStrata() .. "/" .. pill:GetFrameLevel() .. ")")
end

local function raiseWinFullscreen(r, w)
	local ui = r.W.UI.state
	ui.overOptions = true
	r.W.UI.Raise()
	w:advance(0.2)
	ui.win:Raise()
end

---------------------------------------------------------------------------
-- Proof tests (fail on unfixed code)
---------------------------------------------------------------------------

test("request_covered 2.9.3 proof: WuberFrame in FULLSCREEN_DIALOG raised by win:Raise() keeps Request overlay on top on first click", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	ui.overOptions = true
	r.W.UI.Raise()
	w:advance(0.2)
	eq(ui.win:GetFrameStrata(), "FULLSCREEN_DIALOG", "setup: window in FULLSCREEN_DIALOG")
	ui.win:Raise()
	assertFirstClickBooks(w, r, toasts, "win:Raise() in FULLSCREEN_DIALOG")
	eq(ui.requestMiss, nil, "no missed click recorded")
	T.clean(w)
end)

test("request_covered 2.9.3 proof: cached b.level/b.strata ignored when overlay was externally lowered", function()
	local w, r, _, toasts = setup()
	local b = r.env.WuberRequestButton
	-- Mutate the live frame without updating b.level / b.strata
	b:SetFrameStrata("HIGH")
	b:SetFrameLevel(1)
	r.W.UI.SyncSecure()
	assertFirstClickBooks(w, r, toasts, "live strata/level restored despite stale cache")
	T.clean(w)
end)

test("request_covered 2.9.3 proof: WuberFrame clamped at level 10000 in FULLSCREEN_DIALOG still leaves Request overlay strictly above", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	local win = ui.win
	win:SetFrameStrata("FULLSCREEN_DIALOG")
	win:SetFrameLevel(10000)
	ui.strata = "FULLSCREEN_DIALOG"
	r.W.UI.SyncSecure()
	local b = r.env.WuberRequestButton
	local pill = ui.screens.confirm.request
	ok(H.STRATA_RANK(b:GetFrameStrata()) > H.STRATA_RANK(pill:GetFrameStrata()),
		"overlay escalates above FULLSCREEN_DIALOG when window is at 10000 (" .. b:GetFrameStrata() .. " vs " .. pill:GetFrameStrata() .. ")")
	assertFirstClickBooks(w, r, toasts, "win at FULLSCREEN_DIALOG/10000")
	T.clean(w)
end)

test("request_covered 2.9.3 proof: RequestButtonState detects win or pill in strictly higher strata than overlay", function()
	local w, r = setup()
	local ui = r.W.UI.state
	local b = r.env.WuberRequestButton
	-- Put overlay below win's strata (win HIGH, or win TOOLTIP vs b FULLSCREEN_DIALOG)
	ui.win:SetFrameStrata("TOOLTIP")
	ui.win:SetFrameLevel(50)
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameLevel(120)
	local st, why = r.W.UI.RequestButtonState()
	eq(st, "covered", "higher-strata window must report covered (got " .. tostring(st) .. ", " .. tostring(why) .. ")")
	ok(type(why) == "string" and why ~= "", "covered reports covering frame name")
	-- Also check standalone pill in higher strata than overlay while win is HIGH
	local origBookOn = r.W.Booking.ON
	r.W.Booking.ON = true
	r.W.UI.Show("home")
	w:advance(0.5)
	ui.win:SetFrameStrata("HIGH")
	ui.win:SetFrameLevel(1)
	local host = r.env.CreateFrame("Frame", "TestStandaloneCard", r.env.UIParent)
	host:SetFrameStrata("TOOLTIP")
	host:SetFrameLevel(200)
	host:SetSize(200, 60)
	host:SetPoint("CENTER", r.env.UIParent, "CENTER", 0, 0)
	host:Show()
	local ext = r.env.CreateFrame("Button", nil, host)
	ext:SetSize(160, 40)
	ext:SetPoint("CENTER", host, "CENTER", 0, 0)
	ext:Show()
	r.W.UI.ArmPlaceRequest(ext, "Ratchet")
	b:SetFrameStrata("FULLSCREEN_DIALOG")
	b:SetFrameLevel(120)
	local st2, why2 = r.W.UI.RequestButtonState()
	eq(st2, "covered", "higher-strata standalone pill must report covered (got " .. tostring(st2) .. ", " .. tostring(why2) .. ")")
	r.W.UI.ArmPlaceRequest(nil)
	r.W.Booking.ON = origBookOn
	host:Hide()
	T.clean(w)
end)

---------------------------------------------------------------------------
-- GOAL triggers 1 through 8
---------------------------------------------------------------------------

-- (1) Clicked the window (SetToplevel raise) in FULLSCREEN_DIALOG: WorldMapFrame, overOptions, overPaused, child click
test("request_covered 2.9.3 trigger 1a: clicking WuberFrame (SetToplevel) with WorldMapFrame open keeps Request on top", function()
	local w, r, _, toasts = setup()
	local map = r.env.WorldMapFrame
	if not map then
		map = r.env.CreateFrame("Frame", "WorldMapFrame", r.env.UIParent)
		r.env.WorldMapFrame = map
	end
	map:SetFrameStrata("FULLSCREEN_DIALOG")
	map:SetFrameLevel(500)
	map:SetSize(200, 200)
	map:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 0, 0)
	map:Show()
	r.W.UI.Raise()
	w:advance(0.2)
	local ui = r.W.UI.state
	eq(ui.win:GetFrameStrata(), "FULLSCREEN_DIALOG", "window lifted over WorldMapFrame")
	-- Click WuberFrame background (triggers SetToplevel) and also click a child frame
	r:clickOn(ui.win)
	assertFirstClickBooks(w, r, toasts, "after clicking WuberFrame with WorldMapFrame open")
	T.clean(w)
end)

test("request_covered 2.9.3 trigger 1b: clicking WuberFrame with overOptions and overPaused keeps Request on top", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	ui.overOptions = true
	r.W.UI.Raise()
	r.W.Fire("DRIVE_BUTTON_STALE", true)
	w:advance(0.2)
	eq(ui.win:GetFrameStrata(), "FULLSCREEN_DIALOG", "window in FULLSCREEN_DIALOG")
	ui.win:Raise()
	r:clickOn(ui.win)
	assertFirstClickBooks(w, r, toasts, "overOptions + overPaused + click + Raise")
	T.clean(w)
end)

-- (2) Dragged WuberFrame (including while in FULLSCREEN_DIALOG)
test("request_covered 2.9.3 trigger 2: dragging WuberFrame in FULLSCREEN_DIALOG keeps Request on top", function()
	local w, r, _, toasts = setup()
	raiseWinFullscreen(r, w)
	local ui = r.W.UI.state
	local onStart = ui.top:GetScript("OnDragStart")
	local onStop = ui.top:GetScript("OnDragStop")
	ok(onStart and onStop, "drag scripts exist")
	onStart(ui.top)
	ui.win:ClearAllPoints()
	ui.win:SetPoint("CENTER", r.env.UIParent, "CENTER", 120, -40)
	onStop(ui.top)
	ui.win:Raise()
	w:advance(0.1)
	assertFirstClickBooks(w, r, toasts, "after drag in FULLSCREEN_DIALOG")
	T.clean(w)
end)

-- (3) Opened another tab and came back
test("request_covered 2.9.3 trigger 3: switching tabs (Ride -> Trips -> Ride) keeps Request on top", function()
	local w, r, _, toasts = setup()
	raiseWinFullscreen(r, w)
	r.W.UI.SelectTab("Trips")
	w:advance(0.3)
	r.W.UI.SelectTab("Ride")
	w:advance(0.3)
	r.W.UI.state.win:Raise()
	assertFirstClickBooks(w, r, toasts, "after switching Ride -> Trips -> Ride")
	T.clean(w)
end)

-- (4) Changed size / scale / theme / Glass
test("request_covered 2.9.3 trigger 4: changing size, scale, theme, and Glass keeps Request on top", function()
	local w, r, _, toasts = setup()
	raiseWinFullscreen(r, w)
	r.W.UI.SetSize("large")
	w:advance(0.2)
	r.W.UI.SetSize("small")
	w:advance(0.2)
	if r.W.Theme and r.W.Theme.SetTheme then r.W.Theme.SetTheme("arcane") end
	r.W.Fire("SETTINGS", "theme")
	if r.W.Theme and r.W.Theme.SetGlass then r.W.Theme.SetGlass(30) end
	w:advance(0.2)
	r.W.UI.state.win:Raise()
	assertFirstClickBooks(w, r, toasts, "after size/scale/theme/Glass changes")
	T.clean(w)
end)

-- (5) A popup closed (Bug sheet hides overlays while open, restores on close; Weekly/News/Hour/ThemeTest/Decide/Raincheck)
test("request_covered 2.9.3 trigger 5: closing Bug sheet and standalone popups keeps Request on top", function()
	local w, r, _, toasts = setup()
	local ui = r.W.UI.state
	raiseWinFullscreen(r, w)
	r.W.UI.Bug.Open()
	w:advance(0.3)
	ok(not r.env.WuberRequestButton:IsShown(), "overlay stays hidden while Bug modal sheet is up")
	r.W.UI.Bug.Close()
	w:advance(0.3)
	ui.win:Raise()
	-- Also cycle optional popups if constructed
	for _, fn in ipairs({
		function()
			local news = r.W.Mod("UI.WhatsNew")
			if news and news.Card then
				local c = news.Card()
				c:Show()
				c:Hide()
			end
		end,
		function()
			local wk = r.W.Mod("UI.Weekly")
			if wk and wk.Card then
				local c = wk.Card()
				c:Show()
				c:Hide()
			end
		end,
	}) do
		fn()
	end
	w:advance(0.2)
	assertFirstClickBooks(w, r, toasts, "after popups closed")
	T.clean(w)
end)

test("request_covered 2.9.3 trigger 5b: Raincheck modal sheet hides overlays while open and restores on close", function()
	local w, r, _, toasts = setup()
	r.W.Raincheck.Mine = function()
		return { { id = "rc293", state = "offered", driver = "Anita Lift", cover = 5000, expires = os.time() + 6 * 86400 } }
	end
	raiseWinFullscreen(r, w)
	local f = r.W.UI.RaincheckOffer()
	w:advance(0.3)
	ok(f and H.visible(f), "raincheck sheet shown")
	ok(not r.env.WuberRequestButton:IsShown(), "overlay hidden while Raincheck modal sheet is up")
	f:Close()
	w:advance(0.5)
	assertFirstClickBooks(w, r, toasts, "after Raincheck modal sheet closed")
	T.clean(w)
end)

-- (6) /reload (fresh client session opens Confirm with WorldMapFrame already open, immediate first click)
test("request_covered 2.9.3 trigger 6: after /reload with window in FULLSCREEN_DIALOG, immediate first click books", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	T.goOnline(d)
	-- Simulate /reload: fresh UI open directly into Confirm with overOptions (FULLSCREEN_DIALOG)
	local map = r.env.WorldMapFrame
	if not map then
		map = r.env.CreateFrame("Frame", "WorldMapFrame", r.env.UIParent)
		r.env.WorldMapFrame = map
	end
	map:SetFrameStrata("FULLSCREEN_DIALOG")
	map:SetFrameLevel(300)
	map:Show()
	local toasts = {}
	local real = r.W.UI.Toast
	r.W.UI.Toast = function(t, ...)
		toasts[#toasts + 1] = tostring(t)
		return real(t, ...)
	end
	r.W.UI.Show("confirm", AKEY)
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.RefreshNow()
	r.W.UI.state.win:Raise()
	assertFirstClickBooks(w, r, toasts, "immediately after /reload open")
	T.clean(w)
end)

-- (7) Daylight UI / ElvUI-style UI scale + UIParent offset
test("request_covered 2.9.3 trigger 7: UIParent scale 0.64 + offset + FULLSCREEN_DIALOG raise keeps Request on top", function()
	local w, r, _, toasts = setup(function(rr)
		offsetUIParent(rr, 240, 60)
		rr.env.UIParent:SetScale(0.64)
	end)
	raiseWinFullscreen(r, w)
	-- Also shift UIParent silently without UI_SCALE_CHANGED and let window poll / raise handle it
	offsetUIParent(r, 180, 40)
	r.env.UIParent:SetScale(0.75)
	r:fire("UI_SCALE_CHANGED")
	r.W.UI.state.win:Raise()
	assertFirstClickBooks(w, r, toasts, "ElvUI/Daylight scale + offset + FULLSCREEN_DIALOG raise")
	T.clean(w)
end)

-- (8) Second Wuber window / floating bar shown (WuberDriveMini, WuberDriveButton)
test("request_covered 2.9.3 trigger 8: showing floating bar / second Wuber window keeps Request on top", function()
	local w, r, _, toasts = setup()
	raiseWinFullscreen(r, w)
	local mini = r.env.WuberDriveMini or r.env.CreateFrame("Frame", "WuberDriveMini", r.env.UIParent)
	mini:SetFrameStrata("MEDIUM")
	mini:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 10, -10)
	mini:SetSize(200, 80)
	mini:Show()
	r.W.UI.state.win:Raise()
	w:advance(0.2)
	assertFirstClickBooks(w, r, toasts, "with WuberDriveMini shown")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- All other secure-overlay buttons
---------------------------------------------------------------------------

test("request_covered 2.9.3 overlays: Home Where to? (Book a place) stays on top after FULLSCREEN_DIALOG raise", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	local origBookOn = r.W.Booking.ON
	r.W.Booking.ON = true
	r.W.db.bookMaxGold = 10
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.SetAdvanced(false)
	r.W.UI.Show("home")
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.RefreshNow()
	local hs = r.W.UI.state.screens.home
	local go = hs and hs.where and hs.where.go
	ok(go and H.visible(go), ("Where to? Summon me button visible (screen=%s adv=%s book=%s where=%s go=%s vis=%s)"):format(
		tostring(r.W.UI.state.screen), tostring(r.W.Advanced()), tostring(r.W.Booking.ON),
		tostring(hs and hs.where and hs.where:IsShown()), tostring(go ~= nil), tostring(go and go:IsVisible())))
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberRequestButton", go, "Home Where to?")
	r:clickOn(go)
	eq(r.W.Booking.State().active, true, "first click on Where to? started booking")
	r.W.Booking.ON = origBookOn
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: Confirm place booking card and standalone ArmPlaceRequest card (in TOOLTIP)", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	local origBookOn = r.W.Booking.ON
	r.W.Booking.ON = true
	r.W.db.bookMaxGold = 10
	T.settle(w)
	T.goOnline(d)
	r.W.UI.Show("place", "Ratchet")
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.RefreshNow()
	local pill = r.W.UI.state.screens.confirm.request
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberRequestButton", pill, "Confirm place mode")
	r:clickOn(pill)
	local bs1 = r.W.Booking.State()
	eq(bs1.active, true, ("first click on Confirm place started booking (status=%s place=%s msgs=%d ride=%s)"):format(
		tostring(bs1.status), tostring(bs1.place), #T.msgs(w, "R", T.TESTCHAR), tostring(r.W.ride and r.W.ride.state)))
	-- Now verify a standalone ArmPlaceRequest card lifted to TOOLTIP (like NextStopCard over a toast)
	r.W.Booking.ON = origBookOn
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: standalone ArmPlaceRequest card lifted to TOOLTIP keeps Request on top", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR)
	local origBookOn = r.W.Booking.ON
	r.W.Booking.ON = true
	r.W.db.bookMaxGold = 10
	T.settle(w)
	T.goOnline(d)
	r.W.UI.Show("home")
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.Toggle(false)
	w:advance(0.5)
	local card = r.env.CreateFrame("Frame", "TestNextStopTooltip", r.env.UIParent)
	card:SetFrameStrata("TOOLTIP")
	card:SetFrameLevel(200)
	card:SetSize(220, 60)
	card:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 40, -200)
	card:Show()
	local summon = r.env.CreateFrame("Button", nil, card)
	summon:SetSize(160, 36)
	summon:SetPoint("CENTER", card, "CENTER", 0, 0)
	summon:Show()
	r.W.UI.ArmPlaceRequest(summon, "Ratchet")
	w:advance(0.2)
	assertOverlayAbove(r, "WuberRequestButton", summon, "standalone TOOLTIP ArmPlaceRequest card")
	r:clickOn(summon)
	local bs2 = r.W.Booking.State()
	eq(bs2.active, true, ("first click on standalone TOOLTIP card started booking (status=%s place=%s)"):format(
		tostring(bs2.status), tostring(bs2.place)))
	r.W.UI.ArmPlaceRequest(nil)
	r.W.Booking.ON = origBookOn
	card:Hide()
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: Cancel button stays on top after FULLSCREEN_DIALOG raise", function()
	local w, r = setup()
	T.requestVia(r, AKEY)
	w:advance(1.5)
	r.W.UI.RefreshNow()
	local scr = r.W.UI.state.screens[r.W.UI.state.screen]
	local cancel = scr and scr.cancel
	ok(cancel and H.visible(cancel), "Cancel pill visible on " .. tostring(r.W.UI.state.screen) .. " screen")
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberCancelButton", cancel, "Cancel on finding")
	r:clickOn(cancel)
	w:advance(0.5)
	eq(r.W.UI.state.screen, "home", "first click on Cancel returned home")
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: Go and Advert buttons stay on top after FULLSCREEN_DIALOG raise", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	W.Driver.AdvertPlan = function() return { channel = "1. General", macro = "/1 [Wuber] Summons to Orgrimmar 50s", text = "[Wuber] Summons to Orgrimmar 50s" } end
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	local v = W.Driver.ui and W.Driver.ui.console
	ok(v and v.open and H.visible(v.open), "Drive Go/Open pill visible")
	raiseWinFullscreen(d, w)
	assertOverlayAbove(d, "WuberGoButton", v.open, "Drive Go button")
	-- Now go online and verify Advert overlay
	W.Driver.SetOnline(true)
	w:advance(1.5)
	ok(v.advert and H.visible(v.advert), "Drive Advert pill visible")
	d.W.UI.state.win:Raise()
	assertOverlayAbove(d, "WuberAdvertButton", v.advert, "Drive Advert button")
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: Share button stays on top after FULLSCREEN_DIALOG raise", function()
	local w, r = setup()
	r.player.group = { T.ANITA }
	local win = r.W.UI.state.win
	local host = r.env.CreateFrame("Frame", nil, win)
	host:SetSize(200, 50)
	host:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 20, 80)
	host:Show()
	local pill = r.env.CreateFrame("Button", nil, host)
	pill:SetSize(120, 32)
	pill:SetPoint("CENTER", host, "CENTER", 0, 0)
	pill:Show()
	r.W.UI.Share.Register(pill, function() return "Summoned in 10 seconds flat" end, { label = "Share" })
	r.W.UI.Share.Sync()
	w:advance(0.5)
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberShareButton", pill, "Share button")
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: Heard button stays on top after FULLSCREEN_DIALOG raise", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	r.W.db.coach = true -- (the first-open guide was read: its card lies over this button, and since 3.0.0 no invisible one lies under it)
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.RefreshNow()
	local pill = r.env.CreateFrame("Button", nil, r.W.UI.state.win)
	pill:SetSize(80, 28)
	pill:SetPoint("BOTTOMLEFT", r.W.UI.state.win, "BOTTOMLEFT", 20, 80)
	pill:Show()
	local origHeard = r.W.Heard
	local origBlock = r.W.UI.HeardBlock
	r.W.Heard = { On = function() return true end, Whisper = function() return "WTB summon to Ratchet", "Seller-Test" end, Whispered = function() end }
	r.W.UI.HeardBlock = { Target = function() return pill, "seller" end, Key = function() return "seller" end }
	r.W.UI.SyncSecure()
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberHeardButton", pill, "Heard button")
	r.W.Heard, r.W.UI.HeardBlock = origHeard, origBlock
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: ScrollKick and ScrollHop stay on top after FULLSCREEN_DIALOG raise", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	local W = d.W
	W.db.coach = true
	W.Char().wizard = true
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(1.5)
	local kickPill = d.env.CreateFrame("Button", nil, W.UI.state.win)
	kickPill:SetSize(120, 32)
	kickPill:SetPoint("BOTTOMLEFT", W.UI.state.win, "BOTTOMLEFT", 20, 120)
	kickPill:Show()
	local origKick = W.Driver.ScrollKickTarget
	W.Driver.ScrollKickTarget = function() return kickPill, "Abuser" end
	W.UI.SyncSecure()
	raiseWinFullscreen(d, w)
	assertOverlayAbove(d, "WuberScrollKickButton", kickPill, "ScrollKick button")
	W.Driver.ScrollKickTarget = origKick

	-- ScrollHop (on Ride home when W.SCROLL_HOP_ON == true)
	local origHopOn = W.SCROLL_HOP_ON
	W.SCROLL_HOP_ON = true
	local hopMod = W.Mod("UI.Rider.ScrollHop")
	local origHopTarget = hopMod.Target
	local hopPill = d.env.CreateFrame("Button", nil, W.UI.state.win)
	hopPill:SetSize(120, 32)
	hopPill:SetPoint("BOTTOMLEFT", W.UI.state.win, "BOTTOMLEFT", 20, 160)
	hopPill:Show()
	hopMod.Target = function() return hopPill, 213548 end
	W.UI.SelectTab("Ride")
	w:advance(0.5)
	W.UI.state.win:Raise()
	W.UI.SyncSecure()
	assertOverlayAbove(d, "WuberScrollHopButton", hopPill, "ScrollHop button")
	hopMod.Target = origHopTarget
	W.SCROLL_HOP_ON = origHopOn
	T.clean(w)
end)

test("request_covered 2.9.3 overlays: EatsAdvert and EatsTarget stay on top after FULLSCREEN_DIALOG raise", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	r.W.db.coach = true -- (the first-open guide was read: its card lies over these buttons, and since 3.0.0 none of theirs lies under it)
	T.settle(w)
	r.W.UI.Show("home")
	w:advance(2.5)
	if r.W.UI.state.splashing and r.W.UI.EndSplash then r.W.UI.EndSplash() end
	r.W.UI.RefreshNow()
	if type(r.W.Eats) ~= "table" or not r.env.WuberEatsAdvertButton then
		ok(true, "Wuber Eats overlays not enabled in this build")
		T.clean(w)
		return
	end
	local win = r.W.UI.state.win
	local advPill = r.env.CreateFrame("Button", nil, win)
	advPill:SetSize(120, 32)
	advPill:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 20, 100)
	advPill:Show()
	local tgtPill = r.env.CreateFrame("Button", nil, win)
	tgtPill:SetSize(120, 32)
	tgtPill:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 160, 100)
	tgtPill:Show()
	local origAdv, origTgt = r.W.Eats.AdvertTarget, r.W.Eats.TargetPill
	r.W.Eats.AdvertTarget = function() return advPill end
	r.W.Eats.TargetPill = function() return tgtPill end
	r.W.UI.SyncSecure()
	raiseWinFullscreen(r, w)
	assertOverlayAbove(r, "WuberEatsAdvertButton", advPill, "EatsAdvert button")
	assertOverlayAbove(r, "WuberEatsTargetButton", tgtPill, "EatsTarget button")
	r.W.Eats.AdvertTarget, r.W.Eats.TargetPill = origAdv, origTgt
	T.clean(w)
end)

---------------------------------------------------------------------------
-- EllesmereUI reproduction (#7): UIParent:SetScale(...) WITHOUT UI_SCALE_CHANGED,
-- plus FULLSCREEN_DIALOG (level 200+) SetToplevel(true) sibling windows
---------------------------------------------------------------------------

-- Mimics WoW's real UIParent:SetScale(s): effective scale becomes s, logical size becomes physW/s x physH/s,
-- and NO UI_SCALE_CHANGED event is fired.
local function setEllesmereScale(r, s, ox, oy)
	local up = r.env.UIParent
	local st = H.state[up]
	st.w = 1920 / s
	st.h = 1080 / s
	if ox ~= nil then st.ox = ox end
	if oy ~= nil then st.oy = oy end
	up:SetScale(s)
end

test("request_covered 2.9.3 ellesmere: UIParent:SetScale(0.5333333333) without UI_SCALE_CHANGED keeps Request aligned immediately", function()
	local w, r, _, toasts = setup(function(rr)
		rr.W.db.pos = { "TOPLEFT", "TOPLEFT", 200, -100 }
	end)
	-- Live scale change without UI_SCALE_CHANGED and before any 1s OnUpdate tick
	setEllesmereScale(r, 0.5333333333)
	assertFirstClickBooks(w, r, toasts, "immediate click after UIParent:SetScale(0.5333333333) with no event")
	T.clean(w)
end)

test("request_covered 2.9.3 ellesmere: login, 2s, and 5s UIParent:SetScale(0.7111111111) timers without UI_SCALE_CHANGED", function()
	local w, r, _, toasts = setup(function(rr)
		rr.W.db.pos = { "TOPLEFT", "TOPLEFT", 180, -80 }
	end)
	-- Simulate login-time, +2s, and +5s UIParent:SetScale calls without UI_SCALE_CHANGED
	setEllesmereScale(r, 0.7111111111)
	r.W.After(2, function() setEllesmereScale(r, 0.5333333333, 60, 0) end)
	r.W.After(5, function() setEllesmereScale(r, 0.64, 0, 20) end)
	w:advance(2)
	eq(r.W.UI.RequestButtonState(), "ready", "after 2s SetScale: RequestButtonState is ready")
	w:advance(3)
	assertFirstClickBooks(w, r, toasts, "after 5s SetScale timer with no UI_SCALE_CHANGED")
	T.clean(w)
end)

test("request_covered 2.9.3 ellesmere: FULLSCREEN_DIALOG level 200+ SetToplevel windows alongside WuberFrame", function()
	local w, r, _, toasts = setup(function(rr)
		rr.W.db.pos = { "TOPLEFT", "TOPLEFT", 220, -90 }
	end)
	local bags = r.env.CreateFrame("Frame", "TestEUIBags", r.env.UIParent)
	bags:SetFrameStrata("FULLSCREEN_DIALOG")
	bags:SetFrameLevel(220)
	bags:SetToplevel(true)
	bags:SetSize(240, 200)
	bags:SetPoint("TOPLEFT", r.env.UIParent, "TOPLEFT", 20, -20)
	bags:EnableMouse(true)
	bags:Show()
	local bank = r.env.CreateFrame("Frame", "TestEUIBank", r.env.UIParent)
	bank:SetFrameStrata("FULLSCREEN_DIALOG")
	bank:SetFrameLevel(240)
	bank:SetToplevel(true)
	bank:SetSize(240, 200)
	bank:SetPoint("TOPRIGHT", r.env.UIParent, "TOPRIGHT", -20, -20)
	bank:EnableMouse(true)
	bank:Show()
	setEllesmereScale(r, 0.7111111111)
	raiseWinFullscreen(r, w)
	r:clickOn(bags)
	r:clickOn(r.W.UI.state.win)
	assertFirstClickBooks(w, r, toasts, "after EUI_Bags/Bank + WuberFrame SetToplevel raise + SetScale")
	bags:Hide()
	bank:Hide()
	T.clean(w)
end)

test("request_covered 2.9.3 lifted (b-hhigh): Kit.OverMap promotes strata when WorldMapFrame clamps at level 10000", function()
	local w, r = setup()
	local map = r.env.WorldMapFrame
	if not map then
		map = r.env.CreateFrame("Frame", "WorldMapFrame", r.env.UIParent)
		r.env.WorldMapFrame = map
	end
	map:SetFrameStrata("FULLSCREEN_DIALOG")
	map:SetFrameLevel(10000)
	map:Show()
	local Kit = r.W.Mod("UI.Kit")
	local st, lv = Kit.OverMap("FULLSCREEN_DIALOG", 10000)
	eq(st, "TOOLTIP", "OverMap promotes FULLSCREEN_DIALOG tie at level 10000 to TOOLTIP")
	eq(lv, 10000, "OverMap preserves level ceiling")
	map:Hide()
	T.clean(w)
end)

test("request_covered 2.9.3 lifted (b-hhigh): RequestButtonState catches top-right size drift as off", function()
	local w, r = setup()
	local b = r.env.WuberRequestButton
	local pill = r.W.UI.state.screens.confirm.request
	b:SetSize((pill:GetWidth() or 100) + 20, pill:GetHeight() or 30)
	local state, why = r.W.UI.RequestButtonState()
	eq(state, "off", "RequestButtonState reports off when right edge drifts by 20px")
	ok(tonumber(why) and tonumber(why) >= 15, "RequestButtonState reports drift distance: " .. tostring(why))
	T.clean(w)
end)

test("request_covered 2.9.3 lifted (b-hhigh): combat UI_SCALE_CHANGED defers SyncSecure to PLAYER_REGEN_ENABLED and PLAYER_ENTERING_WORLD resyncs", function()
	local w, r, _, toasts = setup(function(rr)
		rr.W.db.pos = { "TOPLEFT", "TOPLEFT", 180, -80 }
	end)
	local b = r.env.WuberRequestButton
	b:SetFrameStrata("LOW")
	b:SetFrameLevel(1)
	w:enterCombat(r)
	r:fire("UI_SCALE_CHANGED")
	w:leaveCombat(r)
	eq(r.W.UI.RequestButtonState(), "ready", "deferred AfterCombat resync restores Request overlay after combat")
	-- Externally lower overlay again, then fire PLAYER_ENTERING_WORLD
	b:SetFrameStrata("LOW")
	b:SetFrameLevel(1)
	r:fire("PLAYER_ENTERING_WORLD")
	assertFirstClickBooks(w, r, toasts, "after PLAYER_ENTERING_WORLD resync")
	T.clean(w)
end)

test("request_covered 2.9.3 lifted (b-hhigh): hookPillEnter resyncs on exposed pill hover without firing during overlay forwarding", function()
	local w, r = setup()
	local b = r.env.WuberRequestButton
	local pill = r.W.UI.state.screens.confirm.request
	-- Lower overlay so pill is exposed, then trigger pill OnEnter directly
	b:SetFrameStrata("LOW")
	b:SetFrameLevel(1)
	local onEnter = pill:GetScript("OnEnter")
	ok(type(onEnter) == "function", "pill has OnEnter hook from hookPillEnter")
	onEnter(pill)
	eq(r.W.UI.RequestButtonState(), "ready", "hovering exposed pill immediately restores overlay above pill")
	-- Forwarding OnEnter from the overlay itself must not recursively call SyncSecure
	local syncCalls = 0
	local origSync = r.W.UI.SyncSecure
	r.W.UI.SyncSecure = function(...)
		syncCalls = syncCalls + 1
		return origSync(...)
	end
	local bEnter = b:GetScript("OnEnter")
	if type(bEnter) == "function" then bEnter(b) end
	r.W.UI.SyncSecure = origSync
	eq(syncCalls, 0, "overlay fwdEnter does not trigger redundant SyncSecure")
	T.clean(w)
end)

test("request_covered 2.9.3 lifted (b-neon): GLOBAL_MOUSE_DOWN next-frame timer and GLOBAL_MOUSE_UP restore overlay", function()
	local w, r, _, toasts = setup()
	local b = r.env.WuberRequestButton
	r:fire("GLOBAL_MOUSE_DOWN")
	-- Simulate C-side SetToplevel raise happening after GLOBAL_MOUSE_DOWN Lua handlers ran
	b:SetFrameStrata("LOW")
	b:SetFrameLevel(1)
	w:advance(0.05)
	eq(r.W.UI.RequestButtonState(), "ready", "W.After(0) from GLOBAL_MOUSE_DOWN restores overlay")
	-- Lower again and verify GLOBAL_MOUSE_UP also restores overlay
	b:SetFrameStrata("LOW")
	b:SetFrameLevel(1)
	r:fire("GLOBAL_MOUSE_UP")
	assertFirstClickBooks(w, r, toasts, "after GLOBAL_MOUSE_UP resync")
	T.clean(w)
end)

test("request_covered 2.9.3 worldmap: WorldMapFrame open (DIALOG/FULLSCREEN/HIGH/FULLSCREEN_DIALOG) + EllesmereUI scale keeps first click on overlay", function()
	for _, strata in ipairs({ "DIALOG", "FULLSCREEN", "HIGH", "FULLSCREEN_DIALOG" }) do
		local w, r, _, toasts = setup()
		local map = r.env.WorldMapFrame
		map:SetFrameStrata(strata)
		map:SetFrameLevel(400)
		map:Show()
		r.W.UI.Raise()
		r.env.UIParent:SetScale(0.5333333333)
		w:advance(0.1)
		local win = r.W.UI.state.win
		r:clickOn(win) -- SetToplevel raise with map open + EllesmereUI scale
		w:advance(0.05)
		assertFirstClickBooks(w, r, toasts, "WorldMapFrame open (" .. strata .. ") + EllesmereUI scale")
		T.clean(w)
	end
end)

test("request_covered 2.9.3 worldmap: WorldMapFrame closed + EllesmereUI scale + window click keeps first click on overlay", function()
	local w, r, _, toasts = setup()
	local map = r.env.WorldMapFrame
	if map and map:IsShown() then map:Hide() end
	r.W.UI.Raise()
	r.env.UIParent:SetScale(0.5333333333)
	w:advance(0.1)
	local win = r.W.UI.state.win
	r:clickOn(win)
	w:advance(0.05)
	assertFirstClickBooks(w, r, toasts, "WorldMapFrame closed + EllesmereUI scale")
	T.clean(w)
end)

test("request_covered 2.9.3 worldmap: DIALOG WorldMapFrame OnShow/OnSizeChanged + 0.35s open animation + scale without UI_SCALE_CHANGED", function()
	local w, r, _, toasts = setup()
	local map = r.env.WorldMapFrame
	map:SetFrameStrata("DIALOG")
	map:SetFrameLevel(200)
	map:Show()
	-- Simulate EllesmereUI opening/skinning/rescaling WorldMapFrame + UIParent scale without firing UI_SCALE_CHANGED
	r.env.UIParent:SetScale(0.5333333333)
	map:SetScale(0.9)
	map:SetSize(960, 640)
	local onSize = map:GetScript("OnSizeChanged")
	if type(onSize) == "function" then onSize(map, 960, 640) end
	w:advance(0.05)
	eq(r.W.UI.RequestButtonState(), "ready", "ready right after DIALOG map OnShow/OnSizeChanged")
	-- Simulate delayed raise/level bump during open animation (0.35s hook catches it)
	map:SetFrameLevel(350)
	w:advance(0.35)
	local b = r.env.WuberRequestButton
	ok(b and b:IsShown(), "overlay shown after DIALOG map open animation")
	assertFirstClickBooks(w, r, toasts, "DIALOG map + 0.35s animation + scale without UI_SCALE_CHANGED")
	T.clean(w)
end)
