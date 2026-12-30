-- One Warlock and two clickers: a summon that can go right now goes before the trade of a rider who landed and before any whisper that
-- does not fit beside it, so the queue does not stand still, whatever an older Wuber saved about the next rider (3.0.0). The
-- money stays in sight and has its turn while the portal is up. Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BOB, CAM = "Ana Smith", "Bob Helper", "Cam Helper"
local DAN, EVE = "Dan Miller", "Eve Moss"
local SPOT, FAR = "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives alone with two clickers; Dan and Eve are in the group and far away. saved: what an older Wuber saved about the next rider.
local function setup(saved)
	local w = H.NewWorld({})
	w.helperEvents = false -- (recorded in the game: a click on a portal sends no spell event to anybody)
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false } }, captain = "", wizard = true } } } } })
	for _, n in ipairs({ BOB, CAM }) do w:addBot(n, { spot = SPOT, class = "MAGE" }) end
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = FAR, class = "ROGUE", money = 500000 }) end
	w:group({ ANA, BOB, CAM, DAN, EVE })
	w:advance(1)
	ana.W.Drive.SetOpen(true)
	ana.W.Drive.opts().takeNextRider = saved
	w:advance(3)
	for _, n in ipairs({ DAN, EVE }) do ana.W.Drive.Do("ADD", n) w:advance(0.5) end
	w:advance(1)
	return w, ana, ana.W.Drive
end

local function press(c)
	c.W.Drive.Button.Refresh()
	return c:clickOn(c.env.WuberDriveButton)
end

local function clicks(w)
	ok(w:clickPortal(BOB), "a clicker clicks")
	ok(w:clickPortal(CAM), "and the other")
	w:player(ANA).client:fire("BAG_UPDATE_DELAYED")
end

-- Dan is summoned and lands
local function landDan(w, ana, DR)
	eq(DR.Plan().title, "Summon Dan")
	press(ana)
	w:advance(2)
	clicks(w)
	local c = DR.customers[key(DAN)]
	for _ = 1, 40 do if c.state == "arrived" then break end w:advance(0.25) end
	eq(c.state, "arrived", "Dan is here")
	return c
end

-- The trade Wuber opens by itself, with Dan's fare in it (his side accepted or not)
local function danPays(w, ana, DR, accept)
	local dan = w:player(DAN)
	for _ = 1, 40 do if dan.trade then break end w:advance(0.25) end
	ok(dan.trade, "Wuber opened the trade")
	w:typeTradeMoney(dan, 1, 0, 0)
	if accept then w:tradeAccept(dan) end
	w:advance(0.1)
	ok(DR.trade and DR.trade.ready, "the fare is in the window")
end

test("summon first: a rider landed and has the fare in the window Wuber opened: the next summon is offered first, then their trade", function()
	local w, ana, DR = setup()
	local c = landDan(w, ana, DR)
	danPays(w, ana, DR, true)
	local p = DR.Plan()
	eq(p.title, "Summon Eve", "the queue goes on")
	eq(p.type, "macro") ok(p.macrotext:find("/cast ", 1, true), p.macrotext)
	ok(p.sub:find("Dan offers 1g", 1, true), "the money stays in sight: " .. p.sub)
	eq(p.acceptTrade, DR.trade, "the sound of a right amount still plays")
	local Rows = ana.W.Driver
	eq(select(2, Rows.Describe(c)), "owes 1g", "the row says what is owed")
	press(ana)
	w:advance(0.3)
	eq(w.casts, 2, "Eve's summon runs")
	p = DR.Plan()
	eq(p.title, "Accept 1g from Dan", "the trade is next, while the portal opens") eq(p.type, "click")
	press(ana)
	w:advance(1)
	eq(c.state, "paid") eq(c.paid, 10000, "paid once, the whole fare")
	ok(w:player(DAN).group, "Wuber took nobody out of the group")
	w:advance(1)
	clicks(w)
	w:advance(1)
	ok(DR.customers[key(EVE)].state == "waiting" or DR.customers[key(EVE)].state == "arrived", "Eve got her summon")
	T.clean(w)
end)

test("summon first: a button that summons says of no other Warlock that they do: that line is forgotten, nobody is asked about it", function()
	local w, ana, DR = setup()
	landDan(w, ana, DR)
	danPays(w, ana, DR)
	DR.turnLine = { c = DR.customers[key(EVE)], who = "bea jones", at = 0, wait = 10 }
	eq(DR.Plan().title, "Summon Eve")
	eq(DR.turnLine, nil, "forgotten")
	T.clean(w)
end)

