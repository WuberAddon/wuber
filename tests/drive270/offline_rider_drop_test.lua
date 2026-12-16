-- Item 2: Rider logs out after requesting — driver must not keep holding them, with 60s offline grace.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local ANA, BEA = "Ana Smith", "Bea Jones"
local BEA_KEY = "bea jones"

local function setupDriver(autoInvite)
	local w = T.newWorld()
	local a = w:addClient(ANA, { spot = "Undercity", class = "WARLOCK", allowMissing = true })
	w:addBot("Click One", { spot = "Undercity" })
	w:addBot("Click Two", { spot = "Undercity" })
	local b = w:addClient(BEA, { spot = "Orgrimmar", class = "WARRIOR" })
	w:advance(15)
	a.W.Drive.SetOpt("autoInvite", autoInvite and true or false)
	a.W.Drive.SetOpt("autoTrade", false)
	a.W.Drive.SetOpen(true)
	w:advance(5)
	return w, a, b, a.W.Drive
end

local function hasIncoming(a, key)
	for _, r in ipairs(a.W.incoming or {}) do
		if r.buyerKey == key then return true end
	end
	return false
end

test("offline rider: queued rider who logs out is kept under 60s and dropped after 60s grace", function()
	local w, a, b, DR = setupDriver(false)
	local ride = b.W.RequestRide("ana smith")
	ok(ride, "rider requested ride")
	w:advance(1)
	ok(DR.customers[BEA_KEY], "rider is in DR.customers")
	eq(DR.customers[BEA_KEY].state, "queued", "rider is queued")
	ok(hasIncoming(a, BEA_KEY), "rider request is in W.incoming")

	w:logout(b)
	-- A whisper to the offline queued rider bounces ERR_CHAT_PLAYER_NOT_FOUND_S
	a.W.SendTo(BEA, "P", ride.id, 1, 60)
	w:advance(1)

	w:advance(30)
	ok(DR.customers[BEA_KEY] ~= nil, "queued rider kept during <60s grace")
	ok(hasIncoming(a, BEA_KEY), "W.incoming kept during <60s grace")

	w:advance(35)
	eq(DR.customers[BEA_KEY], nil, "queued rider dropped after 60s offline grace")
	eq(hasIncoming(a, BEA_KEY), false, "W.incoming cleared after 60s offline grace")
	eq(DR.Busy(), false, "DR.Busy() is freed")
	T.clean(w)
end)

test("offline rider: in-group rider who logs out is kept under 60s and dropped after 60s grace", function()
	local w, a, b, DR = setupDriver(true)
	local ride = b.W.RequestRide("ana smith")
	ok(ride, "rider requested ride")
	w:advance(1)
	-- Rider accepts invite / joins group
	b.env.AcceptGroup()
	w:advance(1)
	local c = DR.customers[BEA_KEY]
	ok(c ~= nil, "rider is in DR.customers")
	ok(c.state == "joined" or c.state == "summoning", "rider is in group (" .. tostring(c.state) .. ")")
	eq(DR.Busy(), true, "driver is busy with rider")
	ok(hasIncoming(a, BEA_KEY), "rider request is in W.incoming")

	w:logout(b)
	w:advance(30)
	ok(DR.customers[BEA_KEY] ~= nil, "in-group rider kept during <60s grace")
	eq(DR.Busy(), true, "driver still busy during <60s grace")

	w:advance(35)
	eq(DR.customers[BEA_KEY], nil, "in-group rider dropped after 60s offline grace")
	eq(hasIncoming(a, BEA_KEY), false, "W.incoming cleared after 60s offline grace")
	eq(DR.Busy(), false, "DR.Busy() is freed after 60s offline grace")

	-- A subsequent GROUP_ROSTER_UPDATE while rider is still offline in party must not re-add them
	a:fire("GROUP_ROSTER_UPDATE")
	w:advance(1)
	eq(DR.customers[BEA_KEY], nil, "offline party member is not re-added on roster update")
	eq(DR.Busy(), false, "DR.Busy() stays false")
	T.clean(w)
end)

test("offline rider: in-group rider who /reloads within 60s is kept", function()
	local w, a, b, DR = setupDriver(true)
	local ride = b.W.RequestRide("ana smith")
	ok(ride, "rider requested ride")
	w:advance(1)
	b.env.AcceptGroup()
	w:advance(1)
	ok(DR.customers[BEA_KEY] ~= nil, "rider is in group")

	local saved = w:logout(b)
	w:advance(30)
	ok(DR.customers[BEA_KEY] ~= nil, "rider kept at 30s")

	-- Rider comes back online before 60s
	w:addClient(BEA, { spot = "Orgrimmar", class = "WARRIOR", saved = saved })
	a:fire("GROUP_ROSTER_UPDATE")
	w:advance(40)
	ok(DR.customers[BEA_KEY] ~= nil, "rider still kept after returning within 60s")
	eq(DR.Busy(), true, "driver still busy with returned rider")
	T.clean(w)
end)
