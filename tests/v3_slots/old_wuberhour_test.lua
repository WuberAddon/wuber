-- Cases taken out of tests/wuberhour/wuberhour_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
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

local function makeRider(w, name)
	local r = T.rider(w, name or "Pip Rider")
	T.settle(w)
	return r
end

test("wuberhour: ride lock across 5:20pm, 2.5g BALLER paid + 3-stack GLOW UP, and both badges", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Lock Driver", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Lock Rider")
	local srv = 1797787140 -- 17:19 UTC
	setRealmClock(d, 17, 19, srv, srv)
	setRealmClock(r, 17, 19, srv, srv)

	d.W.Drive.WuberHourSetAuto(true)
	d.W.Drive.NetCheck()
	w:advance(6)

	-- Rider requests and driver accepts at 17:19
	local okReq = r.W.RequestRide(d.W.Key("Lock Driver"))
	ok(okReq, "rider requested ride at 67s")
	w:advance(2)

	eq(r.W.ride.wuberHour, true, "rider locked r.wuberHour = true from A field 5")
	eq(r.W.ride.price, 6700, "rider locked 67s fare")
	local c = d.W.Drive.customers[d.W.Key("Lock Rider")]
	ok(c ~= nil, "driver has customer row")
	eq(c.wuberHour, true, "driver locked c.wuberHour = true")
	eq(c.agreedPrice, 6700, "driver locked c.agreedPrice = 6700")

	-- Clock crosses 17:20 (WUBER HOUR ends!) BEFORE trade/pay
	setRealmClock(d, 17, 21, srv + 120, srv + 120)
	setRealmClock(r, 17, 21, srv + 120, srv + 120)
	eq(d.W.Drive.WuberHourActive(), false, "WUBER HOUR is now over")
	eq(d.W.Drive.EffectivePrice(), 10000, "new rides would be 1g")

	-- Existing ride stays locked at 67s and 2.5g BALLER!
	eq(d.W.Drive.AgreedPrice(c), 6700, "locked ride keeps 67s agreedPrice after 17:20")
	eq(r.W.BallerTipFor(r.W.ride), 25000, "rider BallerTipFor stays 25000 after 17:20")

	-- Rider enables BALLER MODE -> sends U <id> 1 25000
	local okB, onB = r.W.ToggleBaller()
	ok(okB and onB, "rider toggled BALLER on")
	w:advance(1)
	eq(c.baller, true, "driver heard BALLER")
	eq(c.ballerTip, 25000, "driver locked c.ballerTip = 25000 from 2.9.1 rider")
	eq(r.W.UI.PayTotal({ price = r.W.ride.price, raw = r.W.ride }), 6700 + r.W.UI.TipFor(6700) + 25000, "UI.PayTotal adds 2.5g BALLER")

	-- Complete ride payment: 67s fare + 2.5g tip (31700 copper) -> triggers BALLER award, 3-bar GLOW UP, and both badges
	r.W.ride.state = "arrived"
	local purse = 100000
	local origUnitName = r.env.UnitName
	r.env.UnitName = function(u) if u == "npc" then return "Lock Driver" end return origUnitName(u) end
	r.env.GetMoney = function() return purse end
	r:fire("TRADE_SHOW")
	r:fire("TRADE_ACCEPT_UPDATE", 1, 1)
	purse = purse - 31700
	r:fire("TRADE_CLOSED")
	r:fire("PLAYER_MONEY")
	w:advance(1)

	eq(r.W.ride.ballerPaid, true, "2.5g tip awarded BALLER to rider")
	eq(r.W.db.milestones["wuberhour_rider"] ~= nil, true, "rider earned wuberhour_rider badge")

	-- Driver side: DRIVE_PAID with 67s fare + 2.5g tip awards 3 GLOW UP bars and wuberhour_driver badge
	d.W.Fire("DRIVE_PAID", "Lock Rider", 31700, 25000, d.W.Key("Lock Driver"), true, "t", 6700)
	w:advance(0.5)
	local g = d.W.Char().glow
	ok(type(g) == "table" and (g.bars or 0) >= 3, "driver received 3 GLOW UP bars (got bars=" .. tostring(g and g.bars) .. " wh=" .. tostring(c and c.wuberHour) .. " bt=" .. tostring(c and c.ballerTip) .. " cust=" .. tostring(d.W.Drive.customers[d.W.Key("Lock Rider")] ~= nil) .. ")")
	d.W.CheckMilestones()
	eq(d.W.db.milestones["wuberhour_driver"] ~= nil, true, "driver earned wuberhour_driver badge")

	T.clean(w)
