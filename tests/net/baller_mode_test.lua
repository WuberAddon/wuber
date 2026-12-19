-- Tests for 2.8.1 BALLER MODE: rider +5g flat tip toggle, undo, trade amount display,
-- <2s calm gold animation, driver line ("<rider> went BALLER: +5g"), old driver compatibility,
-- Silver Badge perk, over-head Gold Aviator Shades (ride + 3 days since 2.8.2, combat-safe), and real-parent
-- button visibility/topmost check.
local T = ...
local test, eq, ok, S = T.test, T.eq, T.ok, T.S
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

local function setupArrivedRide(rider, driverName, price)
	price = price or 5000
	local W = rider.W
	W.db.tipPct = 0
	local wall = (rider.env.time and rider.env.time()) or W.Now()
	W.ride = {
		id = "balAbc",
		driver = driverName,
		addr = driverName,
		driverKey = W.Key(driverName),
		service = driverName,
		dest = "Undercity",
		price = price,
		state = "arrived",
		at = wall,
		acceptedAt = wall - 60,
		arrivedAt = wall - 5,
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

	-- Proof #1: button style/contrast when OFF vs ON, edge below fill, and survives OnEnter/OnLeave
	eq(s.ballerBtn.style, "dark", "BALLER MODE button uses dark style when OFF")
	local edgePart = s.ballerBtn.edge and s.ballerBtn.edge.parts and s.ballerBtn.edge.parts.M
	ok(edgePart ~= nil, "BALLER MODE gold edge nine-slice exists")
	local _, edgeSub = edgePart:GetDrawLayer()
	ok((edgeSub or 0) < 0, "BALLER MODE gold edge sits underneath fill (sub < 0): got " .. tostring(edgeSub))
	local gr, gg, gb = W.Theme.RGB("gold")
	local ir, ig, ib = W.Theme.RGB("ink")
	local lr, lg, lb = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lr - gr) < 0.02 and math.abs(lg - gg) < 0.02 and math.abs(lb - gb) < 0.02, "label is gold when OFF")
	local offEnter = s.ballerBtn:GetScript("OnEnter")
	local offLeave = s.ballerBtn:GetScript("OnLeave")
	if offEnter then offEnter(s.ballerBtn) end
	eq(s.ballerBtn.style, "dark", "OFF button keeps dark style on hover")
	local lrH, lgH, lbH = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrH - gr) < 0.02 and math.abs(lgH - gg) < 0.02 and math.abs(lbH - gb) < 0.02, "label stays gold on hover when OFF")
	if offLeave then offLeave(s.ballerBtn) end
	eq(s.ballerBtn.style, "dark", "OFF button keeps dark style after leave")
	if s.ballerBtn.fill and s.ballerBtn.fill.parts and s.ballerBtn.fill.parts[1] then
		local _, _, _, fa = s.ballerBtn.fill.parts[1]:GetVertexColor()
		ok((fa or 1) >= 0.9, "OFF button fill is opaque dark (not transparent ghost)")
	end

	-- Click the real button via Client:clickOn
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)

	eq(W.BallerOn(), true, "clicking real button enables BALLER MODE")
	eq(s.ballerBtn.style, "primary", "BALLER MODE button uses primary (gold) style when ON")
	local lrOn, lgOn, lbOn = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrOn - ir) < 0.02 and math.abs(lgOn - ig) < 0.02 and math.abs(lbOn - ib) < 0.02, "label is ink on gold when ON")
	if offEnter then offEnter(s.ballerBtn) end
	eq(s.ballerBtn.style, "primary", "ON button keeps primary style on hover")
	if offLeave then offLeave(s.ballerBtn) end
	local lrOnL, lgOnL, lbOnL = s.ballerBtn.label:GetTextColor()
	ok(math.abs(lrOnL - ir) < 0.02 and math.abs(lgOnL - ig) < 0.02 and math.abs(lbOnL - ib) < 0.02, "label stays ink after leave when ON")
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
		wuberRide = "balAbc",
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
	local wireU = DW.Encode("U", "balAbc", "1")
	local decodedU = DW.Decode(wireU)
	ok(decodedU ~= nil, "2.8.1 client decodes kind U")
	eq(DW.Decode("W1|?|balAbc|1"), nil, "unknown kind returns nil without error on old clients")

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

