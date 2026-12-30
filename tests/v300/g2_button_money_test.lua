-- 3.0.0: what the earnings say: gold on a ride that cost nothing is a tip, gold that went back to a rider is not taken, a ride counts
-- once and for the Warlock whose it was.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/v3_guild_rides/lib.lua")(T)
local DAN = G.DAN
local function totals(s) return s.DR.LogTotals(0) end

test("v300 earnings: a tip on a ride the driver gave away is a tip, in the totals and for that customer", function()
	local s = G.scene({ guild = false })
	local c = G.join(s)
	ok(s.DR.GiftRide(c), "a gift")
	G.cast(s) G.land(s)
	s.DR.Do("PAID", DAN, 20000)
	s.w:advance(1)
	local t = totals(s)
	eq(t.rides, 1, "one ride")
	eq(t.copper, 20000, "the gold")
	eq(t.tips, 20000, "all of it a tip")
	eq(s.DR.db.stats.tips, 20000, "in the lifetime count too")
	eq(s.DR.ShiftSummary().tips, 20000, "and in the shift")
	local f = s.DR.CustomerFacts(DAN)
	eq(f.tipTotal, 20000, "the customer's page")
	eq(f.lastTip, nil, "which says nothing of \"no tip\"")
	s.DR.Remove(c, "done")
	eq(s.DR.RecentRides(DAN).rides[1].tip, 20000, "the list of their rides")
	T.clean(s.w)
end)

test("v300 earnings: a fare paid in full while the gift was still held is a fare", function()
	local s = G.scene({ guild = false })
	local c = G.join(s)
	ok(s.DR.GiftRide(c, true), "clicked")
	s.DR.Do("PAID", DAN, G.FARE)
	s.w:advance(1)
	eq(c.gifted, nil, "control: not given")
	eq(totals(s).tips, 0, "no tip")
	eq(s.DR.db.stats.tips, 0, "nor in the lifetime count")
	ok(G.lines(s)[1]:find(",1$"), "a paid ride: " .. G.lines(s)[1])
	T.clean(s.w)
end)

test("v300 earnings: a guild ride on the house, a tip after they left the group: the same ride, and a tip", function()
	local s = G.scene({ wuber = true })
	G.ride(s)
	eq(#G.lines(s), 1, "control: the ride's own line")
	G.leave(s, nil, 5)
	s.DR.Do("PAID", DAN, 10000)
	s.w:advance(1)
	eq(#G.lines(s), 1, "no second line")
	local t = totals(s)
	eq(t.rides, 1, "one ride") eq(t.copper, 10000, "the gold") eq(t.tips, 10000, "a tip")
	T.clean(s.w)
end)

test("v300 earnings: marked as paid for a Warlock of the crew without Wuber: their ride, not one of mine", function()
	local s = G.scene({ guild = false })
	local c = G.ride(s)
	s.DR.PayeeKey = function() return "bea jones" end
	s.DR.FareOpen = function() return false end
	local before = s.DR.db.stats and s.DR.db.stats.rides or 0
	s.DR.MarkPaid(c)
	s.w:advance(1)
	ok(c.state == "paid" or c.state == "done", "control: settled: " .. c.state)
	eq(#s.d.W.db.drive.log.team, 1, "on the crew's list")
	eq(s.DR.db.stats and s.DR.db.stats.rides or 0, before, "not in my count")
	T.clean(s.w)
end)

for _, part in ipairs({ false, true }) do
	test("v300 earnings: gold paid before the ride and handed back " .. (part and "in part" or "in full") .. " is not taken, and not shared out", function()
		local s = G.scene({ guild = false })
		G.join(s)
		s.DR.Do("PAID", DAN, G.FARE)
		s.w:advance(1)
		eq(s.DR.session.copper, G.FARE, "control") eq(s.DR.cut.gold, G.FARE, "control")
		local back = part and 10000 or G.FARE
		s.DR.GaveBack(G.key(DAN), back, true)
		s.w:advance(1)
		local left = G.FARE - back
		eq(s.DR.session.copper, left, "this session")
		eq(s.DR.db.stats.copper, left, "ever")
		eq(totals(s).copper, left, "the log")
		eq(totals(s).rides, part and 1 or 0, "rides in it")
		eq(s.DR.cut.gold, left, "the crew's split")
		eq(s.DR.cut.held[s.d.W.myKey], left, "and what this window holds of it")
		s.DR.Do("PAID", DAN, back)
		s.w:advance(1)
		eq(totals(s).copper, G.FARE, "paid again: once") eq(totals(s).rides, 1, "one ride")
		eq(s.DR.cut.gold, G.FARE, "in the split too")
		T.clean(s.w)
	end)
end
