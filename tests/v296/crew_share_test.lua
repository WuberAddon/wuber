-- 2.9.6, the clicker cut: one cast counts per ride, and the gold a crew member's window says it took comes off that member's own
-- suggested share (not off the runner's, who pays the others).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 crew share"
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local DAN, EVE = "Dan Miller", "Eve Moss"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Three Warlocks of one crew (Ana the captain) with Dan and Eve in the group, open
local function team()
	local w = H.NewWorld({})
	local names, c = { ANA, BEA, CAL }, {}
	for i, me in ipairs(names) do
		local crew = {}
		for _, n in ipairs(names) do if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end end
		c[i] = w:addClient(me, { spot = "Undercity", class = "WARLOCK",
			saved = { Wuber = { chars = { [key(me)] = { crew = crew, captain = me == ANA and "" or ANA, wizard = true } } } } })
	end
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:addBot(EVE, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, CAL, DAN, EVE })
	w:advance(1)
	c[1].W.Drive.SetOpen(true)
	w:advance(3)
	return w, c[1], c[2], c[3]
end

-- (all in one moment: a second later the caster's Wuber looks for the real cast of the game)
local function summon(w, rider, caster, clicker)
	caster.W.Drive.Do("CAST", rider) w:advance(0.1)
	if clicker then clicker.W.Drive.Do("HELP", rider) w:advance(0.1) end
	caster.W.Drive.Do("END", rider, 1) w:advance(1)
end

local function rowsOf(c)
	local rows, _, info = c.W.Drive.Cut()
	local out = {}
	for _, r in ipairs(rows) do out[r.name] = r end
	return out, info
end
local function casts(c, name) local r = rowsOf(c)[name] return r and r.casts or 0 end

test("296 crew share: a rider summoned again for the same ride adds no cast, whoever casts; every window agrees", function()
	local w, ana, bea, cal = team()
	summon(w, DAN, ana, cal)
	summon(w, DAN, ana, cal)
	summon(w, DAN, bea, cal)
	summon(w, EVE, bea, cal)
	for _, c in ipairs({ ana, bea, cal }) do
		eq(casts(c, ANA), 1, c.player.name .. ": Ana, for Dan")
		eq(casts(c, BEA), 1, c.player.name .. ": Bea, for Eve")
		eq(rowsOf(c)[CAL].clicks, 4, c.player.name .. ": a click counts at every summon, as before")
	end
	T.clean(w)
end)

test("296 crew share: the next ride of the same rider counts: paid and asked again, left and back, another ride id, a long time after", function()
	local w, ana = team()
	local DR = ana.W.Drive
	local k = key(DAN)
	local function row() return DR.customers[k] end
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 1, "the first ride")
	DR.Do("PAID", DAN, row().price) w:advance(1)
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 1, "a summon after paying is still that ride")
	DR.SetState(row(), "done")
	DR.Do("ADD", DAN) w:advance(1)
	eq(row() and row().state, "joined", "setup: Dan asked again")
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 2, "a second ride")
	w:leave(DAN) w:advance(12)
	w:group({ ANA, BEA, CAL, EVE, DAN }) w:advance(2)
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 3, "left and came back")
	row().wuberRide = "rideXx"
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 3, "the id of the same ride, learned late")
	row().wuberRide = "rideXy"
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 4, "another ride id")
	w:advance(901)
	DR.SetOpen(true) w:advance(2)
	local before = casts(ana, ANA)
	summon(w, DAN, ana)
	eq(casts(ana, ANA), before + 1, "a quarter of an hour later")
	T.clean(w)
end)

test("296 crew share: a row taken off and put back is no new ride", function()
	local w, ana = team()
	local DR = ana.W.Drive
	summon(w, DAN, ana)
	DR.Do("DROP", DAN) w:advance(1)
	DR.Do("ADD", DAN) w:advance(1)
	summon(w, DAN, ana)
	eq(casts(ana, ANA), 1, "one ride, one cast")
	T.clean(w)
end)