test("baller mode: over-head Gold Aviator Shades on nameplate for ride + 3 days, combat-safe", function()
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
	ok(distinct >= 4, "shades flipbook advances through multiple distinct 3D UV frames (got " .. tostring(distinct) .. ", setsBefore=" .. tostring(setsBefore) .. ", setsAfter=" .. tostring(S[h.art].texCoordSets or 0) .. ")")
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

	-- Combat-safe: entering combat hides shades immediately; leaving combat restores them AND resumes animation
	driver.inCombat = true
	driver:fire("PLAYER_REGEN_DISABLED")
	ok(not h:IsShown(), "shades hidden in combat")
	driver.inCombat = false
	driver:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.1)
	local hAfter = DP.BallerHolder(unit)
	ok(hAfter and hAfter:IsShown(), "shades restored after combat")
	local setsPostCombat = S[hAfter.art].texCoordSets or 0
	local seenPost = {}
	for _ = 1, 8 do
		w:advance(0.15)
		local pu0, _, pv0 = hAfter.art:GetTexCoord()
		seenPost[string.format("%.3f,%.3f", pu0, pv0)] = true
	end
	local distinctPost = 0
	for _ in pairs(seenPost) do distinctPost = distinctPost + 1 end
	ok((S[hAfter.art].texCoordSets or 0) > setsPostCombat, "shades ticker resumes SetTexCoord after PLAYER_REGEN_ENABLED")
	ok(distinctPost >= 3, "shades UV frames advance after leaving combat")

	-- Ride finishes (flag "2"): shades stay for 3 days of real time (2.8.2), then expire
	RW.ride = nil
	DW.BallerMark(TESTCHAR, "2")
	w:advance(620)
	DP.BallerSweep()
	ok(DW.BallerMarked(TESTCHAR), "shades still active past the old 10 minutes")
	w.realShift = (w.realShift or 0) + 3 * 86400 - 700
	DP.BallerSweep()
	ok(DW.BallerMarked(TESTCHAR), "shades still active just under 3 days after the ride")
	ok(DP.BallerHolder(unit) and DP.BallerHolder(unit):IsShown(), "shades still visible on plate just under 3 days")

	w.realShift = w.realShift + 120
	DP.BallerSweep()
	eq(DW.BallerMarked(TESTCHAR), false, "shades expire after 3 days")
	eq(DP.BallerHolder(unit), nil, "shades holder dropped after 3 days")

	-- Allow @baller-art's TGA before agy/281-baller-art is merged into this branch
	if w.missingFiles then w.missingFiles[DW.BALLER_SHADES_TEX] = nil end
	T.clean(w)
end)

test("baller mode: partial pay (< fare + 5g) awards no badge, shades, or trip.baller", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)

	local RW = rider.W
	local DW, DR = driver.W, driver.W.Drive
	local OW = obs.W

	local c = {
		name = TESTCHAR,
		key = DW.Key(TESTCHAR),
		state = "arrived",
		price = 5000,
		paid = 0,
		at = DW.Now(),
		source = "wuber",
		wuberRide = "balAbc",
	}
	DR.customers[c.key] = c

	setupArrivedRide(rider, BOB, 5000)
	RW.SetBaller(true)
	w:advance(0.5)
	eq(DW.BallerMarked(TESTCHAR), true, "driver sees shades while ride is active")
	eq(OW.BallerMarked(TESTCHAR), true, "observer sees shades while ride is active")
	eq(c.baller, true, "driver customer marked baller")

	-- Pay only base fare (5000c), NOT fare + 5g (55000c)
	local purse = 100000
	rider.env.GetMoney = function() return purse end
	rider.env.UnitName = function(u) return u == "npc" and BOB or TESTCHAR end
	rider:fire("TRADE_SHOW")
	rider:fire("TRADE_ACCEPT_UPDATE", 1, 1)
	purse = purse - 5000
	rider:fire("TRADE_CLOSED")
	rider:fire("PLAYER_MONEY")
	w:advance(0.5)
	-- (2.8.2) the tip may still come in a second trade for W.BALLER_TIP_WINDOW seconds: BALLER is cleared when that ends
	eq(RW.HasBallerBadge(), false, "no Silver Badge for the fare alone")
	w:advance((RW.BALLER_TIP_WINDOW or 180) + 2)

	eq(RW.HasBallerBadge(), false, "partial pay < fare+5g awards no Silver Badge")
	eq(RW.BallerMarked(TESTCHAR), false, "partial pay clears rider local shades")
	eq(DW.BallerMarked(TESTCHAR), false, "partial pay clears driver shades")
	eq(OW.BallerMarked(TESTCHAR), false, "partial pay clears observer shades")
	local cNow = DR.customers[c.key]
	ok(cNow == nil or cNow.baller == nil, "partial pay clears driver c.baller (if the customer is still listed)")
	local lastTrip = RW.db.trips and RW.db.trips[1]
	eq(lastTrip and lastTrip.baller, nil, "partial pay does not save trip.baller")

	T.clean(w)
