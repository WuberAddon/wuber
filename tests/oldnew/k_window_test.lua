-- The same messages as main: where the windows are during a ride. Both shut from the request to the landing (the ride must go on
-- without a screen to draw it), the driver's open on the Drive tab with the big button docked in it, or on another tab, and a
-- driver who uses the button's key. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("both windows shut from the request to the fare", function(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER, function() w.latency = 2 end) -- (a slow server: the window is shut before any answer)
	r.W.UI.Toggle(false)
	eq(P.state(r), "requesting", "no answer yet")
	w:advance(0.5)
	local function shut() eq(r.W.UI.IsShown() or d.W.UI.IsShown(), false, "no window came up by itself") end
	P.reach(w, r, "ingroup")
	w.latency = nil
	w:advance(3)
	shut()
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 10000)
	eq(P.state(r), "done", "paid")
	P.idle(w, 20)
end, "R, A, S:invited, S:arrived, S:paid", nil, {
	{ "an invite is only accepted while the window is open", "Net/Rides.lua", "if not (W.db and W.db.autoAccept) then return false end",
		"if not (W.db and W.db.autoAccept) or not (W.UI and W.UI.IsShown()) then return false end" },
})

X.same("the driver's window open on Drive, with room to unfold: Open and the ride by the docked button, then a ride from another tab", function(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.noEats(d, r)
	P.open(w, d, true)
	eq(d.W.Drive.Button.Docked(), true, "the button is in the Drive tab")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	eq(d.W.Drive.Button.Docked(), true, "and stays there")
	P.finish(w, d, r, 10000, 5)
	P.over(w, d, r)
	w:move(P.RIDER, "Orgrimmar")
	P.clickWords(d, "Trips")
	w:advance(2)
	eq(d.W.Drive.Button.Docked(), false, "another tab: the button floats")
	w:advance(0.3) -- (off the whole second: version 3 takes a rider who asks again a tenth of a second sooner, allowed.lua "sooner")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r, 10000, 4)
	eq(r.player.money, 480000, "paid twice")
	P.idle(w, 20)
end, "R 2, A 2, S:arrived 2, S:paid 2", { wide = true }, {
	{ "the docked button takes no click", "Drive/Button.lua", "b:SetSize(w, h)", "b:SetSize(w, h) b:EnableMouse(false)" },
})

X.same("a driver who only uses the button's key", function(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetKey("F5")
	d.key = "F5"
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 10000, "button")
	eq(r.player.money, 490000, "the key accepted the trade")
	P.idle(w, 20)
end, "R, A, S:arrived, S:paid", nil, {
	{ "the key clicks a button that is not there", "Drive/Button.lua", 'SetOverrideBindingClick(b, true, key, "WuberDriveButton", "LeftButton")',
		'SetOverrideBindingClick(b, true, key, "WuberBigButton", "LeftButton")' },
})
