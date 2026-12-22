-- The hands of the scripted rides in tests/oldnew/: what a rider, a driver, a clicker and the game do, through things that
-- both Wubers have: a click on a secure button where it is drawn, a trade typed by hand, the game's own summon box, or a
-- public W.* name. Not a test file itself. local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
return function(T)
	local P = {}
	local H, ok, eq = T.H, T.ok, T.eq

	P.DRIVER, P.SECOND, P.THIRD = T.ANITA, T.BOB, T.BEA
	P.RIDER, P.RIDER2, P.RIDER3 = T.TESTCHAR, "Dan Miller", "Eve Moss"
	P.CLICK1, P.CLICK2 = "Cam Helper", "Dee Helper"
	P.SPOT = "Ratchet"

	function P.key(name) return (name:lower():gsub("[%s%-]+", " ")) end
	local key = P.key

	-- time runs until fn() says yes; what: named when it never does
	function P.wait(w, limit, what, fn)
		local stop = w.time + limit
		while true do
			local v = fn()
			if v then return v end
			if w.time >= stop then error("waited " .. limit .. " s in vain: " .. what, 2) end
			w:advance(0.5)
		end
	end

	-- a long quiet while: one frame a second (a timer still runs on its own time)
	function P.idle(w, seconds)
		local step = w.frameStep
		w.frameStep = 1
		w:advance(seconds)
		w.frameStep = step
	end

	---------------------------------------------------------------------------
	-- Drivers and crews
	---------------------------------------------------------------------------

	-- a Warlock on their own at spot, with two friends without Wuber who click the portal, open for riders
	function P.driver(w, name, o)
		o = o or {}
		local d = T.driver(w, name or P.DRIVER, { spot = o.spot or P.SPOT, saved = o.saved, shards = o.shards or 20 })
		d.clickers = {}
		for i = 1, o.clickers or 2 do
			local n = (o.clickerNames or { P.CLICK1, P.CLICK2 })[i]
			w:addBot(n, { spot = o.spot or P.SPOT, class = "MAGE" })
			d.clickers[i] = n
		end
		local ch = d.W.Char()
		ch.wizard = true
		ch.price = o.price or 5000
		return d
	end

	-- the friends are in the driver's group and known as clickers, and the driver opens
	function P.open(w, d)
		if #d.clickers > 0 then
			for _, n in ipairs(d.clickers) do d.W.Drive.AddPlainHelper(n) end
			w:group({ d.player.name, unpack(d.clickers) })
			w:advance(1)
		end
		ok(d.W.Drive.SetOpen(true) ~= false, d.player.name .. " could not open")
		w:advance(3)
	end

	-- WuberDB of a crew member, as the wizard leaves it: lock1 is the captain
	function P.crewSaved(me, locks, helpers, extra)
		local crew = {}
		for i, list in ipairs({ locks, helpers }) do
			for _, n in ipairs(list) do if n ~= me then crew[#crew + 1] = { name = n, role = i == 1 and "lock" or "helper", app = true } end end
		end
		local ch = { crew = crew, captain = me == locks[1] and "" or locks[1], wizard = true, price = 5000 }
		for k, v in pairs(extra or {}) do ch[k] = v end
		return { Wuber = { chars = { [key(me)] = ch } } }
	end

	-- a whole crew of Wuber windows, grouped, the captain (locks[1]) open. o.extra: more saved fields of the captain
	function P.crew(w, locks, helpers, o)
		o = o or {}
		local cs, names = {}, {}
		for i, list in ipairs({ locks, helpers }) do
			for _, n in ipairs(list) do
				names[#names + 1] = n
				cs[#cs + 1] = w:addClient(n, { spot = o.spot or P.SPOT, class = i == 1 and "WARLOCK" or "MAGE", shards = i == 1 and 20 or 0,
					saved = P.crewSaved(n, locks, helpers, n == locks[1] and o.extra or nil), prepare = o.prepare })
			end
		end
		w:group(names)
		T.settle(w)
		if o.before then o.before(cs) end
		ok(cs[1].W.Drive.SetOpen(true) ~= false, "the crew could not open")
		w:advance(5)
		return cs
	end

	-- One click on the big button. True when it did something the game saw (a cast, a macro, a trade accepted).
	function P.press(c)
		local b = c.env.WuberDriveButton
		ok(b and H.visible(b), c.player.name .. ": the big button is hidden")
		local before = #c.world.macros + c.world.casts + c.world.trades
		c:clickOn(b)
		return #c.world.macros + c.world.casts + c.world.trades > before
	end

	function P.row(c, name) return c.W.Drive.customers[key(name)] end
	function P.rowState(c, name) local x = P.row(c, name) return x and x.state end

	---------------------------------------------------------------------------
	-- Riders
	---------------------------------------------------------------------------

	-- a rider in Orgrimmar with the window's splash over; o as T.rider's
	function P.rider(w, name, o)
		o = o or {}
		local r = T.rider(w, name or P.RIDER, { money = o.money or 500000, spot = o.spot, class = o.class, saved = o.saved, realm = o.realm })
		return r
	end

	-- the window opened on Ride (a rider joins the drivers' channel then), until the list has that driver open
	function P.look(r) r.W.UI.Show("home") end
	function P.knows(w, r, name)
		if not r.W.UI.IsShown() then P.look(r) end
		return P.wait(w, 90, r.player.name .. " lists " .. name, function() local d = r.W.drivers[key(name)] return d and d.state == "open" and d end)
	end

	-- the click on Request, where the button is drawn, on that driver's page. first: done just before the click (a change
	-- of the driver's that has not reached the rider yet)
	function P.request(w, r, name, first)
		r.W.UI.Show("confirm", key(name))
		w:advance(3)
		local b = r.env.WuberRequestButton
		ok(b and H.visible(b), r.player.name .. ": no Request button over " .. name .. "'s page")
		if first then first() end
		r:clickOn(b)
		w:advance(0.3)
		ok(r.W.ride and r.W.ride.driverKey == key(name), r.player.name .. ": the click asked " .. name)
		return r.W.ride
	end

	-- the click on Request over a button that asks for a place (whoever drives there, up to three one after another): the
	-- button here is the script's own, armed by UI.ArmPlaceRequest as the "Where to?" screen arms its button
	function P.requestPlace(w, r, place)
		P.look(r)
		w:advance(2)
		local env = r.env
		local b = env.CreateFrame("Button", nil, env.UIParent)
		b:SetSize(200, 40)
		b:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 20, 20)
		b:Show()
		r.W.UI.ArmPlaceRequest(b, place)
		w:advance(0.5)
		local s = env.WuberRequestButton
		ok(s and H.visible(s), r.player.name .. ": no Request button for a place")
		r:clickOn(s)
		w:advance(0.3)
		r.W.UI.ArmPlaceRequest(nil)
		b:Hide()
		ok(r.W.Booking.State().active and r.W.ride, r.player.name .. ": the click started a booking for " .. place)
		return r.W.ride
	end

	-- a booking for the place would ask these drivers, in this order (heard from themselves, not from another driver)
	function P.wouldAsk(w, r, place, names)
		if not r.W.UI.IsShown() then P.look(r) end
		local want = {}
		for i, n in ipairs(names) do want[i] = key(n) end
		want = table.concat(want, ", ")
		local got
		local good, err = pcall(P.wait, w, 120, "a booking for " .. place .. " asks " .. want, function()
			got = {}
			for i, d in ipairs(r.W.Booking.Plan(place, r.W.db.bookMaxGold and r.W.db.bookMaxGold * 10000 or nil).drivers) do got[i] = d.key end
			return table.concat(got, ", ") == want
		end)
		if not good then error(err .. "; it would ask " .. table.concat(got, ", "), 2) end
	end

	-- the whole ride after "in the group": summoned by d, two clickers without Wuber, landed, paid, five stars
	function P.finish(w, d, r, copper, stars)
		P.reach(w, r, "ingroup")
		P.cast(w, d, r.player.name)
		P.portal(w, d.clickers[1], d.clickers[2])
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		if copper then P.pay(w, d, r, copper) end
		if stars then P.stars(w, r, stars) end
	end

	-- the click on Cancel, where the button is drawn, on the page the window shows for the ride
	function P.cancel(w, r)
		if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
		w:advance(1)
		local b = r.env.WuberCancelButton
		ok(b and H.visible(b), r.player.name .. ": no Cancel button (ride " .. tostring(P.state(r)) .. ")")
		r:clickOn(b)
		w:advance(1)
		ok(not r.W.RideActive(), r.player.name .. ": the click on Cancel ended the ride (" .. tostring(P.state(r)) .. ")")
	end

	-- everything of the last ride is over: out of the group, the window shut, no open ride left on the driver's list
	function P.over(w, d, r)
		w:advance(3)
		if r.player.group then w:leave(r.player.name) end
		r.W.ClearRide()
		if r.W.UI.IsShown() then r.W.UI.Toggle(false) end
		P.idle(w, 40)
		local s = P.rowState(d, r.player.name)
		ok(s == nil or s == "paid" or s == "done", d.player.name .. " still lists " .. r.player.name .. ": " .. tostring(s))
	end

	function P.state(r) return r.W.ride and r.W.ride.state or nil end
	function P.reach(w, r, state, limit)
		local rank = r.W.RIDE_RANK
		return P.wait(w, limit or 60, r.player.name .. "'s ride gets to " .. state, function()
			local s = P.state(r)
			return s and (s == state or (rank[state] and (rank[s] or 0) >= rank[state]))
		end)
	end

	-- the game's own summon box: Accept. wuber: Wuber's "Accept summon" button instead
	function P.takeSummon(w, r, wuber)
		P.wait(w, 20, r.player.name .. " gets the summon box", function() return r.player.pendingSummon end)
		w:advance(2)
		if wuber then
			if not r.W.UI.IsShown() then r.W.UI.Toggle(true) w:advance(1) end
			r:clickText("Accept summon")
		elseif r.player.pendingSummon then r.env.C_SummonInfo.ConfirmSummon() end
		P.wait(w, 20, r.player.name .. " lands", function() return r.player.zone ~= "Orgrimmar" end)
		w:advance(2)
	end

	---------------------------------------------------------------------------
	-- The ride's steps
	---------------------------------------------------------------------------

	-- the driver's click on the big button casts on this rider
	function P.cast(w, d, name)
		P.wait(w, 40, d.player.name .. " casts on " .. name, function()
			local r = w.rituals and w.rituals[d.player.name]
			if r and r.target.name == name then return true end
			P.press(d)
			w:advance(0.5)
			r = w.rituals and w.rituals[d.player.name]
			return r and r.target.name == name
		end)
		w:advance(1.5)
	end

	-- both clickers click (names of players without Wuber, or windows)
	function P.portal(w, a, b)
		ok(w:clickPortal(a), "the first clicker clicks the portal")
		w:advance(1)
		ok(w:clickPortal(b), "the second clicker clicks the portal")
		w:advance(0.5)
	end

	-- the rider types the money and accepts; the driver accepts with the big button, or with Trade when that offers nothing
	function P.pay(w, d, r, copper, byHand)
		local dp, rp = d.player, r.player
		if not rp.trade then ok(w:openTrade(d, r), "the trade window opens") end
		w:advance(1)
		w:typeTradeMoney(rp, math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100)
		w:advance(0.5)
		w:tradeAccept(rp)
		w:advance(0.5)
		if dp.trade and not byHand then P.press(d) w:advance(0.5) end
		if dp.trade then w:tradeAccept(dp) end
		w:advance(3)
	end

	function P.stars(w, r, n)
		ok(r.W.Rate(n) ~= false, r.player.name .. " could not rate the ride")
		w:advance(3)
	end

	return P
end
