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

test("perf270: Theme.Forms Snap reflects row hide/show and resize without stale cache", function()
	local _, w, Th, host, env = setup()
	local s = Th.Scroll(host, { snap = true })
	s:SetAllPoints(host)
	s:SetSize(300, 200)
	local c = s.content
	c:SetWidth(300)

	local rowFrames = {}
	for i = 1, 5 do
		local row = env.CreateFrame("Frame", nil, c)
		row:SetSize(280, 60)
		row:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -((i - 1) * 70))
		local fs = Th.Text(row, "body", "text", "LEFT", "regular")
		fs:SetPoint("LEFT", row, "LEFT", 8, 0)
		fs:SetText("Row " .. i)
		rowFrames[i] = row
	end

	s:SetContentHeight(400)
	s:Snap()
	local stops1 = s:Stops()
	ok(type(stops1) == "table" and #stops1 >= 2, "initial Snap collects stops")

	-- Hiding the last row while keeping content height unchanged must still update stops
	rowFrames[5]:Hide()
	s:SetContentHeight(400)
	s:Snap()
	local stops2 = s:Stops()
	ok(#stops2 < #stops1, "stops update when a row is hidden even with same content height")

	-- Showing the row again restores the original stops
	rowFrames[5]:Show()
	s:Snap()
	local stops3 = s:Stops()
	eq(#stops3, #stops1, "stops restore when row is shown again")
	T.clean(w)
end)

test("perf270: Theme.Forms Scroll EdgeFade detaches OnUpdate when idle and wakes on scroll", function()
	local _, w, Th, host, env = setup()
	local s = Th.Scroll(host)
	s:SetAllPoints(host)
	local fd = s.edgeFade
	s:SetContentHeight(600)
	w:advance(0.5)

	eq(fd.holder:GetScript("OnUpdate"), nil, "Scroll EdgeFade OnUpdate is detached when scroll is idle")
	ok(fd:Shown("bottom") and not fd:Shown("top"), "fades still accurate when idle at top")

	-- Smooth scroll wakes EdgeFade while moving, then detaches again once settled
	s:ScrollTo(200)
	ok(fd.holder:GetScript("OnUpdate") ~= nil, "Scroll EdgeFade wakes on smooth scroll")
	w:advance(1.5)
	eq(s.offset, 200, "smooth scroll reaches target")
	eq(fd.holder:GetScript("OnUpdate"), nil, "Scroll EdgeFade OnUpdate detaches after settling")
	ok(fd:Shown("top") and fd:Shown("bottom"), "both fades shown in middle")

	-- Standalone EdgeFade with external source keeps following source changes on the next frame
	local off, max = 0, 300
	local view2 = env.CreateFrame("Frame", nil, env.UIParent)
	view2:SetSize(200, 100)
	view2:SetPoint("CENTER", host:GetParent(), "CENTER", 0, 0)
	local fd2 = Th.EdgeFade(view2, { source = function() return off, max end })
	w:advance(0.5)
	ok(fd2:Shown("bottom"), "standalone EdgeFade updated")
	local before = fd2.thumb:GetTop()
	off = 150
	w:advance(1 / 60)
	ok(math.abs((fd2.thumb:GetTop() or 0) - (before or 0)) > 1, "standalone EdgeFade thumb follows external source on next frame")
	T.clean(w)
end)
