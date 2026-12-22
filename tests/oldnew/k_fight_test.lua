-- The same messages as main: fights. In a fight the game lets no addon move, show or change a secure button, so a click on the
-- drawn button must ask by itself, and the driver's big button must do nothing at all until the fight is over. Side by side:
-- tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function open(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return d, r
end

X.same("the rider asks in a fight, is invited in it, and in a second fight takes the summon", function(w)
	local d, r = open(w)
	r.W.UI.Show("home")
	w:advance(2)
	w:enterCombat(r)
	r.W.UI.Show("confirm", P.key(P.DRIVER))
	w:advance(2)
	P.clickWords(r, P.REQUEST_FIGHT)
	w:advance(0.3)
	ok(r.W.ride and r.W.ride.driverKey == P.key(P.DRIVER), "asked, in the fight")
	P.reach(w, r, "ingroup")
	w:advance(2)
	w:leaveCombat(r)
	w:advance(2)
	P.cast(w, d, P.RIDER)
	w:enterCombat(r)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon box", function() return r.player.pendingSummon end)
	w:advance(2)
	eq(r.player.zone, "Orgrimmar", "the box waits, nobody lands in a fight")
	w:leaveCombat(r)
	w:advance(1)
	P.takeSummon(w, r, true)
	P.reach(w, r, "arrived")
	P.pay(w, d, r, 5000)
	P.stars(w, r, 5)
	P.idle(w, 20)
end, "R, A, S:invited, S:summoning, S:arrived, S:paid, T", nil, {
	{ "Request in a fight asks nobody", "UI/Rider/Confirm.lua", "local ride, no = call(W.RequestRide, ui.confirmKey)", "local ride, no = nil, nil" },
})

X.same("the rider asks on a page that was up before the fight, and cancels on one that came up in it", function(w)
	local d, r = open(w)
	r.W.UI.Show("confirm", P.key(P.DRIVER))
	w:advance(3)
	w:enterCombat(r)
	w:advance(1)
	P.clickWords(r, { P.REQUEST_FIGHT, P.REQUEST[1] })
	w:advance(0.3)
	ok(r.W.ride and r.W.ride.driverKey == P.key(P.DRIVER), "asked, in the fight")
	w:advance(1)
	w:leaveCombat(r)
	P.reach(w, r, "ingroup")
	r.W.UI.Toggle(false)
	w:advance(1)
	w:enterCombat(r)
	P.window(w, r)
	P.clickWords(r, "Cancel ride")
	w:advance(1)
	ok(not r.W.RideActive(), "cancelled, in the fight")
	w:advance(5)
	w:leaveCombat(r)
	P.idle(w, 30)
	eq(P.rowState(d, P.RIDER), nil, "the driver knows")
end, "R, A, C", nil, {
	{ "Cancel in a fight cancels nothing", "UI/Rider/Ride.lua", "safeScript(s.cancel, \"OnClick\", function() doCancel(false) end)", "" },
})

X.same("the driver's big button in a fight: three clicks do nothing, after it the ride goes on", function(w)
	local d, r = open(w)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	local function done() return #w.macros + w.casts + w.trades + #X.sent(w, P.DRIVER, "WUBERT", "CAST") end
	local before = done()
	w:enterCombat(d)
	for _ = 1, 3 do
		d:clickOn(d.env.WuberDriveButton)
		w:advance(1)
	end
	eq(done(), before, "nothing cast, whispered or targeted in the fight")
	w:leaveCombat(d)
	w:advance(1)
	P.finish(w, d, r)
	-- and with the fare in the trade window
	ok(w:openTrade(d, r), "the trade")
	w:advance(1)
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:tradeAccept(r)
	w:enterCombat(d)
	w:advance(0.5)
	d:clickOn(d.env.WuberDriveButton)
	w:advance(1)
	ok(r.player.trade, "the button accepts nothing in a fight")
	w:leaveCombat(d)
	w:advance(1)
	P.wait(w, 10, "the button accepts the trade", function() if d.player.trade then P.press(d) end return not d.player.trade end)
	P.stars(w, r, 5)
	eq(r.player.money, 495000, "paid once")
	P.idle(w, 20)
end, "R, A, S:arrived, S:paid, T, WUBERT.PAID", nil, {
	{ "the big button keeps its last macro in a fight", "Drive/Button.lua", "	apply(b, paused)\n	paint(b, paused, true)", "	paint(b, paused, true)" },
})
