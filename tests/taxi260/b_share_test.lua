-- Taxi ideas B (2.6.0): a trade with a crew member during a shift shows that member's suggested share so far
-- (Drive.Cut, read only) under the trade window, in the captain's window only (the split rule is the captain's
-- setting). Never for someone outside the crew, never while the captain has a ride to pay, never any gold put in.
-- Loaded by tests/run.lua with its helper table T (tests/taxi260/ is found by name).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL = "Ana Smith", "Bea Jones", "Cal Brown"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- three Warlocks of one crew (Ana the captain) and a rider, grouped, open (as tests/drive/cut_test.lua)
local function team()
	local w = H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(name, names, ANA) } })
		cs[i].W.VERSION = "2.3.0"
	end
	w:addBot("Dan Miller", { spot = "Orgrimmar" })
	w:addBot("Sly Fox", { spot = SPOT })
	w:group({ ANA, BEA, CAL, "Dan Miller" })
	w:advance(1)
	cs[1].W.Drive.SetOpen(true)
	w:advance(3)
	return w, cs[1], cs[2], cs[3]
end

local function summon(w, rider, caster, helpers)
	caster.W.Drive.Do("CAST", rider)
	w:advance(1)
	for _, h in ipairs(helpers) do h.W.Drive.Do("HELP", rider) end
	w:advance(1)
	caster.W.Drive.Do("END", rider, 1)
	w:advance(1)
end

local function has(c, text) return #c:findText(text, nil, true) > 0 end

local function trade(w, a, b)
	H.state[a.env.TradeFrame].shown = true
	if b.env then H.state[b.env.TradeFrame].shown = true end
	ok(w:openTrade(b.player or w:player(b), a.player), "the trade opens")
	w:advance(1)
end

test("taxi B share: the captain trading a clicker sees the clicker's suggested share; it follows a payment while open", function()
	local w, ana, bea, cal = team()
	summon(w, "Dan Miller", ana, { bea, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 50000)
	w:advance(1)
	local rows = {}
	for _, r in ipairs((ana.W.Drive.Cut())) do rows[r.name] = r end
	eq(rows[BEA] and rows[BEA].share, 15000, "control: Bea's share by the 40% rule")
	trade(w, ana, bea)
	ok(has(ana, "Wuber: suggested share for Bea Jones so far: 1g 50s"), "the captain's line: " .. T.list(ana:visibleTexts()):sub(1, 400))
	eq(ana.env.GetPlayerTradeMoney(), 0, "no gold put in by Wuber")
	eq(#w.violations, 0, "no protected call: " .. tostring(w.violations[1]))
	ana.W.Drive.Do("PAID", "Dan Miller", 50000)
	w:advance(1)
	ok(has(ana, "Wuber: suggested share for Bea Jones so far: 3g"), "a payment while the trade is open: the line follows: " .. T.list(ana:visibleTexts()):sub(1, 400))
	w:tradeCancel(bea.player)
	w:advance(1)
	ok(not has(ana, "suggested share"), "the trade closed: the line is gone")
	eq(#w.errors, 0, "no Lua errors: " .. table.concat(w.errors, "; "))
	T.clean(w)
end)

test("taxi B share: only the captain's split counts: a member's window shows no share of its own", function()
	local w, ana, bea, cal = team()
	ana.W.Drive.SetOpt("cutCaster", 65) -- the captain's rule; Bea's own window keeps the default 40
	summon(w, "Dan Miller", ana, { bea, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 40000)
	w:advance(1)
	trade(w, ana, bea)
	ok(has(ana, "Wuber: suggested share for Bea Jones so far: 70s"), "the captain's rule: 35% of 4g shared by two clicks: " .. T.list(ana:visibleTexts()):sub(1, 400))
	ok(not has(bea, "suggested share"), "the member sees no share (its own rule could differ): " .. T.list(bea:visibleTexts()):sub(1, 400))
	T.clean(w)
end)

test("taxi B share: no band while the captain has a ride of their own to pay (the rider's pay strip hangs there)", function()
	local w, ana, bea, cal = team()
	summon(w, "Dan Miller", ana, { bea, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 50000)
	w:advance(1)
	ana.W.ride = { id = "r9", driver = "Mia Runner", driverKey = "mia runner", price = 5000, state = "arrived", at = ana.env.GetTime() }
	trade(w, ana, bea)
	eq(ana.W.UI.ClickersBoard.ShareLine(), nil, "a ride to pay: no share line")
	ok(not has(ana, "suggested share"), "no band")
	ana.W.ride = nil
	T.clean(w)
end)

test("taxi B share: no line for a trade with someone outside the crew, nor before any gold came in", function()
	local w, ana, bea, cal = team()
	trade(w, ana, bea)
	ok(not has(ana, "suggested share"), "no takings yet: no line")
	w:tradeCancel(bea.player)
	w:advance(1)
	summon(w, "Dan Miller", ana, { bea, cal })
	ana.W.Drive.Do("PAID", "Dan Miller", 50000)
	w:advance(1)
	trade(w, ana, "Sly Fox")
	ok(not has(ana, "suggested share"), "a stranger: no line")
	eq(ana.W.UI.ClickersBoard.ShareLine(), nil, "no words for a stranger")
	w:tradeCancel(w:player("Sly Fox"))
	w:advance(1)
	-- two members trading each other: neither is the captain, so no line
	trade(w, bea, cal)
	ok(not has(bea, "suggested share"), "member to member: no line")
	T.clean(w)
end)
