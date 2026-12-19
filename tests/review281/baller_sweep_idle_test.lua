-- Review of 2.8.1, note 1: the BALLER shades sweep (Wuber/FX/Nameplates.lua, P.BallerSweep) runs every 2 s and on
-- several events. With nobody marked BALLER it must not walk the 40 nameplates (no unit or nameplate calls at all);
-- with someone marked it still places the shades on their plate.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

-- counts the game calls a sweep makes on the driver's client (the plate lookup and the unit reads)
local function counting(driver)
	local env = driver.env
	local n = { plate = 0, unit = 0 }
	local NP = env.C_NamePlate
	local getPlate = NP and NP.GetNamePlateForUnit
	if NP and getPlate then NP.GetNamePlateForUnit = function(...) n.plate = n.plate + 1 return getPlate(...) end end
	local W = driver.W
	local un, isP = W.UnitName, env.UnitIsPlayer
	W.UnitName = function(...) n.unit = n.unit + 1 return un(...) end -- stub: counts the calls, then answers as the real one does
	if isP then env.UnitIsPlayer = function(...) n.unit = n.unit + 1 return isP(...) end end
	local function undo()
		if NP and getPlate then NP.GetNamePlateForUnit = getPlate end
		W.UnitName = un
		if isP then env.UnitIsPlayer = isP end
	end
	return n, undo
end

test("review281 baller sweep: nobody BALLER -> a sweep makes no nameplate or unit calls", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.rider(w, TESTCHAR)
	T.settle(w)
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)
	local DW, DP = driver.W, driver.W.Plates
	eq(DW.BallerMarked(TESTCHAR), false, "nobody is marked")
	local n, undo = counting(driver)
	DP.BallerSweep()
	DP.BallerSweep()
	undo()
	eq(n.plate, 0, "no nameplate looked up with nobody BALLER")
	eq(n.unit, 0, "no unit read with nobody BALLER")
	eq(DP.BallerCount(), 0, "no shades held")
	T.clean(w)
end)

test("review281 baller sweep: someone BALLER -> the sweep still places the shades on their plate", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.rider(w, TESTCHAR)
	T.settle(w)
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)
	local DW, DP = driver.W, driver.W.Plates
	local n, undo = counting(driver)
	DW.BallerMark(TESTCHAR, "1")
	DP.BallerSweep()
	undo()
	ok(DW.BallerMarked(TESTCHAR), "the rider is marked")
	ok(n.plate > 0 and n.unit > 0, "the sweep looks at the plates while someone is marked")
	eq(DP.BallerCount(), 1, "one pair of shades placed")
	local shown
	for _, f in ipairs(driver:onPlate(TESTCHAR)) do
		if f.art and f.sparkle and f:IsShown() then shown = f end
	end
	ok(shown ~= nil, "the shades show on the rider's plate")
	-- the mark ends: the held shades go at the next sweep, and the sweep after that walks nothing
	DW.BallerMark(TESTCHAR, "0")
	DP.BallerSweep()
	eq(DP.BallerCount(), 0, "shades dropped once nobody is marked")
	local n2, undo2 = counting(driver)
	DP.BallerSweep()
	undo2()
	eq(n2.plate + n2.unit, 0, "no calls after the last mark went")
	local DWm = DW
	if w.missingFiles then w.missingFiles[DWm.BALLER_SHADES_TEX] = nil end
	T.clean(w)
end)

test("review281 baller sweep: a mark that runs out drops shades still held (expiry, not BallerMark 0)", function()
	local w = T.newWorld()
	local driver = T.driver(w, BOB, { dest = "Undercity", price = 5000 })
	T.rider(w, TESTCHAR)
	T.settle(w)
	driver:showPlate(TESTCHAR, { force = true })
	w:advance(0.5)
	local DW, DP = driver.W, driver.W.Plates
	DW.BallerMark(TESTCHAR, "2")
	DP.BallerSweep()
	eq(DP.BallerCount(), 1, "shades placed")
	w:advance((DW.BALLER_SHADES_SECS or 600) + 5)
	DP.BallerSweep()
	eq(DP.BallerCount(), 0, "the expired mark's shades are dropped")
	eq(DW.BallerMarked(TESTCHAR), false, "the mark is gone")
	if w.missingFiles then w.missingFiles[DW.BALLER_SHADES_TEX] = nil end
	T.clean(w)
end)
