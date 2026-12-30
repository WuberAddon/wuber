-- The scene of tests/v3_pay (and v2931/cancel_300_test): the captain takes the gold in the riders' town, a Warlock of the crew summons at the
-- stone with two friends who click. Not a test file. local L = dofile(T.dir .. "/v3_pay/lib.lua")(T)
return function(T)
	local ok = T.ok
	local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
	local L = { P = P, ANA = "Ana Smith", BEA = "Bea Jones", CAM = "Cam Helper", DEE = "Dee Helper", RAE = "Rae Rider", TOWN = "Orgrimmar", STONE = "Ratchet" }
	local key = P.key

	-- o.own: every window is marked as one player's own (nobody else clicks)
	function L.scene(o)
		o = o or {}
		local w = T.newWorld()
		w.autoConvert = true
		local s = { w = w, crew = {} }
		local add = w.addClient
		for i, me in ipairs({ L.ANA, L.BEA }) do
			s.crew[i] = add(w, me, { version = "3.0.0", spot = i == 1 and L.TOWN or L.STONE, class = i == 1 and "MAGE" or "WARLOCK", shards = 20, saved = { Wuber = { chars = {
				[key(me)] = { captain = i == 1 and "" or L.ANA, summoners = i == 1 and { key(L.BEA) } or nil, wizard = true, price = 10000,
					crew = { { name = i == 1 and L.BEA or L.ANA, role = i == 1 and "lock" or "helper", app = true }, { name = L.CAM, role = "helper", app = false },
						{ name = L.DEE, role = "helper", app = false } } } } } } })
		end
		s.ana, s.bea = s.crew[1], s.crew[2]
		w:addBot(L.CAM, { spot = L.STONE, class = "MAGE" })
		w:addBot(L.DEE, { spot = L.STONE, class = "MAGE" })
		s.rae = add(w, L.RAE, { version = "3.0.0", spot = L.TOWN, class = "ROGUE", money = 900000 })
		w:group({ L.ANA, L.BEA, L.CAM, L.DEE })
		T.settle(w)
		if o.own then for _, c in ipairs(s.crew) do for _, n in ipairs({ L.CAM, L.DEE }) do c.W.Drive.SetBookOwn(key(n), true) end end end
		ok(s.ana.W.Drive.SetOpen(true), "open")
		w:advance(20)
		return s
	end

	function L.row(c) return c.W.Drive.customers[key(L.RAE)] end
	function L.due(c) return L.row(c) and c.W.Drive.Due(L.row(c)) end

	function L.ask(s)
		local w, r = s.w, s.rae
		P.knows(w, r, L.ANA)
		local got, why = r.W.RequestRide(key(L.ANA))
		ok(got, "booked: " .. tostring(why))
		P.wait(w, 40, "in the group and on the list", function()
			if r.popups.PARTY_INVITE and not r.player.group then r:asClick(function() r.env.AcceptGroup() end) end
			return r.player.group and L.row(s.ana) and L.row(s.ana).state == "joined"
		end)
		w:advance(4)
	end

	-- from: who puts the gold in; to: who gets it (windows or bots)
	function L.trade(s, from, to, copper)
		local w = s.w
		from, to = from.player or from, to.player or to
		if not from.trade then ok(w:openTrade(from, to), "the trade opens") end
		w:advance(1)
		w:typeTradeMoney(from, math.floor(copper / 10000), math.floor(copper % 10000 / 100), 0)
		w:advance(0.5)
		w:tradeAccept(from)
		w:advance(0.5)
		if to.trade then w:tradeAccept(to) end
		w:advance(4)
	end
	function L.pays(s, copper) L.trade(s, s.rae, s.ana, copper) end
	function L.handsBack(s, copper) L.trade(s, s.ana, s.rae, copper) end

	function L.box(s)
		P.cast(s.w, s.bea, L.RAE)
		P.portal(s.w, L.CAM, L.DEE)
		P.wait(s.w, 10, "the summon box", function() return s.rae.player.pendingSummon end)
	end
	-- summoned by the Warlock and landed; which states the rider's window went through
	function L.lands(s)
		local seen = {}
		L.box(s)
		s.w:advance(1)
		s.rae:asClick(function() s.rae.env.C_SummonInfo.ConfirmSummon() end)
		for _ = 1, 24 do
			s.w:advance(0.5)
			if s.rae.W.ride then seen[s.rae.W.ride.state] = true end
		end
		return seen
	end
	return L
end
