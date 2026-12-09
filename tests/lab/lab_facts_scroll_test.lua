-- Tests for WuberLabFactsPanel height cap, scrolling, wheel/slider sync, and unconditional OnDragStop
-- in lab/WuberLab/GameFacts.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean

local LAB_DIR = os.getenv("WUBER_LAB_DIR") or (H.root .. "/lab/WuberLab")
H.ADDONS.WuberLab = LAB_DIR

local function setup(screenH)
	local w = newWorld({})
	local c = w:addClient("Anita Lift", {
		spot = "Orgrimmar",
		class = "WARLOCK",
		level = 60,
		money = 100000,
		addons = { "Wuber", "WuberLab" },
	})
	settle(w)
	if screenH then
		c.env.UIParent:SetSize(1366, screenH)
	end
	return w, c, function() clean(w) end
end

local function findChildrenByType(panel)
	local scroll, sb
	for _, child in ipairs({ panel:GetChildren() }) do
		local ot = child.GetObjectType and child:GetObjectType()
		if ot == "ScrollFrame" then scroll = child
		elseif ot == "Slider" then sb = child end
	end
	return scroll, sb
end

test("facts_scroll: panel height is capped at 0.78 * screenH with positive scroll range and visible slider", function()
	local _, c, done = setup(768)
	c.ns.WuberLab.GameFacts.Open()
	local panel = c.env.WuberLabFactsPanel
	ok(panel ~= nil, "WuberLabFactsPanel created")

	local screenH = c.env.UIParent:GetHeight()
	local panelH = panel:GetHeight()
	ok(panelH <= screenH * 0.78, "panel height capped at <= 0.78 * screenH (" .. tostring(panelH) .. " <= " .. tostring(screenH * 0.78) .. ")")
	eq(panelH, math.floor(screenH * 0.78), "panel height hits 0.78 * screenH cap on 768px screen")

	local scroll, sb = findChildrenByType(panel)
	ok(scroll ~= nil, "ScrollFrame child found")
	ok(sb ~= nil, "Slider child found")
	ok(sb:IsShown(), "Slider shown when content overflows")

	local lo, hi = sb:GetMinMaxValues()
	eq(lo, 0, "slider min is 0")
	ok(hi > 0, "slider maxScroll > 0 (" .. tostring(hi) .. ")")

	local content = scroll:GetScrollChild()
	ok(content ~= nil, "ScrollFrame has scroll child")
	ok(content:GetHeight() > panelH - 70, "content taller than scroll viewport")
	done()
end)

test("facts_scroll: tall screen with no overflow hides slider and clamps scroll to 0", function()
	local _, c, done = setup(3000)
	c.ns.WuberLab.GameFacts.Open()
	local panel = c.env.WuberLabFactsPanel
	ok(panel ~= nil, "WuberLabFactsPanel created")

	local scroll, sb = findChildrenByType(panel)
	ok(scroll ~= nil and sb ~= nil, "ScrollFrame and Slider created")
	local lo, hi = sb:GetMinMaxValues()
	eq(lo, 0, "slider min is 0")
	eq(hi, 0, "maxScroll is 0 when content fits")
	eq(sb:IsShown(), false, "slider hidden when maxScroll == 0")

	local onWheel = scroll:GetScript("OnMouseWheel")
	ok(type(onWheel) == "function", "scroll has OnMouseWheel")
	onWheel(scroll, -1)
	eq(scroll:GetVerticalScroll(), 0, "wheel leaves scroll at 0 when maxScroll == 0")
	eq(sb:GetValue(), 0, "slider stays at 0 when maxScroll == 0")
	done()
end)

