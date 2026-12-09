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

test("ui.settings.scroll_rows: Scroll Hop rows hidden when W.SCROLL_HOP_ON is false, shown when true", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	eq(d.W.SCROLL_HOP_ON, false, "W.SCROLL_HOP_ON is false by default")
	local stOff = openDriving(d, w)
	eq(stOff.controls["drive.allowScrollHop"], nil, "drive.allowScrollHop hidden when W.SCROLL_HOP_ON is false")
	eq(stOff.controls["drive.scrollHopFee"], nil, "drive.scrollHopFee hidden when W.SCROLL_HOP_ON is false")
	ok(stOff.controls["drive.scrollProtection"] ~= nil, "drive.scrollProtection stays visible")
	local Find = d.W.Mod("UI.Settings.Find")
	local function searchHits(q, label)
		for _, m in ipairs(Find.match(q)) do
			if m.label == label then return true end
		end
		return false
	end
	eq(searchHits("Allow Scroll", "Allow Scroll of Liminal Passage hops"), false, "Settings search does not find hidden allowScrollHop")
	eq(searchHits("Hop fee", "Hop fee"), false, "Settings search does not find hidden scrollHopFee")
	T.clean(w)

	w = T.newWorld()
	d = T.driver(w, T.BOB)
	d.W.SCROLL_HOP_ON = true
	T.settle(w)
	local st = openDriving(d, w)

	local allowCtrl = st.controls["drive.allowScrollHop"]
	local feeCtrl = st.controls["drive.scrollHopFee"]
	local protCtrl = st.controls["drive.scrollProtection"]

	ok(allowCtrl, "drive.allowScrollHop control exists when W.SCROLL_HOP_ON is true")
	ok(feeCtrl, "drive.scrollHopFee control exists when W.SCROLL_HOP_ON is true")
	ok(protCtrl, "drive.scrollProtection control exists")
	Find = d.W.Mod("UI.Settings.Find")
	local function searchHitsOn(q, label)
		for _, m in ipairs(Find.match(q)) do
			if m.label == label then return true end
		end
		return false
	end
	eq(searchHitsOn("Allow Scroll", "Allow Scroll of Liminal Passage hops"), true, "Settings search finds allowScrollHop when enabled")
	eq(searchHitsOn("Hop fee", "Hop fee"), true, "Settings search finds scrollHopFee when enabled")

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
	T.clean(w)
end)
