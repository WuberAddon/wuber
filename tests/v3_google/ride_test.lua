-- 3.0.0: the ride against the game's own words. A request that got lost is said again once the driver's invite was quicker; a summon taken in
-- the game's own box counts as one taken with Wuber's button; a crew's invite never takes a
-- member out of the ride they wait for; a name the game cannot read for a moment costs no raider their place; the lead goes to somebody
-- who is there. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local key = P.key

local function start(o)
	local w = T.newWorld()
	local d, r = P.driver(w, nil, o), P.rider(w)
	T.settle(w)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	return w, d, r, d.W.Drive
end
-- how many messages of a kind went from one to the other
local function sent(w, kind, from, to)
	local n = 0
	for _, e in ipairs(w.addonLog) do
		if e.from == from and (not to or e.target == to) and e.text:match("^[^~]*") == kind then n = n + 1 end
	end
	return n
end

-- the rider's hidden request is lost, the whisper of the same click is not: the driver invites at once
local function lostRequest()
	local w, d, r, DR = start()
	w.drop = { R = 1 }
	P.request(w, r, P.DRIVER)
	if not DR.customers[key(P.RIDER)] then w:botWhisper(P.RIDER, d, "WTB summon to " .. P.SPOT .. " (Wuber)") end
	P.reach(w, r, "ingroup")
	eq(P.rowState(d, P.RIDER), "joined", "control: on the driver's list, by the whisper")
	eq(P.row(d, P.RIDER).wuberRide, nil, "control: the request itself never came")
	return w, d, r, DR
end

test("v3 google ride: a lost request is said once more, also when the driver's invite came first: the driver knows the ride, and Skip tells the rider", function()
	local w, d, r, DR = lostRequest()
	w:advance(12)
	eq(P.row(d, P.RIDER).wuberRide, r.W.ride.id, "the driver has the ride now")
	eq(r.W.ride.state, "ingroup")
	eq(r.W.ride.price, P.row(d, P.RIDER).price, "one fare on both sides")
	w:advance(60)
	eq(sent(w, "R", P.RIDER), 2, "once more, not again and again")
	DR.Do("DROP", P.RIDER) -- (Skip)
	w:advance(3)
	eq(r.W.RideActive(), false, "the rider does not wait for a driver who has let them go")
	T.clean(w)
end)

test("v3 google ride: a request that arrived is not said again in the group; nor one by a chat line only", function()
	local w, d, r = start()
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	w:advance(40)
	eq(sent(w, "R", P.RIDER), 1, "the driver has answered")
	T.clean(w)
	w, d, r = lostRequest()
	r.W.ride.noAddon = true
	w:advance(20)
	eq(sent(w, "R", P.RIDER), 1, "an account that sends no such messages")
	T.clean(w)
end)

local function toBox()
	local w, d, r, DR = start()
	P.request(w, r, P.DRIVER)
	P.reach(w, r, "ingroup")
	P.cast(w, d, P.RIDER)
	P.portal(w, P.CLICK1, P.CLICK2)
	P.reach(w, r, "portal")
	w:advance(1)
	ok(r.player.pendingSummon, "control: the box is up")
	return w, d, r, DR
end

test("v3 google ride: Accept in the game's own summon box: the driver hears it, as from Wuber's button, once", function()
	local w, d, r = toBox()
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(0.5)
	eq(r.W.ride.summonAccepted, true)
	eq(P.row(d, P.RIDER).summonAccepted, true, "the driver knows")
	r.env.C_SummonInfo.ConfirmSummon()
	P.reach(w, r, "arrived")
	eq(sent(w, "Y", P.RIDER), 1)
	T.clean(w)
	w, d, r = toBox()
	eq(r.W.AcceptSummon(), true)
	w:advance(1)
	eq(sent(w, "Y", P.RIDER), 1, "Wuber's button: once too")
	T.clean(w)
end)

test("v3 google ride: a summon the game does not let the player take now is not said to be taken, by the button or by another addon", function()
	local w, d, r = toBox()
	local go = false
	r.env.PlayerCanTeleport = function() return go end
	local SI, summon = r.env.C_SummonInfo, r.player.pendingSummon
	local left = SI.GetSummonConfirmTimeLeft
	SI.GetSummonConfirmTimeLeft = function() return 90 end
	r.player.pendingSummon = nil -- (the game does nothing with the call; its box stays)
	local took, line = r.W.AcceptSummon()
	eq(took, false)
	eq(line, r.W.L["Click Accept on the game's summon box."])
	r.env.C_SummonInfo.ConfirmSummon()
	w:advance(1)
	eq(r.W.ride.summonAccepted, nil)
	eq(sent(w, "Y", P.RIDER), 0)
	r.player.pendingSummon, go, SI.GetSummonConfirmTimeLeft = summon, true, left
	eq(r.W.AcceptSummon(), true, "down again: it can be taken")
	w:advance(1)
	eq(sent(w, "Y", P.RIDER), 1)
	T.clean(w)
end)

