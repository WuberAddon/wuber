-- 2.9.13: "Bea summons Dan" on a crew window stands no longer than its reason. A rider who paid, stayed in the group and asks again
-- before anybody thanked them is on Bea's list too; a window whose list is behind is asked and told; and when the Warlock whose turn
-- it is cannot summon, the button says why.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN = "Ana Smith", "Bea Jones", "Dan Miller"
local BOB, CAM = "Bob Helper", "Cam Helper"
local STONE, TOWN = "Ratchet", "Orgrimmar"
local LINE -- what the leader's button says meanwhile; a Warlock's own (3.0.0) that it is her turn

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end
local function row(c) return c.W.Drive.customers[key(DAN)] end
local function title(c) return c.W.Drive.Plan().title end
local function press(c) c.W.Drive.Button.Refresh() return c:clickOn(c.env.WuberDriveButton) end
local function untilTrue(w, secs, what, fn)
	for _ = 1, secs * 4 do if fn() then return end w:advance(0.25) end
	ok(fn(), what)
end

-- Ana leads, invites and takes the gold; Bea alone summons (3.0.0: with "Choose who summons" on). Both are Warlocks (mage: Ana is a Mage) and stand at the stone
local function setup(mage)
	LINE = mage and "Bea Jones summons Dan" or "Bea Jones's turn: Dan"
	local w = H.NewWorld()
	local bob, cam = { name = BOB, role = "helper", app = false }, { name = CAM, role = "helper", app = false }
	local ana = w:addClient(ANA, { spot = STONE, class = mage and "MAGE" or "WARLOCK", shards = not mage and 20 or nil, saved = { Wuber = {
		drive = { opts = { chooseCaster = true } }, chars = { [key(ANA)] = { captain = "", wizard = true, price = 10000, summoners = { key(BEA) }, crew = { { name = BEA, role = "lock", app = true }, bob, cam } } } } } })
	local bea = w:addClient(BEA, { spot = STONE, class = "WARLOCK", shards = 20, saved = { Wuber = { chars = { [key(BEA)] = { captain = ANA,
		wizard = true, price = 10000, crew = { { name = ANA, role = mage and "helper" or "lock", app = true }, bob, cam } } } } } })
	w:addBot(BOB, { spot = STONE, class = "WARRIOR" })
	w:addBot(CAM, { spot = STONE, class = "WARRIOR" })
	w:group({ ANA, BEA, BOB, CAM })
	w:advance(3)
	ana.W.Drive.SetOpen(true)
	w:advance(10)
	w:addBot(DAN, { spot = TOWN, class = "WARRIOR", money = 900000, acceptsSummon = false })
	w:botWhisper(DAN, ana, "summon pls")
	untilTrue(w, 40, "Dan joins", function()
		if not w:player(DAN).group and tostring(ana.env.WuberDriveButton.title:GetText()):find("nvite") then press(ana) end
		return w:player(DAN).group and row(ana) and row(ana).state == "joined"
	end)
	w:advance(3)
	return w, ana, bea
end

local function ride(w, bea, to)
	local before = w.casts
	untilTrue(w, 30, "Bea summons Dan", function() press(bea) return w.casts > before end)
	untilTrue(w, 10, "Bob clicks", function() return w:clickPortal(BOB) end)
	w:advance(1)
	ok(w:clickPortal(CAM), "Cam clicks")
	local dan = w:player(DAN)
	untilTrue(w, 20, "Dan's box", function() return dan.pendingSummon end)
	dan.summonAnswer = { status = 2, at = w.time }
	w:arrive(dan, dan.pendingSummon)
	w:advance(4)
	if not dan.trade then ok(w:openTrade(dan, to), "the trade opens") end
	w:advance(1)
	local with = dan.trade.a == dan and dan.trade.b or dan.trade.a
	w:typeTradeMoney(dan, 1, 0, 0)
	w:advance(0.5)
	w:tradeAccept(dan)
	w:advance(0.5)
	if dan.trade then w:tradeAccept(with.client) end
	w:advance(3)
end

