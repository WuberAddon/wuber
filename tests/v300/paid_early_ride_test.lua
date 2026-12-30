-- 3.0.0: the captain stands in the riders' town. A rider who booked with Wuber pays there, before the summon, and then leaves, or calls
-- the ride off. That gold counts for their next ride within half an hour, once, as it does for a rider without Wuber; their own window
-- asks for no more than the rest. What the crew has handed back since is not owed any more.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local ANA, BEA, CAM, DEE, RAE = "Ana Smith", "Bea Jones", "Cam Helper", "Dee Helper", "Rae Rider"
local TOWN, STONE = "Orgrimmar", "Ratchet"
local key = P.key

-- Ana, a Mage, leads and takes the gold in town; Bea, a Warlock, summons in Ratchet with two friends who click. o: noWuber, guild, price
local function scene(o, world)
	o = o or {}
	local w = world or T.newWorld()
	w.autoConvert = true
	local s = { w = w, crew = {} }
	for i, me in ipairs({ ANA, BEA }) do
		local mate = i == 1 and BEA or ANA
		s.crew[i] = w:addClient(me, { spot = i == 1 and TOWN or STONE, class = i == 1 and "MAGE" or "WARLOCK", shards = 20, saved = { Wuber = { chars = {
			[key(me)] = { captain = i == 1 and "" or ANA, summoners = i == 1 and { key(BEA) } or nil, wizard = true, price = o.price or 10000,
				crew = { { name = mate, role = i == 1 and "lock" or "helper", app = true }, { name = CAM, role = "helper", app = false },
					{ name = DEE, role = "helper", app = false } } } } } } })
	end
	s.ana, s.bea = s.crew[1], s.crew[2]
	w:addBot(CAM, { spot = STONE, class = "MAGE" })
	w:addBot(DEE, { spot = STONE, class = "MAGE" })
	if o.noWuber then w:addBot(RAE, { spot = TOWN, class = "ROGUE", money = 900000 })
	else s.rae = w:addClient(RAE, { spot = TOWN, class = "ROGUE", money = 900000 }) end
	s.p = w:player(RAE)
	w:group({ ANA, BEA, CAM, DEE })
	T.settle(w)
	ok(s.ana.W.Drive.SetOpen(true), "open")
	w:advance(20)
	return s
end

local function row(c) return c.W.Drive.customers[key(RAE)] end
local function due(c) return row(c) and c.W.Drive.Due(row(c)) end
local function note(c) local e = (c.W.Drive.db.paidEarly or {})[key(RAE)] return e and e.paid end
local function owes(s, copper, what)
	for _, c in ipairs(s.crew) do eq(due(c), copper, what .. ", in the window of " .. c.player.name) end
end

local function ask(s)
	local w, r = s.w, s.rae
	if r then
		if r.W.RideActive() then r.W.CancelRide() end
		r.W.ClearRide()
		P.knows(w, r, ANA)
		local got, why = r.W.RequestRide(key(ANA))
		ok(got, "booked: " .. tostring(why))
	else w:botWhisper(RAE, s.ana, "summon to ratchet pls") end
	P.wait(w, 40, "in the group and on the list", function()
		if r and r.popups.PARTY_INVITE and not s.p.group then r:asClick(function() r.env.AcceptGroup() end) end
		return s.p.group and row(s.ana) and row(s.ana).state == "joined"
	end)
	w:advance(4)
end

