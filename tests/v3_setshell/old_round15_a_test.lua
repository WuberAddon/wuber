-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "setshell" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local ANITA, TESTCHAR, BOB = T.ANITA, T.TESTCHAR, T.BOB

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

-- a rider (Wuber) with Bob driving (Net-only), the app open on Home; lists set before the window opens
local function riderWorld(riders, drivers, spot)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, BOB, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = spot })
	local restore = fake(r, riders, drivers)
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, restore
end

test("r15 a: Settings > About credits - short sorted names under 'Thanks to our first riders and drivers', hidden while the lists are empty", function()
	local w, r, restore = riderWorld({ "Mia Lift-CAMWOW EU5 Realm 5", TESTCHAR }, { BOB, "Cal Brown" })
	r.W.UI.OpenSettings("window")
	w:advance(1)
	local st = r.W.UI.settings
	ok(st.creditsHead and H.visible(st.creditsHead), "the credits heading shows")
	ok(st.credits and H.visible(st.credits), "the credits show")
	local h = st.creditsHead:GetText()
	ok(h:find("Thanks to our first riders and drivers", 1, true), "the heading: " .. h)
	local t = st.credits:GetText()
	ok(t:find("Drivers: Bob, Cal", 1, true), "the drivers, short, sorted: " .. t)
	ok(t:find("Riders: Mia, Wuber", 1, true), "the riders: " .. t)
	restore()
	r.W.UI.LayoutSettings()
	ok(not st.creditsHead:IsShown() and not st.credits:IsShown(), "lists empty: hidden entirely")
	T.clean(w)
end)