for _, mage in ipairs({ false, true }) do
	test("asks again before the thanks: the crew's Warlock gets the second ride, the leader a " .. (mage and "Mage" or "Warlock"), function()
		local w, ana, bea = setup(mage)
		ride(w, bea, ana)
		eq(row(ana).state, "paid") eq(row(bea).state, "paid")
		w:move(DAN, TOWN)
		w:advance(5)
		w:botWhisper(DAN, ana, "wtb summon to Ratchet")
		w:advance(3)
		for _, c in ipairs({ ana, bea }) do eq(row(c).state, "joined", c.player.name) eq(c.W.Drive.Due(row(c)), 10000, c.player.name) end
		eq(title(ana), LINE) eq(title(bea), "Summon Dan")
		ride(w, bea, bea)
		for _, c in ipairs({ ana, bea }) do eq(c.W.Drive.session.rides, 2, c.player.name) eq(c.W.Drive.session.copper, 20000, c.player.name) end
		T.clean(w)
	end)
end

test("the line does not outlive its reason: Bea's list is behind, she is asked and lists the rider again", function()
	local w, ana, bea = setup()
	ride(w, bea, ana)
	w:move(DAN, TOWN)
	w:advance(5)
	local apply = bea.W.Drive.Apply
	bea.W.Drive.Apply = function(kind, ...) if kind ~= "ADD" then return apply(kind, ...) end end -- (that message is lost)
	w:botWhisper(DAN, ana, "wtb summon to Ratchet")
	w:advance(3)
	bea.W.Drive.Apply = apply
	eq(title(ana), LINE) eq(row(bea).state, "paid", "control: behind")
	untilTrue(w, 15, "Bea has Dan to summon", function() title(ana) return title(bea) == "Summon Dan" end)
	eq(bea.W.Drive.Due(row(bea)), 10000)
	T.clean(w)
end)

test("the line does not outlive its reason: the leader's list is behind, and Bea tells what became of the ride", function()
	local w, ana, bea = setup()
	w:advance(20)
	ride(w, bea, bea)
	w:move(DAN, TOWN) -- (they went off again)
	local r = row(ana) -- this window heard nothing of that ride: not the summon, not the gold
	r.state, r.paid, r.tries, r.paidAt, r.arrivedAt, r.thanked = "joined", 0, 0, nil, nil, nil
	ana.W.Drive.Changed()
	w:advance(1)
	eq(r.state, "joined") eq(title(ana), LINE, "control: behind")
	local before = w.casts
	untilTrue(w, 15, "the line is gone", function() return title(ana) ~= LINE end)
	eq(ana.W.Drive.Due(row(ana)), 0, "nothing is owed for the ride Bea was paid for")
	ok(row(bea).state == "paid" or row(bea).state == "done", "and Bea's row stays paid")
	eq(bea.W.Drive.session.rides, 1) eq(w.casts, before)
	T.clean(w)
end)

test("the line does not outlive its reason: a Warlock with no Soul Shards is named with the reason", function()
	for _, mage in ipairs({ false, true }) do
		local w, ana, bea = setup(mage)
		eq(title(ana), LINE)
		bea.player.shards = 0
		bea:fire("BAG_UPDATE_DELAYED")
		untilTrue(w, 20, "the button says why", function() return title(ana) ~= LINE end)
		local p = ana.W.Drive.Plan()
		eq(p.title, "Dan is in the group") eq(p.sub, "Nobody can summon now (Bea Jones has no Soul Shards).")
		bea.player.shards = 5
		bea:fire("BAG_UPDATE_DELAYED")
		untilTrue(w, 20, "her turn again", function() return title(ana) == LINE end)
		T.clean(w)
	end
end)

test("the question is rare: a Warlock who takes their time is asked at most 5 times in 5 minutes, and nothing changes", function()
	local w, ana, bea = setup()
	local n, send = 0, ana.W.Drive.Send
	ana.W.Drive.Send = function(kind, ...) if kind == "TURN" then n = n + 1 end return send(kind, ...) end
	for _ = 1, 300 do title(ana) w:advance(1) end
	ok(n >= 1 and n <= 5, "asked " .. n .. " times")
	eq(row(bea).state, "joined") eq(row(ana).state, "joined") eq(row(bea).tries, 0)
	T.clean(w)
end)
