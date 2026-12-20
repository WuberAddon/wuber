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

	-- Turn Reduce motion ON: flash stops, half price still shows
	W.db.reduceMotion = true
	W.UI.Refresh(true)
	w:advance(0.2)
	eq(bBtn.whFlash:IsShown(), false, "flash hidden when Reduce motion is on")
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
