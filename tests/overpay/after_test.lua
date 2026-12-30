-- UI.Overpay after the trade (version 3): the note and the chat line of the rider who paid far too much and of the driver whose window got the
-- gold, once a trade, gone by itself. And the chat line of a rider blocked by Wuber itself for not paying. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR
local DAN, EVE = "Dan Miller", "Eve Moss"
local PRICE = 10000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function note(c)
	local f = c.W.UI.OverpayNote()
	return f and H.visible(f) and f or nil
end
local function lines(c, what)
	local n, last = 0, nil
	for _, l in ipairs(c.chatLines) do if tostring(l):find(what, 1, true) then n, last = n + 1, l end end
	return n, last
end
local PAID, GOT = "You paid ", " paid you "
local function trade(w, a, b, copper, cancel)
	ok(w:openTrade(a, b), "a trade")
	w:advance(0.5)
	w:typeTradeMoney(b, 0, 0, copper)
	w:advance(0.5)
	if cancel then
		w:tradeCancel(b)
	else
		w:tradeAccept(b)
		w:tradeAccept(a)
	end
	w:advance(4)
end

-- a driver and a rider with Wuber, the rider in the group (landed: at the driver's)
local function both(order, landed, prepare)
	local w = T.newWorld()
	w.tradeOrder = order
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, TESTCHAR, { spot = "Ratchet", money = 3000000 })
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	T.goOnline(d, { price = PRICE })
	w:advance(5)
	r.W.db.tipPct = 0
	if prepare then prepare(w, d, r) end
	local ride = ok(r.W.RequestRide(key(ANITA)), "asked") or r.W.ride
	w:advance(1)
	d.W.AcceptRequest(ride.id, 5)
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then r.env.AcceptGroup() w:advance(1) end
	eq(ride.price, PRICE, "control: the fare")
	if landed then
		w:move(TESTCHAR, "Orgrimmar")
		d.W.Drive.Do("ARRIVED", TESTCHAR)
		w:advance(1)
	else
		w:move(ANITA, "Ratchet") -- (they meet before the summon)
		w:advance(1)
		eq(ride.state, "ingroup", "control: not summoned yet")
	end
	return w, d, r, ride
end

