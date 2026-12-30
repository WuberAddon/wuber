-- A fare that comes just after the rider left the group is that ride's fare, whatever the rider whispers in between: nobody who paid is
-- judged as if they had not, in any window of the crew. Who does leave without paying is judged as before.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local BEA, CAL, DAN, EVE = "Bea Jones", "Cal Brown", P.RIDER2, P.RIDER3
local FARE = 10000

-- the driver and two windows: "warlocks" (each may take a fare), "own" (two Mages, marked as the driver's own), "crew" (two Mages of
-- other players), "friends" (two clickers without Wuber). sides: who runs the Wuber of main (tests/lib/twin.lua)
local function crew(kind, sides, order)
	local w = sides and X.world(sides, { tradeOrder = "real" }) or T.newWorld({ tradeOrder = order or "real" })
	local s = { w = w, all = {} }
	if kind == "friends" then
		s.d = P.driver(w, nil, { clickerNames = { BEA, CAL } })
		T.settle(w)
		P.open(w, s.d)
		s.all = { s.d }
	else
		local locks, helpers = { P.DRIVER }, { BEA, CAL }
		if kind == "warlocks" then locks, helpers = { P.DRIVER, BEA, CAL }, {} end
		s.all = P.crew(w, locks, helpers)
		s.d = s.all[1]
		if kind == "own" then for _, n in ipairs(helpers) do ok(s.d.W.Drive.SetBookOwn(P.key(n), true), "control: marked as an own window") end end
	end
	s.d.W.Drive.SetOpt("autoTrade", false)
	s.notes = {}
	local toast = s.d.W.UI.Toast
	s.d.W.UI.Toast = function(text, ...) s.notes[#s.notes + 1] = tostring(text) return toast(text, ...) end
	return s
end

-- a rider asks by whisper, or with Wuber, and is summoned: landed, nothing paid
local function land(s, name, wuber)
	local w, d = s.w, s.d
	local p, r
	if wuber then
		r = P.rider(w, name)
		T.settle(w)
		P.knows(w, r, P.DRIVER)
		r.W.db.tipPct = 0
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		p = r.player
	else
		p = w:addBot(name, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
		T.settle(w)
		w:botWhisper(name, d, "summon to Ratchet pls")
		P.wait(w, 30, name .. " is in the group", function() return p.group end)
	end
	P.cast(w, d, name)
	P.portal(w, BEA, CAL)
	if r then P.takeSummon(w, r) end -- (a player without a window takes it by themselves)
	P.wait(w, 20, name .. " has landed", function() return P.rowState(d, name) == "arrived" end)
	return p, r
end

local function offer(s, p, copper)
	ok(s.w:openTrade(p, s.d), "control: the trade opens")
	s.w:advance(0.5)
	s.w:typeTradeMoney(p, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0)
	s.w:advance(0.5)
	s.w:tradeAccept(p)
	s.w:advance(0.2)
end

local function take(s, copper)
	local had = s.d.player.money
	ok(s.d.player.trade, "control: the trade is still open")
	s.w:tradeAccept(s.d)
	s.w:advance(1.5)
	eq(s.d.player.money - had, copper, "control: the driver has the gold")
end

local function blocked(c, name)
	local e = c.W.Drive.BlockEntry(P.key(name))
	return e and (e.reason or "") or nil
end

-- the driver goes on clicking; every whisper that leaves
local function said(s, clicks)
	local n, out = #s.w.macros, {}
	for _ = 1, clicks or 4 do P.press(s.d) s.w:advance(2) end
	for i = n + 1, #s.w.macros do local m = s.w.macros[i] out[#out + 1] = tostring(type(m) == "table" and m.text or m) end
	return table.concat(out, " | ")
end

local function settled(s, name)
	local k = P.key(name)
	for _, c in ipairs(s.all) do
		eq(blocked(c, name), nil, c.player.name .. " has the rider who paid on the block list")
		eq(c.W.Drive.leftUnpaid[k], nil, c.player.name .. " is shown the rider who paid as one who owes")
		eq(c.W.Drive.owing[k], nil, c.player.name .. " still waits for the fare")
	end
	eq(s.d.W.Drive.Stats().rides, 1, "the ride counts once")
	eq(said(s):find("by mail", 1, true), nil, "asked to pay by mail after paying")
end

-- the rider has typed the fare and leaves the group before the driver accepts
for _, kind in ipairs({ "warlocks", "own", "crew", "friends" }) do
	-- (friends: without a crew's windows the driver's Wuber waits 2 seconds, not 10)
	for _, after in ipairs(kind == "warlocks" and { 0.3, 4 } or { 1 }) do
		test(("v300 paid after leaving, %s: the driver takes the open trade %s s after the rider left"):format(kind, after), function()
			local s = crew(kind)
			local p = land(s, P.RIDER, true)
			offer(s, p, FARE)
			s.w:leave(P.RIDER)
			s.w:advance(after)
			take(s, FARE)
			s.w:advance(14)
			for _, n in ipairs(s.notes) do eq(n:find("without paying", 1, true), nil, "said of a rider who paid: " .. n) end
			settled(s, P.RIDER)
			T.clean(s.w)
		end)
	end
end

-- a rider without Wuber leaves first, whispers something and opens the trade
for _, kind in ipairs({ "warlocks", "crew" }) do
	for _, word in ipairs({ "ty!", "thanks! where are you?", "summon to Ratchet again pls" }) do
		test(("v300 paid after leaving, %s: the rider left, whispered '%s' and pays"):format(kind, word), function()
			local s = crew(kind)
			local p = land(s, DAN)
			s.w:leave(DAN)
			s.w:advance(1)
			s.w:botWhisper(DAN, s.d, word)
			s.w:advance(1)
			offer(s, p, FARE)
			take(s, FARE)
			s.w:advance(14)
			settled(s, DAN)
			T.clean(s.w)
		end)
	end
end

-- the driver's own line about the payment: nothing is due any more
test("v300 paid after leaving: nothing said about the payment says that the fare is still due", function()
	local s = crew("friends")
	local p = land(s, DAN)
	s.w:leave(DAN)
	s.w:advance(0.3)
	s.w:botWhisper(DAN, s.d, "ty!")
	s.w:advance(0.2)
	local n, told = #s.d.chatLines, #s.notes
	offer(s, p, FARE)
	take(s, FARE)
	local lines = {}
	for i = n + 1, #s.d.chatLines do lines[#lines + 1] = s.d.chatLines[i] end
	local all = table.concat(lines, "\n")
	local fares = 0
	for i = told + 1, #s.notes do if s.notes[i]:find("+1g from Dan", 1, true) then fares = fares + 1 end end
	eq(fares, 1, "control: the payment is said, by its toast")
	eq(all:find("paid 1g", 1, true), nil, "and once: " .. all)
	eq(all:find("still due", 1, true), nil, all)
	T.clean(s.w)
end)

-- later than the time a rider is given: judged first, and the late fare puts it right
for _, kind in ipairs({ "warlocks", "crew" }) do
	for _, word in ipairs({ "", "omw, one sec" }) do
		test(("v300 paid after leaving, %s: the fare comes after 15 seconds%s"):format(kind, word ~= "" and ", a whisper before it" or ""), function()
			local s = crew(kind)
			local p = land(s, DAN)
			local k = P.key(DAN)
			s.w:leave(DAN)
			s.w:advance(1)
			if word ~= "" then s.w:botWhisper(DAN, s.d, word) end
			s.w:advance(14)
			if kind == "warlocks" then ok(blocked(s.d, DAN), "control: judged by then") else ok(s.d.W.Drive.leftUnpaid[k], "control: the driver is asked by then") end
			offer(s, p, FARE)
			take(s, FARE)
			s.w:advance(3)
			settled(s, DAN)
			T.clean(s.w)
		end)
	end
end

-- who leaves and does not pay is judged as before, also when they whisper something
for _, kind in ipairs({ "warlocks", "own", "crew" }) do
	for _, word in ipairs({ "", "ty!" }) do
		test(("v300 left without paying, %s%s: judged as before"):format(kind, word ~= "" and ", a whisper after it" or ""), function()
			local s = crew(kind)
			land(s, DAN)
			local k = P.key(DAN)
			s.w:leave(DAN)
			s.w:advance(1)
			if word ~= "" then s.w:botWhisper(DAN, s.d, word) end
			s.w:advance(14)
			if kind == "crew" then
				eq(blocked(s.d, DAN), nil, "a clicker may have the gold: the driver decides")
				eq(s.d.W.Drive.leftUnpaid[k] and s.d.W.Drive.leftUnpaid[k].due, FARE, "the row with Block")
			else
				for _, c in ipairs(kind == "own" and { s.d } or s.all) do ok(blocked(c, DAN), c.player.name .. " blocks them") end
			end
			ok(said(s):find("by mail", 1, true), "told that the fare can still come by mail")
			T.clean(s.w)
		end)
	end
end

test("v300 paid after leaving: half of the fare does not settle the ride", function()
	local s = crew("warlocks")
	local p = land(s, DAN)
	s.w:leave(DAN)
	s.w:advance(1)
	s.w:botWhisper(DAN, s.d, "ty!")
	s.w:advance(1)
	offer(s, p, 5000)
	take(s, 5000)
	s.w:advance(14)
	local why = blocked(s.d, DAN)
	ok(why, "still judged")
	ok(why:find("50s", 1, true), "for the half that is missing: " .. tostring(why))
	T.clean(s.w)
end)

test("v300 paid after leaving: two riders left, one pays: the fare settles that ride only", function()
	local s = crew("warlocks")
	land(s, DAN)
	local p = land(s, EVE)
	s.w:leave(DAN)
	s.w:leave(EVE)
	s.w:advance(1)
	s.w:botWhisper(DAN, s.d, "ty!")
	s.w:botWhisper(EVE, s.d, "ty!")
	s.w:advance(1)
	offer(s, p, FARE)
	take(s, FARE)
	s.w:advance(14)
	for _, c in ipairs(s.all) do
		eq(blocked(c, EVE), nil, c.player.name .. ": the rider who paid")
		ok(blocked(c, DAN), c.player.name .. ": the rider who did not")
	end
	eq(s.d.W.Drive.Stats().rides, 1, "one ride is paid")
	T.clean(s.w)
end)

-- a new ride of the same rider, long after an unpaid one was let go: its fare is its own
test("v300 paid after leaving: a rider who is back in the group and lands again pays the new ride", function()
	local s = crew("crew")
	local p = land(s, DAN)
	local k = P.key(DAN)
	s.w:leave(DAN)
	s.w:advance(20)
	ok(s.d.W.Drive.leftUnpaid[k], "control: the old ride is still listed")
	s.w:move(DAN, "Orgrimmar")
	s.w:botWhisper(DAN, s.d, "summon to Ratchet pls")
	P.wait(s.w, 40, "back in the group", function() return p.group end)
	P.cast(s.w, s.d, DAN)
	P.portal(s.w, BEA, CAL)
	P.wait(s.w, 20, "landed again", function() return P.rowState(s.d, DAN) == "arrived" end)
	offer(s, p, FARE)
	take(s, FARE)
	s.w:advance(2)
	local state = P.rowState(s.d, DAN)
	ok(state == "paid" or state == "done", "the new ride is paid: " .. tostring(state))
	ok(s.d.W.Drive.leftUnpaid[k], "and the old one is still the driver's to decide")
	T.clean(s.w)
end)

-- out of the group by mistake and back: they stand where they were summoned to, and owe that ride only
for _, kind in ipairs({ "friends", "crew" }) do
	test(("v300 paid after leaving, %s: landed, left by mistake, invited again and pays: nothing says any more that they owe"):format(kind), function()
		local s = crew(kind)
		local p = land(s, DAN)
		s.w:leave(DAN)
		s.w:advance(kind == "friends" and 4 or 12)
		ok(s.d.W.Drive.leftUnpaid[P.key(DAN)], "control: the driver is asked by then")
		s.d.env.C_PartyInfo.InviteUnit(DAN)
		s.w:advance(3)
		ok(p.group, "control: back in the group")
		offer(s, p, FARE)
		take(s, FARE)
		s.w:advance(3)
		settled(s, DAN)
		T.clean(s.w)
	end)
end

-- a sale is a sale: who never travelled owes no ride, whatever they buy
for _, wait in ipairs({ 5, 600 }) do
	test(("v300 a sale: the rider left in the middle of the summon and never travelled; %s seconds later the driver sells them something: no ride"):format(wait), function()
		local s = crew("friends")
		local p = s.w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = true, money = 500000 })
		T.settle(s.w)
		s.w:botWhisper(DAN, s.d, "summon to Ratchet pls")
		P.wait(s.w, 30, "in the group", function() return p.group end)
		P.cast(s.w, s.d, DAN)
		P.portal(s.w, BEA, CAL)
		s.w:leave(DAN)
		s.w:advance(1)
		ok(s.d.W.Drive.leftUnpaid[P.key(DAN)], "control: the row with Block")
		if wait > 60 then P.idle(s.w, wait) else s.w:advance(wait) end
		s.w:placePlayer(p, "Ratchet")
		s.w:advance(1)
		s.d:setBag(5350, 20)
		local had = s.d.player.money
		ok(s.w:openTrade(p, s.d), "control: the trade opens")
		s.w:advance(0.4)
		s.w:tradeItem(s.d, 1, 5350, 20)
		s.w:advance(0.3)
		s.w:typeTradeMoney(p, 1, 0, 0)
		s.w:advance(0.3)
		s.w:tradeAccept(p)
		s.w:advance(0.3)
		s.w:tradeAccept(s.d)
		s.w:advance(2)
		eq(s.d.player.money - had, FARE, "control: sold")
		eq(s.d.W.Drive.session.rides, 0, "rides")
		eq(s.d.W.Drive.session.copper, 0, "takings of rides")
		ok(s.d.W.Drive.leftUnpaid[P.key(DAN)], "the row is still the driver's to decide")
		T.clean(s.w)
	end)
