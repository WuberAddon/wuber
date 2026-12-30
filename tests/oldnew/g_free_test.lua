-- The same messages as main: rides nobody pays for: a crew member's, a guild ride on the house, a ride made a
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

X.same("free rides: a crew member's, a guild ride on the house", function(w)
	local d, r, DR = open(w)
	local mate = P.rider(w, P.RIDER2)
	w:setGuild(P.DRIVER, "Portal Works")
	w:setGuild(P.RIDER2, "Portal Works")
	T.settle(w)
	DR.SetOpt("guildHouse", true)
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
	for _ = 1, 6 do P.press(d) w:advance(3) end
	P.idle(w, 20)
	eq(d.player.money, 1000000, "nobody paid")
	eq(r.player.money + mate.player.money, 1000000, "nobody paid")
end, "R 2, A 2, S:crew, S:gift, S:arrived")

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

-- (3.0.0) A guild ride is free only when it was booked through Wuber, and the rider joins with the driver's yes, so its messages leave a
-- moment later and in another order than main's. Above those rules are kept quiet and every message is compared; here they are at work,
-- and the ride must end as main's does: one request, one yes, no trade, no gold, the same groups, casts and books.
T.test("free rides: a guild ride on the house ends as with main: one yes, one summon, no trade, nobody pays, the same books", function()
	X.withOld(function()
		local rec = {}
		for _, side in ipairs({ "old", "new" }) do
			local w = X.world({ all = side }) -- (X.play would keep these rules quiet: X.LATER)
			X.act(w, function(w)
				local d, r, DR = open(w)
				w:setGuild(P.DRIVER, "Portal Works")
				w:setGuild(P.RIDER, "Portal Works")
				T.settle(w)
				DR.SetOpt("guildHouse", true)
				P.open(w, d)
				book(w, r)
				P.finish(w, d, r)
				eq(r.W.ride.guildRide, true, side .. ": a guild ride")
				w:leave(P.RIDER)
				P.idle(w, 20)
				eq(d.player.money .. " " .. r.player.money, "1000000 500000", side .. ": nobody paid")
			end, side)
			T.clean(w)
			local kinds = X.kinds(w)
			eq(table.concat({ kinds.R or 0, kinds.A or 0, kinds.N or 0, kinds.C or 0, kinds.L or 0, kinds["S:arrived"] or 0, kinds["S:paid"] or 0 }, " "), "1 1 0 0 1 1 0",
				side .. ": requests, yes, no, cancels, landings, arrivals, payments")
			ok((kinds["S:gift"] or 0) >= 1, side .. ": the rider is told that it is a gift")
			eq(#w.tradeSteps, 0, side .. ": no trade window")
			rec[side] = table.concat(X.record(w).last, "\n")
		end
		eq(rec.new, rec.old, "how it ended")
	end)
end)