-- from: who puts the gold in; to: who gets it
local function trade(s, from, to, copper)
	local w = s.w
	if not from.trade then ok(w:openTrade(from, to), "the trade opens") end -- (the Warlock's window may have opened it)
	w:advance(1)
	w:typeTradeMoney(from, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0)
	w:advance(0.5)
	w:tradeAccept(from)
	w:advance(0.5)
	if to.trade then w:tradeAccept(to) end
	w:advance(4)
end
local function pays(s, copper) trade(s, s.p, s.ana.player, copper) end
local function handsBack(s, copper) trade(s, s.ana.player, s.p, copper) end

local function leaves(s) s.w:leave(RAE) s.w:advance(6) end

-- summoned by Bea; the pages the rider sees after landing: seen[state] = true
local function lands(s)
	local w, r, seen = s.w, s.rae, {}
	P.cast(w, s.bea, RAE)
	P.portal(w, CAM, DEE)
	w:advance(2)
	if r then r:asClick(function() r.env.C_SummonInfo.ConfirmSummon() end) else w:answerSummon(RAE, true) end
	for _ = 1, 24 do
		w:advance(0.5)
		if r and r.W.ride then seen[r.W.ride.state] = true end
	end
	return seen
end

local function counted(s, rides, copper)
	for _, c in ipairs(s.crew) do
		eq(c.W.Drive.session.rides, rides, c.player.name .. ": rides")
		eq(c.W.Drive.session.copper, copper, c.player.name .. ": gold taken")
	end
end

local function paidRide(s, what)
	for _, c in ipairs(s.crew) do
		local st = row(c) and row(c).state
		ok(st == "paid" or st == "done", what .. ": paid, in the window of " .. c.player.name .. " (" .. tostring(st) .. ")")
	end
end

for _, how in ipairs({ "asks again", "is invited by hand", "called it off and asks again" }) do
	test("v300 paid early with Wuber, gone, " .. how .. ": one fare and one ride, and nobody asks for more", function()
		local s = scene()
		local w, r = s.w, s.rae
		ask(s)
		pays(s, 10000)
		owes(s, 0, "control: paid")
		if how:find("^called") then ok(r.W.CancelRide(), "called off") w:advance(3) eq(row(s.ana), nil, "off the list") else leaves(s) end
		if how:find("by hand") then w:advance(5) w:join(s.ana.player, s.p) w:advance(6)
		else w:advance(35) ask(s) end
		owes(s, 0, "their gold counts")
		eq(row(s.ana).cashier, key(ANA), "and who has it")
		if not how:find("by hand") then eq(r.W.ride.price, 0, "their own window: nothing to pay") end
		local seen = lands(s)
		paidRide(s, "landed")
		counted(s, 1, 10000)
		if not how:find("by hand") then ok(not seen.arrived and not seen.paying, "no page of theirs asks for gold") end
		for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": used once") end
		T.clean(w)
	end)
end

for _, noWuber in ipairs({ false, true }) do
	local who = noWuber and "without Wuber" or "with Wuber"
	test("v300 paid early " .. who .. ", gone, and the gold is handed back: the next ride costs its fare, in every window", function()
		local s = scene({ noWuber = noWuber })
		ask(s)
		pays(s, 10000)
		leaves(s)
		eq(note(s.ana), 10000, "control: remembered")
		eq(note(s.bea), 10000, "control: remembered by Bea too")
		handsBack(s, 10000)
		for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": nothing is owed") end
		s.w:advance(35)
		ask(s)
		owes(s, 10000, "a new fare")
		if s.rae then eq(s.rae.W.ride.price, 10000, "their own window names it") end
		T.clean(s.w)
	end)
end

test("v300 paid early, called off, half of it handed back while still in the group: that half is due", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	ok(s.rae.W.CancelRide(), "called off")
	s.w:advance(4)
	handsBack(s, 5000)
	s.w:advance(35)
	ask(s)
	owes(s, 5000, "the rest")
	eq(s.rae.W.ride.price, 5000, "their own window: the rest")
	T.clean(s.w)
end)

test("v300 paid early, called off, still in the group and summoned by hand all the same: the gold was for that ride", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	ok(s.rae.W.CancelRide(), "called off")
	s.w:advance(6)
	s.ana.W.Drive.Do("CAST", RAE, key(BEA))
	s.w:advance(2)
	owes(s, 0, "a row again, and paid already")
	T.clean(s.w)
end)