end)

test("wuberhour: strikethrough 5g -> 2g 50s, Reduce motion stops flash, and flash stops at 17:20 while keeping half price", function()
	local w = T.newWorld()
	local r = makeRider(w, "Motion Rider")
	local W = r.W
	local srv = 1797784200 -- 16:30 UTC
	setRealmClock(r, 16, 30, srv, srv)
	W.db.coach = true
	W.Char().frontDoor = true
	W.ride = {
		id = "whuiAb", driver = "Lock", addr = "Lock", driverKey = "lock",
		service = "Lock", dest = "Undercity", price = 6700, state = "arrived",
		wuberHour = true, at = W.Now() - 20, acceptedAt = W.Now() - 15, arrivedAt = W.Now() - 2,
	}
	W.Fire("RIDE", W.ride)
	W.UI.Show("found")
	W.UI.Refresh(true)
	w:advance(0.2)

	local s = W.UI.found or (W.UI.screens and W.UI.screens.found) or (W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found)
	local bBtn = s and s.ballerBtn
	ok(bBtn ~= nil and bBtn:IsShown(), "ballerBtn shown")
	ok(bBtn.whOld and bBtn.whOld:IsShown(), "5g old price shown")
	eq(bBtn.whOld:GetText(), "5g", "old price is plain '5g' (no U+0336)")
	ok(bBtn.whStrike and bBtn.whStrike:IsShown(), "1-2px Texture strikethrough shown")
	ok(bBtn.whNew and bBtn.whNew:IsShown(), "2g 50s new price shown")
	eq(bBtn.whNew:GetText(), "2g 50s", "new price is '2g 50s'")
	ok(bBtn.whFlash and bBtn.whFlash:IsShown(), "flash shown during active hour when Reduce motion is off")

	-- Turn Reduce motion ON: animation stops, still gold highlight stays visible, half price still shows
	W.db.reduceMotion = true
	W.UI.Refresh(true)
	w:advance(0.2)
	ok(bBtn.whFlash:IsShown(), "still gold highlight shown when Reduce motion is on")
	ok((bBtn.whFlash:GetAlpha() or 0) > 0, "still gold highlight has non-zero alpha when Reduce motion is on")
	eq(bBtn.whFlashAg and bBtn.whFlashAg:IsPlaying() == true or false, false, "flash animation stopped when Reduce motion is on")
	ok(bBtn.whOld:IsShown() and bBtn.whStrike:IsShown() and bBtn.whNew:IsShown(), "half price + strikethrough still shown with Reduce motion")

	-- Turn Reduce motion back OFF, then advance clock past 17:20: flash stops, half price stays on locked ride
	W.db.reduceMotion = false
	W.UI.Refresh(true)
	w:advance(0.2)
	ok(bBtn.whFlash:IsShown(), "flash back on at 16:30 with Reduce motion off")
	setRealmClock(r, 17, 20, srv + 3000, srv + 3000)
	W.UI.Refresh(true)
	w:advance(0.2)
	eq(bBtn.whFlash:IsShown(), false, "flash stops at 17:20 when WUBER HOUR ends")
	ok(bBtn.whOld:IsShown() and bBtn.whStrike:IsShown() and bBtn.whNew:IsShown(), "locked ride keeps 5g -> 2g 50s strikethrough after 17:20")

	T.clean(w)
end)

