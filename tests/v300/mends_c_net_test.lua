-- 3.0.0: a ride with nothing to pay hears each step like any other, and what is left of a fare paid in part before is asked for to the copper.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)

local function scene(kind)
	local w = T.newWorld()
	local d, r = P.driver(w), P.rider(w)
	if kind == "guild" then w:setGuild(d.player.name, "Night Owls") w:setGuild(r.player.name, "Night Owls") end
	T.settle(w)
	if kind == "guild" then d.W.Drive.SetOpt("guildHouse", true) end
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(3)
	if kind == "gift" then ok(d.W.Drive.GiftRide(P.row(d, P.RIDER), true), "given") w:advance(8) end
	eq(r.W.ride.gifted, kind ~= "paid" or nil, "control: nothing to pay")
	return w, d, r
end

for _, kind in ipairs({ "paid", "gift", "guild" }) do
	test("v300 steps of a " .. kind .. " ride: the rider reads the cast, and each step comes", function()
		local w, d, r = scene(kind)
		local at = #w.addonLog
		P.cast(w, d, P.RIDER)
		w:advance(3)
		eq(P.state(r), "summoning", "the cast")
		P.portal(w, d.clickers[1], d.clickers[2])
		P.takeSummon(w, r)
		w:advance(3)
		local told = {}
		for i = at + 1, #w.addonLog do
			local e = w.addonLog[i]
			local step = e.from == P.DRIVER and e.target == P.RIDER and e.text:match("^S~%d+~%w+~(%w+)")
			if step then told[step] = (told[step] or 0) + 1 end
		end
		eq(told.summoning, 1, "told of the cast once") eq(told.portal, 1, "and of the portal")
		eq(r.W.ride.gifted, kind ~= "paid" or nil, "still nothing to pay")
		T.clean(w)
	end)
	test("v300 steps of a " .. kind .. " ride: the cast breaks off, and the rider waits in the group", function()
		local w, d, r = scene(kind)
		P.cast(w, d, P.RIDER)
		w:advance(14)
		eq(P.state(r), "summoning", "control")
		w:cancelRitual(P.DRIVER)
		w:advance(15)
		eq(P.state(r), "ingroup", "back in the group") eq(P.rowState(d, P.RIDER), "joined", "as in the driver's window")
		w:advance(320)
		eq(P.state(r), "ingroup", "and the ride goes on")
		P.cast(w, d, P.RIDER)
		w:advance(3)
		eq(P.state(r), "summoning", "the next cast")
		T.clean(w)
	end)
end

-- the riders' town and the stone: the captain takes the gold before the summon
local ANA, BEA, CAM, DEE, RAE = "Ana Smith", "Bea Jones", "Cam Helper", "Dee Helper", "Rae Rider"
local function town()
	local w, key = T.newWorld(), P.key
	w.autoConvert = true
	local s = { w = w, crew = {} }
	for i, me in ipairs({ ANA, BEA }) do
		local mate = i == 1 and BEA or ANA
		s.crew[i] = w:addClient(me, { spot = i == 1 and "Orgrimmar" or "Ratchet", class = i == 1 and "MAGE" or "WARLOCK", shards = 20, saved = { Wuber = { chars = {
			[key(me)] = { captain = i == 1 and "" or ANA, summoners = i == 1 and { key(BEA) } or nil, wizard = true, price = 10000,
				crew = { { name = mate, role = i == 1 and "lock" or "helper", app = true }, { name = CAM, role = "helper", app = false },
					{ name = DEE, role = "helper", app = false } } } } } } })
	end
	w:addBot(CAM, { spot = "Ratchet", class = "MAGE" })
	w:addBot(DEE, { spot = "Ratchet", class = "MAGE" })
	s.rae = w:addClient(RAE, { spot = "Orgrimmar", class = "ROGUE", money = 900000 })
	w:group({ ANA, BEA, CAM, DEE })
	T.settle(w)
	ok(s.crew[1].W.Drive.SetOpen(true), "open")
	w:advance(20)
	return s
end
local function ask(s)
	local w, r, k = s.w, s.rae, P.key(ANA)
	r.W.ClearRide()
	P.knows(w, r, ANA)
	ok(r.W.RequestRide(k), "booked")
	P.wait(w, 40, "in the group", function() local c = P.row(s.crew[1], RAE) return r.player.group and c and c.state == "joined" end)
	w:advance(4)
end

for _, early in ipairs({ 3000, 6000, 8000 }) do
	test("v300 " .. early / 100 .. "s of 1g paid before, booked again: both windows ask for the rest, also after a /reload", function()
		local s = town()
		local w, ana = s.w, s.crew[1]
		ask(s)
		ok(w:openTrade(s.rae.player, ana.player), "the trade")
		w:advance(1) w:typeTradeMoney(s.rae.player, 0, early / 100, 0)
		w:advance(0.5) w:tradeAccept(s.rae.player)
		w:advance(0.5) if ana.player.trade then w:tradeAccept(ana.player) end
		w:advance(4)
		w:leave(RAE) w:advance(41)
		ask(s)
		eq(ana.W.Drive.Due(P.row(ana, RAE)), 10000 - early, "the driver's window")
		eq(s.rae.W.ride.price, 10000 - early, "the rider's window")
		s.rae = w:reload(s.rae)
		w:advance(8)
		eq(s.rae.W.ride and s.rae.W.ride.price, 10000 - early, "after a /reload")
		T.clean(w)
	end)
end