-- a crew Warlock (their captain is the driver) waits for a ride with somebody else
local function member()
	local w = T.newWorld()
	local cap = w:addClient(T.BOB, { spot = "Booty Bay", class = "WARLOCK", shards = 9, saved = P.crewSaved(T.BOB, { T.BOB, P.RIDER }, {}) })
	local r = w:addClient(P.RIDER, { spot = "Orgrimmar", class = "WARLOCK", shards = 9, money = 500000, saved = P.crewSaved(P.RIDER, { T.BOB, P.RIDER }, {}) })
	T.settle(w)
	r.W.Drive.opts().autoAccept = true
	eq(r.W.Drive.SteerKey(key(T.BOB)), true, "control: the captain's invite is accepted by itself")
	return w, cap, r
end

test("v3 google ride: a captain's invite does not take a crew member out of the ride they wait for; without one it is accepted as before", function()
	local w, cap, r = member()
	r.W.ride = { id = "abc123", driver = P.DRIVER, addr = P.DRIVER, driverKey = key(P.DRIVER), state = "accepted", dest = "Ratchet", from = "Orgrimmar",
		price = 10000, at = r.env.GetTime(), changed = r.env.GetTime() }
	r.player.pendingInvite = cap.player
	w:showInvite(r.player)
	w:advance(1)
	eq(r.acceptedGroup, nil, "the invite waits for a click")
	ok(r.popups.PARTY_INVITE, "in the game's box")
	r.W.ride = nil
	w:withdrawInvite(cap.player, r.player)
	r.player.pendingInvite = cap.player
	w:showInvite(r.player)
	w:advance(1)
	eq(r.acceptedGroup, 1, "no ride: at once")
	T.clean(w)
end)

test("v3 google ride: the box of another player's invite stays open when it comes just after a captain's", function()
	local w, cap, r = member()
	r.player.pendingInvite = cap.player
	w:showInvite(r.player)
	eq(r.acceptedGroup, 1, "control: accepted")
	r.player.joining = nil -- (the captain's group is full meanwhile, say)
	w:advance(0.05)
	r.player.pendingInvite = w:addBot("Zed Rook", { spot = "Orgrimmar" })
	w:showInvite(r.player)
	w:advance(1)
	ok(r.popups.PARTY_INVITE, "still there to answer")
	T.clean(w)
end)

test("v3 google ride: raid summons: a name the game cannot read for a moment costs nobody their place or their Warlock; one who left goes", function()
	local w = H.NewWorld({})
	local SPOT, RAIDER, OTHER, LOCK = "Blackrock Mountain", "Raider Ra", "Raider Rb", T.CAL
	local d = w:addClient(P.DRIVER, { spot = SPOT, class = "WARLOCK", shards = 9, saved = P.crewSaved(P.DRIVER, { P.DRIVER, LOCK }, {}) })
	w:addClient(LOCK, { spot = SPOT, class = "WARLOCK", shards = 9, saved = P.crewSaved(LOCK, { P.DRIVER, LOCK }, {}) })
	local names = { P.DRIVER, LOCK, RAIDER, OTHER }
	for i = 3, 7 do
		names[i] = names[i] or "Raider R" .. string.char(96 + i)
		w:addBot(names[i], { spot = "Orgrimmar", class = "WARRIOR" })
	end
	w:group(names)
	T.settle(w)
	local DR = d.W.Drive
	ok(DR.SetMode("raid"))
	ok(DR.SetOpen(true))
	w:advance(5)
	ok(DR.RaidAdd(RAIDER)) ok(DR.RaidAdd(OTHER))
	DR.RaidApply("CAST", key(LOCK), false, RAIDER, nil, nil, d.env.GetTime())
	w:advance(1)
	eq(DR.raidRows[key(RAIDER)].claimedBy, key(LOCK), "control: the other Warlock has them")
	local real, dark = d.env.UnitName, { [DR.units[key(LOCK)]] = true, [DR.units[key(OTHER)]] = true }
	d.env.UnitName = function(u) if dark[u] then return "Unknown" end return real(u) end
	d:fire("GROUP_ROSTER_UPDATE")
	w:advance(4)
	ok(DR.raidRows[key(OTHER)], "on the list still")
	eq(DR.raidRows[key(RAIDER)].claimedBy, key(LOCK), "and still that Warlock's")
	dark = {}
	w:advance(5)
	ok(DR.units[key(OTHER)] and DR.raidRows[key(OTHER)], "the names are back")
	w:leave(OTHER)
	w:advance(3)
	eq(DR.raidRows[key(OTHER)], nil, "who has left is off the list")
	T.clean(w)
end)

test("v3 google ride: a clicker who got the lead hands it to a Warlock who is online, never to the captain who lost the connection", function()
	local w = T.newWorld()
	local cs = P.crew(w, { P.DRIVER, T.BOB }, { T.BEA })
	local DR = cs[3].W.Drive
	cs[1].player.group.leader = T.BEA
	w:rosterChanged(cs[1].player.group)
	w:advance(0.1)
	DR.handLeadAt = 1e9 -- (the script asks, nothing is handed over)
	eq(select(2, DR.LeadTarget()), P.DRIVER, "control: the captain first")
	cs[1].player.online = false
	eq(select(2, DR.LeadTarget()), T.BOB)
	cs[2].player.online = false
	eq(DR.LeadTarget(), nil, "nobody to hand it to")
	T.clean(w)
end)
