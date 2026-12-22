-- 2.9.1 WUBER HOUR proof tests:
-- Clock (4:19 no, 4:20 yes, 5:19 yes, 5:20 no, skewed PC clock, /reload, logout/login, realmDay+1),
-- price & ride lock across 5:20pm, list order, BALLER 2.5g paid + 3-stack GLOW UP, all 4 mixed-version pairings,
-- both badges, strikethrough & Reduce motion, advert waiver, 4:20 combat-deferred nudge, 9-locale advert length.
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

-- Helper to inject a D beacon on a rider client
local BASE_D = { "D", "1", "Undercity", "1458", "500", "500", "10000", "Svc", "open", "3", "4", "", "2.9.1", "", "0", "1", "", "1" }
local function injectBeacon(w, name, o)
	o = o or {}
	local f = {}
	for i, v in ipairs(BASE_D) do f[i] = v end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 10000)
	f[8] = o.service or name
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[13] = o.ver or "2.9.1"
	f[15] = tostring(o.queue or 0)
	if o.glow or o.wuberHour then
		for i = 19, 34 do f[i] = f[i] or "" end
		if o.glow then f[32] = o.glow end -- field 30 in D payload = index 32 (after "D","1")
		if o.wuberHour then f[35] = "1" end -- field 33 in D payload = index 35 (after "D","1")
	end
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

test("wuberhour: clock boundaries 4:19 / 4:20 / 5:19 / 5:20 and skewed PC clock", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Clock Lock", { price = 10000 })
	local W, DR = d.W, d.W.Drive
	-- Base server time: 2026-12-20 16:19:00 UTC = 1797783540 (realmDay = 20807)
	local baseSrv = 1797783540
	-- Skew PC time() by +11 hours so any PC-clock usage would give wrong day/time
	local skewedPc = baseSrv + 11 * 3600

	DR.WuberHourSetAuto(true)
	eq(W.Char().wuberHourAuto, true, "wuberHourAuto stored on Char")

	setRealmClock(d, 16, 19, baseSrv, skewedPc)
	eq(DR.WuberHourWindow(), "pre", "16:19 is pre-hour window")
	eq(DR.WuberHourActive(), false, "16:19 is not active")
	eq(DR.EffectivePrice(), 10000, "16:19 keeps base price")

	setRealmClock(d, 16, 20, baseSrv + 60, skewedPc)
	eq(DR.WuberHourWindow(), "active", "16:20 is active window")
	eq(DR.WuberHourActive(), true, "16:20 is active when opted in")
	eq(DR.EffectivePrice(), 6700, "16:20 caps price at 67s")
	eq(W.Char().price, 10000, "DR.char().price is never mutated to 6700")

	setRealmClock(d, 17, 19, baseSrv + 3600, skewedPc)
	eq(DR.WuberHourWindow(), "active", "17:19 is still active")
	eq(DR.WuberHourActive(), true, "17:19 active")
	eq(DR.EffectivePrice(), 6700, "17:19 still capped at 67s")

	setRealmClock(d, 17, 20, baseSrv + 3660, skewedPc)
	eq(DR.WuberHourWindow(), nil, "17:20 is off")
	eq(DR.WuberHourActive(), false, "17:20 not active")
	eq(DR.EffectivePrice(), 10000, "17:20 restores normal base price")

	-- Lower base price (< 67s) is kept untouched during WUBER HOUR
	W.Char().price = 5000
	setRealmClock(d, 16, 30, baseSrv + 660, skewedPc)
	eq(DR.EffectivePrice(), 5000, "base price under 67s stays 50s")

	-- Raid mode never discounts or activates WUBER HOUR
	W.Char().price = 10000
	DR.SetMode("raid")
	eq(DR.WuberHourActive(), false, "raid mode disables WUBER HOUR")
	eq(DR.EffectivePrice(), 10000, "raid mode does not discount")
	DR.SetMode("sell")

	T.clean(w)
end)

test("wuberhour: join/skip persistence across /reload, logout/login, and realmDay+1", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Persist Lock", { price = 10000 })
	local srvDay1 = 1797783600 -- 16:20 UTC
	setRealmClock(d, 16, 20, srvDay1, srvDay1 - 7200)
	local day1 = d.W.RealmDay()
	ok(type(day1) == "number" and day1 > 20000, "valid realmDay")

	-- Default: off
	eq(d.W.Drive.WuberHourOptedIn(), false, "off by default")
	-- Join today
	d.W.Drive.WuberHourJoinToday()
	eq(d.W.Drive.WuberHourOptedIn(), true, "opted in after JoinToday")
	eq(d.W.Drive.WuberHourActive(), true, "active after JoinToday")

	-- Reload preserves joinDay
	local d2 = w:reload(d)
	setRealmClock(d2, 16, 25, srvDay1 + 300, srvDay1 - 7200)
	T.settle(w)
	eq(d2.W.Drive.WuberHourOptedIn(), true, "joinDay survives /reload")
	eq(d2.W.Drive.WuberHourActive(), true, "active survives /reload")

	-- Next realmDay resets joinToday (since auto is false)
	setRealmClock(d2, 16, 20, srvDay1 + 86400, srvDay1 - 7200)
	eq(d2.W.RealmDay(), day1 + 1, "realmDay incremented by 1")
	eq(d2.W.Drive.WuberHourOptedIn(), false, "joinToday does not carry to realmDay+1")

	-- Auto on + Skip today: skipped today, opted in again on realmDay+2
	d2.W.Drive.WuberHourSetAuto(true)
	eq(d2.W.Drive.WuberHourOptedIn(), true, "auto opts in on day1+1")
	d2.W.Drive.WuberHourSkipToday()
	eq(d2.W.Drive.WuberHourOptedIn(), false, "SkipToday overrides auto for today")
	setRealmClock(d2, 16, 20, srvDay1 + 2 * 86400, srvDay1 - 7200)
	eq(d2.W.Drive.WuberHourOptedIn(), true, "auto resumes on realmDay+2")

	T.clean(w)
end)

