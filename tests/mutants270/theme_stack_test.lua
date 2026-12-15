-- Mutant-killing tests for Wuber/Theme/Stack.lua (Wuber 2.7.0, L2).
-- Loaded automatically by tests/run.lua with helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768 })
	T.settle(w)
	return w, r
end

test("m270 theme.stack: TextHeight guards non-table, wrapped fallback, paraN >=, LineExtra, and Stack x offset", function()
	local w, r = world()
	local Th, env = r.W.Theme, r.env

	-- L32: non-table returns 0, valid table returns > 0
	eq(Th.TextHeight(nil), 0, "nil fontstring returns 0")
	eq(Th.TextHeight("nope"), 0, "string returns 0")

	local holder = env.CreateFrame("Frame", nil, env.UIParent)
	holder:SetSize(200, 300)
	local fs = Th.Text(holder, "body", "white", "LEFT", "regular")
	fs:SetText("Hello")
	local oneH = Th.TextHeight(fs, 1)
	ok(oneH > 0, "valid fontstring has positive 1-line height")

	-- L38: wuberWrapped with wuberLines = nil defaults to 2 lines
	local wrapped = { wuberBase = "body", wuberWrapped = true, wuberLines = nil, GetNumLines = function() return 1 end }
	local twoH = Th.TextHeight(wrapped)
	ok(twoH > oneH, "wuberWrapped without wuberLines uses at least 2 lines")
	eq(twoH, Th.TextHeight(fs, 2), "wuberWrapped defaults to 2 lines")

	-- L43: paraH with paraN and lines >= paraN adds (lines - paraN) * lineStep
	local para = { wuberBase = "body", paraLines = 2, paraH = 40 }
	eq(Th.TextHeight(para, 2), 40, "lines == paraN returns paraH")
	local step = Th.DrawnSize("body") + Th.Spacing("body")
	eq(Th.TextHeight(para, 3), 40 + step, "lines > paraN adds lineStep to paraH")

	-- L52: LineExtra returns exact non-negative extra height
	eq(Th.LineExtra(fs), 0, "single line has 0 LineExtra")
	eq(Th.LineExtra(wrapped), twoH - oneH, "wrapped label has positive LineExtra")

	-- L99: Stack uses self.x when item.x is omitted, and item.x when given
	local box1 = env.CreateFrame("Frame", nil, holder)
	box1:SetSize(100, 20)
	local box2 = env.CreateFrame("Frame", nil, holder)
	box2:SetSize(100, 20)
	local st = Th.Stack(holder, { top = 5, x = 14 })
	st:Add(box1)
	st:Add(box2, { x = 28 })
	st:Layout()
	local _, _, _, x1 = box1:GetPoint(1)
	local _, _, _, x2 = box2:GetPoint(1)
	eq(tonumber(x1), 14, "item without x inherits stack x")
	eq(tonumber(x2), 28, "item with explicit x overrides stack x")

	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)
