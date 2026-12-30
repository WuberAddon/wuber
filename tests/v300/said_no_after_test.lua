-- 3.0.0: what the driver's window does with a rider's no to the summon: they are not asked out of the group in the same moment (they may have
-- pressed the wrong button and ask again), and a rider who has paid already keeps the ride.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ANA, BEA, BOB, CAM = "Ana Smith", "Bea Jones", "Bob Helper", "Cam Helper"
local STONE, TOWN, FARE = "Ratchet", "Orgrimmar", 10000
local function key(name) return P.key(name) end

-- Ana leads in the riders' town, Bea summons at the stone with two clickers; the rider has Wuber and is in the group. Their windows
-- summon by the big button. Returns the world, Ana's window, Bea's, the rider's
local function joined()
	local w = T.newWorld()
	local bob, cam = { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false }
	local ana = w:addClient(ANA, { spot = TOWN, class = "MAGE", saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true,
		price = FARE, summoners = { key(BEA) }, crew = { { name = BEA, role = "lock", app = true }, bob, cam } } } } } })
	local bea = w:addClient(BEA, { spot = STONE, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(BEA)] = { captain = ANA,
		wizard = true, price = FARE, crew = { { name = ANA, role = "helper", app = true }, bob, cam } } } } } })
	w:addBot(BOB, { spot = STONE, class = "WARRIOR" })
	w:addBot(CAM, { spot = STONE, class = "WARRIOR" })
	w:group({ ANA, BEA, BOB, CAM })
	w:advance(3)
	ana.W.Drive.SetOpt("autoTrade", false)
	ana.W.Drive.SetOpen(true)
	w:advance(10)
	local r = P.rider(w)
	r.W.db.tipPct = 0
	P.knows(w, r, ANA)
	P.request(w, r, ANA)
	P.reach(w, r, "ingroup")
	w:advance(2)
	return w, ana, bea, r
end

-- Bea's summon is up in front of the rider
local function box(w, ana, bea, r)
	local before = w.casts
	P.wait(w, 40, "Bea summons", function() P.press(ana) P.press(bea) return w.casts > before end)
	w:advance(3)
	P.portal(w, BOB, CAM)
	P.wait(w, 20, "the box", function() return r.player.pendingSummon end)
	w:advance(1)
end

test("said no: the rider is not asked out of the group for half a minute, and after that they are", function()
	local w, ana, bea, r = joined()
	box(w, ana, bea, r)
	r.env.C_SummonInfo.CancelSummon()
	w:advance(4)
	local row = P.row(ana, P.RIDER)
	eq(row and row.refused, true, "control: Ana's window heard the no")
	eq(#ana.W.Drive.FinishedInGroup(), 0, "nobody to take out of the group yet")
	w:advance(ana.W.Drive.NO_KEPT)
	eq(#ana.W.Drive.FinishedInGroup(), 1, "their ride is over: now they are")
	T.clean(w)
end)

test("said no: a rider who has paid keeps the ride and the gold they gave for it", function()
	local w, ana, bea, r = joined()
	P.pay(w, ana, r, FARE)
	local row = P.row(ana, P.RIDER)
	eq(row.prepaid, true, "control: paid before the summon")
	box(w, ana, bea, r)
	w:inject(P.RIDER, "C~1~" .. row.wuberRide .. "~n", "WHISPER", ana)
	w:advance(1)
	row = P.row(ana, P.RIDER)
	ok(row and not row.refused, "still a rider")
	eq(row.paid, FARE, "their gold is on the row")
	T.clean(w)
end)