test("296 crew share: rule maths: what a member holds comes off their own share, never under nothing, never off the runner's", function()
	local W, w = T.contract("Drive.Cut", "tests/drive/cut_test.lua", {})
	local split = W.Drive.CutSplit
	local plain = split(100000, { a = 1, b = 1 }, { c = 2 }, "clicks", 40, "a")
	local s = split(100000, { a = 1, b = 1 }, { c = 2 }, "clicks", 40, "a", { b = 5050 })
	eq(s.b, 14900, "20000 less 5050, in whole silver") eq(s.a, plain.a, "the runner's stands") eq(s.c, plain.c, "and the others'")
	s = split(100000, { a = 1, b = 1 }, { c = 2 }, "clicks", 40, "a", { b = 90000, a = 10000 })
	eq(s.b, 0, "more than the share: nothing left to get") eq(s.a, plain.a, "the runner's own takings are not taken off")
	s = split(100000, { a = 1 }, { c = 2 }, "clicks", 40, "a", { z = 5000 })
	eq(s.z, nil, "somebody without a share gets none by it")
	T.clean(w)
end)

test("296 crew share: gold a member's window reports makes their own share smaller, in the trade's line too", function()
	local w, ana, bea, cal = team()
	summon(w, DAN, ana, cal)
	summon(w, EVE, bea, cal)
	ana.W.Drive.Do("PAID", DAN, 50000) w:advance(1)
	local before = rowsOf(ana)
	eq(before[BEA].share, 10000, "setup: half of the casters' 40 %")
	bea.W.Drive.Do("PAID", EVE, 4000) w:advance(1)
	for _, c in ipairs({ ana, bea, cal }) do
		local rows, info = rowsOf(c)
		eq(info.gold, 54000, c.player.name .. ": the crew's takings")
		eq(rows[BEA].held, 4000, c.player.name .. ": Bea holds 40s")
		eq(rows[BEA].share, 6800, c.player.name .. ": 1g 8s less the 40s")
		eq(rows[CAL].share, 32400, c.player.name .. ": Cal's stands")
		eq(rows[ANA].share, 10800, c.player.name .. ": the runner's stands")
	end
	w:openTrade(ana, bea) w:advance(0.5)
	local line = ana.W.UI.ClickersBoard.ShareLine()
	ok(tostring(line):find("68s", 1, true), "the line in the trade: " .. tostring(line))
	w:tradeCancel(ana) w:advance(1)
	bea.W.Drive.Do("PAID", EVE, 900000) w:advance(1)
	eq(rowsOf(ana)[BEA].share, 0, "a big sum said to be held is a share of nothing")
	T.clean(w)
end)

test("296 crew share: the held gold is kept over a reload, a tally saved before 2.9.6 loads, and resetting the earnings clears it", function()
	local w, ana, bea = team()
	summon(w, EVE, bea)
	summon(w, DAN, ana)
	ana.W.Drive.Do("PAID", DAN, 50000) w:advance(1)
	eq(ana.W.db.drive.log.shift.cut.held[key(ANA)], 50000, "saved with the shift")
	bea.W.Drive.Do("PAID", EVE, 4000) w:advance(1)
	local a2 = w:reload(ana)
	w:advance(3)
	local rows = rowsOf(a2)
	eq(rows[BEA].held, 4000, "kept") eq(rows[BEA].share, 23000, "and still taken off")
	a2.W.db.drive.log.shift.cut.held = nil
	local a3 = w:reload(a2)
	w:advance(3)
	rows = rowsOf(a3)
	eq(rows[BEA].held, 0, "an older tally") eq(rows[BEA].share, 27000, "the plain split")
	a3.W.Drive.cut.held[key(BEA)] = 4000
	a3.W.Drive.ResetCutGold()
	eq(rowsOf(a3)[BEA].held, 0, "reset")
	eq(a3.W.db.drive.log.shift.cut.held, nil, "the saved one too")
	T.clean(w)
end)
