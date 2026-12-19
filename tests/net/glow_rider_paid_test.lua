-- Tests of 2.9.0 GLOW UP on the rider's side of a paid ride (brief section 5 "When the ride is paid", 8 "tests/ui/rider"):
-- the forecast's sums (W.GlowForecast), RIDE_GLOW once with the right tier, up and baller, r.glow saved with the ride so
-- the Done row is still there after a /reload, and nothing at all for a tip under the rule or an older driver.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

test("glow rider: the forecast's sums: the 10 % rule, tiers at 1 3 6 10, a BALLER tip lifts a whole tier, SUPERNOVA keeps it", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local F = W.GlowForecast
	eq(F(0, 5000, 0), nil, "no tip: nothing")
	eq(F(0, 5000, 499), nil, "9.98 %: nothing")
	eq((F(0, 5000, 500)), 1, "10 %: LIT from off")
	eq(F(0, 5001, 500), nil, "10 % of 50s 1c is 501c, rounded up: 500 is short")
	eq((F(0, 5001, 501)), 1, "501c counts")
	eq((F(0, 1, 1)), 1, "a 1c fare: 1c counts (at least 1 copper)")
	eq(F(0, 0, 5000), nil, "no fare: nothing")
	local plain = { [0] = { 1, true }, [1] = { 1, nil }, [2] = { 2, true }, [5] = { 3, true }, [8] = { 3, nil }, [9] = { 4, true } }
	for bars, want in pairs(plain) do
		local tier, up = F(tostring(bars), 5000, 500)
		eq(tier, want[1], bars .. " bars + 1: tier")
		eq(up, want[2], bars .. " bars + 1: up")
	end
	local tier, up, baller = F("X", 5000, 500)
	eq(tier, 4, "SUPERNOVA: still SUPERNOVA")
	eq(up, nil, "SUPERNOVA: no rise")
	eq(baller, nil, "not BALLER")
	-- a BALLER tip from 0, 1, 2, 5, 6 and 9 bars lands on 3, 4, 5, 8, 10 and 10
	local land = { [0] = 3, [1] = 4, [2] = 5, [5] = 8, [6] = 10, [9] = 10 }
	for bars, after in pairs(land) do
		local t2, up2, b2 = F(tostring(bars), 5000, W.BALLER_TIP)
		eq(t2, W.GlowTier(after), bars .. " bars, BALLER: lands on " .. after)
		eq(up2, true, bars .. " bars, BALLER: always a tier up")
		eq(b2, true, bars .. " bars, BALLER")
	end
	local t3, up3, b3 = F("X", 5000, W.BALLER_TIP)
	eq(t3, 4, "BALLER in SUPERNOVA: SUPERNOVA")
	eq(up3, nil, "no rise")
	eq(b3, true, "BALLER")
	T.clean(w)
end)

