-- Mutant-killing tests for Wuber/Theme/Anim.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r
end

test("m270 theme.anim: SpinSet fxOff & period clamp, Tween same-value immediate apply, Glide easing curves", function()
	local w, r = world()
	local Th = r.W.Theme
	local A = Th.Animate

	-- L546: SpinSet:Still respects fxOff and T.FxLevel() == "off"
	r.W.db.reduceMotion = false
	r.W.db.fx = "full"
	local sFx = A.SpinSet(2, true, { fxOff = true })
	local sNoFx = A.SpinSet(2, true, { fxOff = false })
	eq(sFx:Still(), false, "fxOff SpinSet turns when fx is full")
	r.W.db.fx = "off"
	eq(sFx:Still(), true, "fxOff SpinSet stands still when fx is off")
	eq(sNoFx:Still(), false, "non-fxOff SpinSet ignores fx=off")
	r.W.db.fx = "full"

	-- L597: period <= 0 clamped to 1
	local sZero = A.SpinSet(0)
	local sNeg = A.SpinSet(-3)
	eq(sZero.period, 1, "zero period clamped to 1")
	eq(sNeg.period, 1, "negative period clamped to 1")
	eq(sFx.period, 2, "positive period kept")

	-- L643: T.Tween with from == to applies immediately
	local applied = nil
	local obj = {}
	Th.Tween(obj, 7, 7, function(_, v) applied = v end)
	eq(applied, 7, "Tween with from==to calls apply synchronously")

	-- L702 & L703: T.Glide easing IN vs NONE vs OUT
	local inVal, noneVal, outVal
	local o1, o2, o3 = {}, {}, {}
	Th.Glide(o1, 1.0, function(_, k) inVal = k end, nil, "IN")
	Th.Glide(o2, 1.0, function(_, k) noneVal = k end, nil, "NONE")
	Th.Glide(o3, 1.0, function(_, k) outVal = k end, nil, "OUT")
	w:advance(0.5)
	ok(inVal and math.abs(inVal - 0.125) < 0.02, "IN ease at 0.5 is ~0.125, got " .. tostring(inVal))
	ok(noneVal and math.abs(noneVal - 0.5) < 0.02, "NONE ease at 0.5 is ~0.5, got " .. tostring(noneVal))
	ok(outVal and math.abs(outVal - 0.875) < 0.02, "OUT ease at 0.5 is ~0.875, got " .. tostring(outVal))
	Th.GlideStop(o1, true)
	Th.GlideStop(o2, true)
	Th.GlideStop(o3, true)

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
