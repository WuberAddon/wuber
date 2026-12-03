-- A raincheck offer the rider has not answered is saved (W.db.rainchecks, state "offered", 30 minutes).
-- The offer sheet with its Accept button is only raised by the RAINCHECK event, so after a /reload inside those
-- 30 minutes nothing shows it again and the rider can no longer accept a raincheck the driver still holds for them.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("an unanswered raincheck offer is still on offer after a /reload", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { money = 100000 })
	T.settle(w)
	local W = r.W
	w:addBot("Boris Vane", { spot = "Orgrimmar" })
	w:advance(2)
	local t = W.Mod("Net.Base").clock()
	W.db.rainchecks = {
		Rc000001 = { driverKey = W.Key("Boris Vane"), driver = "Boris Vane", addr = "Boris Vane", service = "boris", cover = 5000, expires = t + 6 * 86400, state = "offered", rideId = "Ride0001", at = t },
	}
	local card = W.UI.RaincheckOffer()
	w:advance(1)
	ok(card and H.visible(card), "control: the offer card shows before the reload")
	-- the real game does not keep UI state over a reload; the saved copy stays
	local r2 = w:reload(r)
	w:advance(60)
	eq(r2.W.Raincheck.Mine()[1].state, "offered", "control: the saved offer is still unanswered, well inside its 30 minutes")
	ok(#r2:findText("offers a raincheck", nil, true) > 0 or #r2:findText("Accept", nil, true) > 0,
		"after the reload the offer has no Accept button; the player sees: " .. T.list(r2:visibleTexts()):sub(1, 200))
	T.clean(w)
end)
