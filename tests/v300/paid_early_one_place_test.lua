-- 3.0.0: the crew summons to one place only and its captain stands in the riders' town: a rider without Wuber who pays the captain
-- there before the summon has not arrived (tests/v2913/paid_before_summon_test.lua is the same with two places).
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

local function rides(c, n, copper)
	eq(c.W.Drive.session.rides, n, c.player.name .. ": rides")
	eq(c.W.Drive.session.copper, copper, c.player.name .. ": gold")
end

local function asked(w)
	local n = 0
	for _, e in ipairs(w.whispers) do if e.to == DAN and e.text:find("open.- trade") then n = n + 1 end end
	return n
end

test("paid before the summon, one place: a rider without Wuber is summoned, one fare and one ride in both windows", function()
	local w, ana, bea = setup()
	join(w, ana)
	pay(w, ana, 1)
	for _, c in ipairs({ ana, bea }) do
		eq(row(c, DAN).state, "joined", "still to be summoned")
		eq(c.W.Drive.Due(row(c, DAN)), 0, "owes nothing")
		rides(c, 0, 10000)
	end
	local before = asked(w)
	summoned(w, ana, bea)
	for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) ok(row(c, DAN).state == "paid" or row(c, DAN).state == "done", "paid") end
	eq(asked(w), before, "nobody asks them for gold again")
	-- the gold was for that ride: asking again is a new one, with its own fare
	untilTrue(w, 20, "thanked", function() press(ana) press(bea) return row(ana, DAN).state == "done" end)
	w:move(DAN, TOWN)
	w:botWhisper(DAN, ana, "summon to Ratchet pls")
	w:advance(5)
	eq(ana.W.Drive.Due(row(ana, DAN)), 10000, "a second ride costs its fare")
	eq(#ana.W.Drive.recentPaid, 0, "in no list of paid rides")
	T.clean(w)
end)
