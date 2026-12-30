-- The crew offer steps aside for the card of the week, so [No thanks] can be clicked: when that card was there first, and when it
-- comes while the offer stands (UI/Driver/Mini.lua buttonBoxes). Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local WEEK = { week = { rides = 12, saved = 5400, spent = 20000, topDriver = "Anita Lift", topCount = 3, medals = { "first" }, summons = 0,
	riders = 0, earned = 0, about = true }, rank = {} }

local function overlaps(a, b)
	return a.l < b.l + b.w - 1 and b.l < a.l + a.w - 1 and a.b < b.b + b.h - 1 and b.b < a.b + a.h - 1
end

for _, first in ipairs({ "week", "offer" }) do
	test("UI crew offer: it stands beside the card of the week; first there: the " .. first, function()
		local w = T.newWorld()
		local a = T.driver(w, T.ANITA, { spot = "Orgrimmar" })
		w:advance(15)
		local W = a.W
		local function week() ok(W.Mod("UI.Weekly").Show("last", WEEK, false), "the card of the week opens") end
		local function offer() ok(W.UI.CrewOffer("CaptainOne", "Orgrimmar"), "the offer opens") end
		if first == "week" then week() else offer() end
		w:advance(0.6)
		if first == "week" then offer() else week() end
		w:advance(1.2) -- (the offer looks for its place every half second)
		local card, recap = W.UI.drive.offer, a.env.WuberWeeklyCard
		ok(card:IsVisible() and recap:IsVisible(), "control: both cards show")
		ok(not overlaps(H.rect(card), H.rect(recap)), "the offer lies over the card of the week")
		a:clickOn(card.no)
		w:advance(0.5)
		eq(card.from, nil, "[No thanks] answers the offer")
		T.clean(w)
	end)
end
