-- The same messages as main: every step of a ride that a player takes by a button of the window, taken there: Open, Pause and
-- Resume, Close, Accept invite, Accept summon, BALLER MODE, a star. The other scripts of this folder call a public W.*
-- function for some of these; a button that does the wrong thing, or nothing, is seen here (and in j_home_test.lua). Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("a ride by the buttons only: Open, Pause, Resume, Accept invite, Accept summon, BALLER MODE, the stars, Close", function(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.noEats(d, r)
	P.open(w, d, true)
	P.clickWords(d, "Pause")
	w:advance(3)
	eq(d.W.Drive.IsPaused(), true, "paused by the button")
	P.clickWords(d, "Resume")
	w:advance(3)
	eq(d.W.Drive.IsPaused(), false, "and on again")
	d.W.UI.Toggle(false)
	r.W.db.autoAccept = false
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "invited")
	w:advance(2)
	ok(r.player.pendingInvite and not r.player.group, "the invite is up")
	P.clickWords(r, "Accept invite")
	P.reach(w, r, "ingroup", 5)
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r, true)
	P.reach(w, r, "arrived")
	P.window(w, r)
	-- (from 3.0.0, which has UI.Slot, the first click asks and the second one takes it: at the same moment as the old one's only click)
	if type(r.W.UI.Slot) == "function" then P.clickWords(r, "BALLER MODE") end
	w:advance(0.8)
	P.clickWords(r, P.sees(r, "Tip %s on top?") and "Tip %s on top?" or "BALLER MODE")
	w:advance(2)
	P.pay(w, d, r, 60000)
	eq(r.W.ride.ballerPaid, true, "the BALLER tip counts")
	P.stars(w, r, 4)
	P.idle(w, 40)
	d.W.UI.Toggle(true)
	w:advance(2)
	P.clickWords(d, "Stop driving")
	w:advance(3)
	eq(d.W.Drive.IsOpen(), false, "closed by the button")
end, "R, A, S:invited, S:arrived, S:paid, U, X, WUBERT.PAU 2, WUBERT.PAID", nil, {
	{ "Accept invite does nothing", "UI/Rider/Ride.lua", "local ok, line = call(W.AcceptInvite)", "local ok, line = true" },
	{ "the stars the wrong way round", "UI/Rider/Done.lua", "local ok = call(W.Rate, i)", "local ok = call(W.Rate, 6 - i)" },
	{ "BALLER MODE does nothing", "UI/Rider/Ride.lua", "local ok, on = UI.ToggleBaller()", "local ok, on = true, true" },
	{ "Pause does nothing", "UI/Driver/State.lua", "call(DR.SetPaused, on and true or false)", "" },
	{ "Open posts its advert and opens nothing", "UI/Driver/State.lua", "if not IsOpen() then D.SetOnline(true) end", "" },
	{ "Close does nothing", "UI/Driver/Build.lua", "D.SetOnline(not wasOpen)", "D.SetOnline(wasOpen)" },
})