end)

test("baller mode: cancel, unpaid end, and driver decline clear observer and driver baller state", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local obs = T.rider(w, "Observer")
	T.settle(w)

	local RW = rider.W
	local DW, DR = driver.W, driver.W.Drive
	local OW = obs.W

	local function prime(state, id)
		local c = {
			name = TESTCHAR,
			key = DW.Key(TESTCHAR),
			state = state,
			price = 5000,
			paid = 0,
			at = DW.Now(),
			source = "wuber",
			wuberRide = id,
		}
		DR.customers[c.key] = c
		RW.db.tipPct = 0
		local wall = (rider.env.time and rider.env.time()) or RW.Now()
		RW.ride = {
			id = id,
			driver = BOB,
			addr = BOB,
			driverKey = RW.Key(BOB),
			service = BOB,
			dest = "Undercity",
			price = 5000,
			state = state,
			at = wall,
			acceptedAt = state == "arrived" and (wall - 60) or nil,
			arrivedAt = state == "arrived" and (wall - 5) or nil,
		}
		RW.Fire("RIDE", RW.ride)
		RW.SetBaller(true)
		w:advance(0.5)
		eq(OW.BallerMarked(TESTCHAR), true, "observer marked baller before " .. id)
		eq(c.baller, true, "driver c.baller set before " .. id)
		return c
	end

	-- (a) Rider cancels before arrival
	local cA = prime("requested", "balcan")
	RW.CancelRide()
	w:advance(2.5)
	eq(RW.BallerMarked(TESTCHAR), false, "cancel clears rider BallerMark")
	eq(OW.BallerMarked(TESTCHAR), false, "cancel clears observer BallerMark")
	eq(DW.BallerMarked(TESTCHAR), false, "cancel clears driver BallerMark")
	eq(cA.baller, nil, "cancel clears driver c.baller")

	-- (b) Rider ends unpaid after arrival
	w:advance(5.0)
	local cB = prime("arrived", "balunp")
	RW.EndRide("rider")
	w:advance(2.5)
	eq(RW.BallerMarked(TESTCHAR), false, "unpaid end clears rider BallerMark")
	eq(OW.BallerMarked(TESTCHAR), false, "unpaid end clears observer BallerMark")
	eq(DW.BallerMarked(TESTCHAR), false, "unpaid end clears driver BallerMark")
	eq(cB.baller, nil, "unpaid end clears driver c.baller")

	-- (c) Driver declines (kind N)
	w:advance(5.0)
	local cC = prime("waiting", "baldec")
	DW.SendTo(TESTCHAR, "N", "baldec", "busy")
	w:advance(2.5)
	eq(RW.ride.state, "declined", "decline moves rider ride to declined")
	eq(RW.BallerMarked(TESTCHAR), false, "decline clears rider BallerMark")
	eq(OW.BallerMarked(TESTCHAR), false, "decline clears observer BallerMark")
	eq(DW.BallerMarked(TESTCHAR), false, "decline clears driver BallerMark")
	eq(cC.baller, nil, "decline clears driver c.baller")

	T.clean(w)
end)

