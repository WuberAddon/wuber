-- 3.0.0: gold a rider paid before their summon is handed back just after the driver closed: it is not shared out either, as while open.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA = "Ana Smith", "Bea Jones"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function crew()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(ANA, BEA) })
	local b = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(BEA, ANA) })
	w:addBot("Dan Miller", { spot = "Orgrimmar" })
	w:addBot("Eve Moss", { spot = "Orgrimmar" })
	w:addBot("Fay Cole", { spot = "Orgrimmar" })
	w:group({ ANA, BEA, "Dan Miller", "Eve Moss", "Fay Cole" })
	w:advance(1)
	a.W.Drive.SetOpen(true)
	w:advance(3)
	for _, n in ipairs({ "Dan Miller", "Eve Moss" }) do
		a.W.Drive.Do("ADD", n) w:advance(1)
		a.W.Drive.Do("CAST", n) w:advance(1)
		b.W.Drive.Do("HELP", n) w:advance(1)
		a.W.Drive.Do("END", n, 1) w:advance(1)
	end
	a.W.Drive.Do("PAID", "Dan Miller", 30000)
	w:advance(2)
	return w, a, b
end
local function close(w, a)
	a.W.Drive.SetOpen(false)
	w:advance(3)
	eq(a.W.Drive.Selling(), false, "control: closed")
end
local function takings(c) return select(3, c.W.Drive.Cut()).gold end

test("v300 fair split: gold handed back just after closing is not shared out", function()
	local w, a = crew()
	a.W.Drive.Do("ADD", "Fay Cole")
	w:advance(1)
	a.W.Drive.Do("PAID", "Fay Cole", 5000)
	w:advance(2)
	eq(takings(a), 35000, "control: paid before the summon")
	close(w, a)
	a.W.Drive.Do("BACK", "Fay Cole", 5000, "t")
	w:advance(2)
	eq(takings(a), 30000, "the takings")
	eq(a.W.Drive.CutLog()[1].gold, 30000, "and what is written down")
	eq(#a.W.Drive.CutLog(), 1, "once")
	T.clean(w)
end)

test("v300 fair split: gold handed back while open, as before", function()
	local w, a = crew()
	a.W.Drive.Do("ADD", "Fay Cole")
	w:advance(1)
	a.W.Drive.Do("PAID", "Fay Cole", 5000)
	w:advance(2)
	a.W.Drive.Do("BACK", "Fay Cole", 5000, "t")
	w:advance(2)
	eq(takings(a), 30000, "the takings")
	T.clean(w)
end)