-- a driver alone and riders with no Wuber, in the group
local function plain(names)
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	for _, n in ipairs(names) do w:addBot(n, { spot = "Ratchet", class = "WARRIOR", acceptsInvites = false }) end
	T.settle(w)
	d.W.Drive.SetOpt("autoTrade", false)
	T.goOnline(d, { price = PRICE })
	local all = { ANITA }
	for _, n in ipairs(names) do all[#all + 1] = n end
	w:group(all)
	w:advance(1)
	for _, n in ipairs(names) do
		d.W.Drive.Do("ADD", n)
		w:move(n, "Orgrimmar")
		d.W.Drive.Do("ARRIVED", n)
	end
	w:advance(1)
	return w, d, d.W.Drive
end

test("overpay after: 85g for 1g - a note and one chat line for each of the two, once, in every order the game ends a trade", function()
	for _, order in ipairs({ "recorded", "real", "closeMoneyLine", "old" }) do
		local w, d, r = both(order ~= "recorded" and order or nil, true)
		trade(w, d, r, 850000)
		local M = r.W.Money
		local a, b = note(r), note(d)
		ok(a, order .. ": the rider's note") ok(b, order .. ": the driver's note")
		eq(a.gold.text.wuberText, M(850000)) eq(b.gold.text.wuberText, M(850000))
		eq(a.line.text.wuberText, "You paid Anita Lift 85g, not 1g.", order)
		eq(a.ask.text.wuberText, "Not a tip? Ask for 84g back.", order)
		eq(b.line.text.wuberText, r.W.ShowName(TESTCHAR, "rider", "as") .. " paid you 85g, not 1g.", order)
		eq(b.ask.text.wuberText, "Not a tip? Hand back 84g.", order)
		local n, line = lines(r, PAID)
		eq(n, 1, order .. ": one line in the rider's chat")
		ok(line:find("85g", 1, true) and line:find("1g", 1, true) and line:find("84g", 1, true) and line:find("Anita", 1, true), line)
		n, line = lines(d, GOT)
		eq(n, 1, order .. ": one line in the driver's chat")
		ok(line:find("85g", 1, true) and line:find("1g", 1, true) and line:find("84g", 1, true), line)
		w:advance(22)
		eq(note(r), nil, order .. ": the rider's has gone by itself") eq(note(d), nil, order .. ": the driver's too")
		w:advance(60)
		eq(lines(r, PAID), 1, order .. ": never again") eq(lines(d, GOT), 1)
		eq(note(r), nil) eq(note(d), nil)
		T.clean(w)
	end
end)

test("overpay after: it stays 20 seconds, a click closes it earlier, but not one made as it came", function()
	local w, d, r = both(nil, true)
	trade(w, d, r, 850000)
	w:advance(12)
	ok(note(r) and note(d), "still there after more than 15 seconds")
	r:clickOn(note(r))
	w:advance(0.5)
	eq(note(r), nil, "a click closes it")
	ok(note(d), "the driver's is their own")
	T.clean(w)
	w, d, r = both(nil, true)
	ok(w:openTrade(d, r))
	w:typeTradeMoney(r, 85) w:tradeAccept(r) w:tradeAccept(d)
	for _ = 1, 60 do
		if note(d) then break end
		w:advance(0.1)
	end
	d:clickOn(ok(note(d), "it comes") or note(d))
	w:advance(0.1)
	ok(note(d), "a click for something else, as it came")
	T.clean(w)
end)

test("overpay after: the fare, a good tip, a trade called off and gold spent elsewhere are none", function()
	for _, o in ipairs({ { "the fare", PRICE }, { "a good tip", 50000 }, { "called off", 850000, true } }) do
		local w, d, r = both(nil, true)
		trade(w, d, r, o[2], o[3])
		if o[3] then
			r.player.money = r.player.money - 850000
			r:fire("PLAYER_MONEY")
			w:advance(2)
		end
		eq(note(r), nil, o[1]) eq(note(d), nil, o[1])
		eq(lines(r, PAID), 0, o[1]) eq(lines(d, GOT), 0, o[1])
		T.clean(w)
	end
end)

test("overpay after: a fare paid in two parts - the second is held against what was left; paid early counts too", function()
	local w, d, r = both(nil, true)
	trade(w, d, r, 5000)
	eq(note(r), nil, "a part") eq(note(d), nil)
	trade(w, d, r, 350000)
	eq(note(r).line.text.wuberText, "You paid Anita Lift 35g, not 50s.")
	eq(note(r).ask.text.wuberText, "Not a tip? Ask for 34g 50s back.")
	eq(note(d).ask.text.wuberText, "Not a tip? Hand back 34g 50s.")
	T.clean(w)
	w, d, r = both(nil, false)
	trade(w, d, r, 850000)
	ok(note(r), "early: the rider") ok(note(d), "early: the driver")
	eq(lines(r, PAID), 1) eq(lines(d, GOT), 1)
	T.clean(w)
end)

test("overpay after: a second trade once the fare is paid is a gift, not a slip of the hand", function()
	local w, d, r = both(nil, true)
	trade(w, d, r, PRICE)
	local M, ride = r.W.Mod("UI.Overpay"), { price = PRICE, driver = ANITA }
	ok(M.Rider(ride, 850000, ANITA), "control")
	ride.paid, ride.paidSoFar = PRICE, PRICE
	eq(M.Rider(ride, 850000, ANITA), nil, "the ride is paid")
	trade(w, d, r, 850000)
	eq(note(r), nil) eq(note(d), nil)
	eq(lines(r, PAID), 0) eq(lines(d, GOT), 0)
	T.clean(w)
end)

test("overpay after: a rider without Wuber - the driver's note works alone", function()
	local w, d, DR = plain({ DAN })
	trade(w, d, w:player(DAN), 850000)
	eq(DR.customers[key(DAN)] and DR.customers[key(DAN)].paid, 850000, "control: counted")
	eq(note(d).line.text.wuberText, "Dan Miller paid you 85g, not 1g.")
	eq(note(d).ask.text.wuberText, "Not a tip? Hand back 84g.")
	eq(lines(d, GOT), 1)
	T.clean(w)
end)

test("overpay after: one trade for several riders is none, and far too much for all of them is one", function()
	local names = { DAN, EVE, "Fay Reed", "Gus Lane" }
	for _, o in ipairs({ { 120000, false }, { 850000, true } }) do
		local w, d = plain(names)
		trade(w, d, w:player(DAN), o[1])
		eq(note(d) ~= nil, o[2], "four owe 4g together, paid " .. o[1])
		eq(lines(d, GOT), o[2] and 1 or 0)
		T.clean(w)
	end
	local w, d = plain({ DAN })
	trade(w, d, w:player(DAN), 120000)
	ok(note(d), "control: 12g from the only rider is one")
	T.clean(w)
end)

test("overpay after: two at once are shown one after the other", function()
	local w, d = plain({ DAN, EVE })
	trade(w, d, w:player(DAN), 850000)
	trade(w, d, w:player(EVE), 950000)
	ok(note(d).line.text.wuberText:find("Dan", 1, true), "the first stays")
	eq(lines(d, GOT), 2, "both in the chat at once")
	w:advance(18)
	ok(note(d).line.text.wuberText:find("Eve", 1, true), "then the second")
	w:advance(22)
	eq(note(d), nil, "then none")
	T.clean(w)
end)

test("overpay after: BALLER MODE and a chosen tip are what the rider meant to pay", function()
	local w, d, r, ride = both(nil, true)
	ride.price = PRICE
	ok(r.W.SetBaller(true), "BALLER MODE")
	w:advance(2)
	r.W.db.tipPct = 0
	trade(w, d, r, r.W.UI.PayTotal(ride))
	eq(note(r), nil, "the rider") eq(note(d), nil, "the driver")
	T.clean(w)
	-- (half of the fare is paid: the rest and the 5g on top are 11 times what is left, and just what their Wuber asked for)
	w, d, r, ride = both(nil, true)
	trade(w, d, r, 5000)
	ok(r.W.SetBaller(true), "BALLER MODE")
	w:advance(2)
	eq(r.W.UI.PayTotal({ price = PRICE, raw = ride }), 55000, "control")
	trade(w, d, r, 55000)
	eq(note(r), nil, "the rider") eq(note(d), nil, "the driver")
	T.clean(w)
end)

test("overpay after: a gift is none, on both screens", function()
	local w, d, r = both(nil, true)
	local c = d.W.Drive.customers[key(TESTCHAR)]
	ok(d.W.Drive.GiftRide(c), "gifted")
	w:advance(30)
	trade(w, d, r, 850000)
	eq(note(r), nil) eq(note(d), nil)
	eq(lines(r, PAID), 0) eq(lines(d, GOT), 0)
	T.clean(w)
end)

test("overpay after: a /reload of either with the trade open or done - each is told once", function()
	local w, d, r = both(nil, true)
	ok(w:openTrade(d, r))
	w:advance(0.5)
	local d2, r2 = w:reload(d), w:reload(r)
	w:advance(1)
	w:typeTradeMoney(r2, 85)
	w:tradeAccept(r2) w:tradeAccept(d2)
	w:advance(6)
	eq(lines(d2, GOT), 1, "the driver")
	eq(lines(r2, PAID), 1, "the rider")
	local d3, r3 = w:reload(d2), w:reload(r2)
	w:advance(20)
	eq(lines(d3, GOT), 0, "not again after the next one") eq(lines(r3, PAID), 0)
	eq(note(d3), nil) eq(note(r3), nil)
	T.clean(w)
end)

test("overpay after: a crew - only the window that got the gold says so", function()
	local ANA, BEA = "Ana Smith", "Bea Jones"
	local w = H.NewWorld({})
	local function member(name, other, captain)
		return w:addClient(name, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(name)] = {
			crew = { { name = other, role = "lock", app = true } }, captain = captain, wizard = true } } } } })
	end
	local a, b = member(ANA, BEA, ""), member(BEA, ANA, ANA)
	w:addBot(DAN, { spot = "Undercity", class = "WARRIOR", acceptsInvites = false })
	w:group({ ANA, BEA, DAN })
	w:advance(15)
	local A = a.W.Drive
	A.SetPrice(PRICE)
	ok(A.SetOpen(true))
	w:advance(5)
	A.Do("ADD", DAN)
	w:advance(2)
	b.W.Drive.Do("CAST", DAN)
	w:advance(2)
	A.Do("ARRIVED", DAN)
	w:advance(2)
	trade(w, b, w:player(DAN), 850000)
	eq(A.customers[key(DAN)] and A.customers[key(DAN)].paid, 850000, "control: the captain's list has it")
	ok(note(b), "who got the gold") eq(lines(b, GOT), 1)
	eq(note(a), nil, "not the captain") eq(lines(a, GOT), 0)
	T.clean(w)
