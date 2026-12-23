-- 2.9.8: counts not shown (Net/Counts.lua, Mod.NOT_SHOWN): a character on that list has no summon count on anybody's screen, on
-- their own world only; everything else about them is as ever. The names here are invented. Loaded by tests/run.lua with its
-- helper table T; lua tests/run.lua "counts not shown"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local NAME, KEY = "Tobin Example", "tobin example"
local DAY = 86400

-- the entry for one character on one world, made as Net/Counts.lua describes it
local function entry(W, world, key)
	return (W.Mod("Core.Proof").Sha256("count~" .. world .. "~" .. key):sub(1, 16):gsub(".", function(c) return ("%02x"):format(c:byte()) end))
end

-- (the fake game's date is before the count existed: the server's clock is moved past it)
local function world()
	local w = T.newWorld()
	w:skipRealClock(35 * DAY)
	w.realm = H.FOUNDER_REALM
	return w
end

local function hear(w, r, name, rank)
	if not w:player(name) then w:addBot(name, { spot = "Ratchet" }) end
	w:inject(name, "D~1~Ratchet~1413~500~500~5000~~open~1~0~~2.9.6" .. ("~"):rep(11) .. rank, "WHISPER", r)
	w:advance(0.5)
	return r.W.drivers[r.W.Key(name)]
end

test("counts not shown: the shipped list holds whole entries and no names", function()
	local w = world()
	local r = T.rider(w, T.TESTCHAR)
	for k, v in pairs(r.W.Mod("Net.Counts").NOT_SHOWN) do
		ok(type(k) == "string" and #k == 32 and not k:find("[^0-9a-f]") and v == true, "an entry: " .. tostring(k))
	end
	T.clean(w)
end)

test("counts not shown: no count for that character on that world; a neighbour's name and the same name elsewhere are shown", function()
	local w = world()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, M = r.W, r.W.Mod("Net.Counts")
	local here = W.RulesetKnown()
	ok(here and here ~= "US-PvP", "setup: a world with a name: " .. tostring(here))
	M.NOT_SHOWN = {}
	eq(hear(w, r, NAME, 900).rank, 900, "nobody listed: shown")
	ok(W.db.countsHeard["D~" .. here .. "~" .. KEY], "setup: remembered")
	M.NOT_SHOWN = { [entry(W, "US-PvP", KEY)] = true }
	eq(hear(w, r, NAME, 901).rank, 901, "listed on another world: shown here")
	M.NOT_SHOWN = { [entry(W, here, KEY)] = true }
	local d = hear(w, r, NAME, 902)
	ok(d and d.state == "open" and d.price == 5000, "still listed, open, at their price")
	eq(d.rank, nil, "without a count")
	eq(W.db.countsHeard["D~" .. here .. "~" .. KEY], nil, "nothing of it is kept")
	eq(hear(w, r, "Tobin Examples", 903).rank, 903, "a name beside it: shown")
	eq(hear(w, r, "Tobia Example", 904).rank, 904, "and another one")
	eq(W.CountBelieved(KEY, 3, "E"), 3, "a courier's title is another count")
	T.clean(w)
end)

test("counts not shown: an entry for the server's number counts too, whether or not the ruleset is known", function()
	local w = world()
	local r = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local W, M = r.W, r.W.Mod("Net.Counts")
	local known = W.RulesetKnown
	W.ServerId = function() return 6112 end
	M.NOT_SHOWN = { [entry(W, "6112", KEY)] = true }
	eq(W.CountBelieved(KEY, 900), nil, "the ruleset is known")
	W.RulesetKnown = function() return nil end
	eq(W.CountBelieved(KEY, 900), nil, "it is not")
	eq(W.CountBelieved("tobia example", 900), 900, "somebody else")
	W.ServerId = function() return 6113 end
	eq(W.CountBelieved(KEY, 900), 900, "another server")
	W.RulesetKnown = known
	T.clean(w)
end)

test("counts not shown: a ride with a listed driver goes from the booking to the pay, with no word about it on either screen", function()
	local w = world()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", shards = 10 })
	local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", class = "WARRIOR", money = 200000 })
	local dk, rk = d.W.myKey, r.W.myKey
	T.settle(w)
	d.W.Char().rank = { n = 900, seen = {} }
	for _, c in ipairs({ d, r }) do c.W.Mod("Net.Counts").NOT_SHOWN = { [entry(c.W, c.W.RulesetKnown(), dk)] = true } end
	T.goOnline(d)
	local function waitFor(what, f, max)
		for _ = 1, (max or 20) * 4 do if f() then return end w:advance(0.25) end
		ok(f(), what)
	end
	waitFor("the driver is listed", function() return r.W.drivers[dk] ~= nil end, 30)
	eq(r.W.drivers[dk].rank, nil, "without a count")
	r.W.UI.Show("home") w:advance(2)
	local ride = r.W.RequestRide(dk)
	ok(ride, "booked")
	local text = r.W.RequestWhisper(dk)
	if text then w:whisper(r, T.ANITA, text, "macro") end
	waitFor("in one group", function()
		if not r.player.group and r.player.pendingInvite then w.hardware = r pcall(r.env.AcceptGroup) w.hardware = nil r.popups.PARTY_INVITE = nil end
		return r.player.group ~= nil and r.player.group == d.player.group
	end, 25)
	for _, n in ipairs({ "Kim Ford", "Lou Grey" }) do
		w:addBot(n, { spot = "Ratchet", class = "PRIEST" })
		w:join(w:player(d.player.group.leader) or d.player, w:player(n))
	end
	w:advance(0.5)
	local b
	waitFor("the cast begins", function()
		b = d.env.WuberDriveButton
		if b and H.visible(b) then d:clickOn(b) end
		w:advance(1)
		return w.rituals and w.rituals[d.player.name] and w.rituals[d.player.name].stage == "channel"
	end, 6)
	w:advance(2.5)
	for _, n in ipairs({ "Kim Ford", "Lou Grey" }) do w:clickPortal(n) end
	waitFor("the summon is offered", function() return r.player.pendingSummon ~= nil end, 8)
	w:answerSummon(T.TESTCHAR, true)
	waitFor("she has landed", function() local c = d.W.Drive.customers[rk] return c and c.state == "arrived" end, 15)
	local before = r.player.money
	local tr = r.player.trade
	if not tr then w:openTrade(d.player, r.player) end
	w:tradeMoney(r.player, ride.price)
	w:tradeAccept(d.player) w:tradeAccept(r.player)
	w:advance(2)
	eq(before - r.player.money, ride.price, "paid in full")
	waitFor("the driver has it as paid", function() local c = d.W.Drive.customers[rk] return c == nil or c.state == "paid" or c.state == "done" end, 8)
	eq(d.W.Mod("Drive.Rank") ~= nil and d.W.Char().rank.n >= 900, true, "the driver's own count is as it was, or one more")
	eq(#(d.errors or {}) + #(r.errors or {}), 0, "no errors")
	T.clean(w)
end)
