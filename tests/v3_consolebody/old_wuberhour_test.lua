-- Cases taken out of tests/wuberhour/wuberhour_test.lua when version 3 was split up: they look at the screens of the part "consolebody" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setRealmClock(c, h, m, srvTime, pcTime)
	c.env.GetGameTime = function() return h, m end
	if srvTime ~= nil then c.env.GetServerTime = function() return srvTime end end
	if pcTime ~= nil then c.env.time = function() return pcTime end end
end

local function makeDriver(w, name, opts)
	opts = opts or {}
	local d = T.driver(w, name or "Lock One", { price = opts.price or 10000, dest = opts.dest or "Undercity" })
	T.settle(w)
	d.W.Char().price = opts.price or 10000
	if opts.dest then d.W.Char().dest = opts.dest end
	if d.W.Driver and d.W.Driver.SetOnline then d.W.Driver.SetOnline(true) end
	w:advance(1)
	return d
end

test("wuberhour: 4:15 Drive-tab card (Join today / Not today)", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Card Lock", { price = 10000, dest = "Undercity" })
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	local srv = 1797783300 -- 16:15 UTC

	-- Open Drive tab
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(0.5)

	-- 16:14: card hidden
	setRealmClock(d, 16, 14, srv - 60, srv - 60)
	D.RefreshNow()
	local v = D.ui and D.ui.console
	ok(v ~= nil, "driver console built")
	eq(v.wuberHourCard and v.wuberHourCard:IsShown() or false, false, "card hidden at 16:14")

	-- 16:15 (pre): card shown with exact text and buttons
	setRealmClock(d, 16, 15, srv, srv)
	D.RefreshNow()
	ok(v.wuberHourCard ~= nil and v.wuberHourCard:IsShown(), "card shown at 16:15")
	eq(v.wuberHourCard.text:GetText(), "WUBER HOUR at 4:20", "card text")
	ok(v.wuberHourCard.joinBtn and v.wuberHourCard.joinBtn:IsShown(), "Join today button shown")
	ok(v.wuberHourCard.skipBtn and v.wuberHourCard.skipBtn:IsShown(), "Not today button shown")

	-- Click "Join today" -> opts in for today, card hides
	d:scrollIntoView(v.wuberHourCard.joinBtn)
	d:clickOn(v.wuberHourCard.joinBtn)
	w:advance(0.2)
	eq(W.Char().wuberHourJoinDay, W.RealmDay(), "Join today stamps wuberHourJoinDay")
	eq(v.wuberHourCard:IsShown(), false, "card hides after Join today")

	-- Reset and test 16:30 (active) + "Not today"
	w:advance(0.6) -- (what comes or moves up right after a click takes none for a moment: clicks_test)
	W.Char().wuberHourJoinDay = 0
	setRealmClock(d, 16, 30, srv + 900, srv + 900)
	D.RefreshNow()
	ok(v.wuberHourCard:IsShown(), "card shown at 16:30 when not yet decided")
	d:scrollIntoView(v.wuberHourCard.skipBtn)
	d:clickOn(v.wuberHourCard.skipBtn)
	w:advance(0.2)
	eq(W.Char().wuberHourSkipDay, W.RealmDay(), "Not today stamps wuberHourSkipDay")
	eq(v.wuberHourCard:IsShown(), false, "card hides after Not today")

	-- Reset and test wuberHourAuto = true -> card hidden
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourAuto = true
	D.RefreshNow()
	eq(v.wuberHourCard:IsShown(), false, "card hidden when wuberHourAuto is true")

	-- Reset auto, test 17:20 -> card hidden
	W.Char().wuberHourAuto = false
	setRealmClock(d, 17, 20, srv + 3900, srv + 3900)
	D.RefreshNow()
	eq(v.wuberHourCard:IsShown(), false, "card hidden at 17:20")

	T.clean(w)
end)

