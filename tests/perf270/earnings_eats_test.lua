-- Proof tests for 2.7.0 performance fixes in UI.Driver.Earnings, UI.Eats.Console, and UI.Eats.Tracker.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

local function openEarnings()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Undercity" })
	w:advance(15)
	local W = a.W
	W.UI.WindowWide(false)
	T.openDrive(a)
	W.UI.ShowDrive("earnings")
	return w, a, W, W.UI.drive.screens.earnings
end

test("perf270 earnings: sliceLift/sliceTopPad never walk 168 heatmap cells and skip nil GetTop", function()
	local w, _, W, e = openEarnings()
	ok(e and e.heat and e.heat.cells and #e.heat.cells == 168, "earnings heatmap built with 168 cells")

	local cellCalls = 0
	local cell = e.heat.cells[1]
	local origGetRegions = cell.GetRegions
	local origGetChildren = cell.GetChildren
	cell.GetRegions = function(self, ...)
		cellCalls = cellCalls + 1
		return origGetRegions(self, ...)
	end
	cell.GetChildren = function(self, ...)
		cellCalls = cellCalls + 1
		return origGetChildren(self, ...)
	end

	-- Force a stamp change so applyStrip recomputes sliceLift / sliceTopPad.
	e.range = "week"
	e.update()
	eq(cellCalls, 0, "applyStrip must not walk heatmap cells via GetRegions/GetChildren")

	-- When content:GetTop() is nil, applyStrip defers once instead of walking.
	local origGetTop = e.content.GetTop
	e.content.GetTop = function() return nil end
	local textCalls = 0
	local origPerGetTop = e.per.GetTop
	e.per.GetTop = function(self, ...)
		textCalls = textCalls + 1
		return origPerGetTop(self, ...)
	end
	e.range = "month"
	e.update()
	eq(textCalls, 0, "applyStrip skips text edge queries when content:GetTop() is nil")
	e.content.GetTop = origGetTop
	e.per.GetTop = origPerGetTop
	w:advance(0.1)
end)

test("perf270 earnings: no 5 Hz cueTick OnUpdate; scroll updates cue immediately", function()
	local w, _, W, e = openEarnings()
	local hasTick = e.cueTick and e.cueTick:GetScript("OnUpdate") ~= nil
	ok(not hasTick, "cueTick has no 5 Hz OnUpdate polling script")

	-- Narrow Earnings with content taller than view shows the cue at top and hides it at bottom.
	local sc = e.scroll
	if (e.strip or 0) > 0 and (sc.max or 0) > 1 then
		sc:ScrollTo(0, true)
		ok(e.cue:IsVisible(), "cue shows at top of narrow Earnings")
		sc:ScrollTo(sc.max, true)
		ok(not e.cue:IsVisible(), "cue hides at bottom of narrow Earnings without OnUpdate polling")
	end
	w:advance(0.1)
end)

test("perf270 eats: hidden Mage console skips redraws until OnShow", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	T.settle(w)
	local W = m.W
	local holder = m.env.CreateFrame("Frame", nil, m.env.UIParent)
	holder:SetSize(360, 400)
	holder:Show()
	local con = W.Eats.Console(holder, 340)
	ok(con and con:IsVisible(), "console starts visible after Eats.Console")

	local redraws = 0
	local origSetHeight = con.SetHeight
	con.SetHeight = function(self, ...)
		redraws = redraws + 1
		return origSetHeight(self, ...)
	end

	holder:Hide()
	ok(not con:IsVisible(), "console is hidden when holder hides")
	for _ = 1, 5 do
		W.Fire("EATS")
		W.Fire("SETTINGS")
	end
	eq(redraws, 0, "hidden console skips redraws on EATS/SETTINGS events")

	holder:Show()
	ok(redraws >= 1, "showing hidden dirty console redraws on OnShow")
end)

test("perf270 eats: hidden Tracker skips redraws until OnShow", function()
	local w = T.newWorld()
	local m = E.mage(w, T.ANA)
	local b = T.rider(w, T.BEA, { class = "WARRIOR" })
	T.settle(w)
	-- Sign up Mage and place an accepted order so TrackerDraw/DrawTrack have active work.
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(2)

	-- Stub MyOrder / ActiveOrder on buyer/mage to exercise TrackerDraw & DrawTrack directly.
	local order = { id = "o1", state = "accepted", mage = T.ANA, mageName = "Ana", buyerName = "Bea", rows = {} }
	local bEats = b.W.Eats
	bEats.MyOrder = function() return order end
	bEats.PinView = function() return { state = "none" } end
	bEats.TrackLine = function() return "On the way" end
	bEats.EstimateText = function() return "About 1 min" end
	bEats.TrackJoke = function() return nil, nil end

	local holder = b.env.CreateFrame("Frame", nil, b.env.UIParent)
	holder:SetSize(320, 300)
	holder:Show()
	local y1 = bEats.TrackerDraw(holder, 300, 0)
	ok(y1 > 0 and holder.wuberEatsTracker, "TrackerDraw builds and sizes tracker when visible")

	local tr = holder.wuberEatsTracker
	local trDraws = 0
	local origSetHeight = tr.frame.SetHeight
	tr.frame.SetHeight = function(self, ...)
		trDraws = trDraws + 1
		return origSetHeight(self, ...)
	end

	holder:Hide()
	local y2 = bEats.TrackerDraw(holder, 300, 0)
	eq(trDraws, 0, "TrackerDraw skips redraw while holder is hidden")
	eq(y2, y1, "TrackerDraw preserves returned y while hidden")

	holder:Show()
	ok(trDraws >= 1, "TrackerDraw redraws dirty tracker on OnShow")
end)