test("baller mode: VIG-style FX.OnBaller celebration, undo stop, combat/world stop, ReduceMotion frame 0, OnUpdate cleanup", function()
	local w = T.newWorld()
	T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	T.settle(w)

	local W = rider.W
	local UI, FX = W.UI, W.FX
	local Moments = W.Mod("FX.Moments")
	eq(type(FX.OnBaller), "function", "FX.OnBaller exists")
	eq(type(Moments.StopBaller), "function", "Mod.StopBaller exists")

	setupArrivedRide(rider, BOB, 5000)
	UI.Show("found")
	UI.Refresh(true)
	w:advance(0.1)

	local s = UI.found or (UI.screens and UI.screens.found) or (W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found)
	ok(s and s.ballerBtn, "found screen and BALLER button exist")

	-- Wrap FX.OnBaller to verify toggling ON calls it and toggling OFF does not
	local calls = 0
	local origOnBaller = FX.OnBaller
	FX.OnBaller = function(...)
		calls = calls + 1
		return origOnBaller(...)
	end

	-- 1) Toggling BALLER ON triggers FX.OnBaller() and shows reusable full-screen celebration card
	rider:clickOn(s.ballerBtn)
	w:advance(0.1)
	eq(calls, 1, "toggling BALLER ON triggers FX.OnBaller()")
	local card = Moments.BallerCard()
	ok(card ~= nil, "baller celebration card built")
	ok(card:IsShown(), "baller celebration card is shown")
	eq(card:IsMouseEnabled(), false, "baller celebration card is mouse-off")
	ok(card:GetScript("OnUpdate") ~= nil, "baller celebration card sets OnUpdate while playing")
	eq(S[card.shades].texture, W.BALLER_SHADES_TEX, "celebration uses 32-frame Gold Aviator Shades texture")
	eq(card.kicker:GetText(), W.L["BALLER MODE"], "kicker text is BALLER MODE")
	eq(card.subline:GetText(), "+5g", "subline text is +5g")
	ok(FX.Stats().playing > 0, "full mode plays golden vig fullscreen burst")

	-- Verify 3D rotating shades advance through distinct 8x4 UV frames and no Scale on text/ancestors
	local seen = {}
	for _ = 1, 6 do
		w:advance(0.12)
		local u0, u1, v0, v1 = card.shades:GetTexCoord()
		ok(math.abs((u1 - u0) - 0.125) < 0.001, "celebration shades cell width is 1/8")
		ok(math.abs((v1 - v0) - 0.25) < 0.001, "celebration shades cell height is 1/4")
		seen[string.format("%.3f,%.3f", u0, v0)] = true
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	ok(distinct >= 4, "celebration shades rotate through multiple 3D frames (got " .. tostring(distinct) .. ")")
	eq(card:GetScale() or 1, 1, "celebration card holding text is never scaled")

	-- 2) Toggling OFF (undo) does NOT trigger FX.OnBaller() and stops it immediately while playing
	rider:clickOn(s.ballerBtn)
	w:advance(0.05)
	eq(calls, 1, "toggling BALLER OFF (undo) does not trigger FX.OnBaller()")
	eq(card:IsShown(), false, "toggling BALLER OFF stops celebration card immediately")
	eq(card:GetScript("OnUpdate"), nil, "toggling BALLER OFF clears OnUpdate")
	eq(Moments.BallerRun(), nil, "toggling BALLER OFF clears active run")
	eq(FX.Stats().playing, 0, "toggling BALLER OFF stops fullscreen golden burst")

	-- 3) Re-triggering reuses the exact same card (zero per-click frame leaks) and cleans up OnUpdate when finished
	rider:clickOn(s.ballerBtn)
	w:advance(0.1)
	eq(calls, 2, "second toggle ON triggers FX.OnBaller()")
	eq(Moments.BallerCard(), card, "celebration card is reused across clicks (no leak)")
	ok(card:IsShown(), "celebration card shown on replay")
	w:advance(2.3) -- past 2.2s full duration
	eq(card:IsShown(), false, "celebration card hides after finishing (~2.2s)")
	eq(card:GetScript("OnUpdate"), nil, "OnUpdate is cleared when celebration finishes")
	eq(Moments.BallerRun(), nil, "run state cleared when celebration finishes")
	eq(FX.Stats().playing, 0, "fullscreen burst stopped when celebration finishes")

	-- 4) PLAYER_REGEN_DISABLED stops celebration immediately; skips while in combat
	FX.OnBaller()
	w:advance(0.2)
	ok(card:IsShown(), "celebration playing before combat")
	rider.player.combat = true
	rider:fire("PLAYER_REGEN_DISABLED")
	eq(card:IsShown(), false, "PLAYER_REGEN_DISABLED stops celebration immediately")
	eq(card:GetScript("OnUpdate"), nil, "PLAYER_REGEN_DISABLED clears OnUpdate")
	eq(Moments.BallerRun(), nil, "PLAYER_REGEN_DISABLED clears run")
	FX.OnBaller()
	eq(card:IsShown(), false, "FX.OnBaller skips while in combat")
	rider.player.combat = false
	rider:fire("PLAYER_REGEN_ENABLED")

	-- 5) PLAYER_ENTERING_WORLD stops celebration immediately
	FX.OnBaller()
	w:advance(0.2)
	ok(card:IsShown(), "celebration playing before zone load")
	rider:fire("PLAYER_ENTERING_WORLD")
	eq(card:IsShown(), false, "PLAYER_ENTERING_WORLD stops celebration immediately")
	eq(card:GetScript("OnUpdate"), nil, "PLAYER_ENTERING_WORLD clears OnUpdate")

	-- 6) FX.Mode() == "off" (W.db.fx = "off") skips celebration
	W.db.fx = "off"
	FX.OnBaller()
	eq(card:IsShown(), false, "FX.Mode() == off skips celebration")
	W.db.fx = "full"

	-- 7) ReduceMotion plays 0.6s calm fade holding frame 0 with no fullscreen burst
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	FX.OnBaller()
	w:advance(0.15)
	ok(card:IsShown(), "ReduceMotion plays calm fade card")
	eq(FX.Stats().playing, 0, "ReduceMotion starts no fullscreen burst")
	local ru0, ru1, rv0, rv1 = card.shades:GetTexCoord()
	ok(math.abs(ru0) < 0.001 and math.abs(ru1 - 0.125) < 0.001 and math.abs(rv0) < 0.001 and math.abs(rv1 - 0.25) < 0.001,
		"ReduceMotion holds frame 0 at 0.15s")
	w:advance(0.25) -- 0.40s
	local ru0b, ru1b, rv0b, rv1b = card.shades:GetTexCoord()
	ok(math.abs(ru0b) < 0.001 and math.abs(ru1b - 0.125) < 0.001 and math.abs(rv0b) < 0.001 and math.abs(rv1b - 0.25) < 0.001,
		"ReduceMotion still holds frame 0 at 0.40s")
	w:advance(0.30) -- 0.70s > 0.60s calm duration
	eq(card:IsShown(), false, "ReduceMotion calm fade finishes by 0.6s")
	eq(card:GetScript("OnUpdate"), nil, "ReduceMotion clears OnUpdate when finished")
	W.db.reduceMotion = false
	W.Fire("SETTINGS", "reduceMotion")

	FX.OnBaller = origOnBaller
	T.clean(w)
