-- Taxi ideas A (2.6.0): the red overpay line under the rider's trade strip when the gold typed is 3 times what is due
-- (the fare plus the tip) or more. Read only: it never blocks the trade or changes the gold.
-- Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local MIA = "Mia Runner"

local function setup()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR)
	w:advance(15)
	return w, r
end

local function ride(r, over)
	local x = { id = "r6", driver = MIA, driverKey = "mia runner", dest = "Undercity", price = 5000, state = "arrived",
		at = r.env.GetTime(), payee = MIA, payto = "Mia", summoner = MIA, service = "Mia's Rides" }
	for k, v in pairs(over or {}) do x[k] = v end
	r.W.ride = x
	return x
end

local function has(r, text) return #r:findText(text, nil, true) > 0 end
local function texts(r) return T.list(r:visibleTexts()):sub(1, 500) end

local function openTradeWith(w, r, name)
	if not w:player(name) then w:addBot(name, { spot = "Orgrimmar" }) end
	H.state[r.env.TradeFrame].shown = true
	ok(w:openTrade(w:player(name), r.player), name .. " opens the trade")
	w:advance(1.5)
end

test("taxi A overpay: OverpayLine is nil under 3 times what is due, and a line at 3 times or more", function()
	local w, r = setup()
	local UI = r.W.UI
	r.W.db.tipPct = 10
	local rv = { price = 5000, raw = {} }
	eq(UI.PayTotal(rv), 5500, "control: 50s fare + 5s tip")
	eq(UI.OVERPAY_TIMES, 3, "three times")
	eq(UI.OverpayLine(rv, 0), nil, "nothing typed")
	eq(UI.OverpayLine(rv, 5500), nil, "the right amount")
	eq(UI.OverpayLine(rv, 16499), nil, "just under 3 times")
	local line = UI.OverpayLine(rv, 16500)
	ok(line ~= nil, "3 times: a line")
	eq(line, "Check the gold: you typed 1g 65s, but 55s is due.", "the words")
	ok(UI.OverpayLine(rv, 500000) ~= nil, "50g for a 55s ride")
	eq(UI.OverpayLine({ price = 0, raw = {} }, 500000), nil, "nothing due: no line")
	eq(UI.OverpayLine(nil, 500000), nil, "no ride: no line")
	T.clean(w)
end)

test("taxi A overpay: typing 50g into the driver's trade shows the red line; fixing it takes it away; the trade is never touched", function()
	local w, r = setup()
	r.W.db.tipPct = 0
	ride(r)
	openTradeWith(w, r, MIA)
	ok(has(r, "Wuber: Pay Mia."), "control: the strip shows: " .. texts(r))
	ok(not has(r, "Check the gold"), "nothing typed: no red line")
	w:typeTradeMoney(r, 50, 0, 0)
	w:advance(0.5)
	ok(has(r, "Check the gold: you typed 50g, but 50s is due."), "50g typed: the red line: " .. texts(r))
	eq(r.env.GetPlayerTradeMoney(), 500000, "the gold stays as the rider typed it")
	w:typeTradeMoney(r, 0, 50, 0)
	w:advance(0.5)
	ok(not has(r, "Check the gold"), "50s typed: the line is gone")
	ok(has(r, "Wuber: Pay Mia."), "the strip stays")
	w:typeTradeMoney(r, 1, 50, 0)
	w:advance(0.5)
	ok(has(r, "Check the gold"), "1g 50s is 3 times 50s: the line again")
	eq(#w.violations, 0, "no protected call: " .. tostring(w.violations[1]))
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	w:tradeCancel(w:player(MIA))
	w:advance(1)
	ok(not has(r, "Check the gold"), "the trade closed: the line is gone with the strip")
	T.clean(w)
end)

test("taxi A overpay: a stranger's trade gets no red line, and typing there adds no second warning toast", function()
	local w, r = setup()
	ride(r)
	local said = {}
	local toast = r.W.UI.Toast
	r.W.UI.Toast = function(text, ...) said[#said + 1] = tostring(text) return toast(text, ...) end
	openTradeWith(w, r, "Sly Fox")
	local before = #said
	ok(before >= 1, "control: the stranger warning")
	w:typeTradeMoney(r, 50, 0, 0)
	w:advance(0.5)
	eq(#said, before, "no further toast while typing")
	ok(not has(r, "Check the gold"), "no red line under a stranger's trade")
	T.clean(w)
end)
