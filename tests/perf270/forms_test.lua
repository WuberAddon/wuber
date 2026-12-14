-- Proof tests for 2.7.0 performance fixes in Wuber/Theme/Forms.lua (hot spots 1 & 7).
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setup()
	local W, w = T.contract("Theme.Forms", "tests/theme/forms_test.lua", {
		["T.EdgeFade"] = "function", ["T.Scroll"] = "function",
	})
	local env = w.clients[1].env
	local host = env.CreateFrame("Frame", nil, env.UIParent)
	host:SetSize(300, 200)
	host:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
	return W, w, W.Theme, host, env
end

test("perf270: Theme.Forms SetContentHeight/Snap caches unchanged row geometry without tree walk", function()
	local _, w, Th, host, env = setup()
	local s = Th.Scroll(host, { snap = true })
	s:SetAllPoints(host)
	s:SetSize(300, 200)
	local c = s.content
	c:SetWidth(300)

	local childWalks = 0
	local rowFrames = {}
	for i = 1, 5 do
		local row = env.CreateFrame("Frame", nil, c)
		row:SetSize(280, 60)
		row:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -((i - 1) * 70))
		local origChildren = row.GetChildren
		row.GetChildren = function(self)
			childWalks = childWalks + 1
			return origChildren(self)
		end
		local fs = Th.Text(row, "body", "text", "LEFT", "regular")
		fs:SetPoint("LEFT", row, "LEFT", 8, 0)
		fs:SetText("Row " .. i)
		rowFrames[i] = row
	end

	s:SetContentHeight(400)
	s:Snap()
	local stops1 = s:Stops()
	ok(type(stops1) == "table" and #stops1 >= 2, "initial Snap collects stops")
	ok(childWalks > 0, "initial Snap walks child rows")

	-- Second call with identical height, view, and children must not re-walk child frames
	childWalks = 0
	s:SetContentHeight(400)
	s:Snap()
	eq(childWalks, 0, "repeat SetContentHeight+Snap skips child tree walk when unchanged")
	local stops2 = s:Stops()
	eq(#stops2, #stops1, "cached stops match initial stops")

	-- Hiding the last row invalidates the geometry cache and updates stops
	rowFrames[5]:Hide()
	s:SetContentHeight(330)
	s:Snap()
	ok(childWalks > 0, "Snap re-walks when content height / child visibility changes")
	local stops3 = s:Stops()
	ok(#stops3 < #stops1, "stops update when a row is hidden")
	T.clean(w)
end)

test("perf270: Theme.Forms EdgeFade detaches OnUpdate when idle and wakes on scroll", function()
	local _, w, Th, host, env = setup()
	local s = Th.Scroll(host)
	s:SetAllPoints(host)
	local fd = s.edgeFade
	s:SetContentHeight(600)
	w:advance(0.5)

	eq(fd.holder:GetScript("OnUpdate"), nil, "EdgeFade OnUpdate is detached when scroll is idle")
	eq(s:GetScript("OnUpdate"), nil, "Scroll OnUpdate is detached when offset == target")
	ok(fd:Shown("bottom") and not fd:Shown("top"), "fades still accurate when idle at top")

	-- Smooth scroll attaches OnUpdate while moving, then detaches again once settled
	s:ScrollTo(200)
	ok(s:GetScript("OnUpdate") ~= nil, "Scroll OnUpdate attaches while offset ~= target")
	w:advance(1.5)
	eq(s.offset, 200, "smooth scroll reaches target")
	eq(s:GetScript("OnUpdate"), nil, "Scroll OnUpdate detaches after reaching target")
	eq(fd.holder:GetScript("OnUpdate"), nil, "EdgeFade OnUpdate detaches after settling")
	ok(fd:Shown("top") and fd:Shown("bottom"), "both fades shown in middle")

	-- Standalone EdgeFade with source also detaches when idle and wakes on mouse wheel
	local off, max = 0, 300
	local view2 = env.CreateFrame("Frame", nil, env.UIParent)
	view2:SetSize(200, 100)
	view2:SetPoint("CENTER", host:GetParent(), "CENTER", 0, 0)
	local fd2 = Th.EdgeFade(view2, { source = function() return off, max end })
	w:advance(0.5)
	eq(fd2.holder:GetScript("OnUpdate"), nil, "standalone EdgeFade detaches when idle")
	ok(fd2:Shown("bottom"), "standalone EdgeFade updated before detaching")

	-- Simulate mouse wheel moving source offset
	off = 150
	local wheel = view2:GetScript("OnMouseWheel")
	if wheel then wheel(view2, -1) end
	w:advance(0.25)
	ok(fd2:Shown("top") and fd2:Shown("bottom"), "standalone EdgeFade wakes on wheel and updates fades")
	w:advance(0.5)
	eq(fd2.holder:GetScript("OnUpdate"), nil, "standalone EdgeFade detaches again once settled")
	T.clean(w)
end)
