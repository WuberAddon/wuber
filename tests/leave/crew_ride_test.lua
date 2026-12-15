-- "Crew ride" (2.7.0): a crew character or the alert character may be summoned by its own driver. No fare, no trade,
-- nothing owed, no rating, and it counts for nothing (summons, titles, milestones, earnings, demand, ride history):
-- else anyone could farm driver titles with alts. A helper who is not crew and a blocked player are refused as before.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, RIDER = T.ANITA, "Whoopsy Daisy"
local KEY = "whoopsy daisy"

local function setup()
	local w = T.newWorld({ incomingSummon = true })
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	local r = T.rider(w, RIDER, { spot = "Ratchet" })
	w:addBot("Hayley Clicks", { spot = "Orgrimmar" })
	w:addBot("Farra Clicks", { spot = "Orgrimmar" })
	T.settle(w)
	r.W.VERSION, d.W.VERSION = "2.7.0", "2.7.0"
	T.goOnline(d)
	return w, d, r, d.W.Drive
end

local function book(w, d, r)
	ok(r.W.RequestRide("anita lift"), "ride requested")
	w:advance(1)
	T.take(d)
	w:advance(3)
end

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- everything a finished ride could count, on both sides
local function counts(d, r)
	local DR = d.W.Drive
	local ever, session = DR.Stats()
	local log = DR.Log()
	return {
		rides = ever.rides, copper = ever.copper, tips = ever.tips, sessionRides = session.rides, sessionCopper = session.copper,
		rank = DR.RankCount(), logRides = #log.rides, logTeam = #log.team, ratings = #log.ratings, demand = count(log.wreq),
		summonTimes = count(d.W.db.drive.summons), history = #(r.W.db.rides or {}), riderRides = r.W.Stats().rides,
		milestones = count(r.W.db.milestones),
	}
end

local function unchanged(before, after)
	for k, v in pairs(before) do eq(after[k], v, "a crew ride does not count: " .. k) end
end

local function summon(w, d, r)
	w:advance(5)
	w:summon(d, RIDER)
	w:advance(3)
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(30)
end