end)

test("overpay after: Wuber types, changes and presses nothing", function()
	local f = assert(io.open(T.dir .. "/../Wuber/UI/Overpay.lua", "rb"))
	local code = f:read("*a"):gsub("%-%-[^\n]*", "")
	f:close()
	for _, name in ipairs({ "SetTradeMoney", "AcceptTrade", "CancelTrade", "CloseTrade", "MoneyInputFrame", "SendChatMessage", "%.Send%(" }) do
		eq(code:find(name), nil, name)
	end
end)

---------------------------------------------------------------------------
-- blocked for not paying: one line in the driver's own chat
---------------------------------------------------------------------------
local BLOCKED = "Undo the block"
local function unpaid(opts)
	local w = T.newWorld()
	local a = w:addClient(ANITA, { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	local DR = a.W.Drive
	for k, v in pairs(opts or {}) do DR.SetOpt(k, v) end
	DR.SetOpen(true)
	w:addBot(DAN, { spot = "Orgrimmar" })
	a:chatEvent("CHAT_MSG_WHISPER", "summon pls", DAN)
	w:advance(3)
	DR.Do("CAST", DAN)
	DR.Do("END", DAN, 1)
	w:move(DAN, "Undercity")
	w:advance(2)
	local owed = a.W.Money(DR.customers[key(DAN)].price)
	w:leave(DAN)
	w:advance(3)
	return w, a, DR, owed
end
test("blocked for not paying: one line in the driver's own chat says who, how much and how to undo it, and nobody is sent anything", function()
	local w, a, DR, owed = unpaid()
	ok(DR.BlockEntry(key(DAN)), "control: blocked")
	local n, line = lines(a, BLOCKED)
	eq(n, 1, "one line")
	ok(line:find("Dan", 1, true) and line:find(owed, 1, true) and line:find("the block", 1, true) and line:find("Undo", 1, true), line)
	for _, m in ipairs(a.sentChat or {}) do ok(not tostring(m.text):find("blocked", 1, true), "not sent: " .. tostring(m.text)) end
	w:advance(60)
	eq(lines(a, BLOCKED), 1, "never again")
	T.clean(w)
end)
test("blocked for not paying: no line when nobody was blocked by Wuber itself", function()
	local w, a, DR = unpaid({ autoBlock = false })
	eq(DR.BlockEntry(key(DAN)), nil, "control: not blocked")
	eq(lines(a, "blocked now"), 0)
	DR.Blacklist(DAN, "by hand")
	w:advance(2)
	eq(lines(a, "blocked now"), 0, "blocked by hand")
	T.clean(w)
end)
