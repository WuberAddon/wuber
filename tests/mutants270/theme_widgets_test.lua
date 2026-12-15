-- Mutant-killing tests for Wuber/Theme/Widgets.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r
end

test("m270 theme.widgets: Slider clamp & fraction, FxLevel ReduceMotion/off/light/full", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env

	-- L961 & L966: Slider clamps below lo / above hi and positions knob by (v - lo) / (hi - lo)
	local holder = env.CreateFrame("Frame", nil, env.UIParent)
	holder:SetSize(240, 40)
	local sl = Th.Slider(holder, 200, { min = 10, max = 50, step = 5 })
	sl:SetValue(0)
	eq(sl.value, 10, "value below lo clamped to lo")
	local _, _, _, xLo = sl.knob:GetPoint(1)
	sl:SetValue(99)
	eq(sl.value, 50, "value above hi clamped to hi")
	local _, _, _, xHi = sl.knob:GetPoint(1)
	ok(tonumber(xHi) > tonumber(xLo) + 50, "knob moves right from lo to hi")
	sl:SetValue(30)
	eq(sl.value, 30, "mid value kept")
	local _, _, _, xMid = sl.knob:GetPoint(1)
	ok(tonumber(xMid) > tonumber(xLo) and tonumber(xMid) < tonumber(xHi), "knob at mid lies between lo and hi")

	-- L1208, L1210, L1211: T.FxLevel()
	r.W.db.reduceMotion = false
	r.W.db.fx = nil
	eq(Th.FxLevel(), "full", "default FxLevel is full")
	r.W.db.fx = "light"
	eq(Th.FxLevel(), "light", "fx=light returns light")
	r.W.db.fx = "off"
	eq(Th.FxLevel(), "off", "fx=off returns off")
	r.W.db.fx = "full"
	r.W.db.reduceMotion = true
	eq(Th.FxLevel(), "off", "ReduceMotion forces FxLevel to off")
	r.W.db.reduceMotion = false

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
