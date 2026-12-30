-- 2.9.13: a rider without Wuber who pays the crew before their summon (the captain stands in the riders' town, the Warlock at the
-- stone) is summoned all the same: one fare, one ride. Leaving first, they are owed that summon once.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller"
local BOB, CAM = "Bob Helper", "Cam Helper"
local STONE, OTHER, TOWN = "Ratchet", "Undercity", "Orgrimmar"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c, name) return c.W.Drive.customers[key(name)] end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function untilTrue(w, secs, what, fn)
	for _ = 1, secs * 4 do if fn() then return end w:advance(0.25) end
	ok(fn(), what)
end

-- Ana, a Mage, leads and invites in the riders' town; Bea summons in Ratchet with two clickers, Cal in Undercity (two stations)
local function setup()
	local w = H.NewWorld()
	local bob, cam = { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false }
	local ana = w:addClient(ANA, { spot = TOWN, class = "MAGE", saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true,
		price = 10000, summoners = { key(BEA), key(CAL) }, crew = { { name = BEA, role = "lock", app = true }, { name = CAL, role = "lock", app = true }, bob, cam } } } } } })
	local bea = w:addClient(BEA, { spot = STONE, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(BEA)] = { captain = ANA,
		wizard = true, price = 10000, crew = { { name = ANA, role = "helper", app = true }, { name = CAL, role = "lock", app = true }, bob, cam } } } } } })
	w:addClient(CAL, { spot = OTHER, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(CAL)] = { captain = ANA,
		wizard = true, price = 10000, crew = { { name = ANA, role = "helper", app = true }, { name = BEA, role = "lock", app = true }, bob, cam } } } } } })
	w:addBot(BOB, { spot = STONE, class = "WARRIOR" })
	w:addBot(CAM, { spot = STONE, class = "WARRIOR" })
	w:group({ ANA, BEA, CAL, BOB, CAM })
	w:player(ANA).group.raid = true -- (room for a sixth)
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

test("paid before the summon: a rider without Wuber is summoned, one fare and one ride in both windows", function()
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

test("paid before the summon and gone: back in the group they are owed one summon, and only one", function()
	local w, ana, bea = setup()
	join(w, ana)
	pay(w, ana, 1)
	local said, print0 = false, ana.W.Print
	ana.W.Print = function(text, ...) said = said or tostring(text):find("Dan Miller left the group before the summon · paid 1g", 1, true) ~= nil return print0(text, ...) end
	w:leave(DAN)
	w:advance(5)
	eq(row(ana, DAN), nil, "off the list")
	for _, c in ipairs({ ana, bea }) do rides(c, 0, 10000) eq(#c.W.Drive.LeftEarlyList(), 0, "no Block row for them") end
	ok(said, "the driver reads that they paid and were not summoned")
	join(w, ana)
	for _, c in ipairs({ ana, bea }) do eq(c.W.Drive.Due(row(c, DAN)), 0, c.player.name .. ": their gold is on the row") end
	summoned(w, ana, bea)
	for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) end
	w:leave(DAN)
	w:advance(130)
	w:move(DAN, TOWN)
	join(w, ana)
	for _, c in ipairs({ ana, bea }) do eq(c.W.Drive.Due(row(c, DAN)), 10000, c.player.name .. ": the next ride costs its fare") end
	T.clean(w)
end)

test("half paid before the summon: the rest is owed after it", function()
	local w, ana, bea = setup()
	ana.W.Drive.SetPrice(20000)
	w:advance(3)
	join(w, ana)
	pay(w, ana, 1)
	summoned(w, ana, bea)
	eq(row(ana, DAN).state, "arrived") eq(ana.W.Drive.Due(row(ana, DAN)), 10000)
	pay(w, bea, 1)
	for _, c in ipairs({ ana, bea }) do rides(c, 1, 20000) end
	T.clean(w)
end)

for _, how in ipairs({ "is declined", "runs out", "is cancelled at the portal" }) do
	test("the first summon " .. how .. ", then the rider without Wuber pays: summoned again, one fare and one ride", function()
		local w, ana, bea = setup()
		join(w, ana)
		local before = w.casts
		untilTrue(w, 30, "Bea summons Dan", function() press(ana) press(bea) return w.casts > before end)
		if how == "is cancelled at the portal" then
			w:advance(3.2)
			w:cancelRitual(BEA)
		else
			untilTrue(w, 10, "Bob clicks", function() return w:clickPortal(BOB) end)
			w:advance(1)
			ok(w:clickPortal(CAM), "Cam clicks")
			untilTrue(w, 20, "Dan's box", function() return w:player(DAN).pendingSummon end)
			if how == "is declined" then w:answerSummon(DAN, false) end
		end
		untilTrue(w, 200, "waiting for the next summon", function() return row(ana, DAN).state == "joined" and row(bea, DAN).state == "joined" end)
		pay(w, ana, 1)
		for _, c in ipairs({ ana, bea }) do
			eq(row(c, DAN).state, "joined", c.player.name .. ": paid, not summoned yet")
			rides(c, 0, 10000)
		end
		summoned(w, ana, bea)
		for _, c in ipairs({ ana, bea }) do rides(c, 1, 10000) eq(c.W.Drive.Due(row(c, DAN)), 0, c.player.name .. ": nothing more to pay") end
		T.clean(w)
	end)
end

for _, gap in ipairs({ 1, 10, 200 }) do
	test("paid, thanked and gone: one word " .. gap .. " s later starts no second ride in any window", function()
		local w, ana, bea = setup()
		join(w, ana)
		summoned(w, ana, bea)
		pay(w, bea, 1)
		-- (3.0.0: the driver's click after the thanks takes them out of the group and off the list)
		untilTrue(w, 20, "the ride is over", function() press(ana) press(bea) return row(ana, DAN) == nil and w:player(DAN).group == nil end)
		w:advance(gap)
		w:botWhisper(DAN, ana, "summon")
		w:botWhisper(DAN, bea, "inv")
		w:advance(15)
		w:botWhisper(DAN, ana, "summon") -- (they say it again: still a click)
		w:botWhisper(DAN, bea, "inv")
		w:advance(6)
		eq(w:player(DAN).group, nil, "nobody is invited without a click")
		for _, c in ipairs({ ana, bea }) do
			local r = row(c, DAN)
			ok(r == nil or r.state == "lead", c.player.name .. ": at most listed for a click")
			rides(c, 1, 10000)
		end
		T.clean(w)
	end)
end
