-- 3.0.0: gold paid before a summon goes back to the rider in a trade: it leaves the lines and the session of the ride it was for, and nothing else.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local ANA, BEA, CAM, DAN = "Ana Smith", "Bea Jones", "Cam Helper", "Dan Miller"
local K = key(DAN)

-- Ana and Bea, two Warlocks of one crew with Wuber. Dan had a ride with Ana, paid to her, and has asked again
local function scene()
	local w = H.NewWorld({})
	w.helperEvents = false
	local function saved(me, list, cap) return { Wuber = { chars = { [key(me)] = { crew = list, captain = cap, wizard = true } } } } end
	local cam = { name = CAM, role = "helper", app = false }
	local ana = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 9, saved = saved(ANA, { { name = BEA, role = "lock", app = true }, cam }, "") })
	local bea = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 9, saved = saved(BEA, { { name = ANA, role = "lock", app = true }, cam }, ANA) })
	w:addBot(CAM, { spot = "Undercity", class = "MAGE" })
	w:addBot(DAN, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:group({ ANA, BEA, CAM, DAN })
	w:advance(1)
	local A, B = ana.W.Drive, bea.W.Drive
	ok(A.SetOpen(true), "setup: open")
	w:advance(5)
	A.Do("ADD", DAN) w:advance(2)
	A.Do("CAST", DAN) w:advance(3) A.Do("END", DAN, 1) w:advance(1)
	w:move(DAN, "Undercity") w:advance(4)
	A.Do("PAID", DAN, 10000) w:advance(3)
	eq(#A.Log().rides, 1, "setup: Ana's own ride")
	w:move(DAN, "Orgrimmar") w:advance(2)
	A.Do("ADD", DAN) w:advance(60)
	return w, A, B
end

test("v300 gold back: a crew mate hands back what they got: my own finished ride with that rider stays, theirs goes", function()
	local w, A, B = scene()
	B.Do("PAID", DAN, 10000) w:advance(3)
	eq(#A.Log().team, 1, "setup: Bea's line in my window")
	eq(A.session.copper, 20000, "setup: both fares in my window's session")
	B.GaveBack(K, 10000, true) w:advance(3)
	eq(#A.Log().rides, 1, "my own ride")
	eq(#A.Log().team, 0, "Bea's line")
	eq((A.Stats()).copper, 10000, "my lifetime gold")
	eq(A.session.copper, 10000, "the session: one fare")
	eq(#B.Log().rides, 0, "Bea's own line")
	T.clean(w)
end)

test("v300 gold back: what I hand back myself leaves my own newest line", function()
	local w, A = scene()
	A.Do("PAID", DAN, 10000) w:advance(3)
	eq(#A.Log().rides, 2, "setup")
	A.GaveBack(K, 10000, true) w:advance(3)
	eq(#A.Log().rides, 1, "one is left")
	eq((A.Stats()).copper, 10000, "my lifetime gold")
	eq(A.session.copper, 10000, "the session")
	T.clean(w)
end)

test("v300 gold back: gold this session never counted is not taken off it: earnings set to zero, or a window that did not hear the payment", function()
	local w, A, B = scene()
	B.Do("PAID", DAN, 10000) w:advance(3)
	A.ResetEarnings() -- (as after a /reload: a new count, the old lines stay)
	A.Do("PAID", "Eve Moss", 30000) w:advance(1)
	eq(A.session.copper, 30000, "setup: another rider's gold since")
	B.GaveBack(K, 10000, true) w:advance(3)
	eq(A.session.copper, 30000, "still all of it")
	T.clean(w)
end)

test("v300 gold back: the counts set to zero and brought back again: the session loses that fare once", function()
	local w, A, B = scene()
	B.Do("PAID", DAN, 10000) w:advance(3)
	local gone = A.ResetStats()
	eq(A.session.copper, 0, "setup: zero")
	A.RestoreStats(gone)
	eq(A.session.copper, 20000, "setup: back again")
	B.GaveBack(K, 10000, true) w:advance(3)
	eq(A.session.copper, 10000, "one fare is left")
	T.clean(w)
end)
