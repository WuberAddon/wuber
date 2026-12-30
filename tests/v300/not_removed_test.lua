-- A rider who still waits for a summon is never taken for one who walked here: not when the game shows them a moment after they
-- join (another layer), and not when the Warlock of the town they booked is quiet for a while. Before 2.9.26 their row went and
-- the big button said "Remove". Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local ANA, BEA, CAL, BOB, BEN, KEY = "Ana Smith", "Bea Jones", "Cal Brown", "Bob Helper", "Ben Walker", "ben walker"
local FILL = { "Fia Done", "Fred Done", "Fay Done", "Finn Done" }
local function key(name) return (name:lower()) end

-- Ana leads a raid at Orgrimmar with two clickers and four more; Bea (when beaSpot is given) summons at another town
local function raid(beaSpot)
	local w = H.NewWorld({})
	w.autoConvert = true
	local clicks = { { name = CAL, role = "helper", app = false }, { name = BOB, role = "helper", app = false } }
	local function driver(name, spot, mates, captain)
		local crew = { clicks[1], clicks[2] }
		for _, m in ipairs(mates) do crew[#crew + 1] = { name = m, role = "lock", app = true } end
		return w:addClient(name, { spot = spot, class = "WARLOCK", shards = 25, saved = { Wuber = { chars = { [key(name)] = {
			crew = crew, captain = captain, wizard = true, price = 20000 } } } } })
	end
	local all = { ANA, CAL, BOB }
	for _, n in ipairs({ CAL, BOB }) do w:addBot(n, { spot = "Orgrimmar", class = "MAGE" }) end
	local ana = driver(ANA, "Orgrimmar", beaSpot and { BEA } or {}, "")
	local bea = beaSpot and driver(BEA, beaSpot, { ANA }, ANA) or nil
	if bea then all[#all + 1] = BEA end
	for _, n in ipairs(FILL) do w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR" }) all[#all + 1] = n end
	w:group(all)
	w:advance(3)
	local DR = ana.W.Drive
	DR.SetOpt("maxGroup", 20)
	ok(DR.SetOpen(true), "control: open")
	w:advance(12)
	ok(DR.InRaid(), "control: a raid")
	return w, ana, DR, bea
end
-- What the game says of a new member (`fn` of `host`) is `val` for the first `secs` seconds after they join
local function late(w, c, host, fn, secs, val)
	local at, join, real = {}, w.join, host[fn]
	w.join = function(self, by, p) at[p.name] = w.time return join(self, by, p) end
	host[fn] = function(u)
		local p = c:unit(u)
		if p and at[p.name] and w.time - at[p.name] < secs then return val end
		return real(u)
	end
end
local function ask(w, c, spot, words)
	w:addBot(BEN, { spot = spot, class = "ROGUE" })
	w:botWhisper(BEN, c, words)
	w:advance(1)
	ok(w:player(BEN).group, "control: in the raid")
end
local function kept(w, DR, secs, state)
	for i = 1, secs do
		w:advance(1)
		local c = DR.customers[KEY]
		ok(c and not DR.ignored[KEY], "still on the list after " .. i .. " s")
		ok(not tostring(DR.Plan().title):find("^Remove"), "the button removes nobody: " .. tostring(DR.Plan().title))
	end
	eq(DR.customers[KEY].state, state)
end

test("not removed: a rider beside the driver whom the game shows a few seconds after they join", function()
	local w, ana, DR = raid()
	late(w, ana, ana.env, "UnitIsVisible", 5, false)
	ask(w, ana, "Orgrimmar", "summon pls")
	kept(w, DR, 40, "arrived") -- (as one who is in sight at once: "is here (no ride)")
	ok(DR.customers[KEY].walked, "no ride is counted")
	T.clean(w)
end)

test("not removed: the game knows a new rider's map a few seconds late, at a station named as its zone", function()
	-- (beside the Warlock out there: here already; at the other end of that zone: they wait for the summon)
	for state, spot in pairs({ arrived = "Barrens", joined = "Crossroads" }) do
		local w, ana, DR = raid("Barrens")
		late(w, ana, ana.env.C_Map, "GetBestMapForUnit", 5, nil)
		ask(w, ana, spot, "summon to the barrens pls")
		kept(w, DR, 40, state)
		T.clean(w)
	end
end)

test("not removed: beside the driver, booked for another Warlock's town, whose window goes quiet or is at a loading screen", function()
	for how, quiet in pairs({
		silent = function(_, bea) bea.chatLock = true end,
		gone = function(w, bea) w:closeClient(bea, true) end,
		dead = function(w) w:player(BEA).dead = true end,
		loading = function(_, bea) bea:blankMap(20) end,
	}) do
		local w, ana, DR, bea = raid("Undercity")
		ask(w, ana, "Orgrimmar", "summon to undercity pls")
		w:advance(6)
		eq(DR.customers[KEY] and DR.customers[KEY].station, "Undercity", how .. ": control: waits for the other town")
		quiet(w, bea)
		kept(w, DR, 80, "joined")
		T.clean(w)
	end
end)

test("not removed: one who really walks up in a raid still leaves the list, from another map and from the same one", function()
	local w, ana, DR = raid()
	ask(w, ana, "Ratchet", "summon to orgrimmar pls")
	w:advance(2)
	w:move(BEN, "Orgrimmar")
	w:advance(8)
	ok(not DR.customers[KEY] and DR.ignored[KEY], "from another map: gone after the hold")
	T.clean(w)
	w, ana, DR = raid()
	local real, far = ana.env.UnitIsVisible, true
	ana.env.UnitIsVisible = function(u) local p = ana:unit(u) if far and p and p.name == BEN then return false end return real(u) end
	ask(w, ana, "Orgrimmar", "summon to orgrimmar pls")
	w:advance(20)
	ok(DR.customers[KEY], "control: waits out of sight")
	far = false
	w:advance(8)
	ok(not DR.customers[KEY] and DR.ignored[KEY], "from the other end of the town: gone after the hold")
	T.clean(w)
end)

test("not removed: a waiting rider who cancels in the raid still leaves the list", function()
	local w, ana, DR = raid()
	local r = w:addClient("Rae Rider", { spot = "Ratchet", class = "MAGE", money = 9000000 })
	w:advance(20)
	ok(r.W.RequestRide(key(ANA)), "control: booked")
	for _ = 1, 20 do
		w:advance(1)
		if r.popups.PARTY_INVITE then r:asClick(function() r.env.AcceptGroup() end) break end
	end
	w:advance(3)
	eq(DR.customers["rae rider"] and DR.customers["rae rider"].state, "joined", "control: waits")
	r.W.db.autoLeave = false -- (they stay in the group after the cancel, as with a Wuber before 2.9.31; tests/v2931/cancel_test.lua has the others)
	r.W.CancelRide()
	w:advance(5)
	ok(not DR.customers["rae rider"] and DR.ignored["rae rider"], "gone, as before")
	T.clean(w)
end)

-- (3.0.0) that Warlock is gone for good: whoever stood beside the driver all the time was never seen away
test("not removed: beside the driver, and the Warlock of the town they booked leaves the group", function()
	local w, ana, DR = raid("Undercity")
	ask(w, ana, "Orgrimmar", "summon to undercity pls")
	w:advance(25)
	eq(DR.customers[KEY] and DR.customers[KEY].station, "Undercity", "control: waits for the other town")
	w:leave(BEA)
	for i = 1, 60 do
		w:advance(1)
		ok(DR.customers[KEY] and not DR.ignored[KEY], "still on the list after " .. i .. " s")
		ok(not tostring(DR.Plan().title):find("^Remove"), "the button removes nobody: " .. tostring(DR.Plan().title))
	end
	T.clean(w)
end)