-- a whole ride on the real fake game (as tests/bugsnext/rt_b_tip_second_trade_test.lua), the driver on 2.9.0 at `bars`;
-- returns the world, the driver, the rider, and what the rider's RIDE_GLOW and FX.OnGlow saw
local function rideTo(bars, ver)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	d.W.VERSION = ver or "2.9.0"
	if bars and bars > 0 and type(d.W.Char) == "function" then
		local now = d.env.time and d.env.time() or 0
		d.W.Char().glow = { bars = bars, road = 0, seen = now, top = d.W.GlowTier(bars), novas = 0 }
	end
	T.settle(w) T.goOnline(d) w:advance(5)
	local seen = { fired = {}, fx = {} }
	r.W.Listen("RIDE_GLOW", function(ride) seen.fired[#seen.fired + 1] = ride end)
	local FX = r.W.FX
	if type(FX) == "table" then
		FX.OnGlow = function(info, who) seen.fx[#seen.fx + 1] = { info = info, who = who } end
	end
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true) w:advance(2.5)
	r:clickText("Accept invite") w:advance(1)
	DR.Do("CAST", TESTCHAR) w:advance(1)
	w:summon(d, TESTCHAR) w:advance(1)
	r:clickText("Accept summon") w:advance(3)
	return w, d, r, seen
end

local function pay(w, d, r, copper)
	w:openTrade(d, r) w:tradeMoney(r, copper) w:tradeAccept(d) w:tradeAccept(r) w:advance(2)
end

test("glow rider: a 10 % tip fires RIDE_GLOW once (GLOWING, up), calls the moment, and the Done row outlives a /reload", function()
	local w, d, r, seen = rideTo(2)
	local key = r.W.Key(ANITA)
	local row = r.W.drivers[key]
	ok(row, "control: the rider heard the driver")
	if row and row.glow ~= "2" then -- (the driver's wire is part A's: should it not say 2 yet, the row says what a 2.9.0 driver says)
		row.ver, row.glow, row.glowTier = "2.9.0", "2", 1
	end
	eq(r.W.ride and r.W.ride.state, "arrived", "control: arrived")
	local fare = r.W.ride.price
	pay(w, d, r, fare + math.ceil(fare / 10))
	eq(r.W.ride.paid ~= nil, true, "control: paid")
	eq(#seen.fired, 1, "RIDE_GLOW once")
	local g = r.W.ride.glow
	ok(type(g) == "table", "r.glow is set")
	eq(g.tier, 2, "2 bars + 1 = GLOWING")
	eq(g.up, true, "up")
	eq(g.baller, nil, "not BALLER")
	eq(#seen.fx, 1, "the moment once")
	eq(seen.fx[1] and seen.fx[1].info.side, "rider", "the rider's side")
	eq(seen.fx[1] and seen.fx[1].info.tier, 2, "the moment's tier")
	eq(seen.fx[1] and seen.fx[1].who, "Anita", "the driver's short name")
	-- a second trade on the same ride (a late extra) never counts it again
	pay(w, d, r, 100)
	eq(#seen.fired, 1, "still once after a second trade")
	-- the Done screen: one row, the badge and the line
	r.W.UI.Show("done") r.W.UI.RefreshNow() w:advance(1)
	local s = r.W.Mod("UI.Kit").ui.screens.done
	ok(s and s.glowPill and s.glowPill:IsVisible(), "the Done row shows")
	eq(s.glowPill.text:GetText(), "Your tip took Anita to GLOWING", "the Done row's line")
	eq(s.glowPill.badge and s.glowPill.badge.tier, 2, "the GLOWING badge")
	eq(math.floor(s.glowPill.badge:GetWidth() + 0.5), 22, "22 px")
	eq(r.W.db.ride and type(r.W.db.ride.glow), "table", "saved with the ride")
	local r2 = w:reload(r)
	w:advance(2)
	ok(r2.W.ride and type(r2.W.ride.glow) == "table", "after the /reload the ride still has its glow")
	eq(r2.W.ride.glow.tier, 2, "the same tier")
	r2.W.UI.Toggle(true) r2.W.UI.Show("done") r2.W.UI.RefreshNow() w:advance(1)
	local s2 = r2.W.Mod("UI.Kit").ui.screens.done
	ok(s2 and s2.glowPill and s2.glowPill:IsVisible(), "the Done row is still there after the /reload")
	eq(s2.glowPill.text:GetText(), "Your tip took Anita to GLOWING", "the same line")
	T.clean(w)
end)

test("glow rider: a BALLER tip on 5 bars: RIDE_GLOW BLAZING, up, baller", function()
	local w, d, r, seen = rideTo(5)
	local row = r.W.drivers[r.W.Key(ANITA)]
	if row and row.glow ~= "5" then row.ver, row.glow, row.glowTier = "2.9.0", "5", 2 end
	local fare = r.W.ride.price
	r.W.SetBaller(true)
	w:advance(0.5)
	pay(w, d, r, fare + r.W.BALLER_TIP)
	eq(#seen.fired, 1, "RIDE_GLOW once")
	local g = r.W.ride.glow or {}
	eq(g.tier, 3, "5 + 3 = 8 bars: BLAZING")
	eq(g.up, true, "up")
	eq(g.baller, true, "baller")
	T.clean(w)
end)

test("glow rider: a tip under the rule, or an older driver: no RIDE_GLOW, no r.glow, no Done row", function()
	for _, case in ipairs({ { "9 % tip", "2.9.0", 0.09 }, { "no tip", "2.9.0", 0 }, { "a 2.8.2 driver, 20 % tip", "2.8.2", 0.2 } }) do
		local w, d, r, seen = rideTo(2, case[2])
		local row = r.W.drivers[r.W.Key(ANITA)]
		if row then row.ver = case[2] if case[2] == "2.9.0" then row.glow, row.glowTier = "2", 1 end end
		local fare = r.W.ride.price
		pay(w, d, r, fare + math.floor(fare * case[3]))
		eq(r.W.ride.paid ~= nil, true, case[1] .. ": control: paid")
		eq(#seen.fired, 0, case[1] .. ": no RIDE_GLOW")
		eq(#seen.fx, 0, case[1] .. ": no moment")
		eq(r.W.ride.glow, nil, case[1] .. ": no r.glow")
		r.W.UI.Show("done") r.W.UI.RefreshNow() w:advance(1)
		local s = r.W.Mod("UI.Kit").ui.screens.done
		eq(s and s.glowPill and s.glowPill:IsShown(), false, case[1] .. ": no Done row")
		T.clean(w)
	end
end)