end

-- the rider has typed the fare and left; the trade is still open and the driver has not looked yet
for _, after in ipairs({ 2, 5, 14 }) do
	test(("v300 paid after leaving: the fare lies in the open trade for %s seconds: nobody is called a rider who did not pay"):format(after), function()
		local s = crew("friends")
		local p = land(s, DAN)
		offer(s, p, FARE)
		s.w:leave(DAN)
		s.w:advance(after)
		eq(said(s, 2), "", "whispers while the trade is open")
		take(s, FARE)
		s.w:advance(3)
		for _, n in ipairs(s.notes) do eq(n:find("without paying", 1, true), nil, "said of a rider who paid: " .. n) end
		settled(s, DAN)
		T.clean(s.w)
	end)
end

-- (the driver's Wuber looks once a second, and counts the gold up to a second after the window closed)
for _, order in ipairs({ "real", "closeMoneyLine" }) do
	for _, after in ipairs({ 4.2, 4.4, 4.6, 4.8 }) do
		test(("v300 paid after leaving: the driver takes the open trade %s s after the rider left (%s) and clicks on: nobody is asked for a fare that is there"):format(after, order), function()
			local s = crew("friends", nil, order)
			local p = land(s, DAN)
			offer(s, p, FARE)
			s.w:leave(DAN)
			s.w:advance(after)
			s.w:tradeAccept(s.d)
			for _ = 1, 20 do
				s.d:clickOn(s.d.env.WuberDriveButton)
				s.w:advance(0.1)
			end
			for _, n in ipairs(s.notes) do eq(n:find("without paying", 1, true), nil, "said of a rider who paid: " .. n) end
			settled(s, DAN)
			T.clean(s.w)
		end)
	end
end

test("v300 left without paying: the open trade holds no gold: judged as if it were not there", function()
	local s = crew("friends")
	local p = land(s, DAN)
	ok(s.w:openTrade(p, s.d), "control: the trade opens")
	s.w:leave(DAN)
	s.w:advance(5)
	ok(s.d.player.trade, "control: still open")
	ok(s.d.W.Drive.leftUnpaid[P.key(DAN)], "the row with Block")
	T.clean(s.w)
end)

test("v300 left without paying: the rider leaves and closes the open trade: judged as soon as it is closed", function()
	local s = crew("friends")
	local p = land(s, DAN)
	offer(s, p, FARE)
	s.w:leave(DAN)
	s.w:advance(6)
	eq(s.d.W.Drive.leftUnpaid[P.key(DAN)], nil, "control: not while the trade is open")
	s.w:tradeCancel(p)
	s.w:advance(4)
	ok(s.d.W.Drive.leftUnpaid[P.key(DAN)], "the row with Block")
	T.clean(s.w)
end)

-- an older Wuber in the crew
for _, old in ipairs({ BEA, CAL }) do
	test("v300 paid after leaving: " .. old .. " of the crew still has the Wuber before this one: nobody blocks the rider who paid", function()
		X.withOld(function()
			local s = crew("warlocks", { all = "new", [old] = "old" })
			eq(s.w:clientOf(old).side, "old", "control: the older window")
			local p = land(s, DAN)
			s.w:leave(DAN)
			s.w:advance(1)
			s.w:botWhisper(DAN, s.d, "ty!")
			s.w:advance(1)
			offer(s, p, FARE)
			take(s, FARE)
			s.w:advance(16)
			for _, c in ipairs(s.all) do eq(blocked(c, DAN), nil, c.player.name .. " (" .. c.side .. ") blocks the rider who paid") end
			T.clean(s.w)
		end)
	end)
end
