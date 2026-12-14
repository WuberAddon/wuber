-- A rider pays less than the price: what the driver is asked to say, and what the two switches take away
-- ("Count a smaller payment as paid" in Settings, and "/wuber drive remind off").
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- a landed rider who owes 1g and hands over 50s; before(DR) sets the driver up first
local function paidHalf(before)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 500000 })
	T.settle(w)
	local DR = d.W.Drive
	DR.char().price = 10000
	if before then before(DR) end
	T.goOnline(d)
	w:advance(1)
	w:botWhisper(TESTCHAR, d, "summon")
	w:advance(1)
	if not r.W.InGroup() then
		w:invite(d, TESTCHAR)
		w:advance(0.5)
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(TESTCHAR, "Orgrimmar")
	DR.Do("ARRIVED", TESTCHAR)
	w:advance(1)
	local k = d.W.Key(TESTCHAR)
	local c = DR.customers[k]
	ok(c, "the rider is on the list")
	c.price = 10000
	ok(w:openTrade(r, d), "trade opened")
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	w:advance(2)
	eq(c.paid, 5000, "half of the price came in")
	return w, d, r, c, k
end

-- everything that would ask the driver to tell the rider they paid short
local function asked(d)
	local DR = d.W.Drive
	local found = {}
	for _, p in ipairs(DR.Pending()) do
		if p.kind == "short" or p.kind == "pay" then found[#found + 1] = "whisper " .. p.kind end
	end
	local plan = DR.Plan()
	local text = table.concat({ tostring(plan.macrotext or ""), tostring(plan.say or ""), tostring(plan.title or ""),
		tostring(plan.sub or ""), tostring(plan.box and plan.box.kind or "") }, "\n")
	for _, word in ipairs({ "remaining", "the rest is due", "Paid too little", "short" }) do
		if text:find(word, 1, true) then found[#found + 1] = "button: " .. word end
	end
	return table.concat(found, ", ")
end

local function toldShort(d)
	for _, p in ipairs(d.W.Drive.Pending()) do
		if p.kind == "short" then return true end
	end
	return false
end

test("underpaid: with the switches as they come, the driver is still asked to tell the rider", function()
	local w, d, _, c = paidHalf()
	ok(c.short, "the row knows the payment was short")
	ok(toldShort(d), "the whisper for the rest is owed: " .. asked(d))
	eq(c.state, "arrived", "not paid yet")
	T.clean(w)
end)

test("underpaid: a smaller payment counted as paid from the start asks nothing", function()
	local w, d, _, c = paidHalf(function(DR) DR.SetOpt("acceptUnder", true) end)
	eq(asked(d), "", "no prompt")
	eq(c.state, "paid", "the ride is paid")
	T.clean(w)
end)

test("underpaid: switching it on after the short trade settles that ride", function()
	local w, d, _, c = paidHalf()
	ok(toldShort(d), "control: asked before the switch")
	local DR = d.W.Drive
	local rides = DR.session.rides
	DR.SetOpt("acceptUnder", true)
	eq(asked(d), "", "no prompt at once")
	eq(c.state, "paid", "the ride is paid")
	eq(c.short, nil, "no longer short")
	eq(DR.session.rides, rides + 1, "counted once")
	w:advance(30)
	eq(asked(d), "", "none later either")
	eq(DR.session.rides, rides + 1, "still once")
	T.clean(w)
end)

test("underpaid: the chat command does the same as the Settings switch", function()
	local w, d, _, c = paidHalf()
	d:slash("/wuber drive under on")
	eq(asked(d), "", "no prompt")
	eq(c.state, "paid", "the ride is paid")
	T.clean(w)
end)

test("underpaid: the saved switch is read after /reload, and a saved short ride is settled", function()
	local w, d, _, _, k = paidHalf()
	-- as an earlier version left it: the switch on in the saved settings, the ride still marked short
	d.W.Drive.opts().acceptUnder = true
	local d2 = w:reload(d)
	w:advance(3)
	local DR = d2.W.Drive
	eq(DR.opts().acceptUnder, true, "the saved choice is kept")
	eq(asked(d2), "", "no prompt")
	local c = DR.customers[k]
	eq(c and c.state, "paid", "the ride is paid")
	T.clean(w)
end)

test("underpaid: reminders off (/wuber drive remind off) stops the ask for the rest too", function()
	local w, d, r, c = paidHalf(function(DR) DR.SetOpt("remindPay", false) end)
	eq(asked(d), "", "no prompt")
	w:advance(40)
	eq(asked(d), "", "none later either")
	eq(c.state, "arrived", "the ride stays open: the rider still owes")
	eq(d.W.Drive.Due(c), 5000, "half is still due")
	ok(w:openTrade(r, d), "the rider can pay the rest")
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	w:advance(2)
	eq(c.state, "paid", "and then the ride is paid")
	T.clean(w)
end)

test("underpaid: reminders switched off after the short trade take the prompt away", function()
	local w, d = paidHalf()
	ok(toldShort(d), "control: asked before")
	d:slash("/wuber drive remind off")
	eq(asked(d), "", "no prompt")
	d:slash("/wuber drive remind on")
	ok(toldShort(d), "on again: asked as before")
	T.clean(w)
end)
