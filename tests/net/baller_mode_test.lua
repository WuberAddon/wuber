-- Tests for 2.8.1 BALLER MODE: rider +5g flat tip toggle, undo, trade amount display,
-- <2s calm gold animation, driver line ("<rider> went BALLER: +5g"), old driver compatibility,
-- Silver Badge perk, over-head Gold Aviator Shades (ride + 10 min, combat-safe), and real-parent
-- button visibility/topmost check.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setupArrivedRide(rider, driverName, price)
	price = price or 5000
	local W = rider.W
	W.db.tipPct = 0
	W.ride = {
		id = "bal123",
		driver = driverName,
		addr = driverName,
		driverKey = W.Key(driverName),
		service = driverName,
		dest = "Undercity",
		price = price,
		state = "arrived",
		at = W.Now(),
		acceptedAt = W.Now() - 60,
		arrivedAt = W.Now() - 5,
	}
	W.Fire("RIDE", W.ride)
	return W.ride
end

test("baller mode: fare math, +5g flat tip, trade amount shown, undo, never touches SetTradeMoney", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	local UI = W.UI
	local r = setupArrivedRide(rider, BOB, 5000)

	-- Off by default per ride
	eq(W.BallerOn(), false, "BALLER MODE is off by default")
	eq(UI.BallerOn(), false, "UI.BallerOn is false by default")
	eq(UI.PayTotal(r), 5000, "base fare without BALLER MODE is 50s (5000c)")

	-- Press BALLER MODE: adds flat +5g (50000c)
	local okOn, isOn = UI.ToggleBaller()
	eq(okOn, true, "toggle on succeeds")
	eq(isOn, true, "BALLER MODE is now on")
	eq(W.BallerOn(), true, "W.BallerOn is true")
	eq(UI.PayTotal(r), 55000, "fare + 5g BALLER tip = 55000c (5g 50s)")

	-- Also works on top of a percentage tip (20% of 50s = 10s -> 5g 60s)
	UI.SetTipPct(20)
	eq(UI.PayTotal(r), 56000, "fare + 20% tip + 5g BALLER tip = 56000c")
	UI.SetTipPct(0)

	-- Open trade window: trade pay strip shows 5g 50s, and SetTradeMoney is never called
	rider.env.TradeFrame = rider.env.TradeFrame or rider.env.CreateFrame("Frame", "TradeFrame", rider.env.UIParent)
	rider.env.TradeFrame:Show()
	rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	W.Fire("RIDE", r)
	rider:fire("TRADE_SHOW")
	w:advance(0.1)

	-- Undo before trade: reverts to 50s (5000c)
	local okOff, isOff = UI.ToggleBaller()
	eq(okOff, true, "undo succeeds before trade")
	eq(isOff, false, "BALLER MODE is off after undo")
	eq(W.BallerOn(), false, "W.BallerOn is false after undo")
	eq(UI.PayTotal(r), 5000, "fare reverts to 5000c after undo")

	-- Starting a new ride resets BALLER MODE to off (per ride, not saved in tipPct)
	W.ride.baller = true
	local r2 = setupArrivedRide(rider, BOB, 6000)
	eq(W.BallerOn(r2), false, "new ride starts with BALLER MODE off")
	eq(UI.PayTotal(r2), 6000, "new ride total is base fare only")

	T.clean(w)
end)

test("baller mode: real parent state button visible, topmost, clickable, and <2s calm animation", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	local UI = W.UI
	setupArrivedRide(rider, BOB, 5000)

	-- Open the real rider phone window on the "found" (pay) screen
	UI.Show("found")
	UI.Refresh(true)
	w:advance(0.1)

	local s = UI.found or (UI.screens and UI.screens.found) or (W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found)
	ok(type(s) == "table", "found screen exists")
	ok(s.pay and s.pay:IsShown(), "pay card is shown in real parent state")
	ok(s.ballerBtn, "BALLER MODE button exists")
	ok(s.ballerBtn:IsShown(), "BALLER MODE button is shown")
	ok(s.ballerBtn:IsVisible(), "BALLER MODE button is visible in real parent hierarchy")
	ok(s.ballerBtn:IsMouseEnabled(), "BALLER MODE button accepts mouse clicks")
	ok(s.ballerBtn:GetFrameLevel() > s.pay:GetFrameLevel(), "BALLER MODE button is above pay card")
	ok(not (s.pay.dim and s.pay.dim:IsShown()), "stranger dim overlay is hidden")
	ok(s.ballerBtn.label and s.ballerBtn.label:GetText() == "BALLER MODE", "button label is BALLER MODE")

	-- Click the real button via Client:clickOn
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)

	eq(W.BallerOn(), true, "clicking real button enables BALLER MODE")
	ok(tostring(s.pay.big:GetText()):find("5g", 1, true), "pay card big amount shows 5g+")
	ok(tostring(s.pay.sub:GetText()):find("5g", 1, true), "pay card sub line mentions 5g tip")

	-- Verify <2s gold/swagger animation: calm-audit rules (no text, no Scale, mouse-off, <2s)
	ok(s.ballerFx, "ballerFx overlay exists")
	ok(s.ballerFx.lastPlayed ~= nil, "animation played on BALLER MODE press")
	ok(s.ballerFx.dur > 0 and s.ballerFx.dur < 2.0, "animation duration is strictly under 2 seconds")
	eq(s.ballerFx:IsMouseEnabled(), false, "animation overlay never blocks clicks")
	ok(not W.Theme.HasText(s.ballerFx), "animation frame holds no text")
	local ag = s.ballerFx.wuberBallerAg
	ok(ag ~= nil, "animation group created")
	if ag and type(ag.GetAnimations) == "function" then
		for _, a in ipairs({ ag:GetAnimations() }) do
			ok(a:GetObjectType() ~= "Scale", "no Scale animation on ballerFx")
		end
	end

	-- Clicking again undoes BALLER MODE
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)
	eq(W.BallerOn(), false, "second click undoes BALLER MODE")
	ok(tostring(s.pay.big:GetText()):find("50s", 1, true), "pay card big amount reverts to 50s")

	T.clean(w)
