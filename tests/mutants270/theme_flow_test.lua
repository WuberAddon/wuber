-- Mutant-killing tests for Wuber/Theme/Flow.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r
end

test("m270 theme.flow: num NaN guard, empty text FlowNeed, FlowPlan wrap, FlowShare fit, FlowSpread return", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env

	-- L27: num() rejects nil and NaN (0/0)
	local placesNan, linesNan = Th.FlowPlan({ 0 / 0, 40 }, 100)
	eq(linesNan, 1, "NaN width falls back to 0 without breaking layout")
	eq(placesNan[1].w, 0, "NaN width clamped to 0")

	-- L44: empty fontstring needs 0 width, non-empty needs > 0
	local holder = env.CreateFrame("Frame", nil, env.UIParent)
	local emptyFs = Th.Text(holder, "body", "white", "LEFT", "regular")
	emptyFs:SetText("")
	eq(Th.FlowNeed(emptyFs), 0, "empty fontstring needs 0 width")
	local fullFs = Th.Text(holder, "body", "white", "LEFT", "regular")
	fullFs:SetText("Orgrimmar")
	ok(Th.FlowNeed(fullFs) > 0, "non-empty fontstring needs positive width")

	-- L65: x > 0 wraps only when not first on line
	local places, lines = Th.FlowPlan({ 60, 60 }, 100, { gap = 8 })
	eq(lines, 2, "two 60px parts in 100px wrap to 2 lines")
	eq(places[1].line, 1, "first part stays on line 1")
	eq(places[2].line, 2, "second part wraps to line 2")
	eq(places[2].x, 0, "wrapped part starts at x=0")

	-- L86: FlowShare returns fits=true when sum <= room and fits=false when sum > room
	local wFit, okFit = Th.FlowShare({ 40, 40 }, 100, { gap = 10 })
	eq(okFit, true, "sum 80 <= room 90 fits")
	eq(wFit[1], 45, "extra space shared evenly")
	local wTight, okTight = Th.FlowShare({ 60, 60 }, 100, { gap = 10 })
	eq(okTight, false, "sum 120 > room 90 does not fit")
	ok(wTight[1] <= 45, "tight share trims widths to room")

	-- L128: FlowSpread returns moves table and fits boolean
	local moves, spreadFits = Th.FlowSpread({ 20, 20 }, { 20, 80 }, { lo = 0, hi = 100, gap = 4, edge = 2 })
	eq(type(moves), "table", "FlowSpread returns moves table")
	eq(spreadFits, true, "FlowSpread fits when words fit inside bounds")
	eq(moves[1], 0, "uncolliding left word stays put")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
