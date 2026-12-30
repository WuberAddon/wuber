-- 3.0.0: a rider without Wuber pays the captain in the riders' town while their summon is on its way (the cast runs, or the box is up).
-- Their gold is for that summon: when it fails they are summoned again, and when they leave and come back they are still owed it.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local BOB, CAM = "Bob Helper", "Cam Helper"
local STONE, TOWN = "Ratchet", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[key(name)] end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function untilTrue(w, secs, what, fn)
	for _ = 1, secs * 4 do if fn() then return end w:advance(0.25) end
	ok(fn(), what)
end

-- Ana, a Mage, leads and invites in the riders' town; Bea summons in Ratchet with two clickers
local function setup()
	local w = H.NewWorld()
	local bob, cam = { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false }
	local ana = w:addClient(ANA, { spot = TOWN, class = "MAGE", saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true,
		price = 10000, summoners = { key(BEA) }, crew = { { name = BEA, role = "lock", app = true }, bob, cam } } } } } })
	local bea = w:addClient(BEA, { spot = STONE, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(BEA)] = { captain = ANA,
		wizard = true, price = 10000, crew = { { name = ANA, role = "helper", app = true }, bob, cam } } } } } })
	w:addBot(BOB, { spot = STONE, class = "WARRIOR" })
	w:addBot(CAM, { spot = STONE, class = "WARRIOR" })
	w:group({ ANA, BEA, BOB, CAM })
	w:advance(3)
	ana.W.Drive.SetOpen(true)
	w:advance(10)
	w:addBot(DAN, { spot = TOWN, class = "WARRIOR", money = 900000, acceptsSummon = false })
	return w, ana, bea
end

local function join(w, ana)
	w:botWhisper(DAN, ana, "summon to Ratchet pls")
	untilTrue(w, 40, "Dan joins", function()
		if not w:player(DAN).group and tostring(ana.env.WuberDriveButton.title:GetText()):find("nvite") then press(ana) end
		return w:player(DAN).group and row(ana, DAN) and row(ana, DAN).state == "joined"
	end)
	w:advance(3)
end

local function pay(w, to, gold)
	local dan = w:player(DAN)
	if not dan.trade then ok(w:openTrade(dan, to), "the trade opens") end
	w:advance(1)
	w:typeTradeMoney(dan, gold, 0, 0)
	w:advance(0.5)
	w:tradeAccept(dan)
	w:advance(0.5)
	if to.player.trade then press(to) w:advance(0.5) end
	if to.player.trade then w:tradeAccept(to) end
	w:advance(3)
end

local function summoned(w, ana, bea)
	local before = w.casts
	untilTrue(w, 30, "Bea summons Dan", function() press(ana) press(bea) return w.casts > before end)
	untilTrue(w, 10, "Bob clicks", function() return w:clickPortal(BOB) end)
	w:advance(1)
	ok(w:clickPortal(CAM), "Cam clicks")
	local dan = w:player(DAN)
	untilTrue(w, 20, "Dan's box", function() return dan.pendingSummon end)
	dan.summonAnswer = { status = 2, at = w.time }
	w:arrive(dan, dan.pendingSummon)
	w:advance(4)
end


-- Bea's cast on Dan is running; box: and both clickers have clicked, so the game asks Dan
local function cast(w, ana, bea, box)
	local before = w.casts
	untilTrue(w, 30, "Bea summons Dan", function() press(ana) press(bea) return w.casts > before end)
	w:advance(3.5)
	if not box then return end
	untilTrue(w, 10, "Bob clicks", function() return w:clickPortal(BOB) end)
	w:advance(1)
	ok(w:clickPortal(CAM), "Cam clicks")
	untilTrue(w, 20, "Dan's box", function() return w:player(DAN).pendingSummon end)
	w:advance(1)
end
local function fail(w, ana, bea, box)
	if box then w:answerSummon(DAN, false) else w:cancelRitual(BEA) end
	untilTrue(w, 200, "waiting for the next summon", function() return row(ana, DAN).state ~= "waiting" and row(bea, DAN).state ~= "waiting" end)
	w:advance(6)
end
local function rides(c, n, copper)
	eq(c.W.Drive.session.rides, n, c.player.name .. ": rides")
	eq(c.W.Drive.session.copper, copper, c.player.name .. ": gold")
end
local function owesNothing(ana, bea, state)
	for _, c in ipairs({ ana, bea }) do
		eq(row(c, DAN).state, state, c.player.name .. ": still to be summoned")
		eq(c.W.Drive.Due(row(c, DAN)), 0, c.player.name .. ": nothing more to pay")
	end
end