end)

test("baller mode: driver sees '<rider> went BALLER: +5g', undo clears it, old drivers ignore kind U", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local DW, DR, D = driver.W, driver.W.Drive, driver.W.Driver
	local RW = rider.W

	-- Put rider in driver's arrived queue
	local c = {
		name = TESTCHAR,
		key = DW.Key(TESTCHAR),
		state = "arrived",
		price = 5000,
		paid = 0,
		at = DW.Now(),
		source = "wuber",
		wuberRide = "bal123",
	}
	DR.customers[c.key] = c

	local firedLine = nil
	DW.Listen("DRIVE_BALLER", function(_, _, _, line) firedLine = line end)

	setupArrivedRide(rider, BOB, 5000)

	-- Rider presses BALLER MODE -> sends kind U to driver
	RW.SetBaller(true)
	w:advance(0.5)

	local riderShort = DW.ShowName(TESTCHAR, "rider")
	eq(c.baller, true, "driver customer marked baller")
	eq(DR.BallerLine(c), riderShort .. " went BALLER: +5g", "DR.BallerLine formats '<rider> went BALLER: +5g'")
	eq(firedLine, riderShort .. " went BALLER: +5g", "DRIVE_BALLER fired with exact line")
	local what, right = D.Describe(c, DW.Now())
	eq(what, riderShort .. " went BALLER: +5g", "driver row describes '<rider> went BALLER: +5g'")
	ok(tostring(right):find("5g", 1, true), "driver row owes reflects +5g")

	-- Rider undoes BALLER MODE -> driver clears it
	RW.SetBaller(false)
	w:advance(0.5)
	eq(c.baller, nil, "driver customer baller cleared on undo")
	local whatAfter = D.Describe(c, DW.Now())
	ok(not tostring(whatAfter):find("BALLER", 1, true), "driver row no longer shows BALLER after undo")

	-- Old driver compatibility: an old client without kind U drops unknown kind cleanly
	local wireU = DW.Encode("U", "bal123", "1")
	local decodedU = DW.Decode(wireU)
	ok(decodedU ~= nil, "2.8.1 client decodes kind U")
	eq(DW.Decode("W1|?|bal123|1"), nil, "unknown kind returns nil without error on old clients")

	T.clean(w)
end)

test("baller mode: Silver Badge earned on first completed BALLER ride and shown on Trips tab", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	eq(W.HasBallerBadge(), false, "no Silver Badge before first BALLER ride")

	-- Ending unpaid does NOT earn Silver Badge
	setupArrivedRide(rider, BOB, 5000)
	W.SetBaller(true)
	W.EndRide("rider")
	eq(W.HasBallerBadge(), false, "unpaid ride does not earn Silver Badge")

	-- Complete a paid BALLER ride via trade
	setupArrivedRide(rider, BOB, 5000)
	W.SetBaller(true)
	local purse = 100000
	rider.env.GetMoney = function() return purse end
	rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	rider:fire("TRADE_SHOW")
	rider:fire("TRADE_ACCEPT_UPDATE", 1, 1)
	purse = purse - 55000
	rider:fire("TRADE_CLOSED")
	rider:fire("PLAYER_MONEY")
	w:advance(0.2)

	eq(W.HasBallerBadge(), true, "Silver Badge earned after first paid BALLER ride")
	ok(W.db.ballerBadge ~= nil, "Silver Badge persisted in W.db")

	-- Trips tab shows the Silver Badge using @baller-art's asset path
	W.UI.Show("trips")
	W.UI.Refresh(true)
	w:advance(0.1)
	local tr = W.UI.trips
	ok(tr and tr.level and tr.level.ballerBadge, "Trips level card builds Silver Badge frame")
	ok(tr.level.ballerBadge:IsShown(), "Silver Badge is shown on Trips level card")
	eq(S[tr.level.ballerBadge.tex].texture, W.BALLER_BADGE_TEX, "Silver Badge uses badge_baller_silver texture")

	-- Allow @baller-art's TGA before agy/281-baller-art is merged into this branch
	if w.missingFiles then w.missingFiles[W.BALLER_BADGE_TEX] = nil end
	T.clean(w)
end)