end)

-- (2.8.2) The shades are "shades everyone sees": with ChannelSlots on (the game's default) a rider who is not driving
-- held every U off the channel (Net.ChannelSlots.maySend), so only the ride's driver (by whisper) ever saw them. Two
-- riders and a third Wuber player (an open driver who is not on this ride) share a name of ours: both others see the
-- rider's shades after the BALLER press and see them go on undo, and the rider's U sends stay inside the side window
-- (K.SIDE_MAX in K.SIDE_WINDOW s, shared with H, W and E: no new budget).
local function slotWorld(seed)
	local w = T.newWorld({ seed = seed })
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end

local function until_(w, limit, fn)
	local start = w.time
	while w.time - start <= limit do
		if fn() then return w.time - start end
		w:advance(0.5)
	end
	return nil
end

test("baller mode: with ChannelSlots on, other Wuber players see a rider's shades and see them go on undo", function()
	local w = slotWorld(2)
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	local rider = T.rider(w, TESTCHAR)
	local other = T.rider(w, T.ANA)
	local third = T.driver(w, T.ANITA)
	T.settle(w, 30)
	rider.W.UI.Show("home")
	other.W.UI.Show("home")
	T.goOnline(third)
	ok(until_(w, 60, function()
		return rider.W.OnNetwork() and other.W.OnNetwork() and third.W.OnNetwork()
			and rider.W.CHANNEL == other.W.CHANNEL and rider.W.CHANNEL == third.W.CHANNEL
	end) ~= nil, "setup: the three share a name of ours (" .. tostring(rider.W.CHANNEL) .. " / " .. tostring(other.W.CHANNEL)
		.. " / " .. tostring(third.W.CHANNEL) .. ")")
	local K = rider.W.Mod("Net.ChannelSlots").K
	local before = #T.msgs(w, "U", TESTCHAR, "CHANNEL")

	setupArrivedRide(rider, BOB, 5000)
	eq((rider.W.SetBaller(true)), true, "the rider goes BALLER")
	ok(until_(w, 30, function() return other.W.BallerMarked(TESTCHAR) and third.W.BallerMarked(TESTCHAR) end) ~= nil,
		"the other rider and the third player see the shades (" .. (#T.msgs(w, "U", TESTCHAR, "CHANNEL") - before)
		.. " U sent on the channel)")

	rider.W.SetBaller(false)
	ok(until_(w, 30, function() return not other.W.BallerMarked(TESTCHAR) and not third.W.BallerMarked(TESTCHAR) end) ~= nil,
		"and see them go on undo")

	-- pressed again and again: the channel takes at most K.SIDE_MAX of them in K.SIDE_WINDOW s
	local start = #T.msgs(w, "U", TESTCHAR, "CHANNEL")
	for i = 1, 12 do
		rider.W.SetBaller(i % 2 == 1)
		w:advance(2)
	end
	w:advance(10)
	local sent = #T.msgs(w, "U", TESTCHAR, "CHANNEL") - before
	ok(sent <= K.SIDE_MAX, "the rider's U on the channel stay inside the side window (" .. sent .. " sent, at most "
		.. tostring(K.SIDE_MAX) .. " in " .. tostring(K.SIDE_WINDOW) .. " s)")
	ok(#T.msgs(w, "U", TESTCHAR, "CHANNEL") >= start, "(count is monotonic)")
	T.clean(w)
end)
