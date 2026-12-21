local T = ...
local test = T.test

test("pitrickle HeadPush updates drag strip inset after toggling gear visibility", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	w:advance(15)
	local W = c.W
	local UI = W.UI
	local ui = W.Mod("UI.Kit").ui

	UI.Show()
	w:advance(1)
	if UI.WindowWide then UI.WindowWide(false) end
	w:advance(1)

	T.ok(ui.win and ui.top and ui.gear, "window, drag strip and gear button exist")
	T.ok(ui.gear:IsShown(), "control: gear button starts shown")

	local stripW = ui.top:GetWidth()
	local roomWithGear = UI.HeadRoom()
	local maxWithGear = stripW - roomWithGear - 8

	-- A header control whose right edge + hitGap (8) sits between maxWithGear and maxWithoutGear.
	local ctrl = c.env.CreateFrame("Frame", nil, ui.win)
	ctrl:SetPoint("TOPLEFT", ui.win, "TOPLEFT", 0, -12)
	ctrl:SetSize(maxWithGear + 12, 32)
	ctrl:Show()
	UI.HeadControl(ctrl)

	local pushedPage = c.env.CreateFrame("Frame", nil, ui.win)
	pushedPage:SetAllPoints(ui.win)
	pushedPage:Hide()
	UI.HeadPush(pushedPage)

	-- Opening a pushed page hides the gear button; HeadPush should compute inset without the gear.
	pushedPage:Show()
	UI.HeadPush()
	T.ok(not ui.gear:IsShown(), "gear button is hidden while pushed page is visible")
	T.eq(ui.top.wuberHitLeft, maxWithGear + 20, "inset uses the freed room when gear hides")

	-- Closing the pushed page shows the gear button again; HeadPush must clamp inset short of the gear.
	pushedPage:Hide()
	UI.HeadPush()
	T.ok(ui.gear:IsShown(), "gear button is shown again when pushed page hides")
	T.eq(ui.top.wuberHitLeft, maxWithGear, "inset clamps back short of the gear when gear returns")

	T.clean(w)
end)
