local T = ...
local test = T.test
-- another sheet over the whole window that lifts the header's buttons (T.Sheet, opts.head), beside the bug report's
local function second(c)
	local ui = c.W.Mod("UI.Kit").ui
	local holder = c.env.CreateFrame("Frame", nil, ui.win)
	holder:SetFrameStrata("FULLSCREEN_DIALOG")
	holder:SetFrameLevel(400)
	holder:SetAllPoints(ui.win)
	local f = c.W.Theme.Sheet(holder, 200, "Second", { head = c.W.UI.HEAD_H })
	f:Open()
	return f
end
test("r2D DS24-03: closing another sheet while the bug report is still open keeps the header buttons lifted over the report's dim", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true) w:advance(3)
	local btn = c.W.Mod("UI.Kit").ui.close
	assert(btn, "control: close button exists")
	assert(UI.Bug.Open(), "control: bug report opens") w:advance(1)
	assert(UI.Bug.Shown(), "control: bug report is up")
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG", "control: close button lifted by the report: " .. btn:GetFrameStrata())
	local f = second(c) w:advance(1)
	assert(f and f.open, "control: the other sheet opens")
	assert(UI.Bug.Shown(), "control: the bug report is still up with it")
	f:Close() w:advance(1)
	assert(UI.Bug.Shown(), "control: the bug report is still up after it closed")
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG",
		"the report is still up but the close button dropped to " .. btn:GetFrameStrata() .. " under its dim")
	T.clean(w)
end)

-- guard: one sheet alone lifts the header and puts it back
test("r2D guard: a sheet alone lifts, then returns to its normal strata", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true) w:advance(3)
	local btn = c.W.Mod("UI.Kit").ui.close
	local was = btn:GetFrameStrata()
	local f = second(c) w:advance(1)
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG", "lifted: " .. btn:GetFrameStrata())
	f:Close() w:advance(1)
	assert(btn:GetFrameStrata() == was, "back to " .. was .. ", is " .. btn:GetFrameStrata())
	T.clean(w)
end)
-- guard: the report alone, and report closed first then the other
test("r2D guard: report alone, and report closed before another sheet", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1920, screenH = 1080 })
	w:advance(15)
	local UI = c.W.UI
	UI.Toggle(true) w:advance(3)
	local btn = c.W.Mod("UI.Kit").ui.close
	local was = btn:GetFrameStrata()
	assert(UI.Bug.Open()) w:advance(1)
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG", "report lifts")
	local f = second(c) w:advance(1)
	UI.Bug.Close() w:advance(1)
	assert(not UI.Bug.Shown(), "report closed")
	assert(btn:GetFrameStrata() == "FULLSCREEN_DIALOG", "the other still holds the lift: " .. btn:GetFrameStrata())
	f:Close() w:advance(1)
	assert(btn:GetFrameStrata() == was, "all closed, back to " .. was .. ", is " .. btn:GetFrameStrata())
	T.clean(w)
end)