test("wuberhour: 4:20 Advertise gold flash, Reduce motion static highlight, stops after advert or at 17:20", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Flash Lock", { price = 10000, dest = "Undercity" })
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAdvertDay = 0
	DR.WuberHourSetAuto(true)
	local srv = 1797783600 -- 16:20 UTC

	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(0.5)
	local v = D.ui and D.ui.console
	ok(v ~= nil and v.advert ~= nil, "driver console advert pill exists")

	-- 16:19: not active -> no gold flash
	setRealmClock(d, 16, 19, srv - 60, srv - 60)
	D.RefreshNow()
	eq(v.advert.whFlash and v.advert.whFlash:IsShown() or false, false, "no flash at 16:19")

	-- 16:20: active, no advert sent yet -> gold flash playing
	setRealmClock(d, 16, 20, srv, srv)
	D.RefreshNow()
	ok(v.advert.whFlash ~= nil and v.advert.whFlash:IsShown(), "gold flash shown at 16:20")
	ok(v.advert.whFlashAg ~= nil and v.advert.whFlashAg:IsPlaying() == true, "gold flash animation playing")

	-- Reduce motion ON -> static gold highlight, animation stopped
	W.db.reduceMotion = true
	D.RefreshNow()
	ok(v.advert.whFlash:IsShown(), "static gold highlight shown under Reduce motion")
	eq(v.advert.whFlashAg:IsPlaying() == true, false, "flash animation stopped under Reduce motion")
	ok((v.advert.whFlash:GetAlpha() or 0) > 0, "static gold highlight has non-zero alpha")

	-- Reduce motion OFF -> flashing again
	W.db.reduceMotion = false
	D.RefreshNow()
	ok(v.advert.whFlash:IsShown() and v.advert.whFlashAg:IsPlaying() == true, "flash resumes when Reduce motion off")

	-- Advert posted during the hour -> flash stops
	W.AdvertPosted({ channel = "Trade - City", text = DR.AdvertText() })
	D.RefreshNow()
	eq(v.advert.whFlash:IsShown(), false, "flash stops after advert posted during WUBER HOUR")
	eq(v.advert.whFlashAg:IsPlaying() == true, false, "flash animation stopped after advert")

	-- Reset advert day and cross 17:20 -> flash stops when hour ends
	W.Char().wuberHourAdvertDay = 0
	D.RefreshNow()
	ok(v.advert.whFlash:IsShown(), "flash back on when advert day cleared during hour")
	setRealmClock(d, 17, 20, srv + 3600, srv + 3600)
	D.RefreshNow()
	eq(v.advert.whFlash:IsShown(), false, "flash stops at 17:20 when hour ends")

	T.clean(w)
end)

test("wuberhour: rider BALLER button flash auto-updates across 16:20 and 17:20 within 1 tick without manual refresh", function()
	local w = T.newWorld()
	local r = makeRider(w, "Baller Auto")
	local W = r.W
	local srv1619 = 1797783540 -- 16:19 UTC
	setRealmClock(r, 16, 19, srv1619, srv1619)
	w:advance(2)

	W.db.coach = true
	W.Char().frontDoor = true
	W.db.reduceMotion = false
	W.ride = {
		id = "whAutoB1", driver = "Lock", addr = "Lock", driverKey = "lock",
		service = "Lock", dest = "Undercity", price = 6700, state = "arrived",
		wuberHour = true, at = W.Now() - 20, acceptedAt = W.Now() - 15, arrivedAt = srv1619,
	}
	W.Fire("RIDE", W.ride)
	W.UI.Toggle(true)
	W.UI.Show("found")
	W.UI.Refresh(true)
	w:advance(0.5)

	local s = W.Mod("UI.Kit").ui and W.Mod("UI.Kit").ui.screens and W.Mod("UI.Kit").ui.screens.found
	local bBtn = s and s.ballerBtn
	ok(bBtn ~= nil and bBtn:IsShown(), "ballerBtn shown")
	eq(bBtn.whFlash and bBtn.whFlash:IsShown() or false, false, "16:19 BALLER flash off")

	local whEvents = {}
	W.Listen("WUBER_HOUR_CHANGED", function(o, n) whEvents[#whEvents + 1] = { old = o, new = n } end)

	-- Cross 16:20: 1 tick, no manual refresh
	setRealmClock(r, 16, 20, srv1619 + 60, srv1619 + 60)
	w:advance(1)
	eq(#whEvents, 1, "16:20 fired WUBER_HOUR_CHANGED on rider")
	ok(bBtn.whFlash ~= nil and bBtn.whFlash:IsShown(), "16:20 BALLER flash auto-shown within 1 tick")
	ok(bBtn.whFlashAg ~= nil and bBtn.whFlashAg:IsPlaying() == true, "16:20 BALLER flash animating")
	eq(bBtn.whOld:GetText(), "5g", "old price 5g")
	eq(bBtn.whNew:GetText(), "2g 50s", "new price 2g 50s")

	-- Cross 17:20: 1 tick, no manual refresh; locked half-price strikethrough remains
	W.ride.arrivedAt = srv1619 + 3600
	setRealmClock(r, 17, 20, srv1619 + 3660, srv1619 + 3660)
	w:advance(1)
	eq(#whEvents, 2, "17:20 fired WUBER_HOUR_CHANGED on rider")
	eq(bBtn.whFlash:IsShown(), false, "17:20 BALLER flash auto-stopped within 1 tick")
	eq(bBtn.whFlashAg:IsPlaying() == true, false, "17:20 BALLER flash animation stopped")
	ok(bBtn.whOld:IsShown() and bBtn.whStrike:IsShown() and bBtn.whNew:IsShown(), "locked ride keeps half-price strikethrough after 17:20")

	T.clean(w)
end)
