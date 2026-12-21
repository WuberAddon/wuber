-- 2.9.0 GLOW UP, the clocks (Drive/Glow.lua): bars never fade below SUPERNOVA; SUPERNOVA's own clock runs on road time only.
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

test("glow clock: bars at 1, 3 and 6 stay after 50 hours on the road and after 30 days parked; no fade, no event", function()
	local w, d, DR, G = solo()
	eq(G.FADE_SECS, nil, "no FADE_SECS any more")
	eq(G.PARK_SECS, nil, "no PARK_SECS any more")
	for _, bars in ipairs({ 1, 3, 6 }) do
		lit(d, bars)
		d.ev = {}
		road(d, 50 * 3600, 100)
		eq(g(d).bars, bars, bars .. " bars after 50 hours of road ticks")
		eq(d.W.GlowTier(g(d).bars), d.W.GlowTier(bars), "the same tier")
		d.W.Mod("Drive.Glow").reset() -- (logged off)
		d.at = d.at + 30 * 86400
		DR.GlowTick()
		DR.GlowTick()
		eq(g(d).bars, bars, bars .. " bars after 30 days parked")
		eq(#d.ev, 0, "no DRIVE_GLOW for any of it")
		eq(g(d).nova, nil, "no SUPERNOVA clock below SUPERNOVA")
	end
	T.clean(w)
end)

test("glow clock: a counted ride adds one bar and nothing else", function()
	local w, d, DR, G = solo()
	lit(d, 4)
	road(d, 3000)
	tip(d)
	eq(g(d).bars, 5, "a counted ride: one more bar")
	road(d, 3000)
	eq(g(d).bars, 5, "3000 s after it: still 5")
	T.clean(w)
end)

test("glow clock: SUPERNOVA counts road time only: closed, logged off or asleep adds nothing; one tick adds 120 s at most", function()
	local w, d, DR, G = solo()
	lit(d, 10)
	eq(g(d).nova, G.NOVA_SECS, "SUPERNOVA starts at NOVA_SECS (3600)")
	road(d, 1000)
	eq(g(d).nova, G.NOVA_SECS - 1000, "1000 s on the road")
	DR.SetOpen(false)
	eq(DR.Selling(), false, "closed")
	d.at = d.at + 3600
	DR.GlowTick()
	d.at = d.at + 3600
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 1000, "two closed hours cost nothing")
	DR.SetOpen(true)
	w:advance(1) -- (Drive.Net's 5 s clock may make the first tick back here)
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 1000, "the first tick back on the road adds nothing for the break")
	d.at = d.at + 10
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 1010, "and the next one counts again")
	-- logged off: a /reload or relog keeps only the saved state (the module starts again)
	d.W.Mod("Drive.Glow").reset()
	d.at = d.at + 3600
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 1010, "an hour offline changes nothing")
	-- a sleeping PC: one tick three hours later
	d.at = d.at + 3 * 3600
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 1010 - G.TICK_CAP, "a 3-hour gap costs TICK_CAP (120 s) at most")
	eq(g(d).bars, 10, "still SUPERNOVA")
	T.clean(w)
end)