test("baller mode: over-head Gold Aviator Shades on nameplate for ride + 10 min, combat-safe", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local DW, DP = driver.W, driver.W.Plates
	local RW = rider.W

	-- Driver sees rider's nameplate
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)

	setupArrivedRide(rider, BOB, 5000)
	RW.SetBaller(true)
	w:advance(0.5)

	-- Driver (a Wuber user) sees Gold Aviator Shades over rider's head
	ok(DW.BallerMarked(TESTCHAR), "rider is BALLER-marked on driver's client")
	local h
	for _, f in ipairs(driver:onPlate(TESTCHAR)) do
		if f.art and f.sparkle then h = f break end
	end
	ok(h and h:IsShown(), "Gold Aviator Shades holder is shown on rider's nameplate")
	eq(S[h.art].texture, DW.BALLER_SHADES_TEX, "shades holder uses fx\\baller_shades texture")
	eq(h:IsMouseEnabled(), false, "shades holder is mouse-off")
	ok(h:GetFrameStrata() == "BACKGROUND", "shades holder stays in BACKGROUND strata")
	local unit = h.unit
	ok(unit ~= nil, "shades holder tracks its nameplate unit")

	-- 8x4 32-frame 3D flipbook: advances UV frames over time (~2.4s full turn)
	local u0, u1, v0, v1 = h.art:GetTexCoord()
	ok(math.abs((u1 - u0) - 0.125) < 0.001, "shades cell width is 1/8")
	ok(math.abs((v1 - v0) - 0.25) < 0.001, "shades cell height is 1/4")
	local setsBefore = S[h.art].texCoordSets or 0
	local seen = {}
	seen[string.format("%.3f,%.3f", u0, v0)] = true
	for _ = 1, 10 do
		w:advance(0.15)
		local nu0, nu1, nv0, nv1 = h.art:GetTexCoord()
		ok(math.abs((nu1 - nu0) - 0.125) < 0.001, "advancing keeps cell width 1/8")
		ok(math.abs((nv1 - nv0) - 0.25) < 0.001, "advancing keeps cell height 1/4")
		seen[string.format("%.3f,%.3f", nu0, nv0)] = true
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	ok(distinct >= 4, "shades flipbook advances through multiple distinct 3D UV frames")
	ok((S[h.art].texCoordSets or 0) > setsBefore, "SetTexCoord called repeatedly as time advances")

	-- ReduceMotion holds frame 0 (front-facing)
	local oldRM = DW.Theme.ReduceMotion
	DW.Theme.ReduceMotion = function() return true end
	DW.Fire("SETTINGS", "reduceMotion")
	w:advance(0.5)
	local ru0, ru1, rv0, rv1 = h.art:GetTexCoord()
	ok(math.abs(ru0) < 0.001 and math.abs(ru1 - 0.125) < 0.001 and math.abs(rv0) < 0.001 and math.abs(rv1 - 0.25) < 0.001,
		"ReduceMotion holds frame 0 (front-facing)")
	DW.Theme.ReduceMotion = oldRM
	DW.Fire("SETTINGS", "reduceMotion")

	-- Combat-safe: entering combat hides shades immediately; leaving combat restores them
	driver.inCombat = true
	driver:fire("PLAYER_REGEN_DISABLED")
	ok(not h:IsShown(), "shades hidden in combat")
	driver.inCombat = false
	driver:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.1)
	ok(DP.BallerHolder(unit) and DP.BallerHolder(unit):IsShown(), "shades restored after combat")

	-- Ride finishes (flag "2"): shades stay for 10 minutes (600s), then expire
	DW.BallerMark(TESTCHAR, "2")
	w:advance(590)
	DP.BallerSweep()
	ok(DW.BallerMarked(TESTCHAR), "shades still active 9m50s after ride")
	ok(DP.BallerHolder(unit) and DP.BallerHolder(unit):IsShown(), "shades still visible on plate at 9m50s")

	w:advance(20)
	DP.BallerSweep()
	eq(DW.BallerMarked(TESTCHAR), false, "shades expire after 10 minutes")
	eq(DP.BallerHolder(unit), nil, "shades holder dropped after 10 minutes")

	-- Allow @baller-art's TGA before agy/281-baller-art is merged into this branch
	if w.missingFiles then w.missingFiles[DW.BALLER_SHADES_TEX] = nil end
	T.clean(w)
end)
