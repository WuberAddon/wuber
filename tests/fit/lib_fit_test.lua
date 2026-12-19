-- Self-test for tests/lib/fit.lua (Part A1).
-- Proves Fit.check can fail on a clipped label, an outside child, and a truncated string,
-- and verifies defaultScale, SIZES, freshWorld, scrolled-clip skip, growth, centerOf, and drive scale.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local Fit = dofile(T.dir .. "/lib/fit.lua")

local function hasKind(probs, kind)
	for _, p in ipairs(probs) do
		if p.kind == kind then return true, p end
	end
	return false, nil
end

test("Fit helper: catches clipped label, outside child, and truncated string (and passes when clean)", function()
	local w = Fit.freshWorld()
	local c = T.rider(w, T.ANITA)
	T.settle(w)

	local env = c.env
	local root = env.CreateFrame("Frame", "WuberFitTestRoot", env.UIParent)
	root:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	root:SetSize(200, 120)
	root:Show()

	-- 1. Clean state: one readable label inside root -> 0 problems
	local cleanLbl = root:CreateFontString(nil, "OVERLAY")
	cleanLbl:SetFont("Fonts\\FRIZQT__.TTF", 12)
	cleanLbl:SetPoint("TOPLEFT", root, "TOPLEFT", 10, -10)
	cleanLbl:SetWidth(180)
	cleanLbl:SetText("Clean label")
	cleanLbl:Show()
	eq(#Fit.check(c, root), 0, "clean root has 0 problems")

	-- 2. Clipped label: a clip frame whose child label overflows its side
	local clipBox = env.CreateFrame("Frame", "WuberFitTestClip", root)
	clipBox:SetPoint("TOPLEFT", root, "TOPLEFT", 10, -35)
	clipBox:SetSize(60, 24)
	clipBox:SetClipsChildren(true)
	clipBox:Show()

	local clippedLbl = clipBox:CreateFontString(nil, "OVERLAY")
	clippedLbl:SetFont("Fonts\\FRIZQT__.TTF", 12)
	clippedLbl:SetPoint("LEFT", clipBox, "LEFT", 0, 0)
	clippedLbl:SetText("This label is much wider than its sixty-unit clip box")
	clippedLbl:Show()

	local probsClip = Fit.check(c, root, { kinds = { "clipped" } })
	ok(hasKind(probsClip, "clipped"), "Fit.check catches a clipped label")

	-- R2.4: mouse-wheel scroll view cutting a label at top/bottom is skipped during a size sweep, not single check
	clipBox:EnableMouseWheel(true)
	clippedLbl:ClearAllPoints()
	clippedLbl:SetPoint("TOPLEFT", clipBox, "TOPLEFT", 0, 6)
	clippedLbl:SetWidth(50)
	clippedLbl:SetText("Row")
	local probsSingle = Fit.check(c, root, { kinds = { "clipped" } })
	ok(hasKind(probsSingle, "clipped"), "single check catches top-clipped row in scroll view")
	local probsSweep = Fit.check(c, root, { kinds = { "clipped" }, sizeSweep = true })
	ok(not hasKind(probsSweep, "clipped"), "size sweep skips scrolled top/bottom clipped hit (R2.4)")
	clipBox:Hide()

	-- 3. Outside child: child frame extending past root's right edge
	local outside = env.CreateFrame("Frame", "WuberFitTestOutside", root)
	outside:SetPoint("TOPLEFT", root, "TOPLEFT", 160, -40)
	outside:SetSize(80, 30)
	outside:Show()

	local probsOut = Fit.check(c, root, { kinds = { "inside" } })
	ok(hasKind(probsOut, "inside"), "Fit.check catches an outside child frame")
	outside:Hide()

	-- 4. Truncated string: non-wrapping label wider than its set width
	local truncLbl = root:CreateFontString(nil, "OVERLAY")
	truncLbl:SetFont("Fonts\\FRIZQT__.TTF", 12)
	truncLbl:SetPoint("TOPLEFT", root, "TOPLEFT", 10, -70)
	truncLbl:SetWidth(40)
	truncLbl:SetWordWrap(false)
	truncLbl:SetText("A very long string that will definitely truncate inside forty units")
	truncLbl:Show()

	local probsTrunc = Fit.check(c, root, { kinds = { "truncated" } })
	ok(hasKind(probsTrunc, "truncated"), "Fit.check catches a truncated string")
	truncLbl:Hide()

	root:Hide()
	T.clean(w)
end)

test("Fit helper: defaultScale, SIZES, freshWorld, centerOf, growth, and drive scale", function()
	local w = Fit.freshWorld()
	local c = T.driver(w, T.ANITA)
	T.settle(w)

	eq(Fit.defaultScale(c), c.W.UI.DEFAULT_SCALE, "defaultScale matches UI.DEFAULT_SCALE")
	eq(Fit.defaultScale(), c.W.UI.DEFAULT_SCALE, "defaultScale() without client matches UI.DEFAULT_SCALE")
	eq(c.W.db.sizeAsked, true, "freshWorld marks sizeAsked = true")

	local seen = {}
	for _, s in ipairs(Fit.SIZES) do seen[tostring(s)] = true end
	for _, s in ipairs({ 0.6, 0.8, 1.0, 1.25, 1.6 }) do
		ok(seen[tostring(s)], "Fit.SIZES includes " .. tostring(s))
	end

	-- firstRun = true leaves sizeAsked unset
	local w2 = Fit.freshWorld({ firstRun = true })
	local c2 = T.rider(w2, T.BOB)
	T.settle(w2)
	eq(c2.W.db.sizeAsked, nil, "freshWorld({ firstRun = true }) leaves sizeAsked nil")

	-- centerOf returns screen center
	local box = c.env.CreateFrame("Frame", "WuberFitCenterBox", c.env.UIParent)
	box:SetPoint("BOTTOMLEFT", c.env.UIParent, "BOTTOMLEFT", 100, 200)
	box:SetSize(80, 40)
	box:Show()
	local cx, cy = Fit.centerOf(box)
	ok(math.abs(cx - 140) < 0.1 and math.abs(cy - 220) < 0.1, "centerOf returns frame center")

	-- growth check: passes when height fits content + 2*pad, fails when too short or too tall
	local gLbl = box:CreateFontString(nil, "OVERLAY")
	gLbl:SetFont("Fonts\\FRIZQT__.TTF", 12)
	gLbl:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
	gLbl:SetWidth(64)
	gLbl:SetText("Two words")
	gLbl:Show()
	local ch = gLbl:GetStringHeight()
	box:SetHeight(ch + 16)
	eq(#Fit.check(c, box, { kinds = {}, growth = { frame = box, content = gLbl, pad = 8 } }), 0, "growth passes when snug")
	box:SetHeight(ch + 2)
	ok(hasKind(Fit.check(c, box, { kinds = {}, growth = { frame = box, content = gLbl, pad = 8 } }), "growth"), "growth catches too-short frame")
	box:SetHeight(ch + 80)
	ok(hasKind(Fit.check(c, box, { kinds = {}, growth = { frame = box, content = gLbl, pad = 8 } }), "growth"), "growth catches too-tall frame")
	box:Hide()

	-- drive size via Run.sizes in Fit.check opts.sizes
	local sawDrive = {}
	Fit.check(c, nil, {
		sizes = { { scale = 1.0, drive = 0.8 }, { scale = 1.0, drive = 1.25 } },
		kinds = {},
		at = function() sawDrive[#sawDrive + 1] = c.W.db.miniScale end,
	})
	eq(sawDrive[1], 0.8, "drive size 0.8 applied via Run.sizes")
	eq(sawDrive[2], 1.25, "drive size 1.25 applied via Run.sizes")

	T.clean(w)
	T.clean(w2)
end)