test("glow clock: SUPERNOVA lasts 3600 road s; a counted ride adds 600 (BALLER 1800), never over 7200; then 6 bars, burnout, and it builds again", function()
	local w, d, DR, G = solo()
	eq(G.NOVA_SECS, 3600, "NOVA_SECS")
	eq(G.NOVA_MAX, 7200, "NOVA_MAX")
	eq(G.NOVA_ADD, 600, "NOVA_ADD")
	eq(G.NOVA_ADD_BALLER, 1800, "NOVA_ADD_BALLER")
	eq(G.NOVA_BACK, 6, "NOVA_BACK")
	lit(d, 9)
	tip(d)
	eq(g(d).bars, 10, "10 bars")
	eq(g(d).nova, G.NOVA_SECS, "SUPERNOVA for NOVA_SECS (3600)")
	eq(d.ev[#d.ev][1], 4, "tier 4")
	road(d, 1000)
	eq(g(d).nova, 2600, "its own clock runs")
	tip(d)
	eq(g(d).nova, 3200, "a counted ride adds NOVA_ADD (600)")
	eq(d.ev[#d.ev][1], 4, "DRIVE_GLOW on a ride that keeps the tier")
	eq(d.ev[#d.ev][2], 4, "wasTier == tier")
	eq(d.ev[#d.ev][3], "tip", "why: tip")
	tip(d, d.W.BALLER_TIP)
	eq(g(d).nova, 5000, "a BALLER one adds NOVA_ADD_BALLER (1800)")
	tip(d, d.W.BALLER_TIP)
	eq(g(d).nova, 6800, "and another")
	tip(d, d.W.BALLER_TIP)
	eq(g(d).nova, G.NOVA_MAX, "never over NOVA_MAX (7200)")
	eq(g(d).bars, 10, "bars stay 10")
	road(d, G.NOVA_MAX - 100)
	eq(g(d).bars, 10, "still SUPERNOVA 100 s before the end")
	eq(DR.GlowInfo().left, 100, "GlowInfo.left: 100 s")
	road(d, 100)
	eq(g(d).bars, G.NOVA_BACK, "burned out: NOVA_BACK (6) bars")
	eq(g(d).nova, nil, "no SUPERNOVA clock")
	local e = d.ev[#d.ev]
	eq(e[1], 3, "BLAZING")
	eq(e[2], 4, "from SUPERNOVA")
	eq(e[3], "burnout", "why: burnout")
	eq(g(d).novas, 1, "reached once")
	eq(DR.GlowInfo().tier, 3, "GlowInfo: BLAZING")
	-- it builds again: four counted rides, SUPERNOVA once more
	for _ = 1, 3 do tip(d) end
	eq(g(d).bars, 9, "9 bars")
	eq(g(d).nova, nil, "not yet")
	tip(d)
	eq(g(d).bars, 10, "10 again")
	eq(g(d).nova, G.NOVA_SECS, "SUPERNOVA again for NOVA_SECS")
	eq(g(d).novas, 2, "reached twice")
	T.clean(w)
end)

test("glow clock: SUPERNOVA waits while parked (30 days); GlowInfo.left is set only at SUPERNOVA", function()
	local w, d, DR, G = solo()
	lit(d, 10)
	road(d, 500)
	d.W.Mod("Drive.Glow").reset()
	d.at = d.at + 30 * 86400
	DR.GlowTick()
	DR.GlowTick()
	eq(g(d).bars, 10, "still 10")
	eq(g(d).nova, G.NOVA_SECS - 500, "the clock did not run parked")
	eq(DR.GlowInfo().left, G.NOVA_SECS - 500, "left at SUPERNOVA")
	for _, bars in ipairs({ 1, 3, 6 }) do
		lit(d, bars)
		eq(DR.GlowInfo().left, nil, "no left at " .. bars .. " bars")
	end
	T.clean(w)
end)

test("glow clock: a clock set back changes nothing", function()
	local w, d, DR, G = solo()
	lit(d, 10)
	road(d, 500)
	d.at = d.at - 5000
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 500, "set back: no road time")
	eq(g(d).bars, 10, "no burnout")
	eq(g(d).seen, d.at, "only seen moves")
	d.at = d.at + 100
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 600, "and the clock runs on from there")
	T.clean(w)
end)

test("glow clock: saved and read back after a /reload and a relog", function()
	local w, d = solo()
	lit(d, 10)
	road(d, 1200)
	local d2 = w:reload(d)
	w:advance(2)
	local s = d2.W.Char().glow
	eq(s and s.bars, 10, "/reload: the bars")
	eq(s and s.nova, d.W.GLOW.NOVA_SECS - 1200, "/reload: the SUPERNOVA clock")
	w:logout(d2)
	local d3 = w:addClient(ANITA, { spot = "Orgrimmar", class = "WARLOCK", saved = w.savedOf[ANITA] })
	w:advance(2)
	local s3 = d3.W.Char().glow
	eq(s3 and s3.bars, 10, "relog: the bars")
	eq(s3 and s3.top, 4, "relog: the top tier")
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
	lit(d, 10)
	for _ = 1, 6 do
		d.at = d.at + 5
		w:advance(5)
	end
	local used = d.W.GLOW.NOVA_SECS - g(d).nova
	ok(used >= 20 and used <= 30, "about 30 s of road time from the existing clock (" .. tostring(used) .. ")")
	local src = io.open("Wuber/Drive/Glow.lua"):read("*a")
	ok(not src:find("OnUpdate", 1, true), "no OnUpdate in Drive/Glow.lua")
	ok(not src:find("W.Every", 1, true) and not src:find("C_Timer", 1, true) and not src:find("W.After", 1, true), "no timer of its own")
	T.clean(w)
end)

test("glow clock: closed or raid mode hides tier/info/wire/GlowOf and keeps saved state; reopen restores quietly and pauses SUPERNOVA between ticks", function()
	local w, d, DR, G = solo()
	lit(d, 10)
	-- seed roadWas after reset so DR.SetOpen transitions emit state events as after login
	d.W.Fire("DRIVE")
	d.at = d.at + 10
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 10, "10 s burned while open")
	d.ev = {}
	-- close: immediate hide everywhere, saved state untouched
	ok(DR.SetOpen(false), "closed")
	eq(DR.Selling(), false, "not selling")
	local t, b = DR.GlowTierNow()
	eq(t, 0, "closed: GlowTierNow tier 0")
	eq(b, 0, "closed: GlowTierNow bars 0")
	local info = DR.GlowInfo()
	eq(info.tier, 0, "closed: GlowInfo tier 0")
	eq(info.bars, 0, "closed: GlowInfo bars 0")
	eq(info.nova, nil, "closed: GlowInfo nova nil")
	eq(info.left, nil, "closed: GlowInfo left nil")
	eq(DR.GlowWire(), nil, "closed: GlowWire nil")
	eq((d.W.GlowOf(d.W.myKey)), 0, "closed: W.GlowOf(myKey) 0")
	eq(DR.GlowProgress(DR.GlowInfo()), nil, "closed: GlowProgress nil")
	eq(d.ev[#d.ev] and d.ev[#d.ev][1], 0, "closed: DRIVE_GLOW tier 0")
	eq(d.ev[#d.ev] and d.ev[#d.ev][2], 4, "closed: from tier 4")
	eq(d.ev[#d.ev] and d.ev[#d.ev][3], "state", "closed: why state")
	eq(DR.GlowBellLine(0, 4, "state"), nil, "state never prints a bell line")
	eq(g(d).bars, 10, "saved bars untouched")
	eq(g(d).nova, G.NOVA_SECS - 10, "saved nova untouched")
	eq(g(d).top, 4, "saved top untouched")
	eq(g(d).novas, 0, "saved novas untouched")
	-- toggling Show my GLOW UP while closed must still report 0
	local evN = #d.ev
	d.W.db.glowMine = false
	d.W.Fire("SETTINGS", "glowMine")
	d.W.db.glowMine = true
	d.W.Fire("SETTINGS", "glowMine")
	eq(#d.ev > evN and d.ev[#d.ev][1] or 0, 0, "setting toggled on while closed stays tier 0")
	-- advance clock without calling GlowTick while closed, then reopen before next tick
	d.at = d.at + 60
	d.ev = {}
	ok(DR.SetOpen(true), "reopened")
	t, b = DR.GlowTierNow()
	eq(t, 4, "reopened: tier 4 immediately")
	eq(b, 10, "reopened: 10 bars immediately")
	info = DR.GlowInfo()
	eq(info.nova, true, "reopened: nova true")
	eq(info.left, G.NOVA_SECS - 10, "reopened: left unchanged")
	eq(DR.GlowWire(), "X", "reopened: GlowWire X")
	eq((d.W.GlowOf(d.W.myKey)), 4, "reopened: W.GlowOf(myKey) 4")
	eq(d.ev[#d.ev] and d.ev[#d.ev][1], 4, "reopened: DRIVE_GLOW tier 4")
	eq(d.ev[#d.ev] and d.ev[#d.ev][2], 0, "reopened: from 0")
	eq(d.ev[#d.ev] and d.ev[#d.ev][3], "state", "reopened: why state (not tip)")
	-- first tick back must not charge the 60 closed seconds
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 10, "closed time between ticks was not charged")
	d.at = d.at + 10
	DR.GlowTick()
	eq(g(d).nova, G.NOVA_SECS - 20, "SUPERNOVA timer resumes on road")
	-- raid mode also hides glow while preserving saved state
	ok(DR.SetMode("raid"), "raid mode")
	eq(DR.GlowTierNow(), 0, "raid mode: GlowTierNow 0")
	eq(DR.GlowInfo().tier, 0, "raid mode: GlowInfo tier 0")
	eq(DR.GlowWire(), nil, "raid mode: GlowWire nil")
	eq((d.W.GlowOf(d.W.myKey)), 0, "raid mode: W.GlowOf(myKey) 0")
	eq(g(d).bars, 10, "raid mode: saved bars untouched")
	eq(g(d).nova, G.NOVA_SECS - 20, "raid mode: saved nova untouched")
	ok(DR.SetMode("sell"), "back to sell mode")
	ok(DR.SetOpen(true), "open again")
	eq(DR.GlowTierNow(), 4, "back open: tier 4")
	T.clean(w)
end)
