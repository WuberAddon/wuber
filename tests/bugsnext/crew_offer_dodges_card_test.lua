-- Regression test for #108: crew offer card dodges the login tip card so No thanks stays clickable.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function overlaps(a, b)
	return a.l < b.l + b.w - 1 and b.l < a.l + a.w - 1 and a.b < b.b + b.h - 1 and b.b < a.b + a.h - 1
end

test("bugsnext: crew offer dodges the login tip card so No thanks is clickable", function()
	local w = T.newWorld()
	local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
	w:advance(15)
	local W = a.W
	ok(W.Mod("UI.Tips").ShowNow(), "the login tip card opens")
	w:advance(5)
	local tip = a.env.WuberTipCard
	ok(tip and tip:IsShown(), "the login tip card is shown")

	ok(W.UI.CrewOffer("CaptainOne", "Orgrimmar"), "UI.CrewOffer shows")
	w:advance(0.5) -- (a card that has just come takes no click for half a second)
	local card = W.UI.drive and W.UI.drive.offer
	ok(card and card:IsShown(), "crew offer card is shown")
	ok(not overlaps(H.rect(card), H.rect(tip)), "crew offer card does not overlap the login tip card")

	a:clickOn(card.no)
	w:advance(0.5)
	eq(card.from, nil, "clicking No thanks clears the crew offer")
	T.clean(w)
end)
