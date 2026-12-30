-- Cases taken out of tests/v24/rem_simple_rider_test.lua when version 3 was split up: they look at the screens of the part "slots" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a real ride with the driver, run as far as the stage: "requested", "ingroup", "arrived" or "done" (paid by trade)
local function rideTo(w, d, r, stage)
	local ride = r.W.RequestRide(r.W.Key(d.player.name))
	if stage == "requested" then
		w:advance(0.1) -- before the driver has answered
		return ride
	end
	w:advance(1)
	d.W.AcceptRequest(d.W.incoming[1].id, 5)
	w:advance(2)
	if stage == "ingroup" then return ride end
	r.W.UI.Toggle(true)
	w:advance(2.5)
	w:summon(d, r.player.name)
	w:advance(1)
	r:clickText("Accept summon")
	w:advance(3)
	if stage == "arrived" then return ride end
	w:openTrade(d, r)
	w:advance(0.5)
	w:tradeMoney(r, 5000)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(1)
	return ride
end

test("v24 simple rider: 13 Pay Custom tip key hidden in Simple with 3 even keys unless custom pct saved", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local r = T.rider(w, T.TESTCHAR, { simple = true })
	T.settle(w)
	T.goOnline(d, { price = 5000 })
	w:advance(2)
	rideTo(w, d, r, "arrived")
	r.W.UI.SetTipPct(0)
	r.W.UI.Toggle(true)
	w:advance(1)
	eq(#r:findText("Custom", false, true), 0, "Custom key hidden in Simple")
	local b1, b2, b3 = r:button("No tip"), r:button("10%"), r:button("20%")
	ok(b1 and b2 and b3, "three tip keys visible in Simple")
	ok(math.abs(b1:GetWidth() - b2:GetWidth()) < 1 and math.abs(b2:GetWidth() - b3:GetWidth()) < 1, "three keys share width evenly")
	ok(b1:GetWidth() > 85, "three keys widened to fill row")
	local three = b1:GetWidth()
	r.W.SetAdvanced(true)
	w:advance(0.5)
	ok(#r:findText("Custom", false, true) > 0, "Custom key shown in Advanced")
	ok(b1:GetWidth() < three * 0.8, "four keys sized for four columns in Advanced: " .. b1:GetWidth() .. " of " .. three)
	r.W.UI.SetTipPct(15)
	w:advance(0.5)
	r.W.SetAdvanced(false)
	w:advance(0.5)
	ok(#r:findText("15%", false, true) > 0, "saved custom percentage key stays in Simple")
	T.clean(w)
end)