test("v300 paid early to a Warlock on their own, called off, and that Warlock casts at them by hand: taken, it is paid, and used once", function()
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	local me = key(P.RIDER)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	d.W.Drive.Do("PAID", P.RIDER, 10000) -- (the trade: they were in the same town a moment ago)
	r.W.ride.paid, r.W.ride.paidSoFar = 10000, 10000
	w:advance(2)
	ok(r.W.CancelRide(), "called off")
	w:advance(4)
	eq(d.W.Drive.EarlyPaid(me), 10000, "control: remembered")
	d:setTarget(r.player)
	w:castBy(d.player, w.ritualName, d)
	w:advance(4)
	eq(P.rowState(d, P.RIDER), nil, "control: no row, as in the game")
	-- (the fake game says CAST in the caster's name when that window has no row for whom the portal brings; the real one says nothing then)
	local DR = d.W.Drive
	local say = DR.Do
	DR.Do = function(kind, ...) if kind ~= "CAST" then return say(kind, ...) end end
	P.portal(w, P.CLICK1, P.CLICK2)
	DR.Do = say
	P.wait(w, 20, "the box", function() return r.player.pendingSummon end)
	w:advance(2)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(12)
	ok(r.player.zone ~= "Orgrimmar", "control: landed")
	eq(d.W.Drive.EarlyPaid(me), 0, "that gold is spent")
	local st = P.rowState(d, P.RIDER)
	ok(st == nil or st == "paid" or st == "done", "nobody is asked for gold: " .. tostring(st))
	eq(d.W.Drive.session.copper, 10000, "taken once")
	T.clean(w)
end)

for _, fare in ipairs({ 20000, 10000 }) do
	test("v300 paid early, and the next ride costs " .. (fare > 15000 and "more: only the rest is due, also after leaving once more" or "less: nothing is due"), function()
		local s = scene({ price = 15000 })
		ask(s)
		pays(s, 15000)
		leaves(s)
		s.ana.W.Drive.SetPrice(fare)
		s.w:advance(35)
		ask(s)
		local rest = math.max(0, fare - 15000)
		owes(s, rest, "the rest")
		eq(s.rae.W.ride.price, rest, "their own window: the rest")
		if rest > 0 then
			leaves(s)
			s.w:advance(35)
			ask(s)
			owes(s, rest, "the rest, as before")
			eq(s.rae.W.ride.price, rest, "their own window")
		end
		lands(s)
		if rest > 0 then
			trade(s, s.p, s.bea.player, rest)
		end
		paidRide(s, "landed")
		counted(s, 1, 15000 + rest)
		T.clean(s.w)
	end)
end

test("v300 paid early, gone, and the captain's window reloads before they are back: the gold still counts", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	leaves(s)
	s.ana = s.w:reload(s.ana)
	s.crew[1] = s.ana
	s.w:advance(35)
	ask(s)
	owes(s, 0, "their gold counts")
	T.clean(s.w)
end)

test("v300 paid early, called off with the summon on their screen: the row stays, and nothing is noted beside it", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	P.cast(s.w, s.bea, RAE)
	P.portal(s.w, CAM, DEE)
	P.wait(s.w, 20, "the box", function() return s.p.pendingSummon end)
	s.rae.W.CancelRide()
	s.w:advance(3)
	ok(row(s.ana), "still on the list")
	for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": no note") end
	s.rae:asClick(function() s.rae.env.C_SummonInfo.ConfirmSummon() end)
	s.w:advance(12)
	paidRide(s, "landed")
	counted(s, 1, 10000)
	T.clean(s.w)
end)

test("v300 paid early, gone with the summon on their screen, and they take it: that was their ride, and the next one costs its fare", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	P.cast(s.w, s.bea, RAE)
	P.portal(s.w, CAM, DEE)
	P.wait(s.w, 20, "the box", function() return s.p.pendingSummon end)
	s.w:advance(2)
	s.w.cancelSummonOnExit = false -- (the box stays: with a summon that is gone nothing is taken, and nobody is told that it was)
	s.w:leave(RAE)
	s.w:advance(1)
	for _, c in ipairs(s.crew) do eq(note(c), 10000, c.player.name .. ": control: remembered") end
	ok(s.rae.W.AcceptSummon(), "taken with Wuber's own button")
	s.w:advance(6)
	for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": that gold is spent") end
	T.clean(s.w)
end)

test("v300 paid early, called off with the summon on their screen, and refused: off the list in the end, and the gold counts for the next ride", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	P.cast(s.w, s.bea, RAE)
	P.portal(s.w, CAM, DEE)
	P.wait(s.w, 20, "the box", function() return s.p.pendingSummon end)
	s.rae.W.CancelRide()
	s.w:advance(3)
	s.rae.env.C_SummonInfo.CancelSummon()
	s.w:advance(s.ana.W.Drive.WAIT_TTL + 20)
	eq(row(s.ana), nil, "off the list")
	eq(note(s.ana), 10000, "remembered")
	leaves(s)
	s.w:advance(35)
	ask(s)
	owes(s, 0, "their gold counts")
	T.clean(s.w)
end)

test("v300 paid early, and their Wuber books once more with nothing said about the first ride: the gold goes along", function()
	local s = scene()
	local w, r = s.w, s.rae
	ask(s)
	pays(s, 10000)
	local id = row(s.ana).wuberRide
	r.W.ride = nil -- (their window lost the ride; they are in the group all along)
	r.W.ClearRide()
	w:advance(35)
	P.knows(w, r, ANA)
	local got, why = r.W.RequestRide(key(ANA))
	ok(got, "booked: " .. tostring(why))
	w:advance(8)
	ok(row(s.ana) and row(s.ana).wuberRide ~= id, "control: a new ride")
	owes(s, 0, "their gold counts")
	T.clean(w)
end)

