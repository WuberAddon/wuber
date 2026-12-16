-- Repeatable fake-game scene for Item 1: paid ride survives /reload or logout+login
-- at each ride stage (request, group, summon, land, pay, thank).
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

local function key(n) return (tostring(n):lower():gsub("[%s%-]+", " ")) end

local function makeRng(seed)
	local s = (seed % 2147483646) + 1
	local rng = {}
	function rng:next()
		s = (s * 16807) % 2147483647
		return (s - 1) / 2147483646
	end
	function rng:int(n) return math.floor(self:next() * n) + 1 end
	return rng
end

local function waitFor(w, pred, max, step)
	step = step or 0.25
	local t = 0
	while true do
		local okP, v = pcall(pred)
		if okP and v then return true end
		if t >= max then return false end
		w:advance(step)
		t = t + step
	end
end

local function hw(w, c, fn, ...)
	w.hardware = c
	local okH, e = pcall(fn, ...)
	w.hardware = nil
	return okH, e
end

local function rideCount(d, riderKey)
	local db = d and d.W and d.W.db
	local l = db and db.drive and db.drive.log
	if type(l) ~= "table" or type(l.rides) ~= "table" then return 0 end
	local n = 0
	for _, line in ipairs(l.rides) do
		local name = tostring(line):match("^[^,]*,[^,]*,([^,]*),")
		if name and key(name) == riderKey then n = n + 1 end
	end
	return n
end

