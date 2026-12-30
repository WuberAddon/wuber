-- A captain who stands in another town than the crew: a rider beside the captain has not landed, one who landed at the crew has,
-- and every line names the crew's town. A captain who stands with the crew sends what they always sent.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local X = dofile(T.dir .. "/lib/twin.lua")(T)

local CAP, LOCK, ONE, TWO = P.SECOND, P.DRIVER, P.CLICK1, P.CLICK2
local TOWN, CREW = "Orgrimmar", "Ratchet"

-- the captain is no Warlock. o: spot (theirs), plain (the Warlock has no Wuber), hand (the place set by hand), second (another
-- Warlock in that town), unseen (the captain's game shows no casts from another town)
local function crew(w, o)
	o = o or {}
	local list = { { name = LOCK, role = "lock", app = not o.plain }, { name = ONE, role = "helper", app = false }, { name = TWO, role = "helper", app = false } }
	local summoners = { P.key(LOCK) }
	if o.second then
		list[#list + 1] = { name = P.THIRD, role = "lock", app = false }
		summoners[2] = P.key(P.THIRD)
	end
	local cap = w:addClient(CAP, { spot = o.spot or TOWN, class = "MAGE", saved = { Wuber = { chars = { [P.key(CAP)] = {
		captain = "", crew = list, summoners = summoners, dest = o.hand, wizard = true, price = 10000 } } } } })
	local lock
	if o.plain then
		w:addBot(LOCK, { spot = CREW, class = "WARLOCK", shards = 20 })
	else
		lock = w:addClient(LOCK, { spot = CREW, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [P.key(LOCK)] = {
			captain = CAP, crew = { { name = CAP, role = "helper", app = true }, list[2], list[3] }, wizard = true, price = 10000 } } } } })
	end
	w:addBot(ONE, { spot = CREW, class = "WARRIOR" })
	w:addBot(TWO, { spot = CREW, class = "WARRIOR" })
	local names = { CAP, LOCK, ONE, TWO }
	if o.second then
		w:addBot(P.THIRD, { spot = o.second, class = "WARLOCK", shards = 20 })
		names[4] = P.THIRD -- (a seat stays free: the captain clicks the portal)
	end
	w:group(names)
	if o.unseen then
		local event = w.unitEvent
		w.unitEvent = function(self, caster, name, ...)
			if name:find("^UNIT_SPELLCAST") and caster.zone ~= cap.player.zone then return end
			return event(self, caster, name, ...)
		end
	end
	return cap, lock
end

local function open(w, cap)
	T.settle(w)
	ok(cap.W.Drive.SetOpen(true) ~= false, "the captain could not open")
	w:advance(10)
end

local function book(w, cap, spot)
	local r = P.rider(w, P.RIDER, { spot = spot })
	open(w, cap)
	P.knows(w, r, CAP)
	P.request(w, r, CAP)
	P.reach(w, r, "ingroup")
	w:advance(5)
	return r
end

local function told(w, stage)
	local n = 0
	for _, e in ipairs(X.sent(w, CAP, "WUBER", "S")) do if e.text:find("~" .. stage, 1, true) then n = n + 1 end end
	return n
end

local function plainCast(w, cap)
	ok(cap.W.Drive.Plan().title:find("^Ask .+ to summon Wuber$"), "the captain's button: " .. cap.W.Drive.Plan().title)
	P.press(cap)
	w:advance(1)
	w:botCast(LOCK, P.RIDER)
	w:advance(2)
	P.portal(w, ONE, TWO)
end

---------------------------------------------------------------------------
-- The ride
---------------------------------------------------------------------------

for _, hand in ipairs({ false, CREW }) do
	test("v300 captain elsewhere: a rider beside the captain has not landed before the summon" .. (hand and ", the place set by hand" or ""), function()
		local w = T.newWorld()
		local cap, lock = crew(w, { hand = hand or nil })
		local r = book(w, cap)
		eq(P.rowState(cap, P.RIDER), "joined", "the captain's list")
		eq(told(w, "arrived"), 0, "told that they landed")
		eq(P.state(r), "ingroup", "the rider's page")
		P.cast(w, lock, P.RIDER)
		P.portal(w, ONE, TWO)
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		w:advance(3)
		eq(P.rowState(cap, P.RIDER), "arrived", "the captain's list after the landing")
		eq(P.row(cap, P.RIDER).walked, nil, "summoned, not walked")
		eq(P.rowState(lock, P.RIDER), "arrived", "the Warlock's list")
		P.pay(w, lock, r, 10000)
		eq(P.state(r), "done", "paid")
		T.clean(w)
	end)