for _, how in ipairs({ "calls off", "leaves", "leaves, and has no Wuber" }) do
	test("v300 paid early, the gold handed back while they are on the list, and then the rider " .. how .. ": the next ride costs its fare", function()
		local s = scene({ noWuber = how:find("no Wuber") ~= nil })
		ask(s)
		pays(s, 10000)
		owes(s, 0, "control: paid")
		handsBack(s, 10000)
		eq(s.p.money, 900000, "control: they have all their gold")
		owes(s, 10000, "not paid any more")
		if how == "calls off" then ok(s.rae.W.CancelRide(), "called off") s.w:advance(4) else leaves(s) end
		for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": nothing is owed to them") end
		s.w:advance(35)
		if s.rae then ask(s) else s.w:join(s.ana.player, s.p) s.w:advance(6) end -- (who left and whispers again is only listed: invited by hand)
		owes(s, 10000, "a new fare")
		T.clean(s.w)
	end)
end

test("v300 paid early, booked again, and only then the gold is handed back: the fare is due after landing", function()
	local s = scene()
	ask(s)
	pays(s, 10000)
	ok(s.rae.W.CancelRide(), "called off")
	s.w:advance(35)
	ask(s)
	owes(s, 0, "control: their gold counts")
	handsBack(s, 10000)
	eq(s.p.money, 900000, "control: they have all their gold")
	lands(s)
	owes(s, 10000, "they have paid nothing")
	for _, c in ipairs(s.crew) do eq(row(c).state, "arrived", c.player.name .. ": not a paid ride") end
	T.clean(s.w)
end)

for _, wait in ipairs({ 1, 40 }) do
	test("v300 paid early, said no to the summon, called off, and booked again " .. wait .. " s later: nobody asks for more", function()
		local s = scene()
		ask(s)
		pays(s, 10000)
		P.cast(s.w, s.bea, RAE)
		P.portal(s.w, CAM, DEE)
		s.w:advance(3)
		s.rae:asClick(function() s.rae.env.C_SummonInfo.CancelSummon() end)
		s.w:advance(3)
		if s.rae.W.RideActive() then s.rae.W.CancelRide() end
		s.w:advance(wait)
		ask(s)
		s.w:advance(3)
		lands(s)
		owes(s, 0, "their gold counts")
		paidRide(s, "landed")
		counted(s, 1, 10000)
		T.clean(s.w)
	end)
end

-- what a crew window said of the gold just before it heard that it went back; it comes in before or after that news
for _, late in ipairs({ false, true }) do
	test("v300 gold handed back, and a crew window's older word of it comes in " .. (late and "after" or "before") .. " the news: not paid, till they pay again", function()
		local s = scene()
		ask(s)
		pays(s, 10000)
		local function older() for i, c in ipairs(s.crew) do c.W.Drive.Send("ST", RAE, "joined", "", 10000, key(s.crew[3 - i].player.name), "", "", 10000) end end
		if not late then older() end
		handsBack(s, 10000)
		if late then older() end
		s.w:advance(3)
		owes(s, 10000, "not paid any more")
		pays(s, 10000)
		owes(s, 0, "paid again")
		lands(s)
		paidRide(s, "landed")
		T.clean(s.w)
	end)
end

test("v300 a part paid early and some of it given back in a second trade: what is due is the fare less what the crew has", function()
	local s = scene()
	ask(s)
	pays(s, 6000)
	owes(s, 4000, "control: a part")
	handsBack(s, 2000)
	owes(s, 6000, "a part of the part")
	pays(s, 6000)
	owes(s, 0, "all of it")
	lands(s)
	paidRide(s, "landed")
	T.clean(s.w)
end)

test("v300 paid early with more than the fare, and the change comes in a second trade: paid, and one ride", function()
	local s = scene()
	ask(s)
	pays(s, 30000)
	handsBack(s, 20000)
	eq(s.p.money, 890000, "control: one fare")
	owes(s, 0, "paid")
	for _, c in ipairs(s.crew) do eq(row(c).paid, 10000, c.player.name .. ": the fare") end
	lands(s)
	paidRide(s, "landed")
	eq(s.ana.W.Drive.session.rides, 1, "one ride")
	T.clean(s.w)
end)

test("v300 landed: a part paid and given back is due again; the change of a ride that is paid changes nothing", function()
	local s = scene()
	ask(s)
	lands(s)
	local bea = s.bea.player -- (her window has the trade open)
	trade(s, s.p, bea, 5000)
	owes(s, 5000, "control: a part")
	trade(s, bea, s.p, 5000)
	owes(s, 10000, "all of it")
	trade(s, s.p, bea, 30000)
	owes(s, 0, "paid")
	trade(s, bea, s.p, 20000)
	owes(s, 0, "with the change")
	paidRide(s, "landed")
	T.clean(s.w)
end)

