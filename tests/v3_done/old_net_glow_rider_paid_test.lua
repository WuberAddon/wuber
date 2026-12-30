-- Cases taken out of tests/net/glow_rider_paid_test.lua when version 3 was split up: they look at the screens of the part "done" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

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

test("glow rider: a 10 % tip fires RIDE_GLOW once (GLOWING, up), calls the moment, and the Done row outlives a /reload (as drawn)", function()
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
