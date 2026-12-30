-- 3.0.0: the crew's split when a fare is marked paid by hand and the rider then trades it: it is one fare, held by whoever took the
-- trade. And whoever holds some of the gold is on the list, also without a cast or a click.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crew()
	local w = H.NewWorld({})
	local names, cs = { ANA, BEA, CAL }, {}
	for i, n in ipairs(names) do
		local list = {}
		for _, m in ipairs(names) do if m ~= n then list[#list + 1] = { name = m, role = "lock", app = true } end end
		cs[i] = w:addClient(n, { spot = SPOT, class = "WARLOCK", saved = { Wuber = { chars = { [key(n)] = { crew = list, captain = n == ANA and "" or ANA, wizard = true } } } } })
	end
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, CAL, DAN })
	w:advance(1)
	ok(cs[1].W.Drive.SetOpen(true))
	w:advance(3)
	cs[1].W.Drive.Do("CAST", DAN)
	w:advance(1)
	cs[1].W.Drive.Do("END", DAN, 1)
	w:advance(1)
	return w, cs[1], cs[2], cs[3]
end
local function split(c)
	local rows, _, info = c.W.Drive.Cut()
	local out = {}
	for _, r in ipairs(rows) do out[r.name] = r end
	return info.gold, out
end

test("v300 crew gold: marked paid by hand and then traded is one fare, and it is with whoever took the trade", function()
	local w, ana, bea = crew()
	local key1 = key(DAN)
	ana.W.Drive.Do("PAID", DAN, 10000, "m")
	w:advance(1)
	eq(split(ana), 10000, "marked")
	bea.W.Drive.Do("PAID", DAN, 12000)
	w:advance(1)
	local gold, rows = split(ana)
	eq(gold, 12000, "the fare once, and what is over it")
	eq(rows[BEA].held, 12000, "Bea has it")
	eq(rows[ANA].held, 0, "Ana has none")
	eq(split(bea), 12000, "every window counts the same")
	-- the same rider asks again: another fare
	local c = ana.W.Drive.customers[key1]
	ana.W.Drive.Do("PAID", DAN, 5000, "m")
	ana.W.Drive.SetState(c, "joined")
	ana.W.Drive.Do("PAID", DAN, 5000)
	w:advance(1)
	eq(split(ana), 22000, "gold of another ride is not the same gold")
	T.clean(w)
end)

test("v300 crew gold: who holds gold is on the list without a cast or a click", function()
	local w, ana, bea, cal = crew()
	cal.W.Drive.Do("PAID", DAN, 10000)
	w:advance(1)
	local gold, rows = split(ana)
	eq(gold, 10000)
	ok(rows[CAL], "Cal is on the list")
	eq(rows[CAL].held, 10000) eq(rows[CAL].share, 0, "and gets no share")
	eq(rows[ANA].share, 10000, "the shares are as before")
	T.clean(w)
end)
