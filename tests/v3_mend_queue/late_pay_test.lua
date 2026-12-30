-- Who left owing and pays the whole fare later is not blocked for not paying any more, however late (Wuber/Drive/Mail.lua). A part of it, or
-- a block for another reason or by the driver's own hand, changes nothing.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local KEY = "wuber testcharacter"

-- the rider landed, left without paying, is blocked for it, and three minutes have gone by
local function leftLongAgo()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet" })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	r.player.money = 500000
	T.settle(w) T.goOnline(d) w:advance(5)
	local DR = d.W.Drive
	DR.SetOpt("autoTrade", false)
	r.W.db.autoAccept = false
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(1)
	r.W.UI.Toggle(true) w:advance(2.5)
	r:clickText("Accept invite") w:advance(1)
	DR.Do("CAST", TESTCHAR) w:advance(1)
	w:summon(d, TESTCHAR) w:advance(1)
	r:clickText("Accept summon") w:advance(3)
	eq(DR.Find(TESTCHAR).state, "arrived", "control: the rider landed")
	local due = DR.Due(DR.Find(TESTCHAR))
	r.env.C_PartyInfo.LeaveParty()
	w:advance(DR.LEFT_KEEP + 60)
	local e = DR.BlockEntry(KEY)
	ok(e and e.reason:find(DR.NONPAY_REASON, 1, true), "control: blocked for not paying")
	eq(DR.MailRecord(TESTCHAR).due, due, "control: the debt is noted")
	return w, d, r, DR, due
end
local function pay(w, d, r, copper)
	eq(w:openTrade(r, d), true, "control: a trade")
	w:tradeMoney(r, copper)
	w:tradeAccept(d) w:tradeAccept(r)
	w:advance(3)
end

test("late fare: paid in full three minutes after leaving: no debt, no block, and the next ride can be booked", function()
	local w, d, r, DR, due = leftLongAgo()
	pay(w, d, r, due)
	eq(DR.MailRecord(TESTCHAR), nil, "nothing owed")
	eq(DR.BlockEntry(KEY), nil, "not blocked")
	w:move(TESTCHAR, "Orgrimmar")
	w:advance(2)
	r.W.ClearRide()
	w:advance(1)
	r.W.RequestRide("anita lift")
	w:advance(1)
	T.take(d)
	w:advance(4)
	local c = DR.customers[KEY]
	ok(c and c.state ~= "lead", "their next ride is taken: " .. tostring(c and c.state))
	T.clean(w)
end)

test("late fare: a part of it leaves the block, the rest lifts it", function()
	local w, d, r, DR, due = leftLongAgo()
	pay(w, d, r, due - 2000)
	eq(DR.MailRecord(TESTCHAR).due, 2000, "the rest is still owed")
	ok(DR.BlockEntry(KEY), "still blocked")
	pay(w, d, r, 2000)
	eq(DR.BlockEntry(KEY), nil, "all of it paid")
	T.clean(w)
end)

test("late fare: a block for another reason, or by the driver's own hand, stays", function()
	for _, how in ipairs({ "reason", "hand" }) do
		local w, d, r, DR, due = leftLongAgo()
		if how == "reason" then
			DR.Blacklist(TESTCHAR, "rude in chat")
		else
			DR.Blacklist(TESTCHAR, DR.NONPAY_REASON .. " (1g)", false, nil, true, true)
		end
		pay(w, d, r, due)
		eq(DR.MailRecord(TESTCHAR), nil, how .. ": nothing owed")
		ok(DR.BlockEntry(KEY), how .. ": the block stays")
		T.clean(w)
	end
end)
