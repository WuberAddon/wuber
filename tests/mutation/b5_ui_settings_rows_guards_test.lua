local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function openDriving(w, d)
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("driving")
	w:advance(1)
	return d.W.UI.settings
end

test("mutation b5 settings rows: Advert reminder clamps positive values below 15 to 15 and keeps 0", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local st = openDriving(w, d)
	local sl = st.controls["drive.adEvery"]
	ok(sl, "drive.adEvery slider")
	sl.onChange(5)
	eq(d.W.Drive.opts().adEvery, 15, "5 min clamped to 15")
	sl.onChange(0)
	eq(d.W.Drive.opts().adEvery, 0, "0 min stays 0")
	T.clean(w)
end)

test("mutation b5 settings rows: enabling Flight offers clears midFlight flag", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	d.W.db.flightOffers = false
	d.W.db.birdTip = false
	d.W.db.midFlight = true
	d.W.db.coach = true
	d.W.UI.Toggle(true)
	w:advance(3)
	d.W.UI.OpenSettings("riding")
	w:advance(1)
	local t = d.W.UI.settings.controls.flightOffers
	ok(t, "flightOffers toggle")
	d:clickOn(t)
	w:advance(0.2)
	eq(d.W.db.flightOffers, true, "flightOffers enabled")
	eq(d.W.db.midFlight, nil, "midFlight cleared when enabling flightOffers")
	T.clean(w)
end)
