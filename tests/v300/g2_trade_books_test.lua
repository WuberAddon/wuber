-- 3.0.0: what is written down of a debt by mail over two rides, and of a shift whose last rider lands after the driver has closed.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, DAN, EVE = "Ana Smith", "Bea Jones", "Dan Miller", "Eve Moss"
local function key(n) return (n:lower():gsub("[%s%-]+", " ")) end

local function driver()
	local w = H.NewWorld({})
	local d = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20 })
	w:advance(1)
	d.W.Drive.SetOpen(true)
	w:advance(2)
	return w, d, d.W.Drive
end
local function ride(tries) return { name = DAN, key = key(DAN), state = "arrived", tries = tries or 1, price = 10000, paid = 0 } end

test("v300 mail: a mail that paid the first ride is not shown as the mail for the second", function()
	local w, _, DR = driver()
	DR.MailOwes(ride(), 10000)
	DR.MailRecord(DAN).seen = { copper = 10000, at = 1 }
	local second = ride()
	DR.MailOwes(second, 10000)
	eq(DR.MailRecord(DAN).due, 10000, "one fare")
	eq(DR.MailNote(DAN), nil, "no mail for this one yet")
	-- the same ride told twice keeps its mail, and so does a debt that was paid in part
	DR.MailRecord(DAN).seen = { copper = 10000, at = 2 }
	DR.MailOwes(second, 10000)
	ok(DR.MailNote(DAN), "the same ride")
	DR.MailRecord(DAN).seen = { copper = 4000, at = 2 }
	DR.MailOwes(ride(), 10000)
	eq(DR.MailRecord(DAN).due, 20000)
	ok(DR.MailNote(DAN), "a part")
	T.clean(w)
end)

test("v300 mail: a ride that costs nothing after all takes only itself off the list", function()
	local w, _, DR = driver()
	DR.MailOwes(ride(), 10000)
	local free = ride()
	DR.MailOwes(free, 20000)
	eq(DR.MailRecord(DAN).due, 30000, "control: both")
	free.heldAgainst = {}
	DR.OwesNothing(free)
	eq((DR.MailRecord(DAN) or {}).due, 10000, "the first ride is still open")
	T.clean(w)
	w, _, DR = driver()
	DR.MailOwes(free, 20000)
	free.heldAgainst = {}
	DR.OwesNothing(free)
	eq(DR.MailRecord(DAN), nil, "nothing else was owed")
	T.clean(w)
end)

local function crew()
	local w = H.NewWorld({})
	local function saved(me, other)
		return { Wuber = { chars = { [key(me)] = { crew = { { name = other, role = "lock", app = true } }, captain = me == ANA and "" or ANA, wizard = true } } } }
	end
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(ANA, BEA) })
	local b = w:addClient(BEA, { spot = "Undercity", class = "WARLOCK", shards = 20, saved = saved(BEA, ANA) })
	w:addBot(DAN, { spot = "Orgrimmar" })
	w:addBot(EVE, { spot = "Orgrimmar" })
	w:group({ ANA, BEA, DAN, EVE })
	w:advance(1)
	a.W.Drive.SetOpen(true)
	w:advance(3)
	return w, a, b
end
local function summons(w, a, b, n, between)
	a.W.Drive.Do("ADD", n) w:advance(1)
	a.W.Drive.Do("CAST", n) w:advance(0.5)
	if between then between() end
	b.W.Drive.Do("HELP", n) w:advance(0.5)
	a.W.Drive.Do("END", n, 1) w:advance(1)
end

for _, first in ipairs({ true, false }) do
	test("v300 fair split: closed while a summon runs" .. (first and ", the first of the shift" or "") .. ": the cast, the click and the fare are in it", function()
		local w, a, b = crew()
		local DR = a.W.Drive
		if not first then summons(w, a, b, EVE) DR.Do("PAID", EVE, 10000) w:advance(1) end
		local n = first and 1 or 2
		summons(w, a, b, DAN, function() DR.SetOpen(false) w:advance(0.2) end)
		DR.Do("PAID", DAN, 10000)
		w:advance(3)
		local log = DR.CutLog()
		eq(#log, 1, "written down once")
		eq(log[1].gold, 10000 * n)
		eq(log[1].casts[ANA], n, "the casts")
		eq(log[1].clicks[BEA], n, "the clicks")
		eq(select(3, DR.Cut()).gold, 10000 * n)
		eq(DR.ShiftSummary().copper, 10000 * n, "the shift's own sum says the same")
		w:advance(5)
		eq(#DR.CutLog(), 1)
		T.clean(w)
	end)
end
