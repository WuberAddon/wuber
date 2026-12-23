-- 2.9.6: a new ride's fare is worked out fresh: the WUBER HOUR fare of the last ride does not stay on the row. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, DAN = "Ana Smith", "Dan Miller"
local OWN = 30000

local function done(hour)
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, allowMissing = true })
	w:advance(1)
	local A = a.W.Drive
	A.SetOpt("autoTrade", false)
	A.SetPrice(OWN)
	A.SetOpen(true)
	w:addBot(DAN, { spot = "Undercity" })
	w:advance(2)
	local on = hour
	A.WuberHourActive = function() return on end
	A.Request(DAN, "manual", "summon pls")
	w:advance(1)
	local c = A.customers[DAN:lower()]
	eq(c and c.price, hour and a.W.WUBER_HOUR_PRICE or OWN, "setup: the first ride's fare")
	eq(c.wuberHour == true, hour, "setup: a WUBER HOUR ride or not")
	w:group({ ANA, DAN })
	w:advance(1)
	c.paid = c.price
	A.SetState(c, "arrived") A.SetState(c, "paid") A.SetState(c, "done")
	w:advance(5)
	return w, a, A, c, function(v) on = v end
end

test("new ride fare 296: a rider who asks again after WUBER HOUR pays the driver's own price", function()
	local w, a, A, c, hour = done(true)
	hour(false)
	A.Request(DAN, "manual", "summon pls")
	w:advance(1)
	eq(A.customers[c.key], c, "setup: the same row")
	eq(c.price, OWN, "the driver's own price")
	eq(c.wuberHour, nil, "no WUBER HOUR ride")
	T.clean(w)
end)

test("new ride fare 296: during WUBER HOUR the next ride has its fare too", function()
	local w, a, A, c, hour = done(false)
	hour(true)
	A.Request(DAN, "manual", "summon pls")
	w:advance(1)
	eq(c.price, a.W.WUBER_HOUR_PRICE, "the hour's fare")
	ok(c.wuberHour, "a WUBER HOUR ride")
	T.clean(w)
end)
