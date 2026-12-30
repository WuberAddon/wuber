-- 3.0.0: the driver was paid and types /reload; the rider leaves the group while the driver has no window. The ride is still over and
-- counted once: the row comes back as "paid, left", for the thanks only (Drive/Core.lua restore).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN, FARE = P.RIDER2, 10000

local function lines(d)
	local n = 0
	for _, l in ipairs(d.W.db.drive.log.rides) do if tostring(l):lower():find(DAN:lower(), 1, true) then n = n + 1 end end
	return n
end
local function toDan(w) return #w:whispersTo(DAN) end
local function asks(w, d)
	w:botWhisper(DAN, d, "summon to ratchet pls")
	P.wait(w, 60, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
end
-- Dan is summoned and has paid; nobody has said thanks
local function paid()
	local w = T.newWorld()
	local d = P.driver(w, nil, { price = FARE })
	T.settle(w)
	P.open(w, d)
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	asks(w, d)
	P.cast(w, d, DAN)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 40, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	local dan = w:player(DAN)
	if not dan.trade then ok(w:openTrade(dan, d), "the trade opens") end
	w:advance(1)
	w:typeTradeMoney(dan, 1, 0, 0)
	w:advance(0.5)
	w:tradeAccept(dan)
	w:advance(0.5)
	if d.player.trade then w:tradeAccept(d) end
	P.wait(w, 5, "paid", function() return P.rowState(d, DAN) == "paid" end)
	eq(d.W.Drive.Stats().copper, FARE, "control: the fare is counted")
	eq(lines(d), 1, "control: one line in the log")
	return w, d
end
-- the /reload takes 8 s; left: Dan leaves the group in the middle of it
local function reload(w, d, left)
	if left then w:after(4, function() w:leave(DAN) end) end
	d = w:reload(d, { gap = 8 })
	w:advance(3)
	eq(w:player(DAN).group == nil, left, "control: whether Dan has left")
	return d
end
-- one trade, counted once; Dan owes nothing, is asked nothing and is not blocked
local function once(w, d, said)
	local DR = d.W.Drive
	eq(w.trades, 1, "one trade")
	eq(DR.Stats().copper, FARE, "the earnings hold the fare once")
	eq(DR.Stats().rides, 1, "one ride")
	eq(lines(d), 1, "one line in the log")
	eq(DR.LeftOwing(P.key(DAN)), nil, "nothing is owed")
	eq(DR.owing[P.key(DAN)], nil, "nothing is to be decided")
	eq(DR.leftUnpaid[P.key(DAN)], nil, "not one who left unpaid")
	eq(DR.db.blocklist[P.key(DAN)], nil, "not blocked")
	eq(toDan(w), said, "whispers to Dan")
	local n = DR.NextSummon()
	ok(not n or n.key ~= P.key(DAN), "nobody would summon Dan again")
end

test("v300 paid, then a /reload in which the rider leaves: the trade counts once, and the thanks can go out once", function()
	local w, d = paid()
	local said = toDan(w)
	d = reload(w, d, true)
	local c = P.row(d, DAN)
	ok(c and c.state == "paid" and c.gone, "the row is back as paid and left")
	eq(d.W.Drive.Due(c), 0, "and owes nothing")
	once(w, d, said)
	ok(tostring(d.W.Drive.Plan().title):find("^Thank Dan"), "the big button thanks Dan: " .. tostring(d.W.Drive.Plan().title))
	P.press(d)
	w:advance(5)
	once(w, d, said + 1)
	eq(P.row(d, DAN), nil, "after the thanks the row goes")
	w:advance(150)
	once(w, d, said + 1)
	T.clean(w)
end)

test("v300 paid, then a /reload in which the rider leaves: without a click the row goes by itself after two minutes, also over a second /reload", function()
	local w, d = paid()
	local said = toDan(w)
	d = reload(w, d, true)
	w:advance(20)
	d = w:reload(d, { gap = 8 })
	w:advance(3)
	ok(P.row(d, DAN) and P.row(d, DAN).gone, "still there for the thanks")
	once(w, d, said)
	w:advance(125)
	eq(P.row(d, DAN), nil, "two minutes later the row is gone")
	once(w, d, said)
	T.clean(w)
end)

test("v300 paid, then a /reload with the rider still in the group: the row is paid and not left", function()
	local w, d = paid()
	local said = toDan(w)
	d = reload(w, d, false)
	local c = P.row(d, DAN)
	ok(c and c.state == "paid" and not c.gone, "paid, in the group")
	once(w, d, said)
	T.clean(w)
end)

test("v300 paid, and the driver is back only minutes later: a rider who left meanwhile is not on the list any more", function()
	local w, d = paid()
	local said = toDan(w)
	w:after(4, function() w:leave(DAN) end)
	d = w:reload(d, { gap = 150 })
	w:advance(3)
	eq(P.row(d, DAN), nil, "no row")
	once(w, d, said)
	T.clean(w)
end)

test("v300 paid, then a /reload in which the rider leaves: Dan asks again and it is a new ride with a fare of its own", function()
	local w, d = paid()
	d = reload(w, d, true)
	w:move(DAN, "Orgrimmar")
	asks(w, d)
	local c = P.row(d, DAN)
	eq(c.paid or 0, 0, "nothing is paid for the new one")
	eq(d.W.Drive.Due(c), FARE, "it costs the fare")
	ok(not c.gone and not c.thanked, "nothing is left of the old one")
	eq(d.W.Drive.Stats().copper, FARE, "the first fare is counted once")
	T.clean(w)
end)