test("v300 gold given to a rider who has paid nothing: the fare is due, no more and no less", function()
	local s = scene()
	ask(s)
	handsBack(s, 5000)
	owes(s, 10000, "the fare")
	for _, c in ipairs(s.crew) do eq(row(c).paid or 0, 0, c.player.name .. ": nothing paid") end
	pays(s, 10000)
	owes(s, 0, "paid")
	T.clean(s.w)
end)

test("v300 not paid, called off with the summon on their screen, and gone: the driver is still asked about them", function()
	local s = scene()
	ask(s)
	P.cast(s.w, s.bea, RAE)
	P.portal(s.w, CAM, DEE)
	P.wait(s.w, 20, "the box", function() return s.p.pendingSummon end)
	s.w:advance(2)
	leaves(s)
	eq(#s.bea.W.Drive.LeftUnpaidList(), 1, "left after the summon")
	for _, c in ipairs(s.crew) do eq(note(c), nil, c.player.name .. ": no gold, no note") end
	T.clean(s.w)
end)

test("v300 paid early, gone, and the next ride is a free guild ride: nothing is asked, and the gold is not used up by it", function()
	local s = scene()
	local w = s.w
	ask(s)
	pays(s, 10000)
	leaves(s)
	for _, c in ipairs({ s.ana, s.bea, s.rae }) do c.player.guild = "Night Bus" end
	w:advance(8)
	s.ana.W.Drive.SetOpt("guildHouse", true)
	w:advance(30)
	ask(s)
	owes(s, 0, "free")
	eq(note(s.ana), 10000, "still theirs for a ride with a fare")
	lands(s)
	eq(s.ana.W.Drive.session.rides, 1, "one ride")
	eq(s.ana.W.Drive.session.copper, 10000, "and the gold from before, once")
	T.clean(w)
end)

test("v300 paid early by a rider on the Wuber from before, gone and back: their window asks for nothing either", function()
	X.withOld(function()
		local s = scene(nil, X.world({ all = "new", [RAE] = "old" }, { version = { new = "3.0.0", old = "own" } }))
		ask(s)
		pays(s, 10000)
		leaves(s)
		s.w:advance(35)
		ask(s)
		owes(s, 0, "their gold counts")
		eq(s.rae.W.ride.price, 0, "their own window: nothing to pay")
		local seen = lands(s)
		paidRide(s, "landed")
		counted(s, 1, 10000)
		ok(not seen.arrived and not seen.paying, "no page of theirs asks for gold")
		T.clean(s.w)
	end)
end)

-- a lost connection: the rider is off the list and out of the group, and the ride is asked for again by itself (Net.Rides Mod.backAgain)
local function lostAndBack(s, secs, kicked)
	local w = s.w
	local saved = w:logout(s.rae)
	local function seen()
		if not s.p.group then return end
		w:eachClient(s.p.group, function(c) for i = 1, 4 do c:fire("UNIT_CONNECTION", "party" .. i, s.p.online ~= false) end end)
		w:rosterChanged(s.p.group)
	end
	seen()
	w:advance(secs)
	if kicked then s.ana.env.UninviteUnit(RAE) w:advance(3) end
	s.rae = w:addClient(RAE, { saved = saved, class = "ROGUE" })
	s.p = w:player(RAE)
	seen()
	P.wait(w, 60, "in the group and on the list", function()
		if s.rae.popups.PARTY_INVITE and not s.p.group then s.rae:asClick(function() s.rae.env.AcceptGroup() end) end
		return s.p.group and row(s.ana) and row(s.ana).state == "joined" and s.rae.W.ride.state == "ingroup"
	end)
	w:advance(6)
end
for _, kicked in ipairs({ true, false }) do
	for _, paid in ipairs({ 4000, 10000 }) do
		test("v300 paid early " .. paid .. ", connection lost, " .. (kicked and "taken out of the group" or "still in the group") .. ": both windows name the same rest", function()
			local s = scene()
			ask(s)
			pays(s, paid)
			lostAndBack(s, kicked and 70 or 100, kicked)
			owes(s, 10000 - paid, "the rest")
			eq(s.rae.W.FareLeft(), 10000 - paid, "their own window")
			eq(s.rae.W.ride.price, 10000, "of the whole fare")
			lands(s)
			if paid < 10000 then
				eq(s.rae.W.FareLeft(), 6000, "landed: their own window")
				trade(s, s.p, s.bea.player, 6000)
			end
			paidRide(s, "paid the rest")
			eq(s.rae.W.ride.paid, 10000, "their own window: paid in full")
			counted(s, 1, 10000)
			T.clean(s.w)
		end)
	end
end
