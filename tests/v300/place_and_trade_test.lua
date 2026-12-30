-- 3.0.0: a Wuber rider keeps hearing their place in line after the invite; and a second click right after the one that accepted a
-- trade goes to the same trade's button, never to anything else. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"

-- Ana drives with two clickers; Dan has landed and his fare is in the trade window; Eve is offline or away
local function trading()
	local w = H.NewWorld({})
	w.helperEvents = false
	local ana = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } }, captain = "", wizard = true } } } } })
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:addBot(EVE, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:group({ ANA, BOB, CAM, DAN, EVE })
	w:advance(1)
	local DR = ana.W.Drive
	DR.SetOpen(true)
	w:advance(3)
	DR.Do("ADD", DAN)
	w:advance(1)
	DR.Button.Refresh()
	ana:clickOn(ana.env.WuberDriveButton)
	w:advance(2)
	w:clickPortal(BOB) w:clickPortal(CAM)
	ana:fire("BAG_UPDATE_DELAYED")
	local c = DR.customers[key(DAN)]
	for _ = 1, 40 do if c.state == "arrived" then break end w:advance(0.25) end
	eq(c.state, "arrived", "setup: Dan is here")
	for _ = 1, 40 do if w:player(DAN).trade then break end w:advance(0.25) end
	w:typeTradeMoney(w:player(DAN), 1, 0, 0)
	w:advance(0.1)
	local n = 0
	ana.env.TradeFrameTradeButton:HookScript("OnClick", function() n = n + 1 end)
	eq(DR.Plan().title, "Accept 1g from Dan", "setup")
	return w, ana, DR, function() DR.Button.Refresh() ana:clickOn(ana.env.WuberDriveButton) return n end
end

test("v300 trade: a second click right after the first goes to the same trade button; a third, or a late one, does not", function()
	local w, ana, DR, press = trading()
	eq(press(), 1, "accepted")
	eq(DR.Plan().title, "Waiting for Dan to accept")
	w:advance(0.2)
	eq(press(), 2, "the second click closes the game's wait")
	w:advance(0.2)
	eq(press(), 2, "a third does nothing")
	w:advance(1)
	eq(press(), 2, "nor a late one")
	T.clean(w)
end)

test("v300 trade: other gold in the window, or another rider's turn: the second click does nothing at all", function()
	local w, ana, DR, press = trading()
	eq(press(), 1)
	w:typeTradeMoney(w:player(DAN), 1, 50, 0)
	w:advance(0.1)
	eq(press(), 1, "other gold")
	T.clean(w)
	w, ana, DR, press = trading()
	eq(press(), 1)
	DR.Do("ADD", EVE)
	w:tradeAccept(w:player(DAN))
	w:advance(0.1)
	local casts = w.casts
	press()
	eq(w.casts, casts, "the quick second click summons nobody")
	w:advance(1)
	press()
	w:advance(0.5)
	eq(w.casts, casts + 1, "the next click does")
	T.clean(w)
end)

test("v300 place: riders who were invited hear their place in the order of the summons, and move up", function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local bob, ana = T.rider(w, T.BOB), T.rider(w, T.ANA)
	T.settle(w)
	T.goOnline(d)
	local DR = d.W.Drive
	T.requestVia(bob, "anita lift")
	w:advance(5)
	T.requestVia(ana, "anita lift")
	w:advance(10)
	local cb, ca = DR.customers[key(T.BOB)], DR.customers[key(T.ANA)]
	ok(cb and ca, "both listed")
	local function inGroup(c) return c.state == "joined" or c.state == "invited" end
	ok(inGroup(cb) and inGroup(ca), "both invited: " .. cb.state .. ", " .. ca.state)
	eq(bob.W.ride.position or 1, 1, "Bob is next: no other place was told")
	eq(ana.W.ride.position, 2, "Ana is second")
	DR.Remove(cb, "drop")
	w:advance(4)
	eq(ana.W.ride.position, 1, "Ana moved up")
	T.clean(w)
end)

-- six riders ask Ana at once and her group holds five. versions: { [rider's number] = the Wuber they have }
local LINE = { "Bob Stone", "Cal Reed", "Bea Jones", DAN, EVE, "Fay Reed" }
local function six(versions)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA)
	local rs = {}
	for i, n in ipairs(LINE) do rs[i] = T.rider(w, n, { version = versions and versions[i] or "3.0.0" }) end
	T.settle(w)
	T.goOnline(d)
	for _, r in ipairs(rs) do T.requestVia(r, "anita lift") end
	local last = {}
	-- s seconds go by; nobody's place goes up in any of them
	local function pass(s)
		for _ = 1, s * 2 do
			w:advance(0.5)
			for i, r in ipairs(rs) do
				local at = r.W.RidePlace and r.W.RidePlace(r.W.ride) or nil
				if at and last[i] then ok(at <= last[i], LINE[i] .. "'s place went up: " .. last[i] .. " to " .. at) end
				last[i] = at or last[i]
			end
		end
	end
	pass(12)
	local DR = d.W.Drive
	local function state(i) local c = DR.customers[key(LINE[i])] return c and c.state end
	eq(state(4), "joined", "setup: four are in the group")
	eq(state(5) .. "," .. state(6), "queued,queued", "setup: two wait outside")
	return w, d, rs, pass, state
end
local function reads(r) local q = r.W.Mod("UI.Rider.Ride").Data(nil, {}).queue return q and q.text or "" end

test("v300 place: a full group: who waits outside counts those inside too, and nobody reads \"next\" while others are summoned first", function()
	local w, d, rs, pass, state = six()
	for i = 2, 6 do ok(reads(rs[i]):find("You're " .. i .. (i == 2 and "nd" or i == 3 and "rd" or "th") .. " in line", 1, true), LINE[i] .. " reads: " .. reads(rs[i])) end
	eq(rs[5].W.ride.position, 1, "what goes with the queue in the driver's row stays the place in the queue")
	-- one after the other is gone from the group: Eve and Fay come in
	for gone = 1, 5 do
		d.W.Drive.Remove(d.W.Drive.customers[key(LINE[gone])], "drop")
		w:leave(LINE[gone], "left")
		pass(25)
		for i = gone + 1, 6 do
			local place, words = i - gone, reads(rs[i])
			if words:find("next", 1, true) then eq(place, 1, LINE[i] .. " reads: " .. words) end
			local at = tonumber(words:match("You're (%d+)"))
			if at then eq(at, place, LINE[i] .. " reads: " .. words) end
			if i <= 4 then ok(words ~= "", LINE[i] .. " was inside from the start: the place is told") end
		end
	end
	eq(state(6), "joined", "Fay is in the group too")
	T.clean(w)
end)

test("v300 place: a rider with an older Wuber is told place and time in the queue as before", function()
	local w, _, rs = six({ [5] = "2.9.25" })
	eq(rs[5].W.ride.position .. " " .. rs[5].W.ride.eta, "1 0", "the first of the queue")
	eq(rs[6].W.ride.position .. " " .. rs[6].W.ride.eta, "2 300", "the newer Wuber behind them: five summons first")
	T.clean(w)
end)
