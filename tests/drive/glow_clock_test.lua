-- 2.9.0 GLOW UP, the clocks (Drive/Glow.lua): fades on road time only, SUPERNOVA's own clock, parked weeks.
-- lua5.1 tests/run.lua "glow clock"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA = T.ANITA

-- a solo driver, open; the wall clock (time()) is the test's own: d.at
local function solo()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.SetPrice(10000)
	T.goOnline(d)
	w:advance(1)
	d.at = 1800000000
	d.env.time = function() return d.at end
	d.W.Mod("Drive.Glow").reset()
	d.W.Char().glow = nil
	d.ev = {}
	d.W.Listen("DRIVE_GLOW", function(t, was, why) d.ev[#d.ev + 1] = { t, was, why } end)
	return w, d, d.W.Drive, d.W.GLOW
end

-- bars n saved, the window on the road (the first road tick after a break adds no time)
local function lit(d, n)
	local G = d.W.GLOW
	d.W.Char().glow = { bars = n, road = 0, seen = d.at, top = d.W.GlowTier(n), novas = 0, nova = n >= G.MAX and G.NOVA_SECS or nil }
	d.W.Mod("Drive.Glow").reset()
	d.W.Drive.GlowTick()
end

-- secs of road time in ticks of step seconds (one GlowTick each)
local function road(d, secs, step)
	step = step or 100
	local done = 0
	while done < secs do
		local s = math.min(step, secs - done)
		d.at = d.at + s
		d.W.Drive.GlowTick()
		done = done + s
	end
end

local function g(d) return d.W.Char().glow end

local riderN = 0
local function tip(d, copper)
	riderN = riderN + 1
	local name = "Clock" .. string.char(96 + riderN % 26 + 1) .. string.char(96 + math.floor(riderN / 26) % 26 + 1) .. "rider"
	local c = d.W.Drive.Create(name, "arrived", "whisper")
	c.price = 10000
	d.W.Drive.Do("PAID", name, 10000 + (copper or 1000))
end

test("glow clock: 3600 road seconds with no counted ride: BLAZING at 8 goes to 5, GLOWING to 2, LIT to 0, each a fade", function()
	local w, d, DR, G = solo()
	eq(G.FADE_SECS, 3600, "the fade is W.GLOW.FADE_SECS")
	lit(d, 8)
	road(d, G.FADE_SECS - 100)
	eq(g(d).bars, 8, "a hundred seconds before the fade: still 8")
	road(d, 100)
	eq(g(d).bars, 5, "BLAZING at 8 bars -> 5")
	eq(g(d).road, 0, "the road clock starts again")
	local e = d.ev[#d.ev]
	eq(e and e[1], 2, "tier 2")
	eq(e and e[2], 3, "from 3")
	eq(e and e[3], "fade", "why: fade")
	road(d, G.FADE_SECS)
	eq(g(d).bars, 2, "GLOWING -> 2")
	road(d, G.FADE_SECS)
	eq(g(d).bars, 0, "LIT -> 0")
	eq(d.ev[#d.ev][1], 0, "tier 0")
	eq(d.ev[#d.ev][3], "fade", "a fade")
	local n = #d.ev
	road(d, G.FADE_SECS * 2)
	eq(#d.ev, n, "nothing lit: no more events")
	T.clean(w)
end)

test("glow clock: a counted ride resets the road clock", function()
	local w, d, DR, G = solo()
	lit(d, 4)
	road(d, 3000)
	eq(g(d).road, 3000, "3000 s on the road")
	tip(d)
	eq(g(d).bars, 5, "a counted ride: one more bar")
	eq(g(d).road, 0, "and the road clock is 0")
	road(d, 3000)
	eq(g(d).bars, 5, "3000 s after it: no fade")
	T.clean(w)
end)

test("glow clock: no road time while closed or logged off; one tick after a 3-hour sleep adds 120 s at most", function()
	local w, d, DR, G = solo()
	lit(d, 4)
	road(d, 1000)
	eq(g(d).road, 1000, "1000 s on the road")
	DR.SetOpen(false)
	eq(DR.Selling(), false, "closed")
	d.at = d.at + 3600
	DR.GlowTick()
	d.at = d.at + 3600
	DR.GlowTick()
	eq(g(d).road, 1000, "two closed hours add nothing")
	DR.SetOpen(true)
	w:advance(1) -- (Drive.Net's 5 s clock may make the first tick back here)
	DR.GlowTick()
	eq(g(d).road, 1000, "the first tick back on the road adds nothing for the break")
	d.at = d.at + 10
	DR.GlowTick()
	eq(g(d).road, 1010, "and the next one counts again")
	-- logged off: a /reload or relog keeps only the saved state (the module starts again)
	d.W.Mod("Drive.Glow").reset()
	d.at = d.at + 3600
	DR.GlowTick()
	eq(g(d).road, 1010, "an hour offline changes nothing")
	-- a sleeping PC: one tick three hours later
	d.at = d.at + 3 * 3600
	DR.GlowTick()
	eq(g(d).road, 1010 + G.TICK_CAP, "a 3-hour gap adds TICK_CAP (120 s) at most")
	eq(g(d).bars, 4, "no fade from a sleep")
	T.clean(w)
end)

test("glow clock: SUPERNOVA lasts 1800 road s; a counted ride adds 600 (BALLER 1800), never over 3600; then 6 bars, burnout", function()
	local w, d, DR, G = solo()
	lit(d, 9)
	tip(d)
	eq(g(d).bars, 10, "10 bars")
	eq(g(d).nova, G.NOVA_SECS, "SUPERNOVA for NOVA_SECS (1800)")
	eq(d.ev[#d.ev][1], 4, "tier 4")
	road(d, 1000)
	eq(g(d).nova, 800, "its own clock runs")
	eq(g(d).road, 0, "the fade clock does not")
	tip(d)
	eq(g(d).nova, 1400, "a counted ride adds NOVA_ADD (600)")
	eq(d.ev[#d.ev][1], 4, "DRIVE_GLOW on a ride that keeps the tier")
	eq(d.ev[#d.ev][2], 4, "wasTier == tier")
	eq(d.ev[#d.ev][3], "tip", "why: tip")
	tip(d, d.W.BALLER_TIP)
	eq(g(d).nova, 3200, "a BALLER one adds NOVA_ADD_BALLER (1800)")
	tip(d, d.W.BALLER_TIP)
	eq(g(d).nova, G.NOVA_MAX, "never over NOVA_MAX (3600)")
	eq(g(d).bars, 10, "bars stay 10")
	road(d, G.NOVA_MAX - 100)
	eq(g(d).bars, 10, "still SUPERNOVA 100 s before the end")
	road(d, 100)
	eq(g(d).bars, G.NOVA_BACK, "burned out: NOVA_BACK (6) bars")
	eq(g(d).nova, nil, "no SUPERNOVA clock")
	local e = d.ev[#d.ev]
	eq(e[1], 3, "BLAZING")
	eq(e[2], 4, "from SUPERNOVA")
	eq(e[3], "burnout", "why: burnout")
	eq(g(d).novas, 1, "reached once")
	T.clean(w)
end)

test("glow clock: 7 days parked costs one tier, 15 days two, 6 days none; SUPERNOVA first ends to BLAZING", function()
	local w, d, DR, G = solo()
	eq(G.PARK_SECS, 7 * 86400, "PARK_SECS is 7 days")
	local function parked(bars, days)
		lit(d, bars)
		d.W.Mod("Drive.Glow").reset() -- (logged off)
		d.at = d.at + days * 86400
		DR.GlowTick()
		return g(d).bars
	end
	eq(parked(8, 6), 8, "6 days: none")
	eq(parked(8, 7), 5, "7 days: one tier (BLAZING -> 5)")
	eq(d.ev[#d.ev][3], "parked", "why: parked")
	eq(parked(8, 15), 2, "15 days: two tiers (-> 5 -> 2)")
	eq(parked(10, 7), G.NOVA_BACK, "SUPERNOVA, 7 days: BLAZING (6)")
	eq(parked(2, 30), 0, "LIT, 30 days: off, never below 0")
	eq(g(d).road, 0, "the road clock starts again")
	T.clean(w)
end)

test("glow clock: a clock set back changes nothing", function()
	local w, d, DR, G = solo()
	lit(d, 4)
	road(d, 500)
	d.at = d.at - 5000
	DR.GlowTick()
	eq(g(d).road, 500, "set back: no road time")
	eq(g(d).bars, 4, "no fade, no parked step")
	eq(g(d).seen, d.at, "only seen moves")
	d.at = d.at + 100
	DR.GlowTick()
	eq(g(d).road, 600, "and the clock runs on from there")
	T.clean(w)
end)

test("glow clock: saved and read back after a /reload and a relog", function()
	local w, d = solo()
	lit(d, 7)
	road(d, 1200)
	local d2 = w:reload(d)
	w:advance(2)
	local s = d2.W.Char().glow
	eq(s and s.bars, 7, "/reload: the bars")
	eq(s and s.road, 1200, "/reload: the road clock")
	w:logout(d2)
	local d3 = w:addClient(ANITA, { spot = "Orgrimmar", class = "WARLOCK", saved = w.savedOf[ANITA] })
	w:advance(2)
	local s3 = d3.W.Char().glow
	eq(s3 and s3.bars, 7, "relog: the bars")
	eq(s3 and s3.top, 3, "relog: the top tier")
	T.clean(w)
end)

test("glow clock: Show my GLOW UP off: tier 0, wire 0, the count still runs; on again shows what was earned", function()
	local w, d, DR = solo()
	lit(d, 2)
	d.W.db.glowMine = false
	d.W.Fire("SETTINGS", "glowMine")
	eq(DR.GlowInfo().tier, 0, "GlowInfo tier 0")
	eq(DR.GlowWire(), "0", "the wire says 0")
	eq(d.W.GlowOf(d.W.myKey), 0, "W.GlowOf: 0 for my own key")
	local n = #d.ev
	tip(d)
	eq(g(d).bars, 3, "the count still runs")
	eq(#d.ev, n, "quietly: no DRIVE_GLOW for the ride")
	d.W.db.glowMine = true
	d.W.Fire("SETTINGS", "glowMine")
	eq(DR.GlowInfo().tier, 2, "on again: GLOWING")
	eq(DR.GlowWire(), "3", "the wire: 3 bars")
	eq(d.ev[#d.ev][3], "setting", "DRIVE_GLOW why setting")
	eq(d.ev[#d.ev][1], 2, "with the tier now")
	T.clean(w)
end)

test("glow clock: with the glow off nothing runs on the tick beyond one nil check", function()
	local w, d, DR = solo()
	d.W.Char().glow = nil
	local asked, inTick = 0, false
	local wrap = {}
	for _, name in ipairs({ "Selling", "Role", "IsCaptain", "IsOpen" }) do
		local f = DR[name]
		wrap[name] = f
		DR[name] = function(...) if inTick then asked = asked + 1 end return f(...) end
	end
	for _ = 1, 5 do
		d.at = d.at + 100
		inTick = true
		DR.GlowTick()
		inTick = false
	end
	for name, f in pairs(wrap) do DR[name] = f end
	eq(d.W.Char().glow, nil, "nothing saved")
	eq(asked, 0, "the tick asked nothing (no open check, no role check)")
	eq(#d.ev, 0, "no event")
	T.clean(w)
end)

test("glow clock: Drive.Net's existing 5 s clock drives the road clock (no timer of its own)", function()
	local w, d = solo()
	lit(d, 4)
	for _ = 1, 6 do
		d.at = d.at + 5
		w:advance(5)
	end
	ok(g(d).road >= 20 and g(d).road <= 30, "about 30 s of road time from the existing clock (" .. tostring(g(d).road) .. ")")
	local src = io.open("Wuber/Drive/Glow.lua"):read("*a")
	ok(not src:find("OnUpdate", 1, true), "no OnUpdate in Drive/Glow.lua")
	ok(not src:find("W.Every", 1, true) and not src:find("C_Timer", 1, true) and not src:find("W.After", 1, true), "no timer of its own")
	T.clean(w)
end)