local function runOneScene(cfg)
	local w = T.newWorld()
	if cfg.tradeOrder then w.tradeOrder = cfg.tradeOrder end
	local d = T.driver(w, ANITA, { spot = "Ratchet", shards = 10 })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 200000 })
	local riderKey = key(TESTCHAR)
	local driverKey = key(ANITA)
	T.settle(w)
	T.goOnline(d)

	local function getRider() return w:clientOf(TESTCHAR) end
	local function getDriver() return w:clientOf(ANITA) end
	local function cust()
		local dc = getDriver()
		return dc and dc.W and dc.W.Drive and dc.W.Drive.customers and dc.W.Drive.customers[riderKey]
	end
	local function riderOpen()
		local rc = getRider()
		return rc and rc.W and rc.W.RideActive and rc.W.RideActive() and true or false
	end
	local function inGroupWith()
		local rp, dp = w:player(TESTCHAR), w:player(ANITA)
		return rp and dp and rp.group ~= nil and rp.group == dp.group
	end

	local countBefore = rideCount(d, riderKey)
	local copperBefore = d.W.Drive.Stats().copper
	local rideId, fare, landed, moneyMoved
	local bots = {}

	local function injectFault()
		local c = cfg.who == "rider" and getRider() or getDriver()
		if not c then return end
		if cfg.how == "reload" then
			w:reload(c)
		else
			local saved = w:logout(c)
			w:advance(cfg.gap)
			w:addClient(c.player.name, {
				saved = saved,
				class = c.player.class,
				shards = cfg.who == "driver" and 10 or nil,
				money = c.player.money,
			})
		end
		w:advance(2)
	end

	local stages = {
		{ "request", function()
			local rc = getRider()
			waitFor(w, function() return rc.W.drivers[driverKey] ~= nil end, 30)
			local ride = rc.W.RequestRide(driverKey)
			if not ride then return "skip" end
			local text = rc.W.RequestWhisper(driverKey)
			if text then w:whisper(rc, ANITA, text, "macro") end
			rideId, fare = ride.id, ride.price
			return true
		end },
		{ "group", function()
			return waitFor(w, function()
				local rc = getRider()
				local p = rc and rc.player
				if p and not p.group and p.pendingInvite then
					hw(w, rc, rc.env.AcceptGroup)
					rc.popups.PARTY_INVITE = nil
				end
				return inGroupWith()
			end, 25)
		end },
		{ "summon", function()
			if not inGroupWith() then return "skip" end
			local dc = getDriver()
			local cp = dc.player
			for _, n in ipairs({ "Kim Ford", "Lou Grey" }) do
				if not w:player(n) then
					w:addBot(n, { spot = "Ratchet", class = "PRIEST" })
					bots[#bots + 1] = n
				end
				local g = cp.group
				local bp = w:player(n)
				if g and bp.group ~= g then w:join(w:player(g.leader) or cp, bp) end
			end
			w:advance(0.5)
			local b
			waitFor(w, function()
				dc = getDriver()
				b = dc.env.WuberDriveButton
				return b and H.visible(b)
			end, 8)
			if not (b and H.visible(b)) then return "skip" end
			local cast = false
			for _ = 1, 4 do
				dc = getDriver()
				b = dc.env.WuberDriveButton
				if b and H.visible(b) then dc:clickOn(b) end
				if waitFor(w, function()
					local rit = w.rituals and w.rituals[cp.name]
					return rit and rit.stage == "channel"
				end, 3) then
					cast = true
					break
				end
			end
			if not cast then return false end
			w:advance(2.5)
			for _, n in ipairs(bots) do pcall(w.clickPortal, w, n) end
			return waitFor(w, function()
				local p = w:player(TESTCHAR)
				local rc = getRider()
				local st = rc and rc.W and rc.W.ride and rc.W.ride.state
				return (p and p.pendingSummon ~= nil) or st == "portal"
			end, 8)
		end },
		{ "land", function()
			local p = w:player(TESTCHAR)
			local rc = getRider()
			local st = rc and rc.W and rc.W.ride and rc.W.ride.state
			if not (st == "portal" or (p and p.pendingSummon)) then return "skip" end
			if st == "portal" then
				hw(w, rc, rc.W.AcceptSummon)
			else
				pcall(w.answerSummon, w, TESTCHAR, true)
			end
			landed = waitFor(w, function()
				local q = w:player(TESTCHAR)
				local dp = w:player(ANITA)
				return q and dp and q.mapID == dp.mapID and q.zone == dp.zone
			end, 12)
			waitFor(w, function()
				local c2 = getRider()
				local r2 = c2 and c2.W and c2.W.ride
				return r2 and (c2.W.RIDE_RANK[r2.state] or 0) >= c2.W.RIDE_RANK.arrived
			end, 4)
			return landed
		end },
		{ "pay", function()
			if not (landed and fare) then return "skip" end
			local rc = getRider()
			waitFor(w, function()
				local cu = cust()
				return cu and cu.state == "arrived"
			end, 4)
			local rp, pp = rc.player, w:player(ANITA)
			local tr = rp.trade
			if tr and not (tr.a == pp or tr.b == pp) then
				pcall(w.tradeCancel, w, rp)
				tr = nil
			end
			if not tr and not pcall(w.openTrade, w, pp, rp) then return false end
			local before = rp.money
			pcall(w.tradeMoney, w, rp, fare)
			pcall(w.tradeAccept, w, pp)
			pcall(w.tradeAccept, w, rp)
			if cfg.stage == "pay" then
				w:advance(cfg.wait)
			else
				w:advance(1)
			end
			moneyMoved = (before or 0) - (rp.money or 0) >= fare
			if cfg.stage ~= "pay" then
				waitFor(w, function()
					local x = getRider() and getRider().W.ride
					return x and (x.paid or 0) >= fare
				end, 4)
			end
			return moneyMoved
		end },
		{ "thank", function()
			if cust() == nil then return "skip" end
			waitFor(w, function()
				local cu = cust()
				return (cu and cu.state == "paid") or cu == nil
			end, 8)
			for _ = 1, 3 do
				local dc = getDriver()
				local b = dc.env.WuberDriveButton
				if cust() == nil then break end
				if b and H.visible(b) then dc:clickOn(b) end
				waitFor(w, function() return cust() == nil end, 2)
			end
			return cust() == nil
		end },
	}

	for _, s in ipairs(stages) do
		s[2]()
		if cfg.stage == s[1] then
			if cfg.stage ~= "pay" then w:advance(cfg.wait) end
			injectFault()
		end
	end

	-- Leave group as players do after ride ends
	for _, n in ipairs(bots) do pcall(w.leave, w, n) end
	w:advance(2)
	if inGroupWith() and (not riderOpen() or landed) then
		pcall(w.leave, w, TESTCHAR)
		w:advance(2)
	end

	-- Settle past every ride/queue timeout
	w.frameStep = 5
	w:advance(660)
	w.frameStep = 0.1

	local kinds = {}
	if #w.errors > 0 then kinds.error = true end
	local ro, dr = riderOpen(), cust() ~= nil
	if ro and dr then kinds.stuck = true
	elseif ro then kinds.rider_only = true
	elseif dr then kinds.driver_only = true end

	if moneyMoved then
		local dc = getDriver()
		local rc = getRider()
		local driverSaw = rideCount(dc, riderKey) > countBefore and (dc.W.Drive.Stats().copper - copperBefore) >= fare
		local riderSaw = false
		local r2 = rc and rc.W and rc.W.ride
		if r2 and r2.id == rideId and (r2.paid or 0) >= fare then riderSaw = true end
		local trips = rc and rc.W and rc.W.db and rc.W.db.rides
		for _, trip in ipairs(type(trips) == "table" and trips or {}) do
			if trip.id == rideId and not trip.unpaid then riderSaw = true end
		end
		if not (driverSaw and riderSaw) then kinds.paid_lost = true end
	end

	T.clean(w)
	return kinds
end

test("net.rides: seeded /reload and logout scene across all ride stages has 0 lost records", function()
	local rng = makeRng(27201)
	local stages = { "request", "group", "summon", "land", "pay", "thank" }
	local counts = { paid_lost = 0, driver_only = 0, rider_only = 0, stuck = 0, error = 0, total = 0 }
	local details = {}

	for _, stage in ipairs(stages) do
		for _, who in ipairs({ "rider", "driver" }) do
			for _, how in ipairs({ "reload", "logout" }) do
				counts.total = counts.total + 1
				local wait = stage == "pay" and (rng:int(4) * 0.15) or (rng:int(6) - 1)
				local gap = 5 + rng:int(30)
				local tradeOrder = rng:next() < 0.5 and "real" or nil
				local kinds = runOneScene({
					stage = stage,
					who = who,
					how = how,
					wait = wait,
					gap = gap,
					tradeOrder = tradeOrder,
				})
				for k in pairs(kinds) do
					counts[k] = (counts[k] or 0) + 1
					details[#details + 1] = string.format("%s/%s/%s(w=%.2f,g=%d):%s", stage, who, how, wait, gap, k)
				end
			end
		end
	end

	-- Extra deterministic edge cases at pay (immediate reload/logout with real tradeOrder)
	for _, who in ipairs({ "rider", "driver" }) do
		for _, how in ipairs({ "reload", "logout" }) do
			counts.total = counts.total + 1
			local kinds = runOneScene({
				stage = "pay",
				who = who,
				how = how,
				wait = 0,
				gap = 10,
				tradeOrder = "real",
			})
			for k in pairs(kinds) do
				counts[k] = (counts[k] or 0) + 1
				details[#details + 1] = string.format("pay-imm/%s/%s:%s", who, how, k)
			end
		end
	end

	local summary = string.format(
		"total=%d paid_lost=%d driver_only=%d rider_only=%d stuck=%d error=%d [%s]",
		counts.total, counts.paid_lost, counts.driver_only, counts.rider_only, counts.stuck, counts.error,
		table.concat(details, "; ")
	)
	eq(counts.paid_lost, 0, "paid_lost: " .. summary)
	eq(counts.driver_only, 0, "driver_only: " .. summary)
	eq(counts.rider_only, 0, "rider_only: " .. summary)
	eq(counts.stuck, 0, "stuck: " .. summary)
	eq(counts.error, 0, "error: " .. summary)
end)

test("net.rides: reload never counts unflagged purse diff and never revives cancelled/endedBy/paid", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Ratchet", shards = 10 })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 200000 })
	T.settle(w)
	T.goOnline(d)

	local ride = r.W.RequestRide(key(ANITA))
	ok(ride, "ride requested")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "driver accepted")
	w:advance(1)
	w:invite(d, TESTCHAR)
	w:advance(0.5)
	if not r.W.InGroup() then
		hw(w, r, r.env.AcceptGroup)
		w:advance(1)
	end
	w:move(TESTCHAR, "Ratchet")
	d.W.Drive.Do("ARRIVED", TESTCHAR)
	w:advance(1)

	-- Open trade, do NOT complete it, rider loses gold (e.g. vendor) and reloads
	ok(w:openTrade(d.player, r.player), "trade opened")
	w:advance(0.5)
	r.player.money = r.player.money - 50000
	local r2 = w:reload(r)
	w:advance(1)
	eq(r2.W.ride.paid, nil, "unflagged purse difference never counted as paid on reload")
	eq(r2.W.ride.paidSoFar, nil, "unflagged purse difference never counted as paidSoFar on reload")

	-- Cancel/end ride and verify driver A/S/P never revives it
	hw(w, r2, r2.W.EndRide, "rider")
	w:advance(0.5)
	eq(r2.W.ride.endedBy, "rider", "ride endedBy rider")
	d.W.SendTo(TESTCHAR, "A", ride.id, 50000, 30)
	d.W.SendTo(TESTCHAR, "S", ride.id, "summoning", ANITA)
	d.W.SendTo(TESTCHAR, "P", ride.id, 1, 30)
	w:advance(1)
	eq(r2.W.RideActive(), false, "endedBy ride is never revived by A/S/P")

	T.clean(w)
end)