for _, box in ipairs({ false, true }) do
	local at = box and "the box is up" or "the cast runs"
	test("v300 paid while " .. at .. ": the summon fails and they are summoned again, one fare and one ride", function()
		local w, ana, bea = setup()
		join(w, ana)
		cast(w, ana, bea, box)
		pay(w, ana, 1)
		for _, c in ipairs({ ana, bea }) do rides(c, 0, 10000) end
		fail(w, ana, bea, box)
		owesNothing(ana, bea, "joined")
		summoned(w, ana, bea)
		for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) end
		T.clean(w)
	end)

	test("v300 paid while " .. at .. ": it brings them, one fare and one ride", function()
		local w, ana, bea = setup()
		join(w, ana)
		cast(w, ana, bea, box)
		pay(w, ana, 1)
		if not box then
			ok(w:clickPortal(BOB), "Bob clicks")
			w:advance(1)
			ok(w:clickPortal(CAM), "Cam clicks")
			untilTrue(w, 20, "Dan's box", function() return w:player(DAN).pendingSummon end)
		end
		local dan = w:player(DAN)
		dan.summonAnswer = { status = 2, at = w.time }
		w:arrive(dan, dan.pendingSummon)
		w:advance(4)
		for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) ok(row(c, DAN).state == "paid" or row(c, DAN).state == "done", "paid") end
		T.clean(w)
	end)

	test("v300 paid while " .. at .. " and gone: back in the group they owe nothing, once", function()
		local w, ana, bea = setup()
		join(w, ana)
		cast(w, ana, bea, box)
		pay(w, ana, 1)
		w:leave(DAN)
		w:advance(8)
		if w.rituals[BEA] then w:cancelRitual(BEA) end
		w:advance(6)
		eq(row(ana, DAN), nil, "off the list")
		join(w, ana)
		owesNothing(ana, bea, "joined")
		summoned(w, ana, bea)
		for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) end
		T.clean(w)
	end)
end

test("v300 paid while the box is up, they accept and leave after landing: no second summon is owed", function()
	local w, ana, bea = setup()
	join(w, ana)
	cast(w, ana, bea, true)
	pay(w, ana, 1)
	local dan = w:player(DAN)
	dan.summonAnswer = { status = 2, at = w.time }
	w:advance(1)
	w:arrive(dan, dan.pendingSummon)
	w:leave(DAN)
	w:advance(130)
	w:move(DAN, TOWN)
	join(w, ana)
	for _, c in ipairs({ ana, bea }) do eq(c.W.Drive.Due(row(c, DAN)), 10000, c.player.name .. ": the next ride costs its fare") end
	T.clean(w)
end)

test("v300 paid before the summon and gone, the Warlock's window did not see it: back in the group both know they paid", function()
	local w, ana, bea = setup()
	join(w, ana)
	pay(w, ana, 1)
	w:leave(DAN)
	w:advance(5)
	bea.W.Drive.db.paidEarly = nil -- (as a window that was not there)
	join(w, ana)
	owesNothing(ana, bea, "joined")
	summoned(w, ana, bea)
	rides(ana, 1, 10000)
	T.clean(w)
end)

test("v300 paid before the summon and gone, with Wuber: every window of the crew notes the gold, as for a rider without", function()
	local w, ana, bea = setup()
	local EVE = "Eve Moss"
	local eve = w:addClient(EVE, { spot = TOWN, class = "MAGE", money = 900000 })
	eve.W.UI.Show("home")
	untilTrue(w, 90, "Eve lists Ana", function() local d = eve.W.drivers[key(ANA)] return d and d.state == "open" end)
	ok(eve.W.RequestRide(key(ANA)), "asked")
	untilTrue(w, 40, "Eve joins", function()
		if not w:player(EVE).group and tostring(ana.env.WuberDriveButton.title:GetText()):find("nvite") then press(ana) end
		return w:player(EVE).group and row(ana, EVE) and row(ana, EVE).state == "joined" and row(bea, EVE)
	end)
	w:advance(5)
	ok(w:openTrade(w:player(EVE), ana), "the trade opens")
	w:advance(1)
	w:typeTradeMoney(w:player(EVE), 1, 0, 0)
	w:tradeAccept(w:player(EVE))
	w:advance(0.5)
	if ana.player.trade then press(ana) w:advance(0.5) end
	if ana.player.trade then w:tradeAccept(ana) end
	w:advance(3)
	for _, c in ipairs({ ana, bea }) do eq(c.W.Drive.Due(row(c, EVE)), 0, c.player.name .. ": control: paid") end
	w:leave(EVE)
	w:advance(5)
	for _, c in ipairs({ ana, bea }) do eq(((c.W.Drive.db.paidEarly or {})[key(EVE)] or {}).paid, 10000, c.player.name .. ": noted") end
	T.clean(w)
end)
