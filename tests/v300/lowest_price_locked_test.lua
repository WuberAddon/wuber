-- Settings, Driving: "Lowest price I accept" is one box that can always be used (3.0.0: no longer greyed until another switch is off). A box that
-- is greyed takes no cursor, wherever it is clicked.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v300 lowest price: a greyed box takes no cursor, wherever it is clicked; switched on again it does", function()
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
	local box = W.UI.settings.controls["drive.lowestPrice"]
	ok(box and box.edit, "control: the box")
	ok(not box.disabled, "it can be used as Wuber comes")
	eq(box:GetAlpha(), 1, "and does not look greyed")
	-- the page's own way to grey a control: the rows of a member's crew settings use it
	W.Mod("UI.Settings.Pages").lock("drive.lowestPrice", true)
	ok(c:scrollIntoView(box, 200), "in view")
	local r = T.H.rect(box)
	for _, at in ipairs({ 0.03, 0.5, 0.97 }) do
		c:clickAt(r.l + r.w * at, r.b + r.h / 2)
		w:advance(0.2)
		eq(box.edit:HasFocus(), false, "no cursor in it, clicked at " .. at)
	end
	ok(box.wuberTip or box:IsMouseEnabled(), "the mouse still gets its tooltip")
	W.Mod("UI.Settings.Pages").lock("drive.lowestPrice", false)
	eq(box.disabled, false, "control: usable now")
	ok(c:scrollIntoView(box, 200), "in view")
	r = T.H.rect(box)
	c:clickAt(r.l + r.w * 0.03, r.b + r.h / 2)
	w:advance(0.2)
	eq(box.edit:HasFocus(), true, "a click at its edge puts the cursor in")
	T.clean(w)
end)
