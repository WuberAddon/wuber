-- The same messages as main: what a driver does by hand, and what a crew hears twice. A rider dropped from the queue, one
-- marked as paid, a queue place said again, a yes said again; a crew led by somebody without the spell, whose Warlock has no
-- Wuber; the clickers' board. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("a driver's own hand: a rider dropped from the queue, one marked as paid, the queue place and the yes said again", function(w)
	local d = P.driver(w)
	local r1, r2, r3 = P.rider(w, P.RIDER), P.rider(w, P.RIDER2), P.rider(w, P.RIDER3)
	T.settle(w)
	d.W.Drive.SetOpt("oneAtATime", true)
	P.open(w, d)
	for _, r in ipairs({ r1, r2, r3 }) do P.knows(w, r, P.DRIVER) end
	P.request(w, r1, P.DRIVER)
	P.reach(w, r1, "ingroup")
	w:advance(2)
	P.request(w, r2, P.DRIVER)
	w:advance(2)
	P.request(w, r3, P.DRIVER)
	P.idle(w, 70)
	ok(#X.sent(w, P.DRIVER, "WUBER", "P") >= 3, "a waiting rider is told the place again after a minute")
	-- the rider's window asks once more (its first question seemed lost): the driver says yes again
	local before = #X.sent(w, P.DRIVER, "WUBER", "A")
	local again = X.sent(w, P.RIDER, "WUBER", "R")[1]
	r1.env.C_ChatInfo.SendAddonMessage("WUBER", again.text, "WHISPER", P.DRIVER)
	w:advance(3)
	eq(#X.sent(w, P.DRIVER, "WUBER", "A"), before + 1, "the yes again")
	d.W.Drive.Command("drop " .. P.RIDER2)
	P.idle(w, 6)
	eq(P.rowState(d, P.RIDER2), nil, "off the driver's list")
	ok(not r2.W.RideActive(), "and that rider's window knows")
	P.cast(w, d, P.RIDER)
	P.portal(w, d.clickers[1], d.clickers[2])
	P.takeSummon(w, r1)
	d.W.Drive.Command("paid " .. P.RIDER)
	w:advance(3)
	eq(P.rowState(d, P.RIDER), "paid", "marked as paid")
	P.idle(w, 30)
end, "R 4, A 2, P 3, N, S:paid, WUBERT.DROP, WUBERT.PAID")

X.same("a crew whose Warlock has no Wuber: the leader's button asks, the cast and its end are told to the crew", function(w)
	local MAGE, LOCK = "Mia Stone", "Pat Lock"
	local function saved(me)
		local crew = {}
		for _, m in ipairs({ { MAGE, "helper", true }, { P.CLICK1, "helper", true }, { LOCK, "lock", false } }) do
			if m[1] ~= me then crew[#crew + 1] = { name = m[1], role = m[2], app = m[3] } end
		end
		return { Wuber = { chars = { [P.key(me)] = { crew = crew, captain = me == MAGE and "" or MAGE, wizard = true, price = 10000,
			runner = me == MAGE or nil, summoners = me == MAGE and { LOCK } or nil } } } }
	end
	local mia = w:addClient(MAGE, { spot = P.SPOT, class = "MAGE", saved = saved(MAGE) })
	local cam = w:addClient(P.CLICK1, { spot = P.SPOT, class = "MAGE", saved = saved(P.CLICK1) })
	w:addBot(LOCK, { spot = P.SPOT, class = "WARLOCK", shards = 10 })
	w:group({ MAGE, P.CLICK1, LOCK })
	local r = P.rider(w)
	T.settle(w)
	ok(mia.W.Drive.SetOpen(true) ~= false, "open")
	P.knows(w, r, MAGE)
	P.request(w, r, MAGE)
	P.reach(w, r, "ingroup")
	-- the first summon ends with nobody at the portal, the second goes through
	for round = 1, 2 do
		P.wait(w, 40, "the leader's button asks the Warlock", function() return P.press(mia) end)
		w:advance(1)
		w:botCast(LOCK, P.RIDER)
		w:advance(1)
		eq(P.rowState(cam, P.RIDER), "summoning", "the crew hears of the cast, round " .. round)
		if round == 1 then w:botCastEnd(LOCK) else P.portal(w, mia, cam) end
		w:advance(3)
		if round == 1 then eq(P.rowState(cam, P.RIDER), "joined", "and of its end") end
	end
	P.takeSummon(w, r)
	P.pay(w, mia, r, 10000)
	P.stars(w, r, 5)
	eq(P.rowState(cam, P.RIDER), "paid", "paid, the crew knows")
	P.idle(w, 20)
end, "R, A, S:summoning 2, S:paid, T, WUBERT.CAST 2, WUBERT.END 2, WUBERT.PAID")

X.same("the clickers' board: a Warlock with a short crew asks, a player offers, another says they can click, both ends", function(w)
	local d = w:addClient(P.DRIVER, { spot = P.SPOT, class = "WARLOCK", shards = 20, saved = P.crewSaved(P.DRIVER, { P.DRIVER }, { P.CLICK1, P.CLICK2 }) })
	d.crewRule = true
	w:addBot(P.CLICK1, { spot = P.SPOT, class = "MAGE" })
	w:addBot(P.CLICK2, { spot = P.SPOT, class = "MAGE" })
	local one, two = w:addClient("Fay Hand", { spot = "Orgrimmar", class = "MAGE" }), w:addClient("Gus Hand", { spot = P.SPOT, class = "ROGUE" })
	T.settle(w)
	w:group({ P.DRIVER, P.CLICK1 })
	w:advance(2)
	for _, c in ipairs({ d, one, two }) do P.look(c) end
	w:advance(5)
	eq(d.W.Clickers.Ask(true), true, "the Warlock asks")
	P.idle(w, 330) -- (twice: once more after five minutes)
	eq(#one.W.Clickers.List(), 1, "on the board")
	eq(one.W.Clickers.Offer(P.key(P.DRIVER)), true, "the offer")
	w:advance(3)
	eq(#d.W.Clickers.Offers(), 1, "heard")
	two.W.Clickers.Available(true)
	P.idle(w, 70)
	two.W.Clickers.Available(false)
	P.idle(w, 70)
	w:group({ P.DRIVER, P.CLICK1, P.CLICK2 })
	P.idle(w, 70)
	eq(d.W.Clickers.Asking(), false, "the crew is complete")
end, "H 5")