test("wuberhour: undecided driver shows 4:15 card at 16:15 and hides at 17:20; undecided and raid-mode drivers send 0 beacons and 0 CFGs", function()
	local w = T.newWorld()
	local srv1614 = 1797783240
	local srv1615 = 1797783300
	local srv1620 = 1797783600
	local srv1720 = 1797787200

	local dc = makeDriver(w, "Card Driver", { price = 10000, dest = "Undercity" })
	dc.W.db.coach = true
	dc.W.Char().frontDoor = true
	dc.W.Char().wizard = true
	dc.W.Char().wuberHourAuto = false
	dc.W.Char().wuberHourJoinDay = 0
	dc.W.Char().wuberHourSkipDay = 0
	setRealmClock(dc, 16, 14, srv1614, srv1614)
	dc.W.UI.Toggle(true)
	w:advance(0.5)
	dc.W.UI.SelectTab("Drive")
	w:advance(6)

	-- Raid-mode driver in a separate world (even with auto-join enabled) must never sync CFG/beacon
	local wRaid = T.newWorld()
	local dr = makeDriver(wRaid, "Raid Driver", { price = 10000, dest = "Undercity" })
	local rh = T.rider(wRaid, "Raid Helper")
	dr.W.Drive.WuberHourSetAuto(true)
	dr.W.Drive.SetMode("raid")
	wRaid:group({ "Raid Driver", "Raid Helper" })
	T.settle(wRaid)
	setRealmClock(dr, 16, 14, srv1614, srv1614)
	setRealmClock(rh, 16, 14, srv1614, srv1614)
	wRaid:advance(6)

	local vc = dc.W.Driver.ui and dc.W.Driver.ui.console
	ok(vc ~= nil, "undecided driver console built")
	eq(vc.wuberHourCard and vc.wuberHourCard:IsShown() or false, false, "16:14 card hidden")

	local cardBeacons, cardCfgs, raidBeacons, raidCfgs = 0, 0, 0, 0
	local origCardChan, origCardSend = dc.W.SendChannel, dc.W.Drive.Send
	dc.W.SendChannel = function(kind, ...) if kind == "D" then cardBeacons = cardBeacons + 1 end return origCardChan(kind, ...) end
	dc.W.Drive.Send = function(kind, ...) if kind == "CFG" then cardCfgs = cardCfgs + 1 end return origCardSend(kind, ...) end
	local origRaidChan, origRaidSend = dr.W.SendChannel, dr.W.Drive.Send
	dr.W.SendChannel = function(kind, ...) if kind == "D" then raidBeacons = raidBeacons + 1 end return origRaidChan(kind, ...) end
	dr.W.Drive.Send = function(kind, ...) if kind == "CFG" then raidCfgs = raidCfgs + 1 end return origRaidSend(kind, ...) end

	-- 16:15: card auto-shows within 1 tick; 0 beacons/CFGs on both
	setRealmClock(dc, 16, 15, srv1615, srv1615)
	setRealmClock(dr, 16, 15, srv1615, srv1615)
	setRealmClock(rh, 16, 15, srv1615, srv1615)
	w:advance(1)
	wRaid:advance(1)
	ok(vc.wuberHourCard ~= nil and vc.wuberHourCard:IsShown(), "16:15 card auto-shows within 1 tick")
	eq(cardBeacons, 0, "16:15 undecided sends 0 beacons")
	eq(cardCfgs, 0, "16:15 undecided sends 0 CFGs")
	eq(raidBeacons, 0, "16:15 raid driver sends 0 beacons")
	eq(raidCfgs, 0, "16:15 raid driver sends 0 CFGs")

	-- 16:20: card stays shown; 0 beacons/CFGs on both
	setRealmClock(dc, 16, 20, srv1620, srv1620)
	setRealmClock(dr, 16, 20, srv1620, srv1620)
	setRealmClock(rh, 16, 20, srv1620, srv1620)
	w:advance(1)
	wRaid:advance(1)
	ok(vc.wuberHourCard:IsShown(), "16:20 card stays shown for undecided driver")
	eq(cardBeacons, 0, "16:20 undecided sends 0 beacons")
	eq(cardCfgs, 0, "16:20 undecided sends 0 CFGs")
	eq(raidBeacons, 0, "16:20 raid driver sends 0 beacons")
	eq(raidCfgs, 0, "16:20 raid driver sends 0 CFGs")

	-- 17:20: card auto-hides within 1 tick; 0 beacons/CFGs on both
	setRealmClock(dc, 17, 20, srv1720, srv1720)
	setRealmClock(dr, 17, 20, srv1720, srv1720)
	setRealmClock(rh, 17, 20, srv1720, srv1720)
	w:advance(1)
	wRaid:advance(1)
	eq(vc.wuberHourCard:IsShown(), false, "17:20 card auto-hides within 1 tick")
	eq(cardBeacons, 0, "17:20 undecided sends 0 beacons")
	eq(cardCfgs, 0, "17:20 undecided sends 0 CFGs")
	eq(raidBeacons, 0, "17:20 raid driver sends 0 beacons")
	eq(raidCfgs, 0, "17:20 raid driver sends 0 CFGs")

	dc.W.SendChannel, dc.W.Drive.Send = origCardChan, origCardSend
	dr.W.SendChannel, dr.W.Drive.Send = origRaidChan, origRaidSend
	T.clean(wRaid)
	T.clean(w)
end)
