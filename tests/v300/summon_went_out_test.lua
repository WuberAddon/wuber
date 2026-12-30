-- The portal is finished while the caster's window has lost its own cast (a /reload in the middle of it): the summon went out all
-- the same, so the rider waits for it like after any other, and the next rider is next. Only on what this window saw itself: a box
-- at the rider that may be another Warlock's or an older one makes no summon of a cast that broke.
-- (A cast that broke with no box at the rider, told once as failed: reload_mid_summon_test.lua.)
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local G = dofile(T.dir .. "/lib/went_out.lua")(T)
local P, FARE, DAN = G.P, G.FARE, G.DAN
local told, wentOut, booked, gone, castBy, rows, landAndPay = G.told, G.wentOut, G.booked, G.gone, G.castBy, G.rows, G.landAndPay

for _, case in ipairs({ { "the captain casts" }, { "the other Warlock is the caster", caster = P.SECOND } }) do
	for _, late in ipairs({ 0, 1, 4 }) do
		test(("v300 summon went out: a /reload in it, the portal is done %d s later (%s): the next rider is next, said once, paid once"):format(late, case[1]), function()
			local w = T.newWorld()
			G.reloadedSummon(w, late, case.caster)
			T.clean(w)
		end)
	end
end

-- a box that is not this cast's, or may not be: nothing of it is called mine, nobody owes, and the rider is summoned again
local function notMine(w, who, when)
	w:advance(5)
	for _, c in ipairs({ who.cap, who.second }) do ok(P.rowState(c, P.RIDER) ~= "waiting", when .. ": no summon of ours") end
	wentOut(w, 0, when)
	w:advance(who.cap.W.Drive.WAIT_TTL + 5)
	rows(who, "joined", when .. ", later")
	wentOut(w, 0, when .. ", later")
	eq(told(w, "S", "failed"), 1, when .. ": told once that it did not go through")
	eq(P.state(who.r), "ingroup", when .. ": the rider's page, nothing to pay")
	eq(who.r.player.money, who.money, when .. ": nothing paid")
	P.cast(w, who.cap, P.RIDER)
	P.portal(w, who.second, who.clicker)
	w:advance(3)
	wentOut(w, 1, "summoned again")
	landAndPay(w, who)
	T.clean(w)
end

test("v300 summon went out: my cast broke in a /reload, somebody else's box comes to the rider: not called mine", function()
	local w = T.newWorld()
	local who = booked(w)
	who.money = who.r.player.money
	castBy(w, who.cap, who)
	gone(w, P.DRIVER)
	who.cap = w:reload(who.cap)
	w:after(1.5, function() w:summon(w:player(P.CLICK1), P.RIDER) end)
	notMine(w, who, "somebody else's box")
end)

for _, when in ipairs({ "broke in a /reload", "ran on after a /reload and broke then" }) do
	test("v300 summon went out: a box was at the rider before my cast, which " .. when .. ": not called mine", function()
		local w = T.newWorld()
		local who = booked(w)
		who.money = who.r.player.money
		w:summon(w:player(P.CLICK1), P.RIDER)
		w:advance(1)
		who.cap:setTarget(w:player(P.RIDER))
		w:castBy(w:player(P.DRIVER), w.ritualName, who.cap)
		w:advance(2)
		eq(P.rowState(who.cap, P.RIDER), "summoning", "control: my cast is on them")
		if when == "broke in a /reload" then gone(w, P.DRIVER) end
		who.cap = w:reload(who.cap)
		if w.rituals[P.DRIVER] then
			w:advance(5)
			gone(w, P.DRIVER)
		end
		notMine(w, who, "an older box")
	end)
end

test("v300 summon went out: my cast still ran after the /reload and broke with no box: failed once, and a box that comes later is not mine", function()
	local w = T.newWorld()
	local who = booked(w)
	who.money = who.r.player.money
	castBy(w, who.cap, who)
	who.cap = w:reload(who.cap)
	w:advance(4)
	gone(w, P.DRIVER)
	w:advance(6)
	eq(P.rowState(who.cap, P.RIDER), "joined", "next again")
	eq(told(w, "S", "failed"), 1, "told once that it did not go through")
	w:summon(w:player(P.CLICK1), P.RIDER)
	w:advance(6)
	wentOut(w, 0, "somebody else's box, later")
	eq(P.state(who.r) ~= "paying" and who.r.player.money, who.money, "nothing to pay")
	T.clean(w)
end)

