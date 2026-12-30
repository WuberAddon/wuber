-- Tests for issue 84: a click on a milestone opens Trips, even with the weekly recap card up. Since 3.0.0 a milestone is a line at the top of
-- the open window; one that came with the window shut waits for the next open.
local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H

-- a made-up week for the card
local WEEK = { week = { rides = 12, saved = 5400, spent = 20000, topDriver = "Anita Lift", topCount = 3, medals = { "first" }, summons = 0, riders = 0, earned = 0, about = true }, rank = {} }

test("#84 moments: tapping the milestone's line opens Trips with the weekly recap card up", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, {})
	w:advance(5)
	local W = c.W
	W.UI.Toggle(true)
	w:advance(3)
	ok(W.Mod("UI.Weekly").Show("last", WEEK), "the weekly recap card shows")
	w:advance(1)
	W.UI.Celebrate("firstride", { "firstride" })
	w:advance(1)
	local pop = W.UI.state.pop
	ok(pop and H.visible(pop), "the milestone's line shows")
	local hit = c:clickOn(pop)
	-- the tap must reach the line, not the weekly recap card beside it
	eq(hit, pop, "the tap lands on the line (it got " .. tostring(hit and hit:GetName()) .. "; on screen: " .. table.concat(c:visibleTexts(), " | ") .. ")")
	w:advance(1.5)
	ok(W.UI.IsShown(), "Wuber stays open")
	eq(W.UI.state.tab, "Trips", "on the Trips tab")
	T.clean(w)
end)

-- one that came while Wuber was shut: nothing over the game, the line at the next open, and Trips stays
test("#84 moments: a milestone with Wuber shut waits for the first open; tapping its line goes to Trips and stays there", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true } } })
	w:advance(10)
	local W = c.W
	W.UI.Celebrate("firstride", { "firstride" })
	w:advance(20)
	ok(not (W.UI.state.pop and H.visible(W.UI.state.pop)), "nothing over the game")
	ok(not W.UI.IsShown(), "Wuber stays shut")
	W.UI.Toggle(true)
	w:advance(3)
	local pop = W.UI.state.pop
	ok(pop and H.visible(pop), "the milestone's line shows")
	c:clickOn(pop)
	w:advance(1.5)
	eq(W.UI.state.tab, "Trips", "Wuber opens on the Trips tab")
	w:advance(8)
	eq(W.UI.state.tab, "Trips", "and stays on Trips")
	T.clean(w)
end)