test("facts_scroll: mouse wheel and slider stay in sync and clamp to [0, maxScroll]", function()
	local _, c, done = setup(768)
	c.ns.WuberLab.GameFacts.Open()
	local panel = c.env.WuberLabFactsPanel
	local scroll, sb = findChildrenByType(panel)
	local _, maxScroll = sb:GetMinMaxValues()
	ok(maxScroll > 0, "positive scroll range")

	eq(scroll:GetVerticalScroll(), 0, "starts at top")
	eq(sb:GetValue(), 0, "slider starts at 0")

	-- Wheel down on ScrollFrame
	local scrollWheel = scroll:GetScript("OnMouseWheel")
	ok(type(scrollWheel) == "function", "ScrollFrame OnMouseWheel wired")
	scrollWheel(scroll, -1)
	local afterOne = scroll:GetVerticalScroll()
	ok(afterOne > 0, "wheel down scrolls down")
	eq(sb:GetValue(), afterOne, "slider syncs to scroll wheel")

	-- Wheel down on Slider itself
	local sbWheel = sb:GetScript("OnMouseWheel")
	ok(type(sbWheel) == "function", "Slider OnMouseWheel wired")
	sbWheel(sb, -1)
	local afterTwo = scroll:GetVerticalScroll()
	ok(afterTwo >= afterOne, "second wheel down advances or clamps at maxScroll")
	eq(sb:GetValue(), afterTwo, "slider and scroll remain equal after slider wheel")

	-- Wheel way past bottom clamps to maxScroll
	scrollWheel(scroll, -1000)
	eq(scroll:GetVerticalScroll(), maxScroll, "wheel down clamps to maxScroll")
	eq(sb:GetValue(), maxScroll, "slider clamps to maxScroll")

	-- Wheel way past top clamps to 0
	scrollWheel(scroll, 1000)
	eq(scroll:GetVerticalScroll(), 0, "wheel up clamps to 0")
	eq(sb:GetValue(), 0, "slider clamps to 0")

	-- Slider SetValue syncs ScrollFrame
	local mid = math.min(maxScroll, 42)
	sb:SetValue(mid)
	eq(scroll:GetVerticalScroll(), mid, "ScrollFrame syncs to slider SetValue")
	eq(sb:GetValue(), mid, "slider keeps value")

	-- Out-of-bounds slider values clamp both
	sb:SetValue(maxScroll + 500)
	eq(scroll:GetVerticalScroll(), maxScroll, "ScrollFrame clamps above maxScroll")
	eq(sb:GetValue(), maxScroll, "slider clamps above maxScroll")

	sb:SetValue(-50)
	eq(scroll:GetVerticalScroll(), 0, "ScrollFrame clamps below 0")
	eq(sb:GetValue(), 0, "slider clamps below 0")
	done()
end)

test("facts_scroll: OnDragStop calls StopMovingOrSizing even if combat starts mid-drag", function()
	local _, c, done = setup(768)
	c.ns.WuberLab.GameFacts.Open()
	local panel = c.env.WuberLabFactsPanel

	local starts, stops = 0, 0
	local origStart = panel.StartMoving
	local origStop = panel.StopMovingOrSizing
	panel.StartMoving = function(self)
		starts = starts + 1
		return origStart(self)
	end
	panel.StopMovingOrSizing = function(self)
		stops = stops + 1
		return origStop(self)
	end

	local onStart = panel:GetScript("OnDragStart")
	local onStop = panel:GetScript("OnDragStop")
	ok(type(onStart) == "function" and type(onStop) == "function", "drag scripts registered")

	-- In combat: OnDragStart does not start moving
	c.player.combat = true
	onStart(panel)
	eq(starts, 0, "OnDragStart skipped in combat")

	-- Out of combat: start drag, then combat begins mid-drag, then release
	c.player.combat = false
	onStart(panel)
	eq(starts, 1, "OnDragStart starts moving out of combat")

	c.player.combat = true
	onStop(panel)
	eq(stops, 1, "OnDragStop still calls StopMovingOrSizing when combat began mid-drag")

	-- Out of combat: OnDragStop also works normally
	c.player.combat = false
	onStart(panel)
	onStop(panel)
	eq(starts, 2, "second OnDragStart out of combat")
	eq(stops, 2, "OnDragStop out of combat calls StopMovingOrSizing")
	done()
end)
