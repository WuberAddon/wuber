-- 3.0.0: nobody is asked for a ride that the rider can't pay, but one of a driver's own crew pays nothing: a crew member without gold (a new
-- character that only clicks) can still ask for a summon back.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local BEA = "Bea Jones"

-- Bea clicks for Anita, or did once (captain false), and is somewhere else without gold
local function away(captain, money)
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER }, { P.CLICK1, BEA })
	w:advance(3)
	local d, b = cs[1], w:clientOf(BEA)
	ok(b.W.Drive.IsCrewKey(P.key(P.DRIVER)), "control: Bea is in Anita's crew")
	b.player.money = money
	if captain == false then
		d.W.Drive.RemoveCrew(BEA)
		w:advance(3)
	end
	w:leave(BEA)
	w:placePlayer(b.player, "Orgrimmar")
	w:advance(3)
	P.knows(w, b, P.DRIVER)
	return w, d, b
end

test("crew ride: a crew member without gold asks their captain: no grey button, and it is a crew ride without a fare", function()
	local w, d, b = away(true, 0)
	b.W.UI.Toggle(true)
	b.W.UI.Show("confirm", P.key(P.DRIVER))
	w:advance(3)
	ok(b.W.UI.SlotButtons().request, "the button asks (" .. T.list(b:visibleTexts()) .. ")")
	local r, why = b.W.RequestRide(P.key(P.DRIVER))
	ok(r, "asked: " .. tostring(why))
	w:advance(3)
	local c = d.W.Drive.Find(BEA)
	ok(c, "on Anita's list")
	eq(c.crewRide, true, "a crew ride")
	eq(b.W.ride.price, 0, "nothing to pay")
	T.clean(w)
end)

test("crew ride: without gold everybody else is still not asked: one who is no longer in the crew", function()
	local w, _, b = away(false, 0)
	local r, why = b.W.RequestRide(P.key(P.DRIVER))
	eq(r, nil, "no longer in the crew")
	eq(why, "purse")
	T.clean(w)
end)
