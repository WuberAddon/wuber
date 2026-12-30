-- 3.0.0: the driver's rows when a message comes at an odd moment: gold that came just before the cast, a summon the game shows as taken, a rider
-- without a connection, a crew window that says gold went back, and another Warlock's station that is quiet for a moment.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local KEY = P.key(P.RIDER)

-- a driver, and a rider without Wuber in the group
local function joined(o)
	local w = T.newWorld(o)
	local d = P.driver(w, P.DRIVER)
	T.settle(w)
	P.open(w, d)
	w:addBot(P.RIDER, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(P.RIDER, d, "summon pls")
	P.wait(w, 20, "in the group", function() return P.rowState(d, P.RIDER) == "joined" end)
	return w, d, d.W.Drive
end
-- the summon is up in front of them, and they have not answered
local function sent(w, d)
	w:player(P.RIDER).acceptsSummon = false
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.wait(w, 20, "the summon is sent", function() return P.rowState(d, P.RIDER) == "waiting" end)
end
-- the game shows that they took it, and they are not here yet
local function took(w)
	local p = w:player(P.RIDER)
	p.pendingSummon, p.summonAnswer = nil, { status = 2, at = w.time }
end
local function offline(w, secs)
	w:player(P.RIDER).online = false
	w:advance(secs)
end

test("v300 rows: gold noted for a rider is on their row when the cast begins in the same second", function()
	local w, d, DR = joined()
	DR.db.paidEarly = { [KEY] = { paid = 4000, at = d.env.time(), by = d.W.myKey } }
	DR.Apply("CAST", d.W.myKey, P.RIDER)
	local c = P.row(d, P.RIDER)
	eq(c.tries, 1, "control: summoned")
	eq(c.paid, 4000, "their gold is on the row")
	eq(DR.EarlyPaid(KEY), 0, "and no more in the book")
	T.clean(w)
end)

test("v300 rows: 'no summon here' is not believed once the game shows that they took it", function()
	for _, taken in ipairs({ true, false }) do
		local w, d, DR = joined({ incomingSummon = true })
		sent(w, d)
		local c = P.row(d, P.RIDER)
		c.wuberRide = "AbCdEf"
		if taken then took(w) else w:player(P.RIDER).pendingSummon = nil end
		c.summonAccepted = nil
		eq(d.W.Mod("Drive.Queue").unheard(nil, nil, KEY, { "AbCdEf" }), not taken)
		eq(P.rowState(d, P.RIDER), taken and "waiting" or "joined")
		T.clean(w)
	end
end)

test("v300 rows: BALLER is said once a ride", function()
	local w, d = joined()
	P.row(d, P.RIDER).wuberRide = "AbCdEf"
	local n = 0
	d.W.Listen("DRIVE_BALLER", function() n = n + 1 end)
	local heard = d.W.Mod("Drive.Queue").heardBaller
	for _ = 1, 3 do
		heard(nil, nil, KEY, "AbCdEf", "1")
		eq(P.row(d, P.RIDER).baller, true)
		heard(nil, nil, KEY, "AbCdEf", "0")
		eq(P.row(d, P.RIDER).baller, nil)
	end
	eq(n, 1)
	T.clean(w)
end)

test("v300 rows: took the summon, lost the connection and is out of the group: a row for the driver to decide, no block", function()
	for _, taken in ipairs({ true, false }) do
		local w, d, DR = joined({ incomingSummon = true })
		sent(w, d)
		if taken then took(w) w:advance(2) end
		offline(w, 75)
		eq(P.row(d, P.RIDER), nil, "control: off the list")
		w:leave(P.RIDER)
		w:advance(3)
		local list = DR.LeftUnpaidList()
		eq(#list, taken and 1 or 0)
		if taken then eq(list[1].due, 10000) end
		eq(DR.BlockEntry(KEY), nil)
		T.clean(w)
	end
end)

local function crew()
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, P.SECOND }, { P.CLICK1 })
	w:addBot(P.RIDER, { spot = "Orgrimmar", class = "ROGUE", money = 500000 })
	w:botWhisper(P.RIDER, cs[1], "summon pls")
	P.wait(w, 30, "joined", function() return P.rowState(cs[1], P.RIDER) == "joined" and P.rowState(cs[2], P.RIDER) == "joined" end)
	w:advance(3)
	return w, cs[1], cs[1].W.Drive, cs
end