test("summon first: an old saved off: the summon first all the same; with nobody else to summon the button waits for the trade", function()
	local w, ana, DR = setup(false)
	landDan(w, ana, DR)
	danPays(w, ana, DR)
	eq(DR.Plan().title, "Summon Eve")
	DR.Do("REMOVE", EVE)
	w:player(EVE).online = false
	w:rosterChanged(w:player(EVE).group)
	w:advance(0.5)
	eq(DR.Plan().title, "Accept 1g from Dan")
	press(ana)
	eq(DR.Plan().title, "Waiting for Dan to accept", "and the button waits for him")
	T.clean(w)
end)

test("summon first: a rider who opens the trade window themselves is served while the next one's portal is up", function()
	local w, ana, DR = setup()
	DR.SetOpt("autoTrade", false)
	landDan(w, ana, DR)
	ok(w:openTrade(w:player(DAN), w:player(ANA)), "Dan opens it")
	w:typeTradeMoney(w:player(DAN), 1, 0, 0)
	w:advance(0.1)
	local p = DR.Plan()
	eq(p.title, "Summon Eve") ok(p.sub:find("Dan offers 1g", 1, true), p.sub)
	-- Ana accepts by hand: the rest is Dan's
	w:tradeAccept(w:player(ANA))
	w:advance(0.1)
	eq(DR.trade.mine, 1)
	p = DR.Plan()
	eq(p.title, "Summon Eve") ok(p.sub:find("Waiting for Dan to accept", 1, true), p.sub)
	press(ana)
	w:advance(0.3)
	eq(w.casts, 2)
	eq(DR.Plan().title, "Waiting for Dan to accept", "nobody else to summon: as before")
	w:tradeAccept(w:player(DAN))
	w:advance(1)
	eq(DR.customers[key(DAN)].state, "paid")
	T.clean(w)
end)

test("summon first: who landed 30 seconds ago still waits for the cast, and is served while it runs", function()
	local w, ana, DR = setup()
	local c = landDan(w, ana, DR)
	danPays(w, ana, DR)
	eq(DR.Plan().title, "Summon Eve")
	w:advance(29 - (ana.W.Now() - c.arrivedAt))
	eq(DR.Plan().title, "Summon Eve", "29 s")
	w:advance(1.5)
	eq(DR.Plan().title, "Summon Eve", "30 s")
	press(ana)
	w:advance(0.3)
	eq(DR.Plan().title, "Accept 1g from Dan")
	T.clean(w)
end)

test("summon first: no summon can go right now: the trade is offered at once", function()
	local w, ana, DR = setup()
	landDan(w, ana, DR)
	danPays(w, ana, DR)
	eq(DR.Plan().title, "Summon Eve")
	local real = { SummonTrouble = DR.SummonTrouble, Shards = DR.Shards, CrewHold = DR.CrewHold }
	for _, kind in ipairs({ "cooldown", "mana", "clickers", "moving" }) do
		DR.SummonTrouble = function() return kind, 1 end -- stub: what the game says stands in the way
		eq(DR.Plan().title, "Accept 1g from Dan", kind)
	end
	DR.SummonTrouble = function() return "mounted" end -- stub: (the same click gets off the mount)
	eq(DR.Plan().title, "Summon Eve", "on a mount")
	DR.SummonTrouble = real.SummonTrouble
	DR.Shards = function() return 0 end -- stub: no Soul Shard left
	eq(DR.Plan().title, "Accept 1g from Dan", "no Soul Shard")
	DR.Shards = real.Shards
	DR.CrewHold = function() return true end -- stub: the clickers are not there
	eq(DR.Plan().title, "Accept 1g from Dan", "no clickers")
	DR.CrewHold = real.CrewHold
	w:player(EVE).online = false
	w:rosterChanged(w:player(EVE).group)
	w:advance(0.5)
	eq(DR.Plan().title, "Accept 1g from Dan", "the next rider is offline")
	T.clean(w)
end)

