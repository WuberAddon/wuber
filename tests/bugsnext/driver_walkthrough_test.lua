-- Driver walkthrough proof tests (expected failures on origin/main; un-pend as each issue is fixed).
local T = ...
local pending, ok, eq = T.pending, T.ok, T.eq

pending("driver walkthrough: Simple-mode Warlock with no crew reaches console after finishing wizard",
	"#1031: Simple-mode Warlock with no crew returns to Welcome after finishing wizard",
	function()
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", price = 5000 })
	d.W.db.advanced = false
	local ch = d.W.Char()
	ch.wizard = false
	ch.welcomed = false
	ch.drive = false
	d.W.UI.Toggle(true)
	w:advance(2.5)
	d:clickText(d.W.L and d.W.L["Drive"] or "Drive")
	w:advance(0.5)

	-- Finish wizard with no crew
	ch.wizard = true
	d.W.Driver.ShowScreen("console")
	d.W.Driver.Refresh(true)
	w:advance(0.2)

	eq(d.W.Driver.Mode(), "console", "Mode() should return console after wizard is completed")
end)

pending("driver walkthrough: /reload mid-summon clears stale summoning lock on big button",
	"#1032: /reload mid-summon leaves RitualBusy locked for 330s",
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

pending("driver walkthrough: ERR_GROUP_FULL reverts invited rider to queued instead of 90s timeout",
	"#1033: ERR_GROUP_FULL leaves rider stuck in invited until 90s timeout",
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