-- One Warlock alone, two clickers without Wuber. What this window keeps of the casts it sees (Drive.Cast, summonWay) is other
-- Warlocks' alone: never its own, also not when the game names me by my raid unit, and not after a /reload.
for _, case in ipairs({ { "in a party" }, { "in a raid, where the game names me by my raid unit too", raid = true } }) do
	test("v300 summon went out: a Warlock alone " .. case[1] .. ": a /reload in the summon, the fare is due and paid once as before", function()
		local w = T.newWorld()
		local d = P.crew(w, { P.DRIVER }, {}, { extra = { caster = "-" } })[1]
		for _, n in ipairs({ "Bob Helper", "Cam Helper" }) do
			w:addBot(n, { spot = P.SPOT, class = "MAGE" })
			w:join(w:player(P.DRIVER), w:player(n))
		end
		local r = P.rider(w, P.RIDER)
		T.settle(w)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		if case.raid then w:player(P.DRIVER).group.raid = true w:rosterChanged(w:player(P.DRIVER).group) w:advance(1) end
		local function echo(event) if case.raid then d:fire(event, "raid1", "Cast-1", w:spellId()) end end
		local function kept(when)
			local n = 0
			for _, x in pairs(d.W.db.drive.summonWay or {}) do if x.by then n = n + 1 end end
			eq(n, 0, when .. ": no cast kept as another Warlock's")
		end
		if case.raid then eq(d.env.UnitName("raid1"), "Anita", "control: the raid unit is me") end
		P.cast(w, d, P.RIDER)
		echo("UNIT_SPELLCAST_START")
		kept("the cast bar")
		P.reach(w, r, "summoning")
		d = w:reload(d)
		echo("UNIT_SPELLCAST_START")
		echo("UNIT_SPELLCAST_CHANNEL_START")
		w:advance(2)
		kept("after the /reload")
		ok(d.W.Drive.SummonUnderWay(P.row(d, P.RIDER)) == nil, "no other summon is under way")
		P.portal(w, "Bob Helper", "Cam Helper")
		echo("UNIT_SPELLCAST_CHANNEL_STOP")
		w:advance(4)
		kept("the portal is done")
		eq(P.rowState(d, P.RIDER), "joined", "the rider keeps their place on the list, as before")
		eq(d.W.Drive.Plan().summon, nil, "and gets no second summon while the box is up")
		local had = r.player.money
		P.takeSummon(w, r)
		P.reach(w, r, "arrived")
		w:advance(3)
		eq(d.W.Drive.Due(P.row(d, P.RIDER)), FARE, "the fare is due")
		P.pay(w, d, r, FARE)
		P.idle(w, 5)
		eq(P.state(r), "done", "paid")
		eq(had - r.player.money, FARE, "paid once")
		T.clean(w)
	end)
end