test("summon first: a thank-you too long to share the click waits for the portal, not the summon for the thank-you", function()
	for _, on in ipairs({ true, false }) do
		local w, ana, DR = setup(on)
		local long = ("Thank you for riding with me, "):rep(6)
		local text = DR.Text
		DR.Text = function(kind, c) if kind == "thanks" then return long end return text(kind, c) end -- stub: the driver's own long words
		DR.SetOpt("autoTrade", false)
		landDan(w, ana, DR)
		DR.Do("PAID", DAN, 10000)
		w:advance(0.2)
		eq(DR.customers[key(DAN)].state, "paid")
		eq(DR.Plan().title, "Summon Eve")
		ok(not DR.Plan().macrotext:find(long, 1, true), "no room for both")
		press(ana)
		w:advance(0.3)
		eq(w.casts, 2)
		local p = DR.Plan()
		eq(p.title, "Summoning Eve") ok(p.sub:find("also Thank Dan", 1, true), p.sub)
		ok(p.macrotext:find(long, 1, true), "the thank-you is this click's")
		press(ana)
		w:advance(0.3)
		eq(DR.customers[key(DAN)].thanked or DR.customers[key(DAN)].state == "done", true, "Dan was thanked")
		T.clean(w)
	end
end)

test("summon first: a whisper somebody far away waits for has its click while the portal opens", function()
	for _, kind in ipairs({ "offer", "where" }) do
		local w, ana, DR = setup()
		local fay = { name = "Fay Reed", key = key("Fay Reed"), state = "invited" }
		DR.Pending = function() return { { c = fay, kind = kind } } end -- stub: one whisper is due, long enough to fill the macro
		DR.Text = function(k) return k == kind and ("words "):rep(35) or k end -- stub: its words
		local p = DR.Plan()
		eq(p.title, "Summon Dan", kind) ok(not p.macrotext:find("/w Fay%-Reed words"), p.macrotext)
		press(ana)
		w:advance(0.3)
		eq(w.casts, 1)
		p = DR.Plan()
		ok(p.macrotext:find("/w Fay%-Reed words"), p.macrotext)
		T.clean(w)
	end
end)

test("summon first: with a landed rider's trade open the summon is cast on the next rider, and that trade then takes the right fare", function()
	local w, ana, DR = setup()
	local c = landDan(w, ana, DR)
	-- a customer price of their own: the fare is this ride's, not the driver's price of the moment
	eq(DR.Due(c), 10000)
	danPays(w, ana, DR)
	ana.W.Drive.SetPrice(19900)
	w:advance(0.2)
	local p = DR.Plan()
	eq(p.title, "Summon Eve")
	ok(p.macrotext:find("/target [@" .. DR.units[key(EVE)] .. "]", 1, true), "Eve is the target: " .. p.macrotext)
	ok(not p.macrotext:find("[@" .. DR.units[key(DAN)] .. "]", 1, true), "never Dan")
	press(ana)
	w:advance(0.3)
	eq(w.rituals[ANA].target.name, EVE, "the portal is for Eve")
	eq(DR.cast.name, EVE)
	eq(DR.customers[key(EVE)].state, "summoning") eq(c.state, "arrived")
	ok(w:player(DAN).trade, "Dan's trade is still open")
	p = DR.Plan()
	eq(p.title, "Accept 1g from Dan") eq(p.clickbutton, ana.env.TradeFrameTradeButton) eq(p.acceptMin, 10000)
	local had = w:player(ANA).money
	press(ana)
	w:tradeAccept(w:player(DAN))
	w:advance(1.5)
	eq(w:player(ANA).money - had, 10000, "the gold came") eq(c.paid, 10000) eq(c.state, "paid")
	eq(DR.Due(c), 0)
	T.clean(w)
end)

test("summon first: too little gold is never offered for accepting, before or after the next summon", function()
	local w, ana, DR = setup()
	landDan(w, ana, DR)
	local dan = w:player(DAN)
	for _ = 1, 40 do if dan.trade then break end w:advance(0.25) end
	w:typeTradeMoney(dan, 0, 20, 0)
	w:advance(0.1)
	eq(DR.Plan().title, "Summon Eve")
	press(ana)
	w:advance(0.3)
	eq(w.rituals[ANA].target.name, EVE)
	local p = DR.Plan()
	eq(p.acceptTrade, nil) ok(p.type ~= "click", "no click takes 20s for 1g")
	w:typeTradeMoney(dan, 1, 0, 0)
	w:advance(0.1)
	eq(DR.Plan().title, "Accept 1g from Dan", "the whole fare: now")
	T.clean(w)
end)