local function wholeRide(w, d, r, DR, why)
	local c = DR.Find(RIDER)
	ok(c and c.state ~= "lead" and c.state ~= "done", why .. ": on the riders list (" .. tostring(c and c.state) .. ")")
	ok(r.W.ride and r.W.ride.state ~= "declined", why .. ": not declined (" .. tostring(r.W.ride and r.W.ride.reason) .. ")")
	eq(c.crewRide, true, why .. ": a crew ride")
	eq(DR.Due(c), 0, why .. ": no fare")
	eq(r.W.ride.price, 0, why .. ": the rider has nothing to pay")
	eq(r.W.ride.crewRide, true, why .. ": the rider is told")
	d.W.UI.Toggle(true)
	d.W.UI.ShowDrive()
	d.world:advance(2)
	ok(#d:findText("Crew ride") > 0, why .. ": the driver's row says Crew ride (" .. table.concat(d:visibleTexts(), " | ") .. ")")
	r.W.UI.Toggle(true)
	r.world:advance(2)
	ok(#r:findText("Crew ride") > 0, why .. ": the rider's screen says Crew ride (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	summon(w, d, r)
	eq(r.W.ride.state, "done", why .. ": the ride is finished without a trade")
	ok(#r:findText("Crew ride") > 0, why .. ": the end screen says Crew ride (" .. table.concat(r:visibleTexts(), " | ") .. ")")
	eq(#r:findText("Tap a star"), 0, why .. ": no rating asked")
	eq(r.W.Rate(5), false, why .. ": no rating sent")
	w:advance(60)
	c = DR.Find(RIDER)
	eq(c and c.reminded, nil, why .. ": no pay reminder")
	eq(c and c.short, nil, why .. ": nothing short")
	eq(#DR.LeftUnpaidList(), 0, why .. ": nobody left without paying")
	DR.MarkPaid(c) -- Ctrl-click on the row: nothing to mark
	w:advance(3)
end

test("crew ride: a crew member asks through Wuber and is served: no fare, counts for nothing", function()
	local w, d, r, DR = setup()
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	local before = counts(d, r)
	book(w, d, r)
	wholeRide(w, d, r, DR, "crew")
	unchanged(before, counts(d, r))
	T.clean(w)
end)

test("crew ride: the alert character asks through Wuber and is served the same way", function()
	local w, d, r, DR = setup()
	DR.db.bell.name = RIDER
	ok(DR.IsBellKey(KEY), "the alert character")
	local before = counts(d, r)
	book(w, d, r)
	wholeRide(w, d, r, DR, "alert character")
	unchanged(before, counts(d, r))
	T.clean(w)
end)

test("crew ride: the driver adds a crew member by hand", function()
	local w, d, r, DR = setup()
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	local c = DR.Request(RIDER, "manual")
	ok(c, "listed")
	eq(c.crewRide, true)
	eq(DR.Due(c), 0)
	T.clean(w)
end)

test("crew ride: a crew member being summoned is not counted as a clicker; after arriving they are again", function()
	local w, d, r, DR = setup()
	ok(DR.AddPlainHelper("Hayley Clicks"), "crew")
	ok(DR.AddPlainHelper("Farra Clicks"), "crew")
	ok(DR.AddPlainHelper(RIDER), "crew")
	w:group({ ANITA, "Hayley Clicks", "Farra Clicks", RIDER })
	w:advance(3)
	eq(DR.CrewHere(), 4, "all four can click")
	eq(DR.Find(RIDER), nil, "a clicker is no rider")
	book(w, d, r)
	eq(DR.Find(RIDER) and DR.Find(RIDER).crewRide, true, "asking makes them the rider")
	eq(DR.CrewHere(), 3, "the one being summoned does not click their own portal")
	summon(w, d, r)
	eq(DR.CrewHere(), 4, "landed: a clicker again")
	T.clean(w)
end)

test("crew ride: another crew window is told it is a crew ride (ST flag C)", function()
	local w, d, r, DR = setup()
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	w:group({ ANITA, RIDER })
	w:advance(3)
	DR.Apply("ST", "hayley clicks", RIDER, "joined", "", 0, "", "GC", "", 0)
	local c = DR.Find(RIDER)
	ok(c, "listed")
	eq(c.crewRide, true)
	eq(DR.Due(c), 0)
	T.clean(w)
end)

test("crew ride: a blocked crew member stays blocked", function()
	local w, d, r, DR = setup()
	DR.Blacklist(RIDER, "blocked by hand")
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	book(w, d, r)
	eq(r.W.ride.reason, "blocked")
	eq(DR.Find(RIDER), nil, "not listed")
	T.clean(w)
end)

test("crew ride: a helper who is not crew is still refused, and a plain rider pays as before", function()
	local w, d, r, DR = setup()
	w:group({ ANITA, "Hayley Clicks", RIDER })
	w:advance(3)
	local row = DR.Find(RIDER)
	DR.NotRider(row)
	w:advance(1)
	book(w, d, r)
	eq(r.W.ride.reason, "helper")
	w:leave(RIDER)
	w:advance(20)
	if r.W.RideActive() then r.W.EndRide("rider") end
	book(w, d, r)
	local c = DR.Find(RIDER)
	ok(c, "a plain rider again")
	eq(c.crewRide, nil)
	ok(DR.Due(c) > 0, "pays the fare")
	T.clean(w)
end)

-- A rider app from before 2.7.0: it knows neither "crew" nor "gift" as a stage, so those messages are dropped. All it
-- can understand is a fare of 0 in the driver's answer.
-- 2.6.4 and older also read a fare of 0 as the lowest fare (clamps: the answer's 0 is rewritten so).
local function olderRider(w, r, clamps)
	r.W.VERSION = clamps and "2.6.4" or "2.6.5"
	local send = w.sendAddon
	w.sendAddon = function(world, client, prefix, text, chatType, target)
		if prefix == "WUBER" and (text:match("^S~%d+~[^~]*~crew$") or text:match("^S~%d+~[^~]*~gift$")) then return 0 end
		if clamps and prefix == "WUBER" then text = text:gsub("^(A~%d+~[^~]*~)0~", "%1" .. r.W.MIN_PRICE .. "~") end
		return send(world, client, prefix, text, chatType, target)
	end
end

test("crew ride: a rider app from before 2.7.0 is quoted no fare and the ride finishes", function()
	local w, d, r, DR = setup()
	olderRider(w, r)
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	book(w, d, r)
	eq(r.W.ride.price, 0, "nothing to pay")
	eq(r.W.ride.crewRide, nil, "the old app never heard of a crew ride")
	summon(w, d, r)
	eq(r.W.ride.state, "done", "finished without a trade")
	eq(r.W.ride.price, 0, "still nothing to pay")
	T.clean(w)
end)

test("crew ride: a 2.6.4 or older rider app cannot be quoted 0, but its ride still ends when they land", function()
	local w, d, r, DR = setup()
	olderRider(w, r, true)
	r.W.db.autoLeave = false
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	book(w, d, r)
	eq(r.W.ride.price, r.W.MIN_PRICE, "what that app makes of a free ride")
	summon(w, d, r)
	eq(r.W.ride.state, "done", "not left waiting to pay")
	eq(DR.Due(DR.Find(RIDER)), 0, "the driver asks for nothing")
	T.clean(w)
end)

-- the alert character need not be crew, so only the row's own mark says it stays in the group
for _, who in ipairs({ "a crew member", "the alert character" }) do
	test("crew ride: " .. who .. " is never removed from the group after landing", function()
		local w, d, r, DR = setup()
		if who == "a crew member" then
			ok(DR.AddPlainHelper(RIDER), "added to the crew")
		else
			DR.db.bell.name = RIDER
			ok(not DR.IsCrewKey(KEY), "not crew")
		end
		DR.opts().kickNow = true
		book(w, d, r)
		summon(w, d, r)
		local c = DR.Find(RIDER)
		eq(c and c.state, "arrived", "landed")
		ok(DR.units[KEY] ~= nil and DR.IsLeader(), "in the driver's group, which the driver leads")
		eq(#DR.FinishedInGroup(), 0, "not someone to remove for room")
		eq(DR.LastRideOwed(), 0, "Last ride does not wait to remove them")
		local seen = {}
		local function uninvites(v)
			if type(v) == "string" then return v:find("/uninvite", 1, true) ~= nil end
			if type(v) ~= "table" or seen[v] then return false end
			seen[v] = true
			for _, x in pairs(v) do if uninvites(x) then return true end end
			return false
		end
		eq(uninvites(DR.Plan()), false, "the big button does not remove them")
		T.clean(w)
	end)
end

test("crew ride: the Done screen offers no Leave group, also where Wuber may not leave by itself", function()
	local w, d, r, DR = setup()
	ok(DR.AddPlainHelper(RIDER), "added to the crew")
	book(w, d, r)
	summon(w, d, r)
	eq(r.W.ride.state, "done")
	r.W.db.blockedBuild = { [r.W.Build()] = { leave = true } }
	r.W.UI.Show("done")
	w:advance(1)
	eq(#r:findText("Leave group"), 0, "crew stay in the group")
	T.clean(w)
end)