-- (a Warlock of the group who is not in the crew: no message says so, this window sees them cast)
test("v300 summon went out: another Warlock of the group summons the same rider while mine runs, theirs brings the box, mine breaks: not called mine", function()
	local w = T.newWorld()
	local who = booked(w)
	who.money = who.r.player.money
	local UNA = "Una Stone"
	w:addBot(UNA, { spot = P.SPOT, class = "WARLOCK", shards = 5 })
	w:join(w:player(P.DRIVER), w:player(UNA))
	w:advance(2)
	castBy(w, who.cap, who)
	w:advance(3)
	who.cap = w:reload(who.cap)
	w:advance(2)
	w:botCast(UNA, P.RIDER)
	P.wait(w, 12, "Una's portal", function() return w.rituals[UNA] and w.rituals[UNA].stage == "channel" end)
	gone(w, P.DRIVER)
	P.portal(w, who.second, who.clicker) -- (Una's)
	ok(who.r.player.pendingSummon, "control: the box is up")
	notMine(w, who, "another Warlock's box")
end)

test("v300 summon went out: the other Warlock took the rider over: their summon is said once, when their portal is done", function()
	local w = T.newWorld()
	local who = booked(w)
	castBy(w, who.cap, who)
	w:advance(10)
	gone(w, P.DRIVER)
	w:after(0.5, function() w:botCast(P.SECOND, P.RIDER) end)
	who.cap = w:reload(who.cap)
	w:advance(8)
	wentOut(w, 0, "their portal is open")
	eq(told(w, "S", "failed"), 0, "their summon runs")
	P.portal(w, who.cap, who.clicker)
	w:advance(4)
	wentOut(w, 1, "their portal is done")
	eq(P.row(who.cap, P.RIDER).caster, P.key(P.SECOND), "whose summon it is")
	who.payee = "second"
	landAndPay(w, who)
	T.clean(w)
end)

-- reloaded: false is a summon with no /reload in it: the same comes of it
for _, how in ipairs({ "declines the box", "lets the box run out" }) do
	test("v300 summon went out: the rider " .. how .. ", with and without a /reload in the summon: owes nothing", function()
		local seen = {}
		for i, reloaded in ipairs({ false, true }) do
			local w = T.newWorld()
			local who = booked(w)
			local had = who.r.player.money
			castBy(w, who.cap, who)
			if reloaded then who.cap = w:reload(who.cap) end
			w:advance(2)
			P.portal(w, who.second, who.clicker)
			w:advance(4)
			rows(who, "waiting", "the box is up")
			if how == "declines the box" then who.r.env.C_SummonInfo.CancelSummon() end
			if how == "declines the box" then
				w:advance(3)
				eq(P.state(who.r), "cancelled", "a no ends the ride (3.0.0)")
				local c = P.row(who.cap, P.RIDER)
				eq(c and c.refused, true, "and the driver's row says so")
				eq(who.cap.W.Drive.Due(c), 0, "nothing due")
			end
			w:advance(who.cap.W.Drive.WAIT_TTL + 5)
			if how == "declines the box" then eq(P.row(who.cap, P.RIDER), nil, "off the list") else rows(who, "joined", "no landing") end
			eq(#who.cap.W.Drive.LeftUnpaidList(), 0, "on no unpaid list")
			wentOut(w, 1, "the summon")
			eq(who.r.player.money, had, "nothing paid")
			seen[i] = ("%s, failed %d, unpaid %s"):format(tostring(P.state(who.r)), told(w, "S", "failed"), tostring(who.r.W.ride and who.r.W.ride.unpaid))
			if how == "lets the box run out" then
				P.cast(w, who.cap, P.RIDER)
				P.portal(w, who.second, who.clicker)
				w:advance(3)
				wentOut(w, 2, "the second summon")
				landAndPay(w, who)
				eq(had - who.r.player.money, FARE, "one fare for both")
			end
			T.clean(w)
		end
		ok(seen[1]:find("unpaid nil", 1, true), seen[1])
		eq(seen[2], seen[1], "as without a /reload")
	end)
end

test("v300 summon went out: a cast over my own open portal loses the first rider's summon: summoned again, one fare, each step said once a try", function()
	local w = T.newWorld()
	local who = booked(w)
	local had = who.r.player.money
	castBy(w, who.cap, who)
	P.wait(w, 12, "the portal", function() return w.rituals[P.DRIVER].stage == "channel" end)
	local old = w.rituals[P.DRIVER]
	w.rituals[P.DRIVER] = nil
	who.cap:fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", old.guid, w:spellId(), "")
	who.cap:setTarget(w:player(DAN))
	w:castBy(w:player(P.DRIVER), w.ritualName, who.cap)
	w:advance(1)
	P.portal(w, who.second, who.clicker) -- (Dan's portal)
	w:advance(6)
	eq(P.rowState(who.cap, DAN), "waiting", "Dan's summon went out")
	wentOut(w, 0, "the first rider's was lost")
	eq(who.r.player.pendingSummon, nil, "control: no box at the first rider")
	ok(who.cap.W.Drive.Plan().title:find("Wuber", 1, true), "the first rider is next: " .. who.cap.W.Drive.Plan().title)
	P.cast(w, who.cap, P.RIDER)
	P.portal(w, who.second, who.clicker)
	w:advance(3)
	wentOut(w, 1, "summoned again")
	landAndPay(w, who)
	eq(had - who.r.player.money, FARE, "one fare")
	T.clean(w)
end)
