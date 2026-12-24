local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function driver()
	local w = T.newWorld()
	local a = w:addClient("Ana Smith", { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	w:advance(1)
	a.W.Drive.SetOpt("autoTrade", false)
	a.W.Drive.SetOpen(true)
	w:advance(2)
	return w, a, a.W.Drive
end

local function queueBot(w, a, name)
	w:addBot(name, { spot = "Undercity" })
	a:chatEvent("CHAT_MSG_WHISPER", "u summoning?", name) -- (they wait for the click; "summon" alone is invited)
	w:advance(1)
	local c = a.W.Drive.customers[name:lower()]
	ok(c, name .. " is in the queue")
	return c
end

test("SettleShort: settles short-paid customer when acceptUnder is enabled", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", true)
	local c = queueBot(w, a, "Anita Lift")
	c.paid = 100
	ok(DR.Rank(c.state) < DR.Rank("paid"), "starts below paid")

	DR.SettleShort()
	ok(DR.Rank(c.state) >= DR.Rank("paid"), "settled to paid or higher")
	T.clean(w)
end)

test("SettleShort: does nothing when acceptUnder is disabled", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", false)
	local c = queueBot(w, a, "Anita Lift")
	c.paid = 100
	local before = c.state

	DR.SettleShort()
	eq(c.state, before, "state is unchanged when acceptUnder is false")
	T.clean(w)
end)

test("SettleShort: handles empty queue and skips zero-paid, prepaid, and paid", function()
	local w, a, DR = driver()
	DR.SetOpt("acceptUnder", true)

	DR.SettleShort()

	local unpaid = queueBot(w, a, "Anita Lift")
	unpaid.paid = 0
	local unpaidState = unpaid.state

	local prepaid = queueBot(w, a, "Testchar")
	prepaid.paid = 100
	prepaid.prepaid = true
	local prepaidState = prepaid.state

	local alreadyPaid = queueBot(w, a, "Bob Rider")
	alreadyPaid.paid = 100
	alreadyPaid.state = "paid"

	DR.SettleShort()
	eq(unpaid.state, unpaidState, "zero-paid customer is not settled")
	eq(prepaid.state, prepaidState, "prepaid customer is not settled")
	eq(alreadyPaid.state, "paid", "already-paid customer stays paid")
	T.clean(w)
end)
