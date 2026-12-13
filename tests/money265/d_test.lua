-- money 265, group D: the pay reminder that goes by itself, and a trade opened right after another closed.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANITA = T.ANITA or "Anita Lift"
local SPOT = "Undercity"

local function autos(w, name)
	local out = {}
	for _, x in ipairs(w.whispers) do
		if x.how == "auto" and (not name or H.key(x.to) == H.key(name)) then out[#out + 1] = x end
	end
	return out
end

local function scene(on)
	local w = T.newWorld()
	local a = w:addClient(ANITA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	w:addBot("Bob Helper", { spot = SPOT })
	w:addBot("Bo Second", { spot = SPOT })
	w:group({ ANITA, "Bob Helper", "Bo Second" })
	w:advance(1)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "the driver opens")
	w:advance(2)
	for _, kind in ipairs(on or {}) do DR.SetLineOn(kind, true) end
	return w, a, DR
end

local function asks(w, a, DR, name)
	w:addBot(name, { spot = "Orgrimmar" })
	w:botWhisper(name, a, "summon pls")
	w:advance(3)
	return DR.Find(name)
end

local function lands(w, a, DR, name)
	local b = a.env.WuberDriveButton
	ok(b and H.visible(b), "the big button is shown")
	a:clickOn(b)
	w:advance(3)
	w:clickPortal("Bob Helper")
	w:clickPortal("Bo Second")
	w:advance(12)
	local c = DR.Find(name)
	eq(c and c.state, "arrived", name .. " landed")
	return c
end

test("money 265: two riders who land together both get their pay reminder, the second a moment after the first", function()
	local w, a, DR = scene({ "pay" })
	DR.SetOpt("autoTrade", false)
	local d = asks(w, a, DR, "Dan Moss")
	local e = asks(w, a, DR, "Eve Hall")
	eq(d and d.state, "joined", "Dan is in the group")
	eq(e and e.state, "joined", "Eve is in the group")
	lands(w, a, DR, "Dan Moss")
	lands(w, a, DR, "Eve Hall")
	-- both landed within the same moment of the ride: their reminders fall due in the same pass
	d.arrivedAt = e.arrivedAt
	w:advance(40)
	eq(#autos(w, "Eve Hall"), 1, "Eve's reminder went by itself")
	eq(#autos(w, "Dan Moss"), 1, "Dan's reminder went by itself")
	local all = autos(w)
	ok(#all == 2 and math.abs(all[2].at - all[1].at) >= 2, "the two whispers are at least 2 seconds apart")
	T.clean(w)
end)

-- ---------------------------------------------------------------------------------------------------------
-- A trade that closes, then a different player's trade opens at once
-- ---------------------------------------------------------------------------------------------------------

local ALICE = T.TESTCHAR

local function ridePaid(order)
	local w = T.newWorld({ tradeOrder = order })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, ALICE, { spot = "Ratchet", money = 200000 })
	local bob = T.rider(w, "Bob Passer", { spot = "Orgrimmar", money = 200000 })
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	ok(ride, "ride requested")
	w:advance(1)
	ok(d.W.AcceptRequest(ride.id, 5), "driver accepted")
	w:advance(1)
	w:invite(d, ALICE)
	w:advance(0.5)
	if not r.W.InGroup() then
		r.env.AcceptGroup()
		w:advance(1)
	end
	w:move(ALICE, "Orgrimmar")
	d.W.Drive.Do("ARRIVED", ALICE)
	w:advance(1)
	ok(w:openTrade(r, d), "Alice's trade opens")
	w:advance(0.5)
	return w, d, r, bob
end

local function backToBack(order, gap)
	local w, d, r, bob = ridePaid(order)
	local DR = d.W.Drive
	w:typeTradeMoney(r.player, 5, 0, 0)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d.player)
	-- Bob walks up and opens his own trade a moment after Alice's closed, and puts in 2g; nobody has accepted
	w:advance(gap)
	ok(w:openTrade(bob, d), "Bob's trade opens")
	w:typeTradeMoney(bob.player, 2, 0, 0)
	w:advance(1.5)
	return w, d, DR, bob
end

test("money 265: a stranger's open trade is not paid out because the last trade's line comes late (recorded order)", function()
	local w, d, DR, bob = backToBack(nil, 0.05)
	eq(DR.Stats().copper, 50000, "only Alice's 5g counted while Bob's trade is still open")
	ok(DR.trade ~= nil, "Bob's trade is still the open one")
	T.clean(w)
end)

