-- 2.9.6, who of a crew may take a ride's fare: the driver tells the rider's Wuber the crew's Warlocks and the windows marked "My own
-- window", so a trade opened by somebody who only clicks the portal is warned about. A rider who leaves owing while somebody who
-- only clicks is about gets a row to decide on, never an automatic block; the captain sees it whoever of the crew summoned.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 crew fare"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DEE = "Ana Smith", "Bea Jones", "Cal Brown", "Dee Ward"
local RIDER = "Dan Miller"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana (Warlock) drives with Dee (Warlock), Bea (Rogue) and Cal (Priest); own: names Ana marked as her own windows.
-- rider: a real rider window that asks for the ride (else a bot in the group). Returns w, ana, the others by name, r.
local function scene(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local class = { [ANA] = "WARLOCK", [BEA] = "ROGUE", [CAL] = "PRIEST", [DEE] = "WARLOCK" }
	local names = opts.names or { ANA, BEA, CAL, DEE }
	local c = {}
	for _, me in ipairs(names) do
		local crew = {}
		for _, n in ipairs(names) do
			if n ~= me then crew[#crew + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		local char = { crew = crew, captain = me == ANA and "" or ANA, wizard = true }
		if me == ANA then
			char.bookOwn = {}
			for _, n in ipairs(opts.own or {}) do char.bookOwn[key(n)] = true end
		end
		c[me] = w:addClient(me, { spot = "Undercity", class = class[me], saved = { Wuber = { chars = { [key(me)] = char } } } })
	end
	local r = w:addClient(RIDER, { spot = "Orgrimmar", class = "MAGE", money = 90000000 })
	if #names > 1 then w:group(names) end
	w:advance(15)
	local DR = c[ANA].W.Drive
	DR.SetOpt("autoTrade", false)
	DR.SetOpt("crewOnCall", true)
	DR.SetOpen(true)
	w:advance(8)
	local row = r.W.drivers[key(ANA)]
	ok(row, "setup: Ana is listed")
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	w:advance(12)
	ok(DR.customers[key(RIDER)], "setup: taken")
	return w, c[ANA], c, r
end

-- Ana summons the rider, who lands and has not paid yet
local function land(w, ana, r)
	local DR = ana.W.Drive
	DR.Do("CAST", RIDER) w:advance(1)
	DR.Do("END", RIDER, 1) w:advance(1)
	r.player.zone, r.player.spot = ana.player.zone, ana.player.spot
	DR.SetState(DR.customers[key(RIDER)], "arrived")
	w:advance(1)
end

local function stages(w)
	local out = {}
	for _, e in ipairs(T.msgs(w, "S", ANA)) do if e.target == RIDER then out[#out + 1] = T.fields(e) end end
	return out
end

test("296 crew fare: the rider is told the crew's Warlocks and the driver's own windows, and nobody who only clicks", function()
	local w, ana, _, r = scene({ own = { CAL } })
	land(w, ana, r)
	local all = stages(w)
	ok(#all >= 3, "setup: steps were sent: " .. #all)
	for _, f in ipairs(all) do
		local said = {}
		for i = 5, #f do said[key(f[i])] = true end
		eq(said[key(DEE)], true, f[4] .. ": the second Warlock")
		eq(said[key(CAL)], true, f[4] .. ": Ana's own window")
		eq(said[key(BEA)], nil, f[4] .. ": not the clicker")
	end
	local W = r.W
	eq(W.RideTrader(W.ride, ANA), true) eq(W.RideTrader(W.ride, DEE), true) eq(W.RideTrader(W.ride, CAL), true)
	eq(W.RideTrader(W.ride, BEA), false, "a trade with the clicker is not the ride's")
	T.clean(w)
end)

test("296 crew fare: with clickers only the step reads as a driver's without a crew, as every older Wuber knows it", function()
	local w, ana, _, r = scene({ names = { ANA, BEA, CAL } })
	land(w, ana, r)
	for _, f in ipairs(stages(w)) do eq(#f, 4, "id and step, no more: " .. table.concat(f, "~")) end
	eq(r.W.RideTrader(r.W.ride, ANA), true, "the driver is always right")
	T.clean(w)
end)

test("296 crew fare: a crew member the game shows as another class is never named as the one to pay", function()
	local w, ana, c = scene()
	local DR = ana.W.Drive
	local real = DR.PayeeKey -- (3.0.0: Drive.Net asks this one; who cast stands before what DR.Payee expects)
	DR.PayeeKey = function() return key(BEA) end
	DR.Do("CAST", RIDER) w:advance(1)
	DR.PayeeKey = function() return key(DEE) end
	DR.Do("END", RIDER, 1) w:advance(1)
	DR.PayeeKey = real
	local all = stages(w)
	for _, f in ipairs(all) do ok(f[5] == nil or key(f[5]) ~= key(BEA), "not Bea: " .. table.concat(f, "~")) end
	eq(key(all[#all][5] or ""), key(DEE), "a second Warlock still is")
	ok(c[BEA], "Bea is there")
	T.clean(w)
end)

local function tradeSays(w, r, with)
	local toasts, real = {}, r.W.UI.Toast
	r.W.UI.Toast = function(t, ...) toasts[#toasts + 1] = tostring(t) return real(t, ...) end
	w:openTrade(with, r)
	r.env.TradeFrame:Show()
	w:advance(1)
	r.W.UI.Toast = real
	w:tradeCancel(r)
	r.env.TradeFrame:Hide()
	w:advance(1)
	return table.concat(toasts, " | ")
end

test("296 crew fare: the rider is warned about a clicker's trade, never about the driver's, the Warlock's or the driver's own window's", function()
	local w, ana, c, r = scene({ own = { CAL } })
	land(w, ana, r)
	r.W.ride.state = "arrived"
	for _, n in ipairs({ ANA, DEE, CAL }) do
		local said = tradeSays(w, r, c[n])
		ok(not said:find("isn't your driver", 1, true), n .. ": " .. said)
	end
	local said = tradeSays(w, r, c[BEA])
	ok(said:find("isn't your driver or crew. Don't pay this trade: pay ", 1, true), "Bea: " .. said)
	T.clean(w)
end)

-- the rider leaves the group owing; returns the driver's block entry and the row
local function leave(w, ana)
	w:leave(RIDER)
	w:advance(15)
	local DR = ana.W.Drive
	local row
	for _, e in ipairs(DR.LeftUnpaidList()) do if e.key == key(RIDER) then row = e end end
	return DR.BlockEntry(key(RIDER)), row
end

test("296 crew fare: a rider who leaves owing with other people of the crew about is a row, not a block", function()
	local w, ana, _, r = scene({ names = { ANA, BEA } })
	land(w, ana, r)
	local alerts = {}
	ana.W.Listen("DRIVE_ALERT", function(text) alerts[#alerts + 1] = tostring(text) end)
	local block, row = leave(w, ana)
	eq(block, nil, "not blocked by itself")
	ok(row and row.due > 0, "listed with what is owed")
	local said = table.concat(alerts, " | ")
	ok(said:find("left without paying", 1, true) and said:find("Ask " .. BEA .. " if they paid.", 1, true), "the driver is told whom to ask: " .. said)
	eq(ana.W.Drive.BlockLeftUnpaid(key(RIDER)), true, "the driver's own click")
	ok(ana.W.Drive.BlockEntry(key(RIDER)), "blocks")
	T.clean(w)
end)

test("296 crew fare: the same when the others left just before the rider, and a payment heard late takes the row away", function()
	local w, ana, _, r = scene({ names = { ANA, BEA, CAL } })
	land(w, ana, r)
	w:leave(BEA) w:leave(CAL)
	for _, n in ipairs({ BEA, CAL }) do ana.W.Drive.peers[key(n)] = nil end
	local block, row = leave(w, ana)
	eq(block, nil, "not blocked by itself") ok(row, "listed")
	ana.W.Drive.Do("PAID", RIDER, row.due)
	w:advance(1)
	eq(#ana.W.Drive.LeftUnpaidList(), 0, "paid after all: the row goes")
	T.clean(w)
end)

test("296 crew fare: a driver alone, or with only their own windows and crew Warlocks, blocks by itself as before", function()
	for _, o in ipairs({ { names = { ANA } }, { names = { ANA, BEA, CAL }, own = { BEA, CAL } }, { names = { ANA, DEE } },
		{ names = { ANA, BEA, DEE }, own = { BEA } } }) do
		local w, ana, _, r = scene(o)
		land(w, ana, r)
		local block, row = leave(w, ana)
		local tag = table.concat(o.names, ", ")
		ok(block and block.reason:find(ana.W.Drive.NONPAY_REASON, 1, true), tag .. ": blocked")
		eq(row, nil, tag .. ": no row")
		T.clean(w)
	end
end)

test("296 crew fare: a crew Warlock summons and the rider leaves owing: the captain gets the row too, unless they paid", function()
	for _, o in ipairs({ { names = { ANA, DEE } }, { names = { ANA, DEE, BEA } }, { names = { ANA, DEE }, own = { DEE } },
		{ names = { ANA, DEE, BEA }, paid = true } }) do
		local w, ana, c, r = scene(o)
		local DR, dee = ana.W.Drive, c[DEE].W.Drive
		local tag = table.concat(o.names, ", ") .. (o.own and ", Dee marked" or "") .. (o.paid and ", paid" or "") .. ": "
		dee.Do("CAST", RIDER) w:advance(1)
		dee.Do("END", RIDER, 1) w:advance(1)
		r.player.zone, r.player.spot = ana.player.zone, ana.player.spot
		for _, D in ipairs({ DR, dee }) do D.SetState(D.customers[key(RIDER)], "arrived") end
		w:advance(1)
		w:leave(RIDER)
		w:advance(3)
		if o.paid then dee.Do("PAID", RIDER, 1000000) end
		w:advance(17)
		eq(#DR.LeftUnpaidList(), (o.own or o.paid) and 0 or 1, tag .. "the captain's row")
		eq(DR.BlockEntry(key(RIDER)) ~= nil, o.own ~= nil, tag .. "blocked at the captain's by itself only by an own window")
		eq(dee.BlockEntry(key(RIDER)) ~= nil, #o.names == 2, tag .. "the summoner's window: a block, or a row with a clicker about")
		if not o.own and not o.paid then
			eq(DR.BlockLeftUnpaid(key(RIDER)), true, tag .. "the captain's click")
			ok(DR.BlockEntry(key(RIDER)), tag .. "blocks")
		end
		T.clean(w)
	end
end)

test("296 crew fare: the row for a rider the crew Warlock's window blocked, once dismissed, does not come again", function()
	local w, ana, c, r = scene({ names = { ANA, DEE } })
	local DR, dee = ana.W.Drive, c[DEE].W.Drive
	dee.Do("CAST", RIDER) w:advance(1)
	dee.Do("END", RIDER, 1) w:advance(1)
	r.player.zone, r.player.spot = ana.player.zone, ana.player.spot
	for _, D in ipairs({ DR, dee }) do D.SetState(D.customers[key(RIDER)], "arrived") end
	w:leave(RIDER)
	w:advance(2)
	dee.Blacklist(RIDER, "left without paying")
	w:advance(1)
	eq(#DR.LeftUnpaidList(), 1, "listed as soon as the other window blocks")
	eq(DR.DismissLeftUnpaid(key(RIDER)), true, "dismissed")
	w:advance(20)
	eq(#DR.LeftUnpaidList(), 0, "stays away")
	eq(DR.BlockEntry(key(RIDER)), nil, "not blocked at the captain's")
	T.clean(w)
end)

test("296 crew fare: with the block switched off the driver is only told, with a crew as without", function()
	local w, ana, _, r = scene({ names = { ANA, BEA } })
	ana.W.Drive.SetOpt("autoBlock", false)
	land(w, ana, r)
	local block, row = leave(w, ana)
	eq(block, nil, "no block") eq(row, nil, "no row")
	T.clean(w)
end)
