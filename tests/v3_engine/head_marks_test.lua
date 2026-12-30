-- tests/v3_engine/head_marks_test.lua: who wears BALLER shades (heard from other players, kept over a /reload) and which driver's GLOW
-- UP the paying rider already knows of are facts of the engine (Drive/Glow.lua). The file that draws them over heads
-- (FX/Nameplates.lua) kept them: with it rebuilt or missing, marks were neither kept nor taken away. And drawing a driver's rise
-- wiped the mark of it from the driver's row.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

-- a rider whose Wuber draws nothing over heads
local function noPlates(w, name)
	local n = 0
	local c = T.rider(w, name, { prepare = function(_, cl)
		cl.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("/", "\\") == "FX\\Nameplates.lua" then
				n = n + 1
				return 'local _, W = ...\nW.Module("FX.Nameplates", { "Theme.Widgets" })\nW.Plates = {}\n'
			end
			return text
		end
	end })
	eq(n, 1, "control: the drawing file is empty")
	return c
end

local function heard(W)
	local got = {}
	W.Listen("BALLER_MARK", function(key, on) got[#got + 1] = tostring(key) .. "=" .. tostring(on) end)
	return got
end

test("v3 engine: BALLER shades heard are kept, run out and come back after a /reload without the drawing", function()
	local w = T.newWorld()
	local c = noPlates(w, TESTCHAR)
	T.settle(w)
	local W = c.W
	local got, key = heard(W), W.Key(BOB)
	eq(W.BallerMarked(BOB), false, "nobody yet")
	eq(W.BallerMark(BOB, "2", W.WallNow() + 500), true, "a paid BALLER ride")
	eq(W.BallerMarked(BOB), true, "marked")
	ok(W.BallerMarkLeft(BOB) > 490, "with the time left")
	eq(W.BallerAny(), true, "somebody is")
	eq(W.BallerAny(key), false, "nobody but him")
	eq(W.db.ballerHeard[key], W.WallNow() + 500, "kept for a /reload, in the same place as before")
	eq(W.BallerMark(T.ANA, "1"), true, "a BALLER ride under way")
	eq(W.db.ballerHeard[W.Key(T.ANA)], nil, "is not kept")
	eq(W.BallerMark(T.ANA, "0"), true, "undone")
	eq(W.BallerMarked(T.ANA), false, "gone")
	eq(table.concat(got, " "), ("%s=true %s=true %s=false"):format(key, W.Key(T.ANA), W.Key(T.ANA)), "each said once")
	W.BallerMark(TESTCHAR, "2")
	eq(W.db.ballerHeard[W.Key(TESTCHAR)], nil, "my own shades are kept elsewhere")
	T.clean(w)
	local c2 = w:reload(c) or c
	w:advance(3)
	W = c2.W
	eq(W.BallerMarked(BOB), true, "still marked after the /reload")
	w.realShift = (w.realShift or 0) + 600
	eq(W.BallerMarked(BOB), false, "and over when the time is up")
	eq(W.BallerMarkLeft(BOB), nil, "no time left")
	eq(W.BallerAny(), false, "nobody any more")
	T.clean(w)
end)

test("v3 engine: asking for shades changes nothing: only the engine's own clock drops what has run out", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = c.W
	W.BallerMark(BOB, "2", W.WallNow() + 100)
	w.realShift = (w.realShift or 0) + 200
	eq(W.BallerMarked(BOB), false, "run out")
	w.realShift = w.realShift - 200
	eq(W.BallerMarked(BOB), true, "asking did not drop it")
	T.clean(w)
end)

-- a driver heard with this many bars (beacon field 30)
local function hear(c, name, bars)
	local W = c.W
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", W.Faction(), W.GLOW.VER, "", "0", "0", "", "1" }
	for i = 17, 29 do f[i] = "" end
	f[30] = bars
	W.Mod("Net.Beacons").heardBeacon(name, name, W.Key(name), f, "2", "CHANNEL", false)
	W.DriversChanged()
	return W.drivers[W.Key(name)]
end

test("v3 engine: the GLOW UP a rider has just paid for is known without the drawing, until the beacon says it or 20 s pass", function()
	local w = T.newWorld()
	local c = noPlates(w, TESTCHAR)
	T.settle(w)
	w:addBot("Glowbot")
	local W, key = c.W, nil
	key = W.Key("Glowbot")
	local paid = { id = "g1", driver = "Glowbot", driverKey = key, glow = { tier = 2, up = true } }
	W.Fire("RIDE_GLOW", paid)
	eq(W.GlowSeen(key), 0, "a driver nobody heard of: nothing")
	ok(hear(c, "Glowbot", "1"), "control: heard")
	eq(W.GlowSeen(key), 1, "LIT, as its beacon says")
	W.Fire("RIDE_GLOW", { id = "g0", driver = "Glowbot", driverKey = key, glow = { tier = 2, up = false } })
	eq(W.GlowSeen(key), 1, "a tip that lifts nothing: nothing")
	W.Fire("RIDE_GLOW", paid)
	eq(W.GlowSeen(key), 2, "GLOWING at once")
	eq((W.GlowOf(key)), 1, "the beacon's own answer stays what it was")
	w:advance(21)
	eq(W.GlowSeen(key), 1, "not for long")
	W.Fire("RIDE_GLOW", paid)
	hear(c, "Glowbot", "3")
	w:advance(3)
	hear(c, "Glowbot", "1")
	w:advance(3)
	eq(W.GlowSeen(key), 1, "the beacon said it: it is over, also when the glow goes down again")
	T.clean(w)
end)

test("v3 engine: drawing a driver's rise plays it once and leaves the driver's row alone", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	w:addBot("Glowbot")
	c:showPlate("Glowbot", { force = true })
	local W, P = c.W, c.W.Plates
	local GL, key = P.GLOW, W.Key("Glowbot")
	local bursts, old = 0, GL.burst
	GL.burst = function(...) bursts = bursts + 1 return old(...) end
	hear(c, "Glowbot", "0")
	local d = hear(c, "Glowbot", "1")
	local rose = d.glowRoseAt
	ok(rose, "control: the engine noted the rise")
	w:advance(1)
	P.GlowSweep()
	eq(P.GlowCount(), 1, "control: the stars are over the head")
	eq(bursts, 1, "the rise is played")
	eq(d.glowRoseAt, rose, "and the row says what it said")
	P.GlowReleaseAll()
	P.GlowSweep()
	eq(P.GlowCount() .. " " .. bursts, "1 1", "the head seen anew: not played again")
	hear(c, "Glowbot", "3")
	P.GlowSweep()
	eq(bursts, 2, "the next rise is")
	P.GlowReleaseAll()
	P.GlowSweep()
	eq(bursts, 2, "once")
	GL.burst = old
	T.clean(w)
end)

test("v3 engine: before the first driver is heard nobody has looked who is lit, and the answer is a plain no", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR, { prepare = function(_, cl)
		cl.rewrite = function(addon, file, text)
			if addon == "Wuber" and file:gsub("/", "\\") == "FX\\Nameplates.lua" then
				return text .. "\nW.testGlowAtLoad = { W.Plates.GLOW.dirty, W.Plates.GLOW.lit }\n"
			end
			return text
		end
	end })
	local at = c.W.testGlowAtLoad
	eq(type(at), "table", "control: read right after the file ran")
	eq(at[1], true, "nobody looked yet")
	eq(at[2], false, "nobody is lit")
	eq(c.W.Plates.GLOW.anyLit(), false, "and nobody is found")
	T.clean(w)
end)

test("v3 engine: what the drawing asks about a GLOW UP is there without it: is one waiting for its beacon, and when did a driver rise", function()
	local w = T.newWorld()
	local c = noPlates(w, TESTCHAR)
	T.settle(w)
	w:addBot("Glowbot")
	local W, key = c.W, c.W.Key("Glowbot")
	eq(W.GlowRose(nil), nil, "nobody")
	eq(W.GlowRose(key), nil, "a driver nobody heard of")
	hear(c, "Glowbot", "0")
	eq(W.GlowRose(key), nil, "the first beacon is no rise")
	hear(c, "Glowbot", "1")
	local rose = W.GlowRose(key)
	eq(rose, W.Now(), "LIT: a rise, now")
	w:advance(2)
	hear(c, "Glowbot", "1")
	eq(W.GlowRose(key), rose, "the same tier again: no other rise")
	eq(W.GlowAhead(), false, "nothing was paid for")
	W.Fire("RIDE_GLOW", { id = "g1", driver = "Glowbot", driverKey = key, glow = { tier = 2, up = true } })
	eq(W.GlowAhead(), true, "paid for, and the beacon does not say it yet")
	hear(c, "Glowbot", "3")
	w:advance(3)
	eq(W.GlowAhead(), false, "it does now")
	eq(W.BALLER_OLD_SECS, 600, "how long an old sender's shades count is the engine's too")
	T.clean(w)
end)

-- (new in 3.0) Until 2.9 the forecast was lost when the tip fell into a fight, and the head stayed at the old tier until the beacon came
test("v3 engine: a GLOW UP paid for in a fight is over the driver's head once the fight ends, with one burst", function()
	local w = T.newWorld()
	local c = T.rider(w, TESTCHAR)
	T.settle(w)
	w:addBot("Glowbot")
	c:showPlate("Glowbot", { force = true })
	local W, P, key = c.W, c.W.Plates, c.W.Key("Glowbot")
	local GL = P.GLOW
	local bursts, old = 0, GL.burst
	GL.burst = function(...) bursts = bursts + 1 return old(...) end
	hear(c, "Glowbot", "1")
	w:advance(3)
	local before = bursts
	w:enterCombat(c)
	W.Fire("RIDE_GLOW", { id = "g1", driver = "Glowbot", driverKey = key, glow = { tier = 3, up = true } })
	w:advance(1)
	eq(bursts, before, "in the fight nothing moves")
	w:leaveCombat(c)
	w:advance(3)
	local h
	for i = 1, 40 do h = h or P.GlowHolder("nameplate" .. i) end
	ok(h, "control: the stars are over the head")
	eq(h and h.tier, 3, "at the tier that was paid for")
	eq(bursts, before + 1, "with the burst that a rise has")
	hear(c, "Glowbot", tostring(W.GLOW.TIERS[3]))
	w:advance(3)
	eq((W.GlowOf(key)), 3, "control: the beacon says it now")
	eq(bursts, before + 1, "and the burst is not played again for it")
	GL.burst = old
	T.clean(w)
end)

test("v3 engine: FX/Nameplates.lua saves nothing and holds no marks of its own", function()
	local _, root = T.H.tocFiles("Wuber")
	local f = assert(io.open(root .. "/FX/Nameplates.lua", "rb"))
	local text = f:read("*a"):gsub("%-%-[^\n]*", "")
	f:close()
	for _, name in ipairs({ "ballerHeard", "ballerActive", "glowRoseAt", "function W.BallerMark", "forecast", "Drive.Glow" }) do
		ok(not text:find(name, 1, true), "FX/Nameplates.lua names " .. name)
	end
end)
