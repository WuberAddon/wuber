-- Version 3: the two Driving pages of Settings are not drawn again while nobody sees them, and are right when they are shown.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v3 settings: Driving is not drawn again while it is hidden, and is up to date the moment it is shown", function()
	local w = T.newWorld()
	local c = T.driver(w, T.BOB)
	T.settle(w)
	local W = c.W
	W.db.coach = true
	W.SetAdvanced(true)
	W.UI.Toggle(true)
	w:advance(3)
	W.UI.OpenSettings("driving")
	w:advance(1)
	local Rows, Pages = W.Mod("UI.Settings.Rows"), W.Mod("UI.Settings.Pages")
	local page = Rows.Shown("driving", Pages)
	local auto = page.rows["drive.autoInvite"].switch
	local real, drawn = Pages.Data, 0
	Pages.Data = function(...) drawn = drawn + 1 return real(...) end
	local function on() return page.items["drive.autoInvite"].on end
	local function change() W.db.drive.opts.autoInvite = not W.db.drive.opts.autoInvite W.Fire("SETTINGS", "drive.autoInvite") end
	ok(auto and page.frame:IsVisible(), "control: the page is up")
	local was = on()
	change()
	ok(drawn > 0, "a page in view follows at once")
	eq(on(), not was)
	W.UI.CloseSettings(true)
	W.UI.Toggle(false)
	w:advance(1)
	ok(not page.frame:IsVisible(), "control: hidden")
	drawn = 0
	change()
	for _ = 1, 5 do W.Fire("DRIVE_CREW") end
	eq(drawn, 0, "hidden: nothing is drawn")
	W.UI.Toggle(true)
	w:advance(1)
	W.UI.OpenSettings("driving")
	ok(page.frame:IsVisible(), "control: shown again")
	eq(on(), was, "in the frame it is shown it says what is set now")
	T.clean(w)
end)