test("v300 rows: back after a lost connection during another Warlock's cast: ready to be summoned again at once", function()
	local w, cap, DR = crew()
	offline(w, 30)
	DR.Apply("CAST", P.key(P.SECOND), P.RIDER)
	eq(P.rowState(cap, P.RIDER), "summoning", "control")
	w:advance(70)
	eq(P.row(cap, P.RIDER), nil, "control: off the list")
	w:player(P.RIDER).online = true
	w:rosterChanged(w:player(P.RIDER).group)
	w:advance(1)
	eq(P.rowState(cap, P.RIDER), "joined")
	T.clean(w)
end)

test("v300 rows: a crew window's word about a rider without a connection waits until they are back", function()
	local w, cap, DR = crew()
	offline(w, 75)
	eq(P.row(cap, P.RIDER), nil, "control: off the list")
	DR.Apply("ST", P.key(P.SECOND), P.RIDER, "joined", "", "0", "", "", "", "10000")
	eq(P.row(cap, P.RIDER), nil, "ST")
	DR.Apply("ADD", P.key(P.SECOND), P.RIDER)
	eq(P.row(cap, P.RIDER), nil, "ADD")
	w:player(P.RIDER).online = true
	w:rosterChanged(w:player(P.RIDER).group)
	w:advance(2)
	eq(P.rowState(cap, P.RIDER), "joined", "back")
	T.clean(w)
end)

test("v300 rows: gold handed back counts from the window that has it, and an old note takes none of it", function()
	local w, cap, DR = crew()
	local one, c = P.key(P.CLICK1), P.row(cap, P.RIDER)
	DR.Apply("PAID", cap.W.myKey, P.RIDER, "4000")
	eq(c.paid, 4000, "control: a part is paid")
	DR.Apply("BACK", one, KEY, "4000", "t")
	eq(c.paid, 4000, "said by one who only clicks and has none of it")
	c.cashier = one
	DR.Apply("BACK", one, KEY, "1000", "t")
	eq(c.paid, 3000, "said by the one who took it")
	DR.db.paidEarly = { [KEY] = { paid = 5000, at = cap.env.time() - 3600, by = one } }
	DR.Apply("BACK", cap.W.myKey, KEY, "3000", "t")
	eq(c.paid, 0, "all of it is off the row")
	T.clean(w)
end)

test("v300 rows: they took the summon and the Warlock's window falls silent: still on the way", function()
	for _, taken in ipairs({ true, false }) do
		local w, cap, DR = crew()
		local c = P.row(cap, P.RIDER)
		DR.Apply("CAST", P.key(P.SECOND), P.RIDER)
		c.summonAccepted = taken or nil
		local gone = DR.ClaimGone
		DR.ClaimGone = function(k, now) return k == P.key(P.SECOND) or gone(k, now) end -- stub: the other window is silent
		w:advance(3)
		eq(c.state, taken and "summoning" or "joined")
		T.clean(w)
	end
end)

for _, how in ipairs({ "quiet for a moment", "raid summons run by now" }) do
	test("v300 rows: summoned to another Warlock's station (" .. how .. "): beside me is no landing, over there is", function()
		local w, cap, DR, all = crew()
		w:move(P.SECOND, "Undercity")
		w:advance(8)
		eq(DR.MultiStation(), true, "control: two stations")
		local c, u = P.row(cap, P.RIDER), DR.units[KEY]
		for _ = 1, 2 do -- (every window has them there; a message on its way may still name the first place)
			for _, x in ipairs(all) do P.row(x, P.RIDER).station = "Undercity" end
			w:advance(3)
		end
		DR.Apply("CAST", P.key(P.SECOND), P.RIDER)
		if how == "quiet for a moment" then w:player(P.SECOND).online = false w:advance(32) else DR.Mode = function() return "raid" end end
		eq(DR.MultiStation(), false, "control: one station counts")
		w:move(P.RIDER, P.SPOT)
		eq(DR.Here(DR.units[KEY]), true, "control: they stand beside me")
		eq(DR.ArrivedAt(c, u), false, "beside me")
		w:move(P.RIDER, "Undercity")
		eq(DR.ArrivedAt(c, u), true, "at the other station")
		T.clean(w)
	end)
end

test("v300 rows: closed while they were on the way: a guild member whom the game names after the landing rides free", function()
	local w, d, DR = joined()
	sent(w, d)
	local asked = 0
	DR.GuildHouseCheck = function() asked = asked + 1 return false end
	DR.SetOpen(false)
	w:move(P.RIDER, P.SPOT)
	w:advance(2)
	eq(P.rowState(d, P.RIDER), "arrived", "control")
	asked = 0
	w:advance(3)
	ok(asked >= 2, "looked again: " .. asked)
	T.clean(w)
end)
