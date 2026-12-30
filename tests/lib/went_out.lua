-- The hands of the rides whose caster loses the window's own cast (a /reload in the summon): tests/v300/summon_went_out_test.lua,
-- tests/v2912/went_out_old_test.lua (one player runs the version before) and tests/cancelfare/crossing_test.lua. Not a test file itself.
return function(T)
	local G = {}
	local ok, eq = T.ok, T.eq
	local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
	local X = dofile(T.dir .. "/lib/twin.lua")(T)
	local FARE, DAN = 10000, "Dan Miller"
	G.P, G.X, G.FARE, G.DAN = P, X, FARE, DAN

	-- how often the rider was sent this line of the ride (kind S or G, what follows the ride's id)
	local function told(w, kind, what, rider)
		local n = 0
		for _, e in ipairs(X.sent(w, nil, "WUBER", kind)) do
			if P.key(e.target) == P.key(rider or P.RIDER) and e.text:find("^%u~1~%w+~" .. what) then n = n + 1 end
		end
		return n
	end
	local function wentOut(w, n, when)
		eq(told(w, "S", "portal"), n, when .. ": told that the portal was done")
		eq(told(w, "G", "s~"), n, when .. ": told that the summon went out")
	end

	-- two Warlocks and a clicker, all with Wuber; caster: who summons ("-": whoever clicks). A rider with Wuber, and one without who is next
	local function booked(w, caster)
		local crew = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1 }, { extra = { caster = caster or "-" } })
		local r = P.rider(w, P.RIDER)
		T.settle(w)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:addBot(DAN, { spot = "Orgrimmar", acceptsInvites = true, acceptsSummon = false })
		w:botWhisper(DAN, crew[1], "summon to Ratchet pls")
		P.wait(w, 40, DAN .. " is in the group", function() return P.rowState(crew[1], DAN) == "joined" end)
		return { cap = crew[1], second = crew[2], clicker = crew[3], r = r, payee = caster and "second" or "cap" }
	end

	-- the cast ends while the window is shut: no event reaches it
	local function gone(w, name)
		if w.ritual == w.rituals[name] then w.ritual = nil end
		w.rituals[name] = nil
	end

	local function castBy(w, c, who)
		P.cast(w, c, P.RIDER)
		P.reach(w, who.r, "summoning")
	end

	local function rows(who, state, when)
		for name, c in pairs({ captain = who.cap, ["the other Warlock"] = who.second, ["the clicker"] = who.clicker }) do
			eq(P.rowState(c, P.RIDER), state, when .. ": the rider on the list of " .. name)
		end
	end

	-- the rider takes the summon and pays; the fare is due once and paid once
	local function landAndPay(w, who)
		local had = who.r.player.money
		P.takeSummon(w, who.r)
		P.reach(w, who.r, "arrived")
		w:advance(3)
		eq(who.cap.W.Drive.Due(P.row(who.cap, P.RIDER)), FARE, "due once they landed")
		P.pay(w, who[who.payee], who.r, FARE)
		P.idle(w, 10)
		eq(P.state(who.r), "done", "paid")
		eq(had - who.r.player.money, FARE, "paid once")
		local x = P.row(who.cap, P.RIDER)
		eq(x and who.cap.W.Drive.Due(x) or 0, 0, "nothing is due any more")
	end

	-- The caster's window goes through a /reload, the portal is done so many seconds later: the next rider is next, each step is said
	-- once, the fare is due once and paid once.
	function G.reloadedSummon(w, late, caster)
		local who = booked(w, caster)
		local by = caster and "second" or "cap"
		castBy(w, who[by], who)
		who[by] = w:reload(who[by])
		w:advance(late)
		P.portal(w, caster and who.cap or who.second, who.clicker)
		ok(who.r.player.pendingSummon, "the box is up")
		w:advance(4)
		rows(who, "waiting", "the box is up")
		ok(who[by].W.Drive.Plan().title:find("Dan", 1, true), "the next rider is next: " .. who[by].W.Drive.Plan().title)
		wentOut(w, 1, "the box is up")
		who[by] = w:reload(who[by])
		w:advance(8)
		rows(who, "waiting", "another /reload")
		wentOut(w, 1, "another /reload")
		landAndPay(w, who)
		wentOut(w, 1, "at the end")
		eq(told(w, "S", "failed"), 0, "called failed")
	end

	G.told, G.wentOut, G.booked, G.gone, G.castBy, G.rows, G.landAndPay = told, wentOut, booked, gone, castBy, rows, landAndPay
	return G
end