end

for _, unseen in ipairs({ false, true }) do
	test("v300 captain elsewhere: a Warlock without Wuber is asked for the summon, and the ride goes on" .. (unseen and " (their cast is not seen from the other town)" or ""), function()
		local w = T.newWorld()
		local cap = crew(w, { plain = true, unseen = unseen })
		local r = book(w, cap)
		eq(P.rowState(cap, P.RIDER), "joined", "the captain's list")
		plainCast(w, cap)
		P.takeSummon(w, r)
		w:advance(8)
		local c = P.row(cap, P.RIDER)
		eq(c and c.state, "arrived", "the captain's list after the landing")
		eq(c.walked, nil, "summoned, not walked")
		eq(cap.W.Drive.Due(c), 10000, "the fare is due")
		ok(not cap.W.Drive.Plan().title:find("^Ask "), "nobody is asked to summon them again: " .. cap.W.Drive.Plan().title)
		T.clean(w)
	end)
end

test("v300 captain elsewhere: a rider without Wuber is not landed either, and one who stands at the crew is", function()
	for _, spot in ipairs({ TOWN, CREW }) do
		for _, at in ipairs({ TOWN, CREW }) do
			local w = T.newWorld()
			local cap = crew(w, { spot = at })
			open(w, cap)
			w:addBot("Dan Miller", { spot = spot, acceptsInvites = true })
			w:botWhisper("Dan Miller", cap, "summon pls")
			w:advance(8)
			local c, where = P.row(cap, "Dan Miller"), "rider in " .. spot .. ", captain in " .. at
			ok(c and cap.W.Drive.units[c.key], where .. ": in the group")
			eq(c.state, spot == CREW and "arrived" or "joined", where)
			eq(c.walked, spot == CREW and true or nil, where .. ": already here")
			T.clean(w)
		end
	end
end)

test("v300 captain elsewhere: the captain walks to the crew, or away from it, during the ride", function()
	for _, from in ipairs({ TOWN, CREW }) do
		for _, when in ipairs({ "before the cast", "after the cast" }) do
			local w = T.newWorld()
			local cap, lock = crew(w, { spot = from })
			local r = book(w, cap)
			local said = from .. ", " .. when
			if when == "before the cast" then w:move(CAP, from == TOWN and CREW or TOWN) w:advance(5) end
			eq(P.rowState(cap, P.RIDER), "joined", said)
			P.cast(w, lock, P.RIDER)
			if when == "after the cast" then w:move(CAP, from == TOWN and CREW or TOWN) w:advance(2) end
			P.portal(w, ONE, TWO)
			w:advance(1)
			eq(told(w, "arrived"), 0, said .. ": not landed yet")
			P.takeSummon(w, r)
			w:advance(5)
			eq(P.rowState(cap, P.RIDER), "arrived", said .. ": landed")
			eq(told(w, "arrived"), 1, said .. ": told once")
			T.clean(w)
		end
	end
end)