test("wuberhour: beacon field 33 emitted only when active, list ranking never puts paused above open", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Beacon Lock", { price = 10000 })
	local srv = 1797783600
	setRealmClock(d, 16, 19, srv, srv)
	local BeaconsMod = d.W.Mod("Net.Beacons")
	local bOff = d.W.DriverBeacon()
	eq(bOff.wuberHour, nil, "beacon wuberHour nil before 16:20")
	local argsOff = { BeaconsMod.beaconArgs(bOff) }
	ok(#argsOff <= 32, "non-WUBER-HOUR beacon stays <= 32 fields, got " .. #argsOff)

	d.W.Drive.WuberHourSetAuto(true)
	setRealmClock(d, 16, 20, srv + 60, srv)
	local bOn = d.W.DriverBeacon()
	eq(bOn.wuberHour, true, "beacon wuberHour true at 16:20")
	eq(bOn.price, 6700, "beacon price capped at 67s")
	local argsOn = { BeaconsMod.beaconArgs(bOn) }
	eq(#argsOn, 33, "WUBER HOUR beacon emits 33 fields")
	eq(argsOn[33], "1", "field 33 is '1'")

	-- Rider list ranking (clean world): WUBER HOUR first within same bucket, never paused above open
	local w2 = T.newWorld()
	local r = makeRider(w2, "Sort Rider")
	injectBeacon(w2, "Paused WH", { price = 6700, state = "paused", wuberHour = true })
	injectBeacon(w2, "Open Cheap", { price = 5000, state = "open", wuberHour = false })
	injectBeacon(w2, "Open WH", { price = 6700, state = "open", wuberHour = true })
	injectBeacon(w2, "Busy Normal", { price = 5000, state = "busy", wuberHour = false })
	injectBeacon(w2, "Busy WH", { price = 6700, state = "busy", wuberHour = true })

	local ds = r.W.DriversSorted()
	eq(ds[1].name, "Open WH", "DriversSorted: open WUBER HOUR ranks first")
	-- Paused WH must NEVER rank above Open Cheap
	local idxOpenCheap, idxPausedWH
	for i, x in ipairs(ds) do
		if x.name == "Open Cheap" then idxOpenCheap = i end
		if x.name == "Paused WH" then idxPausedWH = i end
	end
	ok(idxOpenCheap < idxPausedWH, "DriversSorted: open driver ranks above paused WUBER HOUR")

	local ready = r.W.DriverList.Sorted("ready")
	eq(ready[1].name, "Open WH", "DL.Sorted(ready): open WUBER HOUR first")
	eq(ready[2].name, "Open Cheap", "DL.Sorted(ready): open normal second")
	eq(ready[3].name, "Busy WH", "DL.Sorted(ready): busy WUBER HOUR before busy normal")
	eq(ready[4].name, "Busy Normal", "DL.Sorted(ready): busy normal fourth")
	eq(ready[5].name, "Paused WH", "DL.Sorted(ready): paused WUBER HOUR last")

	local best = r.W.DriverList.Sorted("best")
	eq(best[1].name, "Open WH", "DL.Sorted(best): open WUBER HOUR first")
	eq(best[2].name, "Open Cheap", "DL.Sorted(best): open normal second")
	eq(best[5].name, "Paused WH", "DL.Sorted(best): paused WUBER HOUR never above open/busy")

	local uiList = r.W.UI.Drivers()
	eq(uiList[1].name, "Open WH", "UI.Drivers: open WUBER HOUR first")
	eq(uiList[5].name, "Paused WH", "UI.Drivers: paused WUBER HOUR last")

	T.clean(w2)
	T.clean(w)
end)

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

test("wuberhour: all 4 mixed-version pairings", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Mix Driver", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Mix Rider")
	local srv = 1797783600
	setRealmClock(d, 16, 30, srv, srv)
	d.W.Drive.WuberHourSetAuto(true)

	-- Pairing 1: 2.9.1 rider + 2.9.1 driver during WUBER HOUR (already verified above, quick check via Mod.heardBaller)
	local c1 = { key = "r291", name = "R291", state = "arrived", order = 1, wuberRide = "rid291", wuberHour = true }
	d.W.Drive.customers["r291"] = c1
	d.W.Mod("Drive.Queue").heardBaller(nil, "R291", "r291", "rid291", "1", "25000")
	eq(c1.ballerTip, 25000, "2.9.1 rider + 2.9.1 driver -> 25000")

	-- Pairing 2: 2.9.0 rider + 2.9.1 driver during WUBER HOUR (2.9.0 sends U without arg4 -> stays 50000!)
	local c2 = { key = "r290", name = "R290", state = "arrived", order = 2, wuberRide = "rid290", wuberHour = true }
	d.W.Drive.customers["r290"] = c2
	d.W.Mod("Drive.Queue").heardBaller(nil, "R290", "r290", "rid290", "1", nil)
	eq(c2.ballerTip, 50000, "2.9.0 rider + 2.9.1 driver -> still 50000 (5g)")
	eq(d.W.BallerTipFor(c2), 50000, "BallerTipFor(c2) = 50000")
	-- 2.5g tip from 2.9.0 rider does NOT give 3 GLOW UP bars (only 1 normal tip bar)
	d.W.Char().glow = nil
	d.W.Fire("DRIVE_PAID", "R290", 31700, 25000, d.W.Key("Mix Driver"), true, "t", 6700)
	eq(d.W.Char().glow.bars, 1, "2.9.0 rider 2.5g tip gives 1 bar, not 3 BALLER bars")

	-- Pairing 3: 2.9.1 rider + 2.9.0 driver (A has no field 5 -> r.wuberHour is nil -> 5g BALLER)
	r.W.ride = { id = "ridold", driver = "OldLock", addr = "OldLock", driverKey = "oldlock", dest = "Undercity", price = 10000, state = "requesting" }
	w:inject("OldLock", "A~1~ridold~10000~5", "WHISPER", r)
	w:advance(0.5)
	eq(r.W.ride.wuberHour, nil, "2.9.0 driver A leaves r.wuberHour nil")
	eq(r.W.BallerTipFor(r.W.ride), 50000, "2.9.1 rider + 2.9.0 driver stays 5g BALLER")

	-- Pairing 4: 2.9.0 rider + 2.9.0 driver (no wuberHour anywhere -> 5g)
	eq(r.W.BallerTipFor({}), 50000, "plain ride stays 5g")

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

test("wuberhour: advert gap respected at 16:20 (no waiver), combat-deferred 4:20 nudge, and 9-locale advert length", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Ad Lock", { price = 10000, dest = "Undercity" })
	local W, DR = d.W, d.W.Drive
	local srv1619 = 1797783540 -- 16:19:00 UTC
	local srv1620 = 1797783600 -- 16:20:00 UTC
	DR.WuberHourSetAuto(true)

	-- Post an advert at 16:19 (60s before 16:20)
	setRealmClock(d, 16, 19, srv1619, srv1619)
	W.AdvertPosted({ channel = "Trade - City", text = "[Wuber] test" })
	ok(W.AdvertWait() > 0, "advert gap active right after posting at 16:19")

	-- Advance to 16:20:05: normal 900s W.ADVERT_GAP MUST still be respected (~835s left, NO waiver)
	w:advance(65)
	setRealmClock(d, 16, 20, srv1620 + 5, srv1619 + 65)
	ok(W.AdvertWait() > 800, "driver who advertised at 16:19 still has W.AdvertWait() > 0 at 16:20 (got " .. tostring(W.AdvertWait()) .. ")")

	-- Combat-deferred 4:20 nudge (never calls SendChatMessage)
	local sentChat = 0
	d.env.SendChatMessage = function() sentChat = sentChat + 1 end
	d.env.InCombatLockdown = function() return true end
	eq(DR.CheckWuberHourNudge(), false, "nudge deferred in combat")
	d.env.InCombatLockdown = function() return false end
	d:fire("PLAYER_REGEN_ENABLED")
	w:advance(0.1)
	eq(sentChat, 0, "nudge never calls SendChatMessage")

	-- All 9 locales + English: advert is exact English line with no comma/tail, <= 200 bytes,
	-- keeps [Wuber] tag and WUBER HOUR, no BALLER/GLOW UP/VIP, and passes W.AdvertOwnText
	local locales = { "enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	local longDest = "Eastern Plaguelands Chapel North" -- 32 bytes
	local wantLong = "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to " .. longDest .. " 67s"
	for _, loc in ipairs(locales) do
		local wL = T.newWorld()
		local cL = T.driver(wL, "Loc Lock", { locale = loc, price = 10000, dest = longDest })
		local WL = cL.W
		local line = WL.AdvertText(longDest, 6700, true)
		eq(line, wantLong, loc .. " exact English WUBER HOUR advert line (67s)")
		ok(#line <= 200, loc .. " advert <= 200 bytes (got " .. #line .. ")")
		ok(not line:find("BALLER", 1, true) and not line:find("GLOW UP", 1, true) and not line:find("VIP", 1, true), loc .. " has no BALLER/GLOW UP/VIP")
		local own, why = WL.AdvertOwnText(line)
		ok(own ~= nil, loc .. " passes AdvertOwnText (why=" .. tostring(why) .. "): " .. line)
		-- Lower driver price (50s) keeps 50s in exact English format
		local lowLine = WL.AdvertText("Undercity", 5000, true)
		eq(lowLine, "[Wuber] It's gone 4:20pm, it's WUBER HOUR! Summons to Undercity 50s", loc .. " lower price 50s exact English line")
		T.clean(wL)
	end

	T.clean(w)
end)

test("wuberhour: channel echo safety, shades-hidden U <id> 1 0 25000, and forged 25000 rejection", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Echo Driver", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Echo Rider")
	local srv = 1797783600
	setRealmClock(d, 16, 30, srv, srv)
	setRealmClock(r, 16, 30, srv, srv)
	d.W.Drive.WuberHourJoinToday()

	local rMod = d.W.Mod("Net.Rides")
	local c1 = { key = "echo1", name = "Echo1", state = "arrived", order = 1, wuberRide = "abcdef", wuberHour = true }
	d.W.Drive.customers["echo1"] = c1
	-- Whisper U <id> 1 25000 sets 25000
	rMod.heardBaller("Echo1", "Echo1", "echo1", { "abcdef", "1", "25000" })
	eq(c1.ballerTip, 25000, "whisper U <id> 1 25000 sets 25000")
	-- Subsequent channel echo U <id> 1 without 25000 must NOT clobber 25000 back to 50000
	rMod.heardBaller("Echo1", "Echo1", "echo1", { "abcdef", "1" })
	eq(c1.ballerTip, 25000, "channel echo U <id> 1 preserves 25000")

	-- Shades hidden: rider sends U <id> 1 0 25000, driver reads 25000
	local sentU = {}
	local origSendTo = r.W.SendTo
	r.W.SendTo = function(to, kind, ...) -- stub: capture outbound U wire fields
		if kind == "U" then sentU[#sentU + 1] = { ... } end
		return origSendTo(to, kind, ...)
	end
	r.W.db.ballerShades = false
	r.W.ride = { id = "ghijkl", driver = "Echo Driver", addr = "Echo Driver", driverKey = d.W.myKey, dest = "Undercity", price = 6700, state = "arrived", wuberHour = true }
	r.W.SetBaller(true)
	eq(sentU[1][1], "ghijkl", "shades-hidden U id")
	eq(sentU[1][2], "1", "shades-hidden U flag 1")
	eq(sentU[1][3], "0", "shades-hidden U field 3 = 0")
	eq(sentU[1][4], "25000", "shades-hidden U field 4 = 25000")

	local c2 = { key = "echo2", name = "Echo2", state = "arrived", order = 2, wuberRide = "ghijkl", wuberHour = true }
	d.W.Drive.customers["echo2"] = c2
	rMod.heardBaller("Echo2", "Echo2", "echo2", { "ghijkl", "1", "0", "25000" })
	eq(c2.ballerTip, 25000, "shades-hidden U <id> 1 0 25000 parsed as 25000")

	-- Forged U <id> 1 25000 on non-WUBER-HOUR ride stays 50000
	local c3 = { key = "echo3", name = "Echo3", state = "arrived", order = 3, wuberRide = "mnopqr", wuberHour = nil }
	d.W.Drive.customers["echo3"] = c3
	rMod.heardBaller("Echo3", "Echo3", "echo3", { "mnopqr", "1", "25000" })
	eq(c3.ballerTip, 50000, "forged 25000 on non-WUBER-HOUR ride stays 50000")

	T.clean(w)
end)

test("wuberhour: CFG field 2/17, skewed-PC advertSrvAt waiver, BallerTipFor raw unwrap, and badge guards", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Cfg Driver", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Cfg Rider")
	local W, DR = d.W, d.W.Drive
	local srv1620 = 1797783600 -- 16:20:00 UTC
	local skew = 21600 -- +6h PC clock skew
	setRealmClock(d, 16, 25, srv1620 + 300, srv1620 + 300 + skew)

	-- CFG field 2 keeps 10000 while field 17 is "1"
	local sentCfg
	local origSend = DR.Send
	DR.Send = function(kind, ...)
		if kind == "CFG" then sentCfg = { ... } end
		return origSend(kind, ...)
	end
	DR.WuberHourJoinToday()
	ok(sentCfg ~= nil, "CFG sent on join")
	eq(sentCfg[2], 10000, "CFG field 2 never mutated to 6700")
	eq(sentCfg[17], "1", "CFG field 17 = '1' when active")
	DR.Send = origSend

	-- Post after 16:20 respects normal 900s gap even with skewed PC clock
	W.db.advertAt = (srv1620 + 60) + skew
	W.net.advertNow = nil
	W.Char().wuberHourAdvertDay = 0
	ok(W.AdvertWait() > 600, "post after 16:20 respects normal 900s gap")

	-- BallerTipFor unwraps rv.raw
	eq(r.W.BallerTipFor({ raw = { wuberHour = true } }), 25000, "BallerTipFor unwraps rv.raw")
	eq(r.W.BallerTipFor({ raw = { wuberHour = false } }), 50000, "BallerTipFor normal rv.raw = 50000")

	-- MilestoneIcon resolves both new badges; unpaid trip earns no rider badge
	eq(r.W.UI.MilestoneIcon("wuberhour_rider"), "ms_wuberhour_ride", "rider milestone icon resolves")
	eq(d.W.UI.MilestoneIcon("wuberhour_driver"), "ms_wuberhour_drive", "driver milestone icon resolves")
	r.W.db.milestones = {}
	r.W.AddTrip({ id = "uwh001", at = srv1620 + 300, driver = "Cfg Driver", driverKey = d.W.myKey, dest = "Undercity", price = 6700, unpaid = true, wuberHour = true })
	r.W.CheckMilestones()
	eq(r.W.db.milestones["wuberhour_rider"], nil, "unpaid trip does not earn wuberhour_rider")

	-- Non-app whisper DR.Request locks c.wuberHour and c.agreedPrice across 17:20
	local cReq = DR.Request("Whisper Rider", "whisper", "WTB summon")
	eq(cReq.wuberHour, true, "DR.Request locks wuberHour")
	eq(cReq.agreedPrice, 6700, "DR.Request locks agreedPrice 6700")
	setRealmClock(d, 17, 25, srv1620 + 3900, srv1620 + 3900 + skew)
	eq(DR.AgreedPrice(cReq), 6700, "non-app ride stays locked at 6700 past 17:20")

	T.clean(w)
end)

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

test("wuberhour: guild rides on the house are unchanged by WUBER HOUR", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Guild Lock", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Guild Rider")
	local W, DR = d.W, d.W.Drive
	local srv = 1797783600 -- 16:20 UTC
	setRealmClock(d, 16, 25, srv + 300, srv + 300)
	setRealmClock(r, 16, 25, srv + 300, srv + 300)

	DR.WuberHourSetAuto(true)
	DR.SetOpt("guildHouse", true)
	-- stub: real W.InMyGuild(who) returns true when who is in the driver's guild roster; this test world has no guild roster loaded
	W.InMyGuild = function(who) return type(who) == "string" and who:lower():find("guild rider", 1, true) ~= nil end
	DR.NetCheck()
	w:advance(6)

	local okReq = r.W.RequestRide(W.Key("Guild Lock"))
	ok(okReq, "guild rider requested ride during WUBER HOUR")
	w:advance(2)

	local c = DR.customers[W.Key("Guild Rider")]
	ok(c ~= nil, "driver has guild rider row")
	eq(c.guildHouse, true, "guild ride marked guildHouse")
	eq(c.wuberHour, nil, "guild ride does NOT get c.wuberHour")
	eq(r.W.ride.wuberHour, nil, "rider does NOT get r.wuberHour on guild-house ride")
	eq(r.W.BallerTipFor(r.W.ride), 50000, "guild-house ride keeps normal 5g BALLER tip")

	T.clean(w)
end)

test("wuberhour: Drive tab shows effective 67s price with WUBER HOUR tag while editor keeps base price", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Fare Lock", { price = 10000, dest = "Undercity" })
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	DR.WuberHourSetAuto(true)
	local srv = 1797783600 -- 16:20 UTC

	W.UI.Toggle(true)
	w:advance(1)
	W.UI.SelectTab("Drive")
	w:advance(0.5)
	local v = D.ui and D.ui.console
	ok(v ~= nil and v.fare ~= nil and v.fare.text ~= nil, "driver console fare pill exists")

	-- 16:19: shows normal 1g price, no WUBER HOUR tag
	setRealmClock(d, 16, 19, srv - 60, srv - 60)
	D.RefreshNow()
	local txtBefore = v.fare.text:GetText() or ""
	ok(txtBefore:find("1g", 1, true) ~= nil, "16:19 fare shows 1g: " .. txtBefore)
	eq(txtBefore:find("WUBER HOUR", 1, true) ~= nil, false, "16:19 fare has no WUBER HOUR tag")

	-- 16:20: shows 67s + WUBER HOUR tag; saved price and D.kit.Price() stay 10000 (1g)
	setRealmClock(d, 16, 20, srv, srv)
	D.RefreshNow()
	local txtActive = v.fare.text:GetText() or ""
	ok(txtActive:find("67s", 1, true) ~= nil, "16:20 fare shows 67s: " .. txtActive)
	ok(txtActive:find("WUBER HOUR", 1, true) ~= nil, "16:20 fare shows WUBER HOUR tag: " .. txtActive)
	eq(W.Char().price, 10000, "saved DR.char().price stays 10000")
	eq(D.kit.Price(), 10000, "price editor D.kit.Price() stays 10000")

	-- Open header also shows 67s while active
	local hdr = D.OpenHeaderState()
	ok(hdr ~= nil and hdr.title:find("67s", 1, true) ~= nil, "OpenHeaderState shows 67s during WUBER HOUR")

	-- 17:20: returns to 1g, tag gone
	setRealmClock(d, 17, 20, srv + 3600, srv + 3600)
	D.RefreshNow()
	local txtAfter = v.fare.text:GetText() or ""
	ok(txtAfter:find("1g", 1, true) ~= nil, "17:20 fare returns to 1g: " .. txtAfter)
	eq(txtAfter:find("WUBER HOUR", 1, true) ~= nil, false, "17:20 fare has no WUBER HOUR tag")

	T.clean(w)
end)

-- (2.9.1 Part C) Pop-up card contrast helpers
local function whSrgbLin(c)
	c = math.max(0, math.min(1, tonumber(c) or 0))
	if c <= 0.03928 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end
local function whRelLum(rgb)
	return 0.2126 * whSrgbLin(rgb[1]) + 0.7152 * whSrgbLin(rgb[2]) + 0.0722 * whSrgbLin(rgb[3])
end
local function whContrast(fg, bg)
	local l1, l2 = whRelLum(fg), whRelLum(bg)
	if l1 < l2 then l1, l2 = l2, l1 end
	return (l1 + 0.05) / (l2 + 0.05)
end
local function whBlendOver(fg, bg)
	local a = fg[4] == nil and 1 or fg[4]
	return { fg[1] * a + bg[1] * (1 - a), fg[2] * a + bg[2] * (1 - a), fg[3] * a + bg[3] * (1 - a), 1 }
end
local function whPillBg(btn, panelRgb)
	local fill = btn and btn.fill
	if type(fill) == "table" and type(fill.parts) == "table" then
		local _, part = next(fill.parts)
		if part and part.GetVertexColor then
			local r, g, b, a = part:GetVertexColor()
			if r then return whBlendOver({ r, g, b, a or 1 }, panelRgb) end
		end
	end
	return panelRgb
end

test("wuberhour popup: shows at 16:15 with window closed and during active up to 17:19; blocks Mage/helper/non-captain/raid/auto/answered", function()
	local w = T.newWorld()
	local d = T.driver(w, "Pop Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC

	-- 16:14: not shown
	setRealmClock(d, 16, 14, srv - 60, srv - 60)
	eq(D.CanShowWuberHourPop(), false, "not eligible at 16:14")
	eq(D.CheckWuberHourPop(), false, "does not show at 16:14")
	eq(D.WuberHourPopShown(), false, "popup hidden at 16:14")

	-- 16:15 (pre): shows automatically via the 5s tick even with window closed
	setRealmClock(d, 16, 15, srv, srv)
	w:advance(6)
	local blk = D.WuberHourPopBlock()
	eq(D.WuberHourPopShown(), true, "popup shown at 16:15 with window closed (block=" .. tostring(blk) .. ")")
	eq(W.UI.IsShown(), false, "main window stays closed")
	local card = D.WuberHourPopCard()
	eq(card:GetName(), "WuberHourCard", "named WuberHourCard")
	ok(card.logo ~= nil and card.logo:IsShown(), "Wuber crest logo shown")
	eq(card.card.surface.edge.colour, "gold", "rounded gold edge present")
	eq(card.title:GetText(), "WUBER HOUR at 4:20", "popup title")
	eq(card.text:GetText(), "67s summons for an hour, and riders see you first.", "popup body line")
	eq(card.joinBtn.label:GetText(), "Join today", "Join today label")
	eq(card.skipBtn.label:GetText(), "Not today", "Not today label")
	eq(card.everyDayBtn.label:GetText(), "Every day", "Every day label")
	eq(W.Char().wuberHourPopDay, W.RealmDay(), "16:15 showing stamps wuberHourPopDay")
	D.HideWuberHourPop()

	-- 17:19 (still active): eligible if not yet shown or answered today
	W.Char().wuberHourPopDay = 0
	setRealmClock(d, 17, 19, srv + 3840, srv + 3840)
	eq(D.CanShowWuberHourPop(), true, "eligible at 17:19 if unanswered")
	eq(D.CheckWuberHourPop(), true, "shows at 17:19 if unanswered")
	-- Passing 17:20 hides it without answering
	setRealmClock(d, 17, 20, srv + 3900, srv + 3900)
	w:advance(6)
	eq(D.WuberHourPopShown(), false, "hides at 17:20")
	eq(W.Char().wuberHourJoinDay, 0, "did not stamp joinDay on timeout")
	eq(W.Char().wuberHourSkipDay, 0, "did not stamp skipDay on timeout")
	eq(D.CanShowWuberHourPop(), false, "not eligible at 17:20")

	-- Back to 16:15: raid mode, non-captain crew Warlock, auto on, already answered
	W.Char().wuberHourPopDay = 0
	setRealmClock(d, 16, 15, srv, srv)
	DR.SetMode("raid")
	eq(D.CanShowWuberHourPop(), false, "blocked in raid mode")
	DR.SetMode("sell")

	W.Char().captain = "Other Captain"
	eq(D.CanShowWuberHourPop(), false, "blocked for non-captain crew Warlock")
	W.Char().captain = ""

	W.Char().wuberHourAuto = true
	eq(D.CanShowWuberHourPop(), false, "blocked when wuberHourAuto is true")
	W.Char().wuberHourAuto = false

	local day = W.RealmDay()
	W.Char().wuberHourJoinDay = day
	eq(D.CanShowWuberHourPop(), false, "blocked when already joined today")
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = day
	eq(D.CanShowWuberHourPop(), false, "blocked when already skipped today")
	W.Char().wuberHourSkipDay = 0

	-- Mage never sees the pop-up
	local m = T.rider(w, "Pop Mage", { class = "MAGE" })
	T.settle(w)
	m.W.db.coach = true
	m.W.Char().frontDoor = true
	m.W.Char().wuberHourAuto = false
	m.W.Char().wuberHourJoinDay = 0
	m.W.Char().wuberHourSkipDay = 0
	setRealmClock(m, 16, 15, srv, srv)
	w:advance(6)
	eq(m.W.Driver.CanShowWuberHourPop(), false, "Mage never eligible for popup")
	eq(m.W.Driver.CheckWuberHourPop(), false, "Mage never shown popup")
	eq(m.W.Driver.WuberHourPopShown(), false, "Mage popup stays hidden")

	-- Helper role (non-Warlock in someone's crew) never sees the pop-up
	local h = T.rider(w, "Pop Helper", { class = "ROGUE" })
	T.settle(w)
	h.W.db.coach = true
	h.W.Char().frontDoor = true
	h.W.Char().captain = "Pop Lock"
	h.W.Char().wuberHourAuto = false
	setRealmClock(h, 16, 15, srv, srv)
	eq(h.W.Driver.Role(), "helper", "helper role verified")
	eq(h.W.Driver.CanShowWuberHourPop(), false, "helper never eligible for popup")
	eq(h.W.Driver.CheckWuberHourPop(), false, "helper never shown popup")

	T.clean(w)
end)

local function whSetCombat(c, on)
	c.env.InCombatLockdown = function() return on and true or false end
	c:fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

test("wuberhour popup: waits in combat, instance, battleground, flight, ride, summon, and over other cards; shows after", function()
	local w = T.newWorld()
	local d = T.driver(w, "Wait Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, D = d.W, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC
	setRealmClock(d, 16, 15, srv, srv)
	w:advance(3)
	D.HideWuberHourPop()
	W.Char().wuberHourPopDay = 0

	-- Combat (even if entered before first check): waits, then shows immediately when combat ends
	whSetCombat(d, true)
	eq(D.WuberHourPopBlock(), "combat", "blocked in combat")
	eq(D.WuberHourPopShown(), false, "hidden in combat")
	whSetCombat(d, false)
	w:advance(0.5)
	eq(D.WuberHourPopShown(), true, "shows automatically after combat ends (block=" .. tostring(D.WuberHourPopBlock()) .. ")")
	-- Entering combat hides it without answering; whPopLive brings it back even though wuberHourPopDay == today
	whSetCombat(d, true)
	eq(D.WuberHourPopShown(), false, "hides when combat starts")
	whSetCombat(d, false)
	w:advance(0.5)
	eq(D.WuberHourPopShown(), true, "comes back after combat when still unanswered")
	D.HideWuberHourPop()
	W.Char().wuberHourPopDay = 0

	-- Instance / Battleground (and ZONE_CHANGED_NEW_AREA wakes when leaving)
	local origInst = d.env.IsInInstance
	d.env.IsInInstance = function() return true, "party" end
	eq(D.WuberHourPopBlock(), "instance", "blocked in instance")
	eq(D.CheckWuberHourPop(), false, "waits in instance")
	d.env.IsInInstance = function() return true, "pvp" end
	eq(D.WuberHourPopBlock(), "battleground", "blocked in battleground")
	eq(D.CheckWuberHourPop(), false, "waits in battleground")
	d.env.IsInInstance = origInst

	-- Flight
	local origTaxi = W.OnTaxi
	W.OnTaxi = function() return true end
	eq(D.WuberHourPopBlock(), "flight", "blocked on flight")
	W.OnTaxi = origTaxi

	-- Summoning (incoming request and pending summon confirmation)
	local origInc = W.incoming
	W.incoming = { { id = "wh1" } }
	eq(D.WuberHourPopBlock(), "summoning", "blocked while incoming request")
	W.incoming = origInc

	local origConfirm = d.env.GetSummonConfirmTimeLeft
	d.env.GetSummonConfirmTimeLeft = function() return 45 end
	eq(D.WuberHourPopBlock(), "summoning", "blocked while summon confirm pending")
	d.env.GetSummonConfirmTimeLeft = origConfirm

	-- Ride
	local origRide = W.Mod("UI.Kit").rideActive
	W.Mod("UI.Kit").rideActive = function() return true end
	eq(D.WuberHourPopBlock(), "ride", "blocked during ride")
	W.Mod("UI.Kit").rideActive = origRide

	-- Another Wuber card up
	local fakeOther = d.env.CreateFrame("Frame", "WuberWeeklyCard", d.env.UIParent)
	fakeOther:Show()
	ok(D.WuberHourPopBlock() ~= nil, "blocked over WuberWeeklyCard")
	fakeOther:Hide()

	eq(D.WuberHourPopBlock(), nil, "unblocked when all clear")
	eq(D.CheckWuberHourPop(), true, "shows once clear")
	T.clean(w)
end)

test("wuberhour popup: Join/Not today/Every day/X each act once, never open window or go Open, never show twice a day or after reload", function()
	local w = T.newWorld()
	local d = T.driver(w, "Act Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, DR, D = d.W, d.W.Drive, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.UI.Toggle(false)
	local srv = 1797783300 -- 16:15 UTC
	setRealmClock(d, 16, 15, srv, srv)
	local day = W.RealmDay()
	eq(DR.Selling(), false, "starts Closed")

	-- Join today: stamps joinDay, hides, runs once, does NOT open window or go Open, never shows again today
	eq(D.CheckWuberHourPop(), true, "popup shown for Join (block=" .. tostring(D.WuberHourPopBlock()) .. ")")
	w:advance(0.5)
	local card = D.WuberHourPopCard()
	local joinCalls = 0
	local origJoin = DR.WuberHourJoinToday
	DR.WuberHourJoinToday = function(...)
		joinCalls = joinCalls + 1
		return origJoin(...)
	end
	d:clickOn(card.joinBtn)
	local ocJoin = card.joinBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocJoin then ocJoin(card.joinBtn) end
	DR.WuberHourJoinToday = origJoin
	eq(joinCalls, 1, "Join today runs once")
	eq(W.Char().wuberHourJoinDay, day, "Join today stamps wuberHourJoinDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after Join today")
	eq(W.UI.IsShown(), false, "Join today does not open main window")
	eq(DR.Selling(), false, "Join today does not go Open")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after Join")

	-- Reload same day: saved answer persists and pop-up never re-appears
	local d2 = w:reload(d)
	setRealmClock(d2, 16, 18, srv + 180, srv + 180)
	T.settle(w)
	w:advance(6)
	eq(d2.W.Driver.WuberHourPopShown(), false, "never shows again after /reload same day")
	W, DR, D = d2.W, d2.W.Drive, d2.W.Driver
	W.UI.Toggle(false)
	card = D.WuberHourPopCard()

	-- Not today: stamps skipDay, hides, runs once
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for Not today")
	w:advance(0.5)
	local skipCalls = 0
	local origSkip = DR.WuberHourSkipToday
	DR.WuberHourSkipToday = function(...)
		skipCalls = skipCalls + 1
		return origSkip(...)
	end
	d2:clickOn(card.skipBtn)
	local ocSkip = card.skipBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocSkip then ocSkip(card.skipBtn) end
	DR.WuberHourSkipToday = origSkip
	eq(skipCalls, 1, "Not today runs once")
	eq(W.Char().wuberHourSkipDay, day, "Not today stamps wuberHourSkipDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after Not today")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after Not today")

	-- X close counts as Not today
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for X")
	w:advance(0.5)
	d2:clickOn(card.close)
	eq(W.Char().wuberHourSkipDay, day, "X close stamps wuberHourSkipDay")
	eq(D.WuberHourPopShown(), false, "popup hidden after X")
	eq(D.CheckWuberHourPop(), false, "never shows twice same day after X")

	-- Every day link: sets wuberHourAuto = true, hides, runs once, does not open window or go Open
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	eq(D.CheckWuberHourPop(), true, "popup shown for Every day")
	w:advance(0.5)
	local autoCalls = 0
	local origAuto = DR.WuberHourSetAuto
	DR.WuberHourSetAuto = function(...)
		autoCalls = autoCalls + 1
		return origAuto(...)
	end
	d2:clickOn(card.everyDayBtn)
	local ocAuto = card.everyDayBtn:GetScript("OnClick") -- direct-click: button is already hidden after first click; testing double-fire guard
	if ocAuto then ocAuto(card.everyDayBtn) end
	DR.WuberHourSetAuto = origAuto
	eq(autoCalls, 1, "Every day runs once")
	eq(W.Char().wuberHourAuto, true, "Every day sets wuberHourAuto = true")
	eq(D.WuberHourPopShown(), false, "popup hidden after Every day")
	eq(W.UI.IsShown(), false, "Every day does not open main window")
	eq(DR.Selling(), false, "Every day does not go Open")
	eq(D.CheckWuberHourPop(), false, "never shows when auto is on")

	T.clean(w)
end)

test("wuberhour popup: never shows both with in-console card; answering one hides the other; reduce motion skips slide", function()
	local w = T.newWorld()
	local d = T.driver(w, "Both Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, D = d.W, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.db.reduceMotion = true
	local srv = 1797783300 -- 16:15 UTC
	setRealmClock(d, 16, 15, srv, srv)

	-- Case 1: pop-up shown first, then Drive tab opens -> in-console card stays hidden
	W.UI.Toggle(false)
	eq(D.CheckWuberHourPop(), true, "popup opens with window closed (block=" .. tostring(D.WuberHourPopBlock()) .. ")")
	local card = D.WuberHourPopCard()
	-- (3.0.0) it fades in where it stands, reduce motion or not: nothing slides
	local _, _, _, xOpen, yOpen = card:GetPoint(1)
	w:advance(0.5)
	local _, _, _, xRest, yRest = card:GetPoint(1)
	eq(xRest, xOpen, "Reduce motion: no slide on open (x)")
	eq(yRest, yOpen, "Reduce motion: no slide on open (y)")
	eq(D.ShowWuberHourCard(), false, "D.ShowWuberHourCard() is false while popup is shown")
	W.UI.Toggle(true)
	W.UI.SelectTab("Drive")
	D.RefreshNow()
	local v = D.ui and D.ui.console
	ok(v ~= nil, "console exists")
	eq(D.WuberHourPopShown(), true, "popup stays up")
	eq(v.wuberHourCard and v.wuberHourCard:IsShown() or false, false, "in-console card hidden while popup is shown")

	-- Answering popup hides it and keeps in-console card hidden
	d:clickOn(card.joinBtn)
	w:advance(0.2)
	eq(D.WuberHourPopShown(), false, "popup hidden after answer")
	eq(v.wuberHourCard and v.wuberHourCard:IsShown() or false, false, "in-console card stays hidden after popup answer")

	-- Case 2: in-console card shown first -> popup does not open over it
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourPopDay = 0
	D.RefreshNow()
	ok(v.wuberHourCard and v.wuberHourCard:IsShown(), "in-console card shown")
	eq(D.WuberHourPopBlock(), "console", "popup waits while in-console card is visible")
	eq(D.CheckWuberHourPop(), false, "popup does not open over in-console card")

	-- Answering in-console card hides it and prevents popup even after closing window
	d:scrollIntoView(v.wuberHourCard.skipBtn)
	d:clickOn(v.wuberHourCard.skipBtn)
	w:advance(0.2)
	eq(v.wuberHourCard:IsShown(), false, "in-console card hidden after Skip")
	eq(D.WuberHourPopShown(), false, "popup still hidden after console Skip")
	W.UI.Toggle(false)
	w:advance(6)
	eq(D.WuberHourPopShown(), false, "popup does not appear after in-console Skip")

	-- Normal motion (reduceMotion = false): the same, a fade and no slide; it ends whole and opaque
	W.db.reduceMotion = false
	W.Char().wuberHourSkipDay = 0
	eq(D.ShowWuberHourPop(true), true, "popup opens under normal motion")
	local _, _, _, _, yNormStart = card:GetPoint(1)
	w:advance(0.5)
	local _, _, _, _, yNormEnd = card:GetPoint(1)
	eq(yNormEnd, yNormStart, "normal motion: no slide")
	eq(card:GetEffectiveAlpha(), 1, "normal motion ends opaque")

	T.clean(w)
end)

test("wuberhour popup: every label has text, font, and >= 4.5:1 contrast across all 11 looks", function()
	local w = T.newWorld()
	local d = T.driver(w, "Look Lock", { price = 10000, dest = "Undercity" })
	T.settle(w)
	local W, D = d.W, d.W.Driver
	local TH = W.Theme
	local looks = {
		"classic", "daylight",
		"arcane_plasma", "fel_fire", "liquid_gold", "molten", "frost",
		"shadow", "daylight_deluxe", "midnight_neon", "colorblind_safe",
	}
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	setRealmClock(d, 16, 15, 1797783300, 1797783300)
	W.UI.Toggle(false)
	eq(D.ShowWuberHourPop(true), true, "popup opened for look sweep")
	w:advance(0.5)
	local card = D.WuberHourPopCard()

	for _, look in ipairs(looks) do
		TH.SetTheme(look)
		w:advance(0.1)
		local panelRgb = { TH.C.panel[1], TH.C.panel[2], TH.C.panel[3], 1 }
		local items = {
			{ name = "title", fs = card.title, bg = panelRgb },
			{ name = "body", fs = card.text, bg = panelRgb },
			{ name = "Join today", fs = card.joinBtn.label, bg = whPillBg(card.joinBtn, panelRgb) },
			{ name = "Not today", fs = card.skipBtn.label, bg = whPillBg(card.skipBtn, panelRgb) },
			{ name = "Every day", fs = card.everyDayBtn.label, bg = whPillBg(card.everyDayBtn, panelRgb) },
		}
		for _, it in ipairs(items) do
			local txt = it.fs:GetText()
			ok(type(txt) == "string" and #txt > 0, look .. " " .. it.name .. " has non-empty text")
			local fp, fsz = it.fs:GetFont()
			ok(type(fp) == "string" and #fp > 0 and (tonumber(fsz) or 0) > 0, look .. " " .. it.name .. " has font")
			ok(it.fs:IsVisible() == true, look .. " " .. it.name .. " is visible")
			local r, g, b, a = it.fs:GetTextColor()
			local fg = whBlendOver({ r, g, b, a or 1 }, it.bg)
			local cr = whContrast(fg, it.bg)
			ok(cr >= 4.5, string.format("%s %s contrast %.2f >= 4.5", look, it.name, cr))
		end
	end

	T.clean(w)
end)

-- (2.9.1 Part D) Auto-refresh across 16:15 / 16:20 / 17:20 window transitions (no manual refresh)
test("wuberhour: auto-refresh across 16:15, 16:20, 17:20 updates Drive console, Mini console, advert flash, nudge, beacon, grouped CFG, and rider Home list within 1 tick", function()
	local w = T.newWorld()
	local srv1614 = 1797783240 -- 16:14 UTC
	local srv1615 = 1797783300 -- 16:15 UTC
	local srv1620 = 1797783600 -- 16:20 UTC
	local srv1621 = 1797783660 -- 16:21 UTC
	local srv1720 = 1797787200 -- 17:20 UTC

	local d = makeDriver(w, "Auto Lock", { price = 10000, dest = "Undercity" })
	local cheap = makeDriver(w, "Cheap Lock", { price = 5000, dest = "Undercity" })
	local r = makeRider(w, "Watch Rider")
	local W, DR, D = d.W, d.W.Drive, d.W.Driver

	-- Separate grouped captain for grouped CFG resend proof (keeps Auto Lock solo/open for rider list re-sort)
	local wCfg = T.newWorld()
	local cap = makeDriver(wCfg, "Cfg Cap", { price = 10000, dest = "Undercity" })
	local hlp = T.rider(wCfg, "Cfg Helper")
	cap.W.Drive.WuberHourSetAuto(true)
	wCfg:group({ "Cfg Cap", "Cfg Helper" })
	T.settle(wCfg)

	local function setAllClocks(h, m, srv)
		setRealmClock(d, h, m, srv, srv)
		setRealmClock(cheap, h, m, srv, srv)
		setRealmClock(r, h, m, srv, srv)
		setRealmClock(cap, h, m, srv, srv)
		setRealmClock(hlp, h, m, srv, srv)
	end
	setAllClocks(16, 14, srv1614)

	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAdvertDay = 0
	r.W.db.coach = true
	r.W.Char().frontDoor = true
	DR.WuberHourSetAuto(true)

	-- Show Drive console, floating Mini console, and rider Home screen
	W.UI.Toggle(true)
	w:advance(0.5)
	W.UI.SelectTab("Drive")
	DR.Button = DR.Button or {}
	DR.Button.Floating = function() return true end
	DR.button = DR.button or d.env.WuberDriveButton
	if DR.button then T.H.state[DR.button].shown = true end
	D.UpdateMini()
	r.W.UI.Toggle(true)
	r.W.UI.Show("home")

	-- Settle past initial 5s BEACON_GAP
	w:advance(7)
	wCfg:advance(7)

	local v = D.ui and D.ui.console
	local mini = W.UI.drive and W.UI.drive.mini
	ok(v ~= nil and v.fare ~= nil and v.advert ~= nil, "driver console built")
	ok(mini ~= nil and mini:IsShown() and mini.openHeader ~= nil, "floating mini console shown with openHeader")
	ok((v.fare.text:GetText() or ""):find("1g", 1, true) ~= nil, "16:14 Drive fare starts at 1g")
	eq((v.fare.text:GetText() or ""):find("WUBER HOUR", 1, true) ~= nil, false, "16:14 no WUBER HOUR tag")
	eq(v.advert.whFlash and v.advert.whFlash:IsShown() or false, false, "16:14 no gold Advertise flash")
	ok((mini.openHeader.title:GetText() or ""):find("1g", 1, true) ~= nil, "16:14 mini openHeader starts at 1g")
	eq(r.W.UI.Drivers()[1].name, "Cheap Lock", "16:14 cheaper normal driver ranks first")

	-- Spy on WUBER_HOUR_CHANGED, 4:20 DRIVE_ALERT nudges, D beacons, and grouped CFG sends
	local events, nudges, beacons, cfgs = {}, {}, {}, {}
	W.Listen("WUBER_HOUR_CHANGED", function(old, new) events[#events + 1] = { old = old, new = new } end)
	W.Listen("DRIVE_ALERT", function(text, kind)
		if kind == "advert" and type(text) == "string" and text:find("WUBER HOUR", 1, true) then
			nudges[#nudges + 1] = text
		end
	end)
	local origSendChannel = W.SendChannel
	W.SendChannel = function(kind, ...)
		if kind == "D" then beacons[#beacons + 1] = { ... } end
		return origSendChannel(kind, ...)
	end
	local origCapSend = cap.W.Drive.Send
	cap.W.Drive.Send = function(kind, ...)
		if kind == "CFG" then cfgs[#cfgs + 1] = { ... } end
		return origCapSend(kind, ...)
	end

	-- 1) Cross 16:15 (nil -> "pre"): 1 tick, no manual refresh
	setAllClocks(16, 15, srv1615)
	w:advance(1)
	wCfg:advance(1)
	eq(#events, 1, "16:15 fires WUBER_HOUR_CHANGED once")
	eq(events[1].old, nil, "16:15 old is nil")
	eq(events[1].new, "pre", "16:15 new is 'pre'")
	eq(#beacons, 0, "16:15 sends 0 beacons")
	eq(#cfgs, 0, "16:15 sends 0 CFGs")
	w:advance(5)
	wCfg:advance(5)
	eq(#events, 1, "no duplicate WUBER_HOUR_CHANGED during pre")
	eq(#beacons, 0, "still 0 beacons during pre")

	-- 2) Cross 16:20 ("pre" -> "active"): 1 tick, no manual refresh
	setAllClocks(16, 20, srv1620)
	w:advance(1)
	wCfg:advance(1)
	eq(#events, 2, "16:20 fires WUBER_HOUR_CHANGED once")
	eq(events[2].old, "pre", "16:20 old is 'pre'")
	eq(events[2].new, "active", "16:20 new is 'active'")
	local txtOn = v.fare.text:GetText() or ""
	ok(txtOn:find("67s", 1, true) ~= nil, "16:20 Drive fare auto-updates to 67s within 1 tick: " .. txtOn)
	ok(txtOn:find("WUBER HOUR", 1, true) ~= nil, "16:20 Drive fare auto-shows WUBER HOUR tag: " .. txtOn)
	ok(v.openHeader and v.openHeader.title and (v.openHeader.title:GetText() or ""):find("67s", 1, true) ~= nil, "16:20 Drive openHeader auto-updates to 67s within 1 tick")
	ok((mini.openHeader.title:GetText() or ""):find("67s", 1, true) ~= nil, "16:20 Mini console openHeader auto-updates to 67s within 1 tick")
	ok(v.advert.whFlash ~= nil and v.advert.whFlash:IsShown(), "16:20 Advertise gold flash auto-starts within 1 tick")
	ok(v.advert.whFlashAg ~= nil and v.advert.whFlashAg:IsPlaying() == true, "16:20 Advertise gold flash animating")
	eq(#nudges, 1, "16:20 fires 4:20 toast nudge once within 1 tick")
	eq(#beacons, 1, "16:20 resends beacon exactly once")
	eq(tostring(beacons[1][5]), "6700", "16:20 beacon price is 6700")
	eq(beacons[1][33], "1", "16:20 beacon field 33 is '1'")
	eq(#cfgs, 1, "16:20 grouped captain resends CFG exactly once")
	eq(cfgs[1][2], 10000, "16:20 CFG field 2 keeps base 10000")
	eq(cfgs[1][17], "1", "16:20 CFG field 17 is '1'")

	-- Steady state (+10s at 16:21): 0 extra events/beacons/CFGs, and rider Home list + row auto-updated
	setAllClocks(16, 21, srv1621)
	w:advance(10)
	wCfg:advance(10)
	eq(#events, 2, "16:21 steady ticks fire 0 extra WUBER_HOUR_CHANGED")
	eq(#beacons, 1, "16:21 steady ticks send 0 extra beacons (channel budget respected)")
	eq(#cfgs, 1, "16:21 steady ticks send 0 extra CFGs")
	local listOn = r.W.UI.Drivers()
	eq(listOn[1].name, "Auto Lock", "16:20 rider list auto-sorts Auto Lock #1 above Cheap Lock")
	eq(listOn[1].price, 6700, "16:20 rider sees 6700 price")
	eq(listOn[1].wuberHour, true, "16:20 rider sees wuberHour=true")
	local rCards = r.W.Mod("UI.Kit").ui and r.W.Mod("UI.Kit").ui.cards
	local autoCard = rCards and rCards[d.W.myKey]
	ok(autoCard ~= nil and autoCard.whChip ~= nil and autoCard.whChip:IsShown(), "16:20 rider Home row shows WUBER HOUR chip automatically")
	ok(autoCard.price and (autoCard.price:GetText() or ""):find("67s", 1, true) ~= nil, "16:20 rider Home row shows 67s automatically")

	-- 3) Cross 17:20 ("active" -> nil): 1 tick, no manual refresh
	setAllClocks(17, 20, srv1720)
	w:advance(1)
	wCfg:advance(1)
	eq(#events, 3, "17:20 fires WUBER_HOUR_CHANGED once")
	eq(events[3].old, "active", "17:20 old is 'active'")
	eq(events[3].new, nil, "17:20 new is nil")
	local txtOff = v.fare.text:GetText() or ""
	ok(txtOff:find("1g", 1, true) ~= nil, "17:20 Drive fare auto-reverts to 1g within 1 tick: " .. txtOff)
	eq(txtOff:find("WUBER HOUR", 1, true) ~= nil, false, "17:20 Drive fare removes WUBER HOUR tag within 1 tick")
	ok((v.openHeader.title:GetText() or ""):find("1g", 1, true) ~= nil, "17:20 Drive openHeader auto-reverts to 1g")
	ok((mini.openHeader.title:GetText() or ""):find("1g", 1, true) ~= nil, "17:20 Mini console openHeader auto-reverts to 1g within 1 tick")
	eq(v.advert.whFlash:IsShown(), false, "17:20 Advertise gold flash auto-stops within 1 tick")
	eq(#beacons, 2, "17:20 resends beacon exactly once")
	eq(tostring(beacons[2][5]), "10000", "17:20 beacon price restored to 10000")
	eq(beacons[2][33], nil, "17:20 beacon field 33 omitted")
	eq(#cfgs, 2, "17:20 grouped captain resends CFG exactly once")
	eq(cfgs[2][17], nil, "17:20 CFG field 17 omitted")

	-- Steady state (+6s): no duplicates and rider Home list + row auto-reverted
	w:advance(6)
	wCfg:advance(6)
	eq(#beacons, 2, "17:20 no duplicate beacon over next 6s")
	eq(#cfgs, 2, "17:20 no duplicate CFG over next 6s")
	eq(r.W.UI.Drivers()[1].name, "Cheap Lock", "17:20 rider list auto-reverts Cheap Lock to #1")
	local autoCardOff = rCards and rCards[d.W.myKey]
	ok(autoCardOff ~= nil and (not autoCardOff.whChip or not autoCardOff.whChip:IsShown()), "17:20 rider Home row hides WUBER HOUR chip automatically")
	ok(autoCardOff.price and (autoCardOff.price:GetText() or ""):find("1g", 1, true) ~= nil, "17:20 rider Home row restores 1g automatically")

	W.SendChannel = origSendChannel
	cap.W.Drive.Send = origCapSend
	T.clean(wCfg)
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

test("wuberhour popup: all 9 locales define and translate all popup strings", function()
	local locales = { "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }
	local keys = {
		"WUBER HOUR at 4:20",
		"67s summons for an hour, and riders see you first.",
		"Join today",
		"Not today",
		"Every day",
	}
	for _, loc in ipairs(locales) do
		local w = T.newWorld()
		local d = T.driver(w, "Loc Lock", { locale = loc })
		T.settle(w)
		for _, k in ipairs(keys) do
			local v = d.W.L[k]
			ok(type(v) == "string" and v ~= "", loc .. " has key: " .. k)
			ok(v ~= k, loc .. " translates key: " .. k)
		end
		T.clean(w)
	end
end)

test("wuberhour: /reload during active WUBER HOUR starts active with 0 spurious transitions and reverts cleanly at 17:20", function()
	local w = T.newWorld()
	-- Set harness clock so native GetGameTime() returns 16:25 before login and across /reload
	w.time = 76080
	w.lastFrame = 76080
	local d = makeDriver(w, "Reload Lock", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Reload Rider")

	d.W.db.coach = true
	d.W.Char().frontDoor = true
	d.W.Char().wizard = true
	d.W.Char().wuberHourAdvertDay = 0
	d.W.Drive.WuberHourSetAuto(true)
	w:advance(6)

	-- Rider locks a real WUBER HOUR ride in "arrived" state before /reload
	r.W.db.coach = true
	r.W.Char().frontDoor = true
	ok(r.W.RequestRide(d.W.myKey), "rider requested WUBER HOUR ride before /reload")
	w:advance(2)
	ok(r.W.ride ~= nil and r.W.ride.wuberHour == true, "ride locked to WUBER HOUR before /reload")
	w:inject("Reload Lock", "S~1~" .. r.W.ride.id .. "~arrived", "WHISPER", r)
	w:advance(0.5)
	eq(r.W.ride.state, "arrived", "ride persisted in arrived state before /reload")

	-- /reload both clients while native realm clock is 16:25 ("active")
	local d2 = w:reload(d)
	local r2 = w:reload(r)
	local whEventsD, whEventsR = {}, {}
	d2.W.Listen("WUBER_HOUR_CHANGED", function(o, n) whEventsD[#whEventsD + 1] = { old = o, new = n } end)
	r2.W.Listen("WUBER_HOUR_CHANGED", function(o, n) whEventsR[#whEventsR + 1] = { old = o, new = n } end)

	d2.W.UI.Toggle(true)
	d2.W.UI.SelectTab("Drive")
	r2.W.UI.Show("found")
	-- Settle past r2's reload Q -> d2's random 1.5..7.0 s heardPing reply + 5 s BEACON_GAP (<= 12 s total)
	T.settle(w)

	eq(d2.W.WuberHourWindow(), "active", "d2 starts in active window after /reload")
	eq(d2.W.Drive.WuberHourActive(), true, "d2 WuberHourActive true immediately after /reload")
	eq(d2.W.Drive.EffectivePrice(), 6700, "d2 EffectivePrice 6700 after /reload")
	eq(#whEventsD, 0, "d2 fires 0 spurious WUBER_HOUR_CHANGED on /reload")
	eq(#whEventsR, 0, "r2 fires 0 spurious WUBER_HOUR_CHANGED on /reload")

	local v2 = d2.W.Driver.ui and d2.W.Driver.ui.console
	ok(v2 ~= nil and v2.fare ~= nil, "d2 console built after /reload")
	local fareReload = v2.fare.text:GetText() or ""
	ok(fareReload:find("67s", 1, true) ~= nil and fareReload:find("WUBER HOUR", 1, true) ~= nil, "d2 Drive tab starts at 67s + WUBER HOUR after /reload: " .. fareReload)
	ok(v2.advert.whFlash ~= nil and v2.advert.whFlash:IsShown(), "d2 gold Advertise flash active after /reload")
	local bRel = d2.W.DriverBeacon()
	eq(bRel.price, 6700, "d2 beacon price 6700 after /reload")
	eq(bRel.wuberHour, true, "d2 beacon wuberHour true after /reload")

	local s2 = r2.W.Mod("UI.Kit").ui and r2.W.Mod("UI.Kit").ui.screens and r2.W.Mod("UI.Kit").ui.screens.found
	local bBtn2 = s2 and s2.ballerBtn
	ok(bBtn2 ~= nil and bBtn2:IsShown(), "r2 BALLER button shown after /reload")
	ok(bBtn2.whFlash ~= nil and bBtn2.whFlash:IsShown(), "r2 BALLER flash active after /reload")

	-- Crossing 17:20 after /reload still auto-refreshes cleanly within 1 tick
	local beaconAfter = {}
	local origSC2 = d2.W.SendChannel
	d2.W.SendChannel = function(kind, ...)
		if kind == "D" then beaconAfter[#beaconAfter + 1] = { ... } end
		return origSC2(kind, ...)
	end
	local srv1720 = 1797787200
	setRealmClock(d2, 17, 20, srv1720, srv1720)
	setRealmClock(r2, 17, 20, srv1720, srv1720)
	w:advance(1)
	eq(#whEventsD, 1, "d2 fires WUBER_HOUR_CHANGED at 17:20 after /reload")
	eq(whEventsD[1].old, "active", "d2 old is 'active'")
	eq(whEventsD[1].new, nil, "d2 new is nil")
	local fareEnd = v2.fare.text:GetText() or ""
	ok(fareEnd:find("1g", 1, true) ~= nil and not fareEnd:find("WUBER HOUR", 1, true), "d2 Drive tab auto-reverts to 1g at 17:20 after /reload: " .. fareEnd)
	eq(v2.advert.whFlash:IsShown(), false, "d2 gold flash auto-stops at 17:20 after /reload")
	eq(bBtn2.whFlash:IsShown(), false, "r2 BALLER flash auto-stops at 17:20 after /reload")
	eq(#beaconAfter, 1, "d2 resends beacon once at 17:20 after /reload")
	eq(tostring(beaconAfter[1][5]), "10000", "d2 beacon restored to 10000")
	d2.W.SendChannel = origSC2

	T.clean(w)
end)

test("wuberhour (C+D): WUBER_HOUR_CHANGED opens standalone popup within 1 tick when closed, keeps mutual exclusion on Drive tab, and hides at 17:20 within 1 tick", function()
	local w = T.newWorld()
	local srv1614 = 1797783240 -- 16:14 UTC
	local srv1615 = 1797783300 -- 16:15 UTC
	local srv1720 = 1797787200 -- 17:20 UTC

	local d = makeDriver(w, "Pop Sync Lock", { price = 10000, dest = "Undercity" })
	local W, D = d.W, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	setRealmClock(d, 16, 14, srv1614, srv1614)
	W.UI.Toggle(false)
	w:advance(16)

	eq(D.WuberHourPopShown(), false, "16:14 standalone popup hidden before pre window")

	-- Cross 16:15 (nil -> "pre"): 1 tick triggers WUBER_HOUR_CHANGED -> popup opens without waiting 5s
	local whFired = 0
	W.Listen("WUBER_HOUR_CHANGED", function() whFired = whFired + 1 end)
	setRealmClock(d, 16, 15, srv1615, srv1615)
	w:advance(1)
	eq(whFired, 1, "16:15 fires WUBER_HOUR_CHANGED once")
	eq(D.WuberHourPopShown(), true, "16:15 standalone popup auto-opens within 1 tick (blk=" .. tostring(D.WuberHourPopBlock()) .. ")")

	-- Opening the Drive tab while standalone popup is up must NOT also show the in-console card
	W.UI.Toggle(true)
	w:advance(0.2)
	W.UI.SelectTab("Drive")
	w:advance(0.2)
	local vc = D.ui and D.ui.console
	ok(vc ~= nil, "driver console built")
	eq(D.WuberHourPopShown(), true, "standalone popup stays shown when switching to Drive tab")
	eq(vc.wuberHourCard and vc.wuberHourCard:IsShown() or false, false, "in-console card stays hidden while standalone popup is shown (mutual exclusion)")

	-- Cross 17:20 ("pre" -> nil): 1 tick hides standalone popup immediately
	setRealmClock(d, 17, 20, srv1720, srv1720)
	w:advance(1)
	eq(D.WuberHourPopShown(), false, "17:20 standalone popup auto-hides within 1 tick")
	eq(vc.wuberHourCard and vc.wuberHourCard:IsShown() or false, false, "17:20 in-console card stays hidden")

	T.clean(w)
end)

test("wuberhour popup (reconciled): once a realm day across /reload without answer, Drive console open waits, toasts pass, and no-room hides then returns", function()
	local w = T.newWorld()
	local srv = 1797783300 -- 16:15 UTC
	local d = makeDriver(w, "OnceDay Lock", { price = 10000, dest = "Undercity" })
	local W, D = d.W, d.W.Driver
	W.db.coach = true
	W.Char().frontDoor = true
	W.Char().wizard = true
	W.Char().wuberHourAuto = false
	W.Char().wuberHourJoinDay = 0
	W.Char().wuberHourSkipDay = 0
	W.Char().wuberHourPopDay = 0
	W.UI.Toggle(false)
	setRealmClock(d, 16, 14, srv - 60, srv - 60)
	w:advance(16)
	setRealmClock(d, 16, 15, srv, srv)

	-- Shows at 16:15 and stamps wuberHourPopDay
	eq(D.CheckWuberHourPop(), true, "shows at 16:15 (blk=" .. tostring(D.WuberHourPopBlock()) .. ")")
	eq(W.Char().wuberHourPopDay, W.RealmDay(), "stamps wuberHourPopDay")

	-- Toast (e.g. 4:20 WUBER HOUR nudge) is never blocked while WuberHourCard is up
	local toastOk, toastWhy = W.UI.MayOpen("toast")
	eq(toastOk, true, "UI.MayOpen('toast') passes while WuberHourCard is up (why=" .. tostring(toastWhy) .. ")")

	-- (3.0.0) It stands beside the window and clear of it (UI.Float finds the place): it stays up when the window opens under it
	local card = D.WuberHourPopCard()
	W.UI.Toggle(true)
	W.UI.SelectTab("Trips")
	w:advance(2)
	eq(D.WuberHourPopShown(), true, "the window opened: still up")
	local H = T.H
	local c, p = H.rect(card), H.rect(d.env.WuberFrame)
	ok(c.l >= p.l + p.w or c.l + c.w <= p.l or c.b >= p.b + p.h or c.b + c.h <= p.b, "and clear of the window")
	-- hidden by a fight it returns, without a second showing being counted
	d.env.InCombatLockdown = function() return true end
	d:fire("PLAYER_REGEN_DISABLED")
	eq(D.WuberHourPopShown(), false, "a fight hides it")
	d.env.InCombatLockdown = function() return false end
	d:fire("PLAYER_REGEN_ENABLED")
	w:advance(6)
	eq(D.WuberHourPopShown(), true, "shown again without resetting wuberHourPopDay")
	W.UI.Toggle(false)

	-- /reload WITHOUT answering: does not show a second time the same realm day, shows again the next realm day
	local d2 = w:reload(d)
	setRealmClock(d2, 16, 16, srv + 60, srv + 60)
	T.settle(w)
	d2.W.UI.Toggle(false)
	w:advance(12)
	eq(d2.W.Driver.WuberHourPopShown(), false, "never shows twice same realm day after /reload without answer")
	eq(d2.W.Driver.CanShowWuberHourPop(), false, "CanShowWuberHourPop false after /reload same day")

	-- Next realm day: shows again
	setRealmClock(d2, 16, 15, srv + 86400, srv + 86400)
	w:advance(6)
	eq(d2.W.Driver.WuberHourPopShown(), true, "shows again on the next realm day")
	d2.W.Driver.HideWuberHourPop()

	-- Drive console open on screen (even if wuberHourCard itself is hidden) blocks popup with "console"
	d2.W.Char().wuberHourPopDay = 0
	d2.W.UI.Toggle(true)
	d2.W.UI.SelectTab("Drive")
	d2.W.Driver.RefreshNow()
	local v = d2.W.Driver.ui and d2.W.Driver.ui.console
	ok(v and v.scroll and v.scroll:IsVisible(), "Drive console scroll visible")
	if v and v.wuberHourCard then v.wuberHourCard:Hide() end
	eq(d2.W.Driver.WuberHourPopBlock(), "console", "Drive console open blocks standalone popup even if card hidden")
	eq(d2.W.Driver.CheckWuberHourPop(), false, "popup waits while Drive console is open")

	T.clean(w)
end)

test("wuberhour: CheckWuberHour exits early within the same realm minute, quiet minute fires 0 events, and grouped non-driver riders send 0 CFGs", function()
	local w = T.newWorld()
	local r1 = makeRider(w, "Plain Rider")
	local r2 = makeRider(w, "Party Pal")
	w:group({ "Plain Rider", "Party Pal" })
	T.settle(w)

	local srv1619 = 1797783540
	local srv1620 = 1797783600
	local srv1720 = 1797787200
	setRealmClock(r1, 16, 19, srv1619, srv1619)
	setRealmClock(r2, 16, 19, srv1619, srv1619)
	w:advance(2)

	-- Wrap W.WuberHourWindow to count calls during steady same-minute ticks
	local winCalls, fired = 0, 0
	-- stub: real W.WuberHourWindow() returns "pre"/"active"/nil; wrapper only counts calls and passes through
	local origWin = r1.W.WuberHourWindow
	r1.W.WuberHourWindow = function(...) winCalls = winCalls + 1; return origWin(...) end
	r1.W.Listen("WUBER_HOUR_CHANGED", function() fired = fired + 1 end)

	-- Spy on CFG / D sends from grouped non-driver rider
	local riderCfgs, riderBeacons = 0, 0
	-- stub: real DR.Send / W.SendChannel queue messages; wrappers count CFG and D sends and pass through
	local origSend, origChan = r1.W.Drive.Send, r1.W.SendChannel
	r1.W.Drive.Send = function(kind, ...) if kind == "CFG" then riderCfgs = riderCfgs + 1 end return origSend(kind, ...) end
	r1.W.SendChannel = function(kind, ...) if kind == "D" then riderBeacons = riderBeacons + 1 end return origChan(kind, ...) end

	-- 5 net ticks inside the same realm minute (16:19): CheckWuberHour early-exits with 0 WuberHourWindow calls and 0 events
	for _ = 1, 5 do
		eq(r1.W.CheckWuberHour(), false, "CheckWuberHour returns false within same realm minute")
	end
	r1.W.NetTick()
	r1.W.NetTick()
	eq(winCalls, 0, "same realm minute skips WuberHourWindow (early-exit)")
	eq(fired, 0, "same realm minute fires 0 WUBER_HOUR_CHANGED")

	-- Cross 16:20: calls WuberHourWindow once, fires once, sends 0 CFG and 0 beacon on grouped non-driver rider
	setRealmClock(r1, 16, 20, srv1620, srv1620)
	setRealmClock(r2, 16, 20, srv1620, srv1620)
	w:advance(1)
	ok(winCalls >= 1, "minute change invokes WuberHourWindow")
	eq(fired, 1, "16:20 fires WUBER_HOUR_CHANGED once")
	eq(riderCfgs, 0, "grouped non-driver rider sends 0 CFG at 16:20")
	eq(riderBeacons, 0, "grouped non-driver rider sends 0 beacon at 16:20")

	-- Quiet 60s inside same minute: 0 extra WUBER_HOUR_CHANGED events and CheckWuberHour skips WuberHourWindow
	local callsBefore = winCalls
	for _ = 1, 5 do eq(r1.W.CheckWuberHour(), false, "CheckWuberHour stays early-exit at 16:20") end
	eq(winCalls, callsBefore, "same minute after 16:20 makes 0 extra WuberHourWindow calls")
	w:advance(60)
	eq(fired, 1, "quiet 60s fires 0 extra WUBER_HOUR_CHANGED")

	-- Cross 17:20: fires once, still 0 CFG and 0 beacon on grouped non-driver rider
	setRealmClock(r1, 17, 20, srv1720, srv1720)
	setRealmClock(r2, 17, 20, srv1720, srv1720)
	w:advance(1)
	eq(fired, 2, "17:20 fires WUBER_HOUR_CHANGED once")
	eq(riderCfgs, 0, "grouped non-driver rider sends 0 CFG at 17:20")
	eq(riderBeacons, 0, "grouped non-driver rider sends 0 beacon at 17:20")

	r1.W.WuberHourWindow = origWin
	r1.W.Drive.Send, r1.W.SendChannel = origSend, origChan
	T.clean(w)
end)

test("wuberhour: Reduce motion auto-refreshes across 16:20 and 17:20 (still gold highlights on driver Advertise and rider BALLER)", function()
	local w = T.newWorld()
	local srv1619 = 1797783540
	local srv1620 = 1797783600
	local srv1720 = 1797787200

	local d = makeDriver(w, "Calm Lock", { price = 10000, dest = "Undercity" })
	local r = makeRider(w, "Calm Rider")
	setRealmClock(d, 16, 19, srv1619, srv1619)
	setRealmClock(r, 16, 19, srv1619, srv1619)

	d.W.db.coach, d.W.db.reduceMotion = true, true
	d.W.Char().frontDoor, d.W.Char().wizard, d.W.Char().wuberHourAdvertDay = true, true, 0
	d.W.Drive.WuberHourSetAuto(true)
	d.W.UI.Toggle(true)
	w:advance(0.5)
	d.W.UI.SelectTab("Drive")

	r.W.db.coach, r.W.db.reduceMotion = true, true
	r.W.Char().frontDoor = true
	r.W.ride = {
		id = "whCalm1", driver = "Calm Lock", addr = "Calm Lock", driverKey = d.W.myKey,
		service = "Calm Lock", dest = "Undercity", price = 6700, state = "arrived",
		wuberHour = true, at = r.W.Now() - 20, acceptedAt = r.W.Now() - 15, arrivedAt = srv1619,
	}
	r.W.Fire("RIDE", r.W.ride)
	r.W.UI.Toggle(true)
	r.W.UI.Show("found")
	r.W.UI.Refresh(true)
	w:advance(2)

	local v = d.W.Driver.ui and d.W.Driver.ui.console
	local s = r.W.Mod("UI.Kit").ui and r.W.Mod("UI.Kit").ui.screens and r.W.Mod("UI.Kit").ui.screens.found
	local bBtn = s and s.ballerBtn
	ok(v ~= nil and v.advert ~= nil and bBtn ~= nil, "driver console and rider BALLER button built")

	-- Cross 16:20 with Reduce motion on: both driver Advertise and rider BALLER get still gold highlights (no animation)
	setRealmClock(d, 16, 20, srv1620, srv1620)
	setRealmClock(r, 16, 20, srv1620, srv1620)
	w:advance(1)
	ok(v.advert.whFlash ~= nil and v.advert.whFlash:IsShown(), "16:20 Reduce motion shows static gold Advertise highlight within 1 tick")
	eq(v.advert.whFlashAg and v.advert.whFlashAg:IsPlaying() == true or false, false, "16:20 Reduce motion does not animate Advertise flash")
	ok(bBtn.whFlash ~= nil and bBtn.whFlash:IsShown(), "16:20 Reduce motion shows still gold BALLER highlight within 1 tick")
	ok((bBtn.whFlash:GetAlpha() or 0) > 0, "16:20 Reduce motion BALLER highlight has non-zero alpha")
	eq(bBtn.whFlashAg and bBtn.whFlashAg:IsPlaying() == true or false, false, "16:20 Reduce motion does not animate BALLER flash")
	ok(bBtn.whOld:IsShown() and bBtn.whNew:IsShown(), "16:20 Reduce motion still shows 5g -> 2g 50s")

	-- Cross 17:20: both static highlights auto-hide within 1 tick
	r.W.ride.arrivedAt = srv1720 - 60
	setRealmClock(d, 17, 20, srv1720, srv1720)
	setRealmClock(r, 17, 20, srv1720, srv1720)
	w:advance(1)
	eq(v.advert.whFlash:IsShown(), false, "17:20 Reduce motion hides static gold Advertise highlight within 1 tick")
	eq(bBtn.whFlash and bBtn.whFlash:IsShown() or false, false, "17:20 Reduce motion hides static gold BALLER highlight within 1 tick")

	T.clean(w)
end)

test("wuberhour: switching it off in Settings also leaves today's hour after joining from the pop-up", function()
	local w = T.newWorld()
	local d = makeDriver(w, "Off Lock", { price = 20000 })
	local srv = 1797783600 -- 16:20 UTC
	setRealmClock(d, 16, 30, srv + 600, srv - 7200)
	d.W.Drive.WuberHourJoinToday()
	eq(d.W.Drive.WuberHourActive(), true, "joined from the pop-up: active")
	eq(d.W.Drive.EffectivePrice(20000), 6700, "capped at 67s while joined")
	d.W.Drive.WuberHourSetAuto(false)
	eq(d.W.Drive.WuberHourOptedIn(), false, "off in Settings: no longer opted in today")
	eq(d.W.Drive.WuberHourActive(), false, "off in Settings: not active")
	eq(d.W.Drive.EffectivePrice(20000), 20000, "off in Settings: own price again")
	d.W.Drive.WuberHourJoinToday()
	eq(d.W.Drive.WuberHourActive(), true, "can still join again by hand the same day")
	T.clean(w)
end)
