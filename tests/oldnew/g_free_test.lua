-- The same messages as main: rides nobody pays for: a crew member's, a guild ride on the house, a coupon, a ride made a
-- gift on the way and after landing. Side by side:
-- tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

local function open(w)
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	return d, r, d.W.Drive
end

local function book(w, r)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
end

X.same("free rides: a crew member's, a guild ride on the house, a coupon", function(w)
	local d, r, DR = open(w)
	local mate = P.rider(w, P.RIDER2)
	local c3 = P.rider(w, P.RIDER3)
	w:setGuild(P.DRIVER, "Portal Works")
	w:setGuild(P.RIDER2, "Portal Works")
	T.settle(w)
	DR.SetOpt("guildHouse", true)
	ok(DR.IssueCoupon(P.RIDER3), "a coupon")
	P.open(w, d)
	ok(DR.AddPlainHelper(P.RIDER), "one of the crew")
	book(w, r)
	P.finish(w, d, r)
	P.wait(w, 20, "the crew ride is over", function() return P.state(r) == "done" end)
	eq(r.W.ride.crewRide, true, "a crew ride")
	w:leave(P.RIDER)
	book(w, mate)
	P.finish(w, d, mate)
	eq(mate.W.ride.guildRide, true, "a guild ride")
	w:leave(P.RIDER2)
	w:advance(10)
	book(w, c3)
	eq(c3.W.ride and c3.W.ride.price, 10000, "shown")
	P.finish(w, d, c3)
	for _ = 1, 6 do P.press(d) w:advance(3) end
	P.idle(w, 20)
	eq(d.player.money, 1000000, "nobody paid")
	eq(r.player.money + mate.player.money + c3.player.money, 1500000, "nobody paid")
end, "R 3, A 3, S:crew, S:gift, S:arrived 2")

X.same("a ride made a gift on the way, and one made a gift after landing", function(w)
	local d, r, DR = open(w)
	local r2 = P.rider(w, P.RIDER2)
	T.settle(w)
	P.open(w, d)
	book(w, r)
	P.reach(w, r, "ingroup")
	ok(DR.GiftRide(P.row(d, P.RIDER)), "a gift")
	P.finish(w, d, r)
	P.wait(w, 20, "the gift ride is over", function() return P.state(r) == "done" end)
	w:leave(P.RIDER)
	w:advance(5)
	book(w, r2)
	P.finish(w, d, r2)
	ok(DR.GiftRide(P.row(d, P.RIDER2)), "a gift after all")
	P.wait(w, 20, "the gift ride is over", function() return P.state(r2) == "done" end)
	P.stars(w, r2, 5)
	w:advance(10)
	eq(d.player.money, 1000000, "nobody paid")
end, "R 2, S:gift 2, S:arrived 2")
