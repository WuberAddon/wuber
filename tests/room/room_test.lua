-- Proof tests for 2.6.2 step 03a: Room in the group (finished riders stay until their seat is needed).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA = "Ana Smith"
local SPOT = "Undercity"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function makeDriver(opts)
	opts = opts or {}
	local w = H.NewWorld({ restricted = true })
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = opts.saved })
	w:advance(15)
	local DR = a.W.Drive
	DR.opts().kickNow = false -- (3.0.0) the choice "When full", which this file is about; the default is "At once": tests/v3_remove_now
	if opts.maxGroup then DR.opts().maxGroup = opts.maxGroup end
	ok(DR.SetOpen(true), "driver opened")
	w:advance(3)
	return w, a, DR
end

local function addGroupBots(w, a, names, opts)
	opts = opts or {}
	local groupNames = { ANA }
	for _, n in ipairs(names) do
		w:addBot(n, { spot = SPOT })
		groupNames[#groupNames + 1] = n
	end
	w:group(groupNames)
	w:advance(1)
	if opts.raid then
		a.player.inRaid = true
		for _, n in ipairs(names) do
			local b = w:player(n)
			if b then b.inRaid = true end
		end
		w:advance(1)
	end
	return groupNames
end

local function addRider(DR, name, state, extra)
	local k = key(name)
	local now = DR.customers and DR.W and DR.W.Now() or 100
	local c = {
		key = k, name = name, state = state, order = extra and extra.order or 1,
		at = now, price = 5000, paid = (state == "done" or state == "paid") and 5000 or 0,
		paidAt = extra and extra.paidAt, doneAt = extra and extra.doneAt,
		thanked = extra and extra.thanked, kicks = extra and extra.kicks,
		kickedAt = extra and extra.kickedAt, station = SPOT,
	}
	DR.customers[k] = c
	return c
end

test("room: finished rider with a free seat stays in the group (no /uninvite)", function()
	local w, a, DR = makeDriver()
	addGroupBots(w, a, { "Bob Two" })
	addRider(DR, "Bob Two", "done", { paidAt = a.W.Now() - 10, doneAt = a.W.Now() - 5, thanked = true })
	local plan = DR.Plan()
	ok(not (plan.macrotext or ""):find("/uninvite", 1, true), "no /uninvite when a free seat exists: " .. tostring(plan.macrotext))
	T.clean(w)
end)

test("room: full group of finished riders accepts a new request, removes ONE on click before invite, no raid prompt", function()
	local w, a, DR = makeDriver()
	local riders = { "Bob Two", "Cal Three", "Dan Four", "Eve Five" }
	addGroupBots(w, a, riders)
	local t0 = a.W.Now()
	for i, n in ipairs(riders) do
		local isLast = (i == 1)
		-- oldest finished first: Bob Two finished earliest, not yet thanked to verify thanks goes first
		addRider(DR, n, isLast and "paid" or "done", {
			order = i, paidAt = t0 - 100 + i * 10, doneAt = isLast and nil or (t0 - 100 + i * 10),
			thanked = not isLast,
		})
	end
	-- AutoReply still accepts a new rider even though 5 players are in the party
	w:addBot("Fay Six", { spot = "Ratchet", acceptsInvites = true })
	local can, why = DR.CanReply("Fay Six-TestRealm")
	ok(can, "CanReply accepts new rider when finished riders can be freed: " .. tostring(why))
	-- Beacon advertises 4 free seats (all 4 finished riders can be freed) and is open
	local beacon = DR.NetBeacon()
	ok(beacon and beacon.state == "open", "beacon is open")
	eq(beacon.seats, 4, "beacon seats counts freeable finished riders")

	-- Queue Fay Six; inviteRoom must NOT invite into full group or set inviteHold or show raid prompt
	local fay = DR.Request("Fay Six", "whisper", "summon")
	eq(fay.state, "queued", "Fay Six is queued")
	local raidAsked = false
	local origAlert = DR.Alert
	DR.Alert = function(msg, kind)
		if tostring(msg):find("raid", 1, true) then raidAsked = true end
		return origAlert(msg, kind)
	end
	local origInvite = a.env.C_PartyInfo.InviteUnit
	local invitedBefore = false
	a.env.C_PartyInfo.InviteUnit = function(...) invitedBefore = true return origInvite(...) end
	DR.PumpInvites()
	eq(invitedBefore, false, "no InviteUnit before removal")
	eq(DR.inviteHold, nil, "no inviteHold set")
	eq(raidAsked, false, "no raid convert prompt")
	eq(fay.state, "queued", "Fay Six still queued")

	-- Big button offers thanks (since Bob Two is paid & not thanked) + Make room: Bob
	local plan = DR.Plan()
	ok((plan.macrotext or ""):find("/uninvite Bob Two", 1, true), "removes oldest finished rider Bob Two: " .. tostring(plan.macrotext))
	ok(not (plan.macrotext or ""):find("/uninvite Cal Three", 1, true), "removes only ONE finished rider")
	ok((plan.title or ""):find("Make room: Bob", 1, true), "button title says Make room: Bob: " .. tostring(plan.title))

	-- Click the real named secure button WuberDriveButton through the topmost-frame click helper
	local btn = a.env.WuberDriveButton
	ok(btn and H.visible(btn), "WuberDriveButton visible")
	DR.Button.Refresh() -- (its words first: a click does only what they say)
	a:clickOn(btn)
	w:advance(2)
	-- After Bob Two leaves and timer pumps, Fay Six is invited without raid prompt
	a.env.C_PartyInfo.InviteUnit = origInvite
	DR.PumpInvites()
	eq(raidAsked, false, "still no raid convert prompt after removal")
	T.clean(w)
end)

test("room: never removes unpaid, summoning, or crew; combat empties button", function()
	local w, a, DR = makeDriver({
		saved = { Wuber = { chars = { ["ana smith"] = { crew = { { name = "Bob Two", role = "lock", app = true } }, wizard = true } } } }
	})
	addGroupBots(w, a, { "Bob Two", "Cal Three", "Dan Four", "Eve Five" })
	local t0 = a.W.Now()
	addRider(DR, "Bob Two", "done", { order = 1, paidAt = t0 - 50, doneAt = t0 - 50, thanked = true }) -- crew!
	addRider(DR, "Cal Three", "arrived", { order = 2 }) -- unpaid!
	addRider(DR, "Dan Four", "summoning", { order = 3 }) -- being summoned!
	addRider(DR, "Eve Five", "waiting", { order = 4 }) -- summon sent!
	DR.Request("Fay Six", "whisper", "summon")
	local plan = DR.Plan()
	ok(not (plan.macrotext or ""):find("/uninvite", 1, true), "never removes crew, unpaid, or summoning: " .. tostring(plan.macrotext))
	eq(DR.FreeSeats(), 0, "no freeable seats when only crew/unpaid/summoning are in group")

	-- Now make Eve Five finished, and enter combat: button empties
	addRider(DR, "Eve Five", "done", { order = 4, paidAt = t0 - 10, doneAt = t0 - 10, thanked = true })
	w:enterCombat(a)
	w:advance(0.5)
	local btn = a.env.WuberDriveButton
	local mt = btn:GetAttribute("macrotext")
	ok(mt == nil or mt == "", "combat empties the secure button: " .. tostring(mt))
	eq(btn.title:GetText(), "Paused during combat", "button title says Paused during combat")
	T.clean(w)
end)

test("room: kickAfter off or non-leader advertises 0 seats and refuses new request", function()
	local w, a, DR = makeDriver()
	local riders = { "Bob Two", "Cal Three", "Dan Four", "Eve Five" }
	addGroupBots(w, a, riders)
	local t0 = a.W.Now()
	for i, n in ipairs(riders) do
		addRider(DR, n, "done", { order = i, paidAt = t0 - 20, doneAt = t0 - 20, thanked = true })
	end
	DR.opts().kickAfter = false
	eq(DR.FreeSeats(), 0, "kickAfter off: 0 free seats")
	local b = DR.NetBeacon()
	eq(b.seats, 0, "kickAfter off: beacon seats is 0")
	local can, why = DR.CanReply("Fay Six-TestRealm")
	eq(can, false, "kickAfter off: CanReply refuses")
	eq(why, "group is full", "kickAfter off: reason is group is full")

	-- Re-enable kickAfter, but make another player leader
	DR.opts().kickAfter = true
	a.player.group.leader = "Bob Two"
	eq(DR.IsLeader(), false, "not leader")
	eq(DR.FreeSeats(), 0, "non-leader: 0 free seats")
	local b2 = DR.NetBeacon()
	eq(b2.seats, 0, "non-leader: beacon seats is 0")
	local can2, why2 = DR.CanReply("Fay Six-TestRealm")
	eq(can2, false, "non-leader: CanReply refuses")
	T.clean(w)
end)

test("room: converted raid in sell mode uses DR.MaxGroup for removal and beacon seats", function()
	local w, a, DR = makeDriver({ maxGroup = 10 })
	local names = {}
	for i = 1, 9 do names[i] = "Rider" .. i .. " Test" end
	addGroupBots(w, a, names, { raid = true })
	local t0 = a.W.Now()
	for i, n in ipairs(names) do
		addRider(DR, n, "done", { order = i, paidAt = t0 - 100 + i, doneAt = t0 - 100 + i, thanked = true })
	end
	eq(DR.GroupSize(), 10, "raid size is 10")
	eq(DR.MaxGroup(), 10, "MaxGroup is 10")
	local b = DR.NetBeacon()
	eq(b.seats, 9, "raid beacon seats counts 9 freeable finished riders")
	DR.Request("Zed Ten", "whisper", "summon")
	local plan = DR.Plan()
	ok((plan.macrotext or ""):find("/uninvite Rider1 Test", 1, true), "raid sell mode removes oldest finished rider: " .. tostring(plan.macrotext))
	ok((plan.title or ""):find("Make room: Rider1", 1, true), "raid sell mode says Make room: " .. tostring(plan.title))
	T.clean(w)
end)

test("room: finished rider whispering 'summon ty' within 5 min of paying is not read as a new request", function()
	local w, a, DR = makeDriver()
	addGroupBots(w, a, { "Bob Two" })
	addRider(DR, "Bob Two", "done", { paidAt = a.W.Now() - 30, doneAt = a.W.Now() - 25, thanked = true })
	w:botWhisper("Bob Two", a, "summon ty")
	w:advance(0.5)
	eq(DR.customers[key("Bob Two")].state, "done", "still done, not re-queued")
	eq(DR.Count("queued"), 0, "no new queued request")
	eq(DR.Count("lead"), 0, "no new lead")
	T.clean(w)
end)

test("room: paid rider without paidAt (e.g. synced via ST after reload) is freeable when full and waiting", function()
	local w, a, DR = makeDriver()
	local riders = { "Bob Two", "Cal Three", "Dan Four", "Eve Five" }
	addGroupBots(w, a, riders)
	for i, n in ipairs(riders) do
		-- paid state without paidAt, as applied by ST sync after a leader reload
		addRider(DR, n, "paid", { order = i })
	end
	w:addBot("Fay Six", { spot = SPOT, acceptsInvites = true })
	eq(DR.FreeSeats(), 4, "paid riders without paidAt count as freeable seats")
	DR.Request("Fay Six", "whisper", "summon")
	local plan = DR.Plan()
	ok((plan.macrotext or ""):find("/uninvite ", 1, true), "removes a paid rider without paidAt when full and waiting: " .. tostring(plan.macrotext))
	T.clean(w)
end)
