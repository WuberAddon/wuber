-- Driver walkthrough proof tests (all fixed and passing).
local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("driver walkthrough: /reload mid-summon clears stale summoning lock on big button",
	function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local c1 = w:addBot("ClickA", { spot = "Ratchet", class = "WARRIOR" })
	local c2 = w:addBot("ClickB", { spot = "Ratchet", class = "MAGE" })
	local r1 = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(d)
	T.settle(w, 2)
	T.requestVia(r1, d.player.name)
	w:advance(0.5)
	w:group({ d.player.name, c1.name, c2.name, r1.player.name })
	w:advance(0.5)

	local DR = d.W.Drive
	DR.SyncRoster()
	local cust
	for _, v in pairs(DR.customers) do
		if v.state ~= "lead" and v.state ~= "clicker" then cust = v break end
	end
	ok(cust ~= nil, "rider in DR.customers")
	DR.SetState(cust, "summoning")
	cust.caster = d.W.myKey
	cust.castAt = d.env.GetTime()
	ok(DR.RitualBusy() ~= nil, "RitualBusy active before reload")

	-- Reload driver client
	d = w:reload(d)
	w:advance(10)

	local DR2 = d.W.Drive
	local busy = DR2.RitualBusy()
	eq(busy, nil, "RitualBusy should be nil after /reload mid-summon")
end)

test("driver walkthrough: /reload preserves another crew Warlock's active summoning state",
	function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local crew = T.driver(w, T.BOB, { spot = "Ratchet", price = 5000 })
	local c2 = w:addBot("ClickB", { spot = "Ratchet", class = "MAGE" })
	local r1 = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	T.goOnline(d)
	T.settle(w, 2)
	T.requestVia(r1, d.player.name)
	w:advance(0.5)
	w:group({ d.player.name, crew.player.name, c2.name, r1.player.name })
	w:advance(0.5)

	local DR = d.W.Drive
	DR.SyncRoster()
	local cust
	for _, v in pairs(DR.customers) do
		if v.state ~= "lead" and v.state ~= "clicker" and v.key ~= crew.W.myKey then cust = v break end
	end
	ok(cust ~= nil, "rider in DR.customers")
	DR.SetState(cust, "summoning")
	cust.caster = crew.W.myKey
	cust.castAt = d.env.GetTime()

	d = w:reload(d)
	w:advance(2)

	local DR2 = d.W.Drive
	local busy = DR2.RitualBusy()
	ok(busy ~= nil, "crew Warlock summoning lock should be preserved across /reload")
end)

test("driver walkthrough: ERR_GROUP_FULL reverts invited rider to queued instead of 90s timeout",
	function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local r = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	r.W.db.autoAccept = false
	d.W.Drive.opts().autoInvite = false
	T.goOnline(d)
	T.settle(w, 2)

	T.requestVia(r, d.player.name)
	w:advance(0.5)
	local DR = d.W.Drive
	local cust
	for _, v in pairs(DR.customers) do
		if v.state == "queued" then cust = v break end
	end
	ok(cust ~= nil, "queued rider added")
	d.W.Drive.opts().autoInvite = true
	DR.PumpInvites()
	eq(cust.state, "invited", "rider moved to invited by PumpInvites")

	-- Game rejects invite because group is full
	d:fire("CHAT_MSG_SYSTEM", d.env.ERR_GROUP_FULL or "Your group is already full.")
	w:advance(0.2)

	eq(cust.state, "queued", "rider should revert to queued on ERR_GROUP_FULL")
	eq(DR.Count("invited"), 0, "invited count should be 0 after ERR_GROUP_FULL")
end)

test("driver walkthrough: ERR_GROUP_FULL only reverts recently invited rider, keeping older invited rider",
	function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	local r1 = T.rider(w, T.ANA, { spot = "Orgrimmar" })
	local r2 = T.rider(w, T.BEA, { spot = "Orgrimmar" })
	r1.W.db.autoAccept = false
	r2.W.db.autoAccept = false
	d.W.Drive.opts().autoInvite = false
	T.goOnline(d)
	T.settle(w, 2)

	T.requestVia(r1, d.player.name)
	w:advance(0.5)
	d.W.Drive.opts().autoInvite = true
	d.W.Drive.PumpInvites()
	w:advance(20) -- r1 was invited 20s ago

	d.W.Drive.opts().autoInvite = false
	T.requestVia(r2, d.player.name)
	w:advance(0.5)
	d.W.Drive.opts().autoInvite = true
	d.W.Drive.PumpInvites()

	local DR = d.W.Drive
	local c1 = DR.customers[r1.W.myKey]
	local c2 = DR.customers[r2.W.myKey]
	ok(c1 and c2, "both customers exist")
	eq(c1.state, "invited", "r1 is invited")
	eq(c2.state, "invited", "r2 is invited")

	d:fire("CHAT_MSG_SYSTEM", d.env.ERR_GROUP_FULL or "Your group is already full.")
	w:advance(0.2)

	eq(c1.state, "invited", "older invited rider r1 should remain invited")
	eq(c2.state, "queued", "just-invited rider r2 should revert to queued")
end)
