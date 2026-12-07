-- Tests for Settings > Driving Scroll of Liminal Passage rows.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriving(c, w)
	c.W.db.coach = true
	c.W.UI.Toggle(true)
	w:advance(3)
	c.W.UI.OpenSettings("driving")
	w:advance(1)
	return c.W.UI.settings
end

test("ui.settings.scroll_rows: defaults and toggles for Scroll Hop & protection", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(d, w)

	local allowCtrl = st.controls["drive.allowScrollHop"]
	local feeCtrl = st.controls["drive.scrollHopFee"]
	local protCtrl = st.controls["drive.scrollProtection"]

	ok(allowCtrl, "drive.allowScrollHop control exists")
	ok(feeCtrl, "drive.scrollHopFee control exists")
	ok(protCtrl, "drive.scrollProtection control exists")

	eq(d.W.Drive.Opt("allowScrollHop"), false, "allowScrollHop off by default")
	eq(d.W.Drive.Opt("scrollHopFee"), 5000, "scrollHopFee defaults to 50s (5000c)")
	eq(d.W.Drive.Opt("scrollProtection"), true, "scrollProtection on by default")

	d:scrollIntoView(allowCtrl)
	w:advance(0.2)
	d:clickOn(allowCtrl)
	w:advance(0.2)
	eq(d.W.Drive.Opt("allowScrollHop"), true, "clicking allowScrollHop turns it on")

	d:scrollIntoView(protCtrl)
	w:advance(0.2)
	d:clickOn(protCtrl)
	w:advance(0.2)
	eq(d.W.Drive.Opt("scrollProtection"), false, "clicking scrollProtection turns it off")
end)