test("v300 captain elsewhere: the Warlock logs out or leaves the group: nobody lands, and the ride waits for them", function()
	for _, how in ipairs({ "logs out", "leaves the group" }) do
		local w = T.newWorld()
		local cap = crew(w, { plain = true })
		local r = book(w, cap)
		if how == "logs out" then
			w:player(LOCK).online = false
			w:rosterChanged(w:player(CAP).group)
		else
			w:leave(LOCK)
		end
		w:advance(60)
		eq(#cap.W.Drive.Stations() > 0 and cap.W.Drive.Stations()[1].open or false, false, how .. ": no station is open")
		local s = P.rowState(cap, P.RIDER)
		ok(s ~= "arrived", how .. ": the captain's list says " .. tostring(s))
		eq(told(w, "arrived"), 0, how .. ": told that they landed")
		ok(P.state(r) ~= "arrived" and P.state(r) ~= "paying", how .. ": the rider's page says " .. tostring(P.state(r)))
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- The words
---------------------------------------------------------------------------

local function names(cap, what)
	return cap.W.Drive.Text(what, P.row(cap, "Dan Miller") or { name = "Dan Miller", price = 10000 })
end

test("v300 captain elsewhere: the advert, the greeting, the price and the whisper back name the crew's town, as the network does", function()
	local w = T.newWorld()
	local cap = crew(w)
	local r = P.rider(w)
	open(w, cap)
	P.knows(w, r, CAP)
	local DR = cap.W.Drive
	eq(r.W.drivers[P.key(CAP)].dest, CREW, "the network")
	eq(DR.Dest(), CREW)
	ok(DR.AdvertText():find("summons to Ratchet", 1, true), "the advert: " .. DR.AdvertText())
	ok(DR.Plan().sub:find("to Ratchet", 1, true), "the button: " .. DR.Plan().sub)
	for _, what in ipairs({ "advert", "greet", "price", "offer" }) do
		local line = names(cap, what)
		ok(line and not line:find(TOWN, 1, true), what .. ": " .. tostring(line))
	end
	ok(names(cap, "greet"):find(CREW, 1, true) or names(cap, "price"):find(CREW, 1, true), "a line to the rider names the town: " .. names(cap, "greet") .. " / " .. names(cap, "price"))
	DR.opts().watchPublic = true
	w:addBot("Eve Stone", { spot = TOWN, faction = cap.player.faction })
	w:chatFrom("Eve Stone", "WTB summon to Ratchet", "CHANNEL", "Trade", cap.player.faction)
	w:advance(1)
	local back = w:whispersTo("Eve Stone", "reply")[1]
	ok(back and back.text:find("I'm in Ratchet", 1, true), "the whisper back: " .. tostring(back and back.text))
	w:addBot("Fay Wood", { spot = TOWN, faction = cap.player.faction })
	w:advance(10)
	w:chatFrom("Fay Wood", "WTB summon to Orgrimmar", "CHANNEL", "Trade", cap.player.faction)
	w:advance(1)
	eq(#w:whispersTo("Fay Wood", "reply"), 0, "a ride to the captain's own town is not offered")
	T.clean(w)
end)

test("v300 captain elsewhere: a place set by hand, a captain with the crew and two crews keep the town they named", function()
	for _, o in ipairs({
		{ { hand = "Undercity" }, "Undercity", "a place set by hand" },
		{ { spot = CREW }, CREW, "with the crew" },
		{ { second = "Undercity" }, TOWN, "two crews, the captain at neither" },
		{ { second = TOWN }, TOWN, "two crews, the captain at one" },
	}) do
		local w = T.newWorld()
		local cap = crew(w, o[1])
		open(w, cap)
		eq(cap.W.Drive.MultiStation(), o[1].second ~= nil, o[3])
		eq(cap.W.Drive.Dest(), o[2], o[3])
		T.clean(w)
	end
end)

---------------------------------------------------------------------------
-- A captain who stands with the crew, and two crews: the same messages and whispers as main
---------------------------------------------------------------------------

for name, plain in pairs({
	["captain elsewhere: a captain without the spell who stands with the crew, the Warlock with Wuber"] = false,
	["captain elsewhere: a captain without the spell who stands with the crew, the Warlock without Wuber"] = true,
}) do
	X.same(name, function(w)
		local cap, lock = crew(w, { spot = CREW, plain = plain })
		local r = book(w, cap)
		if plain then
			P.press(cap)
			w:advance(1)
			w:botCast(LOCK, P.RIDER)
			w:advance(2)
		else
			P.cast(w, lock, P.RIDER)
		end
		P.portal(w, ONE, TWO)
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		w:advance(5)
		w:leave(P.RIDER)
		P.idle(w, 20)
	end, "R, A, S:invited, S:summoning, S:arrived")
end

X.same("captain elsewhere: two crews in two towns, the captain at one of them", function(w)
	local cap, lock = crew(w, { spot = CREW, second = "Undercity" })
	local r = book(w, cap)
	P.cast(w, lock, P.RIDER)
	P.portal(w, ONE, CAP)
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.idle(w, 20)
end, "R, A, S:invited, S:summoning, S:arrived")

-- the captain's own second window stands in town and takes the fare before the summon: one ride in its books, once the rider landed
X.same("captain elsewhere: a crew member in town takes the fare early, then the rider is summoned", function(w)
	local crewOf = P.crew(w, { P.DRIVER }, { P.CLICK1, P.CLICK2, "Gus Helper" })
	local d, town = crewOf[1], crewOf[4]
	d.W.Drive.SetBookOwn(P.key("Gus Helper"), true)
	local r = P.rider(w)
	w:move("Gus Helper", TOWN)
	T.settle(w)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	P.pay(w, town, r, 10000, true)
	eq(r.player.money, 490000, "paid before the summon")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.takeSummon(w, r)
	P.wait(w, 30, "the ride is over", function() return P.state(r) == "done" end)
	P.idle(w, 20)
	eq(town.W.Drive.session.rides, 1, "one ride in the books")
end, "R, A, S:invited, S:summoning, S:paid, WUBERT.PAID")
