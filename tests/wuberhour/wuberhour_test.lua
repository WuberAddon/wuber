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

	-- (3.0.0) a base price under 67s cannot be set any more: a stray 50s counts as 1g, so WUBER HOUR makes it 67s
	W.Char().price = 5000
	setRealmClock(d, 16, 30, baseSrv + 660, skewedPc)
	eq(DR.EffectivePrice(), 6700, "a stray base price of 50s: 67s")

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

-- (2.9.1 Part D) Auto-refresh across 16:15 / 16:20 / 17:20 window transitions (no manual refresh)
test("wuberhour: auto-refresh across 16:15, 16:20, 17:20 updates Drive console, Mini console, advert flash, nudge, beacon, grouped CFG, and rider Home list within 1 tick", function()
	local w = T.newWorld()
	local srv1614 = 1797783240 -- 16:14 UTC
	local srv1615 = 1797783300 -- 16:15 UTC
	local srv1620 = 1797783600 -- 16:20 UTC
	local srv1621 = 1797783660 -- 16:21 UTC
	local srv1720 = 1797787200 -- 17:20 UTC

	local d = makeDriver(w, "Auto Lock", { price = 20000, dest = "Undercity" })
	local cheap = makeDriver(w, "Cheap Lock", { price = 10000, dest = "Undercity" })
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
	ok((v.fare.text:GetText() or ""):find("2g", 1, true) ~= nil, "16:14 Drive fare starts at 2g")
	eq((v.fare.text:GetText() or ""):find("WUBER HOUR", 1, true) ~= nil, false, "16:14 no WUBER HOUR tag")
	eq(v.advert.whFlash and v.advert.whFlash:IsShown() or false, false, "16:14 no gold Advertise flash")
	ok((mini.openHeader.title:GetText() or ""):find("2g", 1, true) ~= nil, "16:14 mini openHeader starts at 2g")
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
	ok(autoCard ~= nil and autoCard.subText:find("WUBER HOUR", 1, true) ~= nil and autoCard.cardKind == "gold" and autoCard.card:IsShown(), "16:20 rider Home row shows WUBER HOUR chip automatically")
	ok(autoCard.price and (autoCard.price:GetText() or ""):find("67s", 1, true) ~= nil, "16:20 rider Home row shows 67s automatically")

	-- 3) Cross 17:20 ("active" -> nil): 1 tick, no manual refresh
	setAllClocks(17, 20, srv1720)
	w:advance(1)
	wCfg:advance(1)
	eq(#events, 3, "17:20 fires WUBER_HOUR_CHANGED once")
	eq(events[3].old, "active", "17:20 old is 'active'")
	eq(events[3].new, nil, "17:20 new is nil")
	local txtOff = v.fare.text:GetText() or ""
	ok(txtOff:find("2g", 1, true) ~= nil, "17:20 Drive fare auto-reverts to 2g within 1 tick: " .. txtOff)
	eq(txtOff:find("WUBER HOUR", 1, true) ~= nil, false, "17:20 Drive fare removes WUBER HOUR tag within 1 tick")
	ok((v.openHeader.title:GetText() or ""):find("2g", 1, true) ~= nil, "17:20 Drive openHeader auto-reverts to 2g")
	ok((mini.openHeader.title:GetText() or ""):find("2g", 1, true) ~= nil, "17:20 Mini console openHeader auto-reverts to 2g within 1 tick")
	eq(v.advert.whFlash:IsShown(), false, "17:20 Advertise gold flash auto-stops within 1 tick")
	eq(#beacons, 2, "17:20 resends beacon exactly once")
	eq(tostring(beacons[2][5]), "20000", "17:20 beacon price restored to 20000")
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
	ok(autoCardOff ~= nil and not autoCardOff.subText:find("WUBER HOUR", 1, true) and not (autoCardOff.card and autoCardOff.card:IsShown()), "17:20 rider Home row hides WUBER HOUR chip automatically")
	ok(autoCardOff.price and (autoCardOff.price:GetText() or ""):find("2g", 1, true) ~= nil, "17:20 rider Home row restores 2g automatically")

	W.SendChannel = origSendChannel
	cap.W.Drive.Send = origCapSend
	T.clean(wCfg)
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
