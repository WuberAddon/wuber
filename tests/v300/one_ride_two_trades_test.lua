-- 3.0.0: a fare paid in two trades is one ride in the driver's earnings, and a tip in a second trade is a tip. Gold marked paid by hand
-- and then traded counts once, as in the counts "ever".
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local DAN = P.RIDER2

local function landed()
	local w = T.newWorld()
	local d = P.driver(w)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetOpt("autoTrade", false)
	local dan = w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 40, "Dan joins", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands", function() return P.rowState(d, DAN) == "arrived" end)
	return w, d, dan
end
local function trade(w, d, from, silver)
	ok(w:openTrade(from, d), "a trade")
	w:typeTradeMoney(from, math.floor(silver / 100), silver % 100, 0)
	w:advance(0.5)
	w:tradeAccept(from)
	w:advance(0.1)
	w:tradeAccept(d)
	w:advance(2)
end
-- every place that counts rides says the same
local function counts(d, rides, copper, tips)
	local DR = d.W.Drive
	local t, sum = DR.LogTotals(DR.LogSince("today")), DR.ShiftSummary()
	eq(t.rides, rides, "rides today")
	eq(t.copper, copper, "gold today")
	eq(t.tips, tips, "tips today")
	eq(sum.rides, rides, "rides of the shift")
	eq(sum.tips, tips, "tips of the shift")
	eq(DR.EarningsRecords().rides, rides, "rides ever")
	eq(DR.Heatmap().rides, rides, "rides by the hour")
	local n = 0
	for _, h in pairs(DR.Hours("today")) do n = n + h.rides end
	eq(n, rides, "rides by the hour of today")
	eq(DR.TonightRides(), rides, "rides tonight")
	eq((DR.RidersHelped()), rides, "riders helped")
	eq(DR.MedalStats().paidRides, rides, "rides for the medals")
	eq(DR.DrivenSoFar().rides, rides, "driven so far")
	eq(d.W.Mod("Core.Wrapped").Week(d.env.time()).summons, rides, "rides of the week")
	eq(DR.Stats().rides, rides, "the count ever")
	eq(DR.Stats().copper, copper, "the gold ever")
end

test("v300 one ride, two trades: a fare in two parts is one ride, and what is over it is the tip", function()
	local w, d, dan = landed()
	trade(w, d, dan, 60)
	eq(P.rowState(d, DAN), "arrived", "40s are still due")
	trade(w, d, dan, 60)
	eq(P.rowState(d, DAN), "paid", "paid")
	counts(d, 1, 12000, 2000)
	T.clean(w)
end)

test("v300 one ride, two trades: a tip in a second trade is no second ride", function()
	local w, d, dan = landed()
	trade(w, d, dan, 100)
	trade(w, d, dan, 50)
	counts(d, 1, 15000, 5000)
	T.clean(w)
end)

test("v300 one ride, two trades: marked paid by hand and traded after it", function()
	local w, d, dan = landed()
	d.W.Drive.MarkPaid(P.row(d, DAN))
	w:advance(1)
	trade(w, d, dan, 100)
	counts(d, 1, 10000, 0)
	T.clean(w)
end)

test("v300 one ride, two trades: the next ride of the same rider counts, also when they leave before they pay", function()
	local w, d, dan = landed()
	trade(w, d, dan, 100)
	eq(P.rowState(d, DAN), "paid")
	w:leave(DAN)
	w:advance(2)
	w:move(DAN, "Orgrimmar")
	w:botWhisper(DAN, d, "summon to Ratchet pls")
	P.wait(w, 60, "Dan joins again", function() return P.rowState(d, DAN) == "joined" end)
	P.cast(w, d, DAN)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.wait(w, 30, "Dan lands again", function() return P.rowState(d, DAN) == "arrived" end)
	w:leave(DAN)
	w:advance(2)
	trade(w, d, dan, 100)
	counts(d, 2, 20000, 0)
	T.clean(w)
end)

test("v300 one ride, two trades: only a line that says so goes on with a ride, and only soon after it", function()
	local w = T.newWorld()
	local d = T.driver(w, T.BOB)
	T.settle(w)
	local DR, t = d.W.Drive, d.env.time() - 7200
	local l = DR.Log()
	local function line(at, copper, name, mark) l.rides[#l.rides + 1] = ("%d,%d,%s,Ratchet,t,10000%s"):format(t + at, copper, name, mark and "," .. mark or "") end
	line(0, 5000, "Dan Miller", "1")
	line(5, 10000, "Eve Moss", "1")
	line(60, 5000, "Dan Miller", "0") -- the rest of Dan's
	line(70, 10000, "Eve Moss") -- an older Wuber's line says nothing: a ride, as before
	line(80, 10000, "Cam Helper", "0") -- nobody's second payment
	line(3600, 10000, "Dan Miller", "0") -- an hour later
	eq(DR.LogTotals(0).rides, 5)
	-- a mate of the crew took the rest
	l.team[#l.team + 1] = ("%d,5000,Eve Moss,Ratchet,bob,bob,0"):format(t + 90)
	eq(DR.LogTotals(0, "crew").rides, 5, "with the crew")
	eq(DR.LogTotals(0, "crew").copper, 55000)
	T.clean(w)
end)
