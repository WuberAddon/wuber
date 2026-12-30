-- 3.0.0: a dead driver takes nobody new and goes on by themselves; and nobody who is paused, for whatever reason, is told to advertise.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"

local function open()
	local w = T.newWorld()
	local crew = { { name = BEA, role = "helper", app = false }, { name = CAL, role = "helper", app = false } }
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20,
		saved = { Wuber = { chars = { ["ana smith"] = { captain = "", wizard = true, crew = crew } } } } })
	a.crewRule = true
	for _, n in ipairs({ BEA, CAL }) do w:addBot(n, { spot = "Undercity", class = "MAGE" }) end
	T.settle(w)
	w:group({ ANA, BEA, CAL })
	w:advance(2)
	local DR = a.W.Drive
	DR.opts().adEvery, DR.opts().adChannels = 15, "Trade"
	ok(DR.SetOpen(true), "open")
	w:advance(2)
	a.W.db.advertAt = nil
	DR.adPosted = {}
	eq(DR.AutoPauseReason(), nil, "control: no pause")
	eq(DR.AdvertDue(), true, "control: an advert is due")
	return w, a, DR
end
local function asks(w, name)
	w:addBot(name, { spot = "Ratchet", acceptsInvites = true, money = 100000 })
	w:botWhisper(name, w:player(ANA).client, "summon uc pls")
	w:advance(3)
	for _, i in ipairs(w.invites) do if i.to == name then return true end end
	return false
end

test("mend crew: a dead driver is paused, invites nobody new and is open again by themselves", function()
	local w, a, DR = open()
	ok(asks(w, "Rik First"), "control: a rider is invited")
	a.player.dead = true
	w:advance(2)
	eq(DR.AutoPauseReason(), "dead")
	eq(DR.AutoPauseLine(), "Paused: you are dead")
	ok(DR.IsOpen() and not DR.IsPaused(), "still open, and no saved pause")
	local b = DR.NetBeacon()
	ok(b == nil or b.state == "paused", "riders do not see an open driver")
	eq(asks(w, "Pat Second"), false, "nobody new is invited")
	eq(DR.AdvertDue(), false, "nor is an advert due")
	local c = DR.Find("Rik First")
	ok(c and c.state == "joined", "who is here already stays: " .. tostring(c and c.state))
	ok(tostring(DR.Plan().title):find("Rik", 1, true), "and is still the next step")
	a.player.dead = false
	w:advance(5)
	eq(DR.AutoPauseReason(), nil, "alive: on again")
	local n = 0
	for _, i in ipairs(w.invites) do if i.to == "Pat Second" then n = n + 1 end end
	eq(n, 1, "and who waited is invited")
	T.clean(w)
end)

test("mend crew: with the pause for such times switched off, a dead driver is not paused either", function()
	local w, a, DR = open()
	DR.opts().autoPause = false
	a.player.dead = true
	w:advance(2)
	eq(DR.AutoPauseReason(), nil)
	T.clean(w)
end)

test("mend crew: no advert is due in a dungeon, on a flight, away or dead", function()
	local w, a, DR = open()
	local env, was = a.env, { inst = a.env.IsInInstance, taxi = a.env.UnitOnTaxi, afk = a.env.UnitIsAFK }
	local function case(why, on, off)
		on()
		eq(DR.AutoPauseReason(), why)
		eq(DR.AdvertDue(), false, why .. ": riders would come to a driver who takes nobody")
		off()
		eq(DR.AdvertDue(), true, why .. " is over")
	end
	case("instance", function() env.IsInInstance = function() return true, "party" end end, function() env.IsInInstance = was.inst end)
	case("flight", function() env.UnitOnTaxi = function() return true end end, function() env.UnitOnTaxi = was.taxi end)
	case("away", function() env.UnitIsAFK = function(u) return u == "player" end end, function() env.UnitIsAFK = was.afk end)
	case("dead", function() a.player.dead = true end, function() a.player.dead = false end)
	T.clean(w)
end)

test("mend crew: a crew with a second living Warlock goes on while its captain is dead, from the request to the gold", function()
	local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1, P.CLICK2 })
	local r = P.rider(w)
	T.settle(w)
	local DR = cs[1].W.Drive
	cs[1].player.dead = true
	w:advance(5)
	eq(DR.AutoPauseReason(), nil, "three are alive, and one of them summons")
	P.knows(w, r, P.DRIVER)
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(1)
	ok(tostring(cs[2].W.Drive.Plan().title):find("^Summon "), "the other Warlock has the button: " .. tostring(cs[2].W.Drive.Plan().title))
	P.cast(w, cs[2], P.RIDER)
	P.portal(w, cs[3], cs[4])
	P.takeSummon(w, r)
	P.reach(w, r, "arrived")
	P.pay(w, cs[2], r, 10000)
	eq(P.state(r), "done")
	-- not without two more who live, nor when only the dead one was chosen to cast
	cs[3].player.dead = true
	w:advance(2)
	eq(DR.AutoPauseReason(), "dead", "a dead clicker clicks no portal")
	cs[3].player.dead = false
	w:advance(2)
	eq(DR.AutoPauseReason(), nil)
	DR.SetOpt("chooseCaster", true)
	DR.SetSummoners({ P.DRIVER })
	w:advance(2)
	eq(DR.AutoPauseReason(), "dead", "only the dead one was chosen to cast")
	DR.SetSummoners({ P.DRIVER, P.SECOND })
	w:advance(2)
	eq(DR.AutoPauseReason(), nil, "the other one is chosen too")
	cs[2].player.dead = true
	w:advance(2)
	eq(DR.AutoPauseReason(), "dead", "both Warlocks are dead")
	T.clean(w)
end)
