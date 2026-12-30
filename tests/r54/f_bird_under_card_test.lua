-- Issue 82: the Skip the bird card must be clickable when another Wuber card (here the weekly recap) is up over it.
-- That card sat in the FULLSCREEN_DIALOG strata; the bird card sat a strata below the flight map,
-- so a bird card placed under the weekly card could not be clicked (the click hit the weekly card).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

-- a made-up week for the card
local WEEK = { week = { rides = 12, saved = 5400, spent = 20000, topDriver = "Anita Lift", topCount = 3, medals = { "first" }, summons = 0, riders = 0, earned = 0, about = true }, rank = {} }
local NODES = { { name = "Thunder Bluff, Mulgore", type = "CURRENT" }, { name = "Orgrimmar, Durotar", type = "REACHABLE", cost = 50 } }

test("issue 82 bird: the weekly recap card is up, you click the Skip the bird card and the booking screen opens", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true } } })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime() }
	local Weekly, Bird = W.Mod("UI.Weekly"), W.Mod("UI.Bird")
	w:advance(5)
	ok(Weekly.Show("last", WEEK, false), "the weekly recap card opens")
	local week = Weekly.Card()
	ok(week and H.visible(week), "the weekly recap card is up")
	w:openTaxiMap(r, NODES)
	w:advance(1)
	local c = Bird.Card()
	ok(c and H.visible(c), "the Skip the bird card shows")
	-- the flight map sits so that the space beside it is where the weekly card is (the card's usual place is right of the map)
	local nr, map = H.rect(week), r.env.TaxiFrame
	local mr = H.rect(map)
	map:ClearAllPoints()
	map:SetPoint("TOPLEFT", r.env.UIParent, "BOTTOMLEFT", nr.l - mr.w + 40, nr.b + nr.h + 20)
	w:advance(0.5)
	ok(Bird.Place(c, map), "the card is placed again beside the moved map")
	local hit = r:frameAt(H.rect(c).l + H.rect(c).w / 2, H.rect(c).b + H.rect(c).h / 2)
	local f, under = hit, false
	while f do
		if f == c then under = true break end
		f = f:GetParent()
	end
	ok(under, "the click at the middle of the Skip the bird card lands on the card, not on the weekly recap card")
	r:clickOn(c)
	w:advance(1)
	eq(W.UI.state.confirmKey, "anita lift", "the booking screen opens for the driver")
	ok(r.env.TaxiFrame:IsShown(), "and the flight map stays open")
	T.clean(w)
end)

test("issue 82 bird: no spot is clear of the weekly recap card, the Skip the bird card rises above it and a click opens the booking screen", function()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { spot = "Thunder Bluff", screenW = 1920, screenH = 1080,
		saved = { Wuber = { coach = true } } })
	w:advance(15)
	local W = r.W
	W.drivers = W.drivers or {}
	W.drivers["anita lift"] = { name = "Anita Lift", key = "anita lift", dest = "Orgrimmar", price = 5000, state = "open", team = 3, service = "Wuber", heard = r.env.GetTime() }
	local Weekly, Bird = W.Mod("UI.Weekly"), W.Mod("UI.Bird")
	w:advance(5)
	ok(Weekly.Show("last", WEEK, false), "the weekly recap card opens")
	local week = Weekly.Card()
	ok(week and H.visible(week), "the weekly recap card is up")
	w:openTaxiMap(r, NODES)
	w:advance(1)
	local c = Bird.Card()
	ok(c and H.visible(c), "the Skip the bird card shows")
	-- the weekly card's frame covers the whole screen: the spots right of, left of and below the map all hit it
	week:SetFrameStrata("FULLSCREEN_DIALOG") -- (3.0.0: the card stands lower, unless it lies over an open map)
	week:SetSize(1920, 1080)
	week:ClearAllPoints()
	week:SetPoint("BOTTOMLEFT", r.env.UIParent, "BOTTOMLEFT", 0, 0)
	ok(Bird.Place(c, r.env.TaxiFrame), "the card is placed")
	ok(H.STRATA_RANK(c:GetFrameStrata()) > H.STRATA_RANK(week:GetFrameStrata()), "card strata " .. tostring(c:GetFrameStrata()) .. " above the weekly card's")
	ok(H.STRATA_RANK(c:GetFrameStrata()) > H.STRATA_RANK("FULLSCREEN_DIALOG"), "above FULLSCREEN_DIALOG")
	ok(c:GetFrameLevel() > week:GetFrameLevel(), "card level " .. tostring(c:GetFrameLevel()) .. " above the weekly card's " .. tostring(week:GetFrameLevel()))
	local cr = H.rect(c)
	local f, under = r:frameAt(cr.l + cr.w / 2, cr.b + cr.h / 2), false
	while f do
		if f == c then under = true break end
		f = f:GetParent()
	end
	ok(under, "the click at the middle of the card lands on the card")
	r:clickOn(c)
	w:advance(1)
	eq(W.UI.state.confirmKey, "anita lift", "the booking screen opens for the driver")
	T.clean(w)
end)
