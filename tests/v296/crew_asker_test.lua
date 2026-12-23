-- 2.9.6: a rider who whispers the crew's second Warlock. The leader's window invites them by itself, by its own switch and limits,
-- also when that window is not marked "My own window", while it stands in the group. (2.9.8) So it does for a crew window of any class
-- and for public chat (tests/v2961/clicker_asks_test.lua). Over DR.CREW_ASKS riders a minute they are listed for one click.
-- Then: when a turned-away invite may not go out again (tests/v296/whose_invite_test.lua and other_group_test.lua have when it does).
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 crew asker"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller", "Eve Moss"
local FAY, BOB = "Fay Reed", "Bob Friend"
local SPOT, PRICE = "Undercity", 50000
local ASK = "summon to undercity pls"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana drives and leads; Bea (o.class: a Warlock) is in her crew, or o.two: the captain of her own; Cal, a Mage, clicks. Nothing is marked.
local function crew(o)
	o = o or {}
	local class = { [ANA] = "WARLOCK", [BEA] = o.class or "WARLOCK", [CAL] = "MAGE" }
	local w, c = H.NewWorld({}), {}
	for _, me in ipairs({ ANA, BEA, CAL }) do
		local list = {}
		for _, n in ipairs({ ANA, BEA, CAL }) do
			if n ~= me then list[#list + 1] = { name = n, role = class[n] == "WARLOCK" and "lock" or "helper", app = true } end
		end
		c[me] = w:addClient(me, { spot = SPOT, class = class[me], shards = 10, saved = { Wuber = { chars = { [key(me)] = {
			crew = list, captain = (me == ANA or o.two and me == BEA) and "" or ANA, wizard = true, price = me == BEA and o.beaPrice or PRICE } } } } })
	end
	for i = 0, 5 do w:addBot("Dan" .. string.char(97 + i) .. " Miller", { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false }) end
	w:addBot(DAN, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = o.joins == true })
	w:addBot(EVE, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false })
	w:group({ ANA, BEA, CAL })
	w:advance(15)
	local A, B = c[ANA].W.Drive, c[BEA].W.Drive
	A.SetPrice(PRICE)
	ok(A.SetOpen(true), "setup: Ana opens")
	if o.two then ok(B.SetOpen(true), "setup: so does Bea") end
	w:advance(8)
	local told = {}
	c[ANA].W.Listen("DRIVE_REQUEST", function(r) told[#told + 1] = r.name end)
	return w, A, B, c, told
end

local function invited(w, who)
	local n = 0
	for _, i in ipairs(w.invites) do if not who or key(i.to) == key(who) then n = n + 1 end end
	return n
end
local function state(D, who) local c = D.customers[key(who)] return c and c.state or "gone" end

test("296 crew asker: Dan whispers the second Warlock and is in the group in seconds, one captain or two", function()
	for _, two in ipairs({ false, true }) do
		local tag = two and "two captains: " or "one captain: "
		local w, A, B, c = crew({ two = two, joins = true })
		w:botWhisper(DAN, c[BEA], ASK)
		w:advance(3)
		eq(invited(w, DAN), 1, tag .. "invited by itself")
		eq(w.invites[#w.invites].from, ANA, tag .. "by the leader")
		eq(state(A, DAN), "joined", tag .. "in the group")
		eq(state(B, DAN), "joined", tag .. "in Bea's window too")
		eq(A.customers[key(DAN)].price, PRICE, tag .. "the fare")
		T.clean(w)
	end
end)

test("296 crew asker: whispering a clicker of another class changes nothing", function()
	local w, A, _, c = crew()
	w:botWhisper(DAN, c[CAL], ASK)
	w:advance(6)
	eq(invited(w, DAN), 0, "not invited")
	eq(state(A, DAN), "gone", "not listed")
	T.clean(w)
end)

test("296 crew asker: the class of the crew member who passes the ask on makes no difference", function()
	for _, o in ipairs({ { "another class", class = "ROGUE" }, { "a class the game does not give" } }) do
		local w, A, B, _, told = crew({ class = o.class })
		if not o.class then
			local old = A.UnitClassKey
			A.UnitClassKey = function(k) if k == key(BEA) then return nil end return old(k) end
		end
		B.Send("ASK", DAN, "", SPOT, PRICE)
		w:advance(20)
		eq(invited(w, DAN), 1, o[1] .. ": invited by itself")
		eq(#told, 1, o[1] .. ": the leader is told once")
		T.clean(w)
	end
end)

-- what keeps it a row to click
local ROWS = {
	["my own switch is off"] = { set = function(A) A.opts().autoInvite = false end },
	["not in my group"] = { set = function(A, w) w:leave(BEA) w:advance(2) end },
}
test("296 crew asker: what is not sure stays a row for one click", function()
	for tag, o in pairs(ROWS) do
		local w, A, B, _, told = crew({ class = o.class })
		if o.set then o.set(A, w) end
		if tag == "not in my group" then A.Apply("ASK", key(BEA), DAN, "", SPOT, PRICE) else B.Send("ASK", DAN, "", SPOT, PRICE) end
		w:advance(20)
		eq(invited(w, DAN), 0, tag .. ": not invited by itself")
		eq(state(A, DAN), "lead", tag .. ": listed")
		eq(told[1], DAN, tag .. ": and the leader is told")
		eq(#told, 1, tag .. ": once")
		A.Invite(A.customers[key(DAN)])
		w:advance(3)
		eq(invited(w, DAN), 1, tag .. ": one click invites")
		T.clean(w)
	end
end)

test("296 crew asker: a listed rider stays three minutes, and then leaves both windows; Bea's window says what is so", function()
	local w, A, B, c, told = crew()
	A.opts().autoInvite = false
	w:botWhisper(DAN, c[BEA], ASK)
	w:advance(3)
	eq(state(A, DAN), "lead", "setup: listed at Ana's")
	eq(told[1], DAN, "Ana is told")
	local plan = B.Plan()
	eq(plan.title, "Dan asked for a summon", "Bea's window")
	eq(plan.sub, "the group leader invites", "who does it")
	w:advance(160)
	eq(state(A, DAN), "lead", "still there after 163 s")
	w:advance(25)
	eq(state(A, DAN), "gone", "over at Ana's")
	eq(state(B, DAN), "gone", "and at Bea's")
	T.clean(w)
	-- and with the switch on, once Ana's window has them in its queue
	w, A, B, c = crew()
	A.SetPaused(true)
	w:advance(3)
	w:botWhisper(DAN, c[BEA], ASK)
	w:advance(3)
	eq(state(A, DAN), "queued", "setup: waits for Ana's Resume")
	ok(B.customers[key(DAN)].listed, "Bea's window knows it")
	T.clean(w)
end)

test("296 crew asker: over the riders a minute from one crew member (three here) they are listed; one who asks twice counts once", function()
	local w, A, B, _, told = crew()
	A.CREW_ASKS = 3
	A.opts().inviteCap = 20
	local names = { "Dana Miller", "Danb Miller", "Danc Miller", "Dand Miller", "Dane Miller" }
	for i = 1, 4 do
		B.Send("ASK", names[i], "", SPOT, PRICE)
		B.Send("ASK", names[i], "", SPOT, PRICE)
		w:advance(1)
	end
	w:advance(3)
	for i = 1, 3 do ok(state(A, names[i]) ~= "lead" and state(A, names[i]) ~= "gone", names[i] .. " is taken: " .. state(A, names[i])) end
	eq(state(A, names[4]), "lead", "the fourth waits for a click")
	eq(invited(w, names[4]), 0, "not invited")
	eq(#told, 4, "told of each once")
	w:advance(62)
	B.Send("ASK", names[5], "", SPOT, PRICE)
	w:advance(1)
	ok(state(A, names[5]) == "queued" or state(A, names[5]) == "invited", "a minute later: " .. state(A, names[5]))
	T.clean(w)
end)

test("296 crew asker: Ana's own rules hold: her block list, her pause, a rider she holds, public invites off", function()
	local w, A, B = crew()
	A.db.blocklist[key(DAN)] = { at = 1, why = "rude" }
	B.Send("ASK", DAN, "", SPOT, PRICE)
	w:advance(6)
	eq(state(A, DAN), "gone", "blocked: not even listed")
	eq(invited(w), 0, "nobody invited")
	A.SetPaused(true)
	B.Send("ASK", EVE, "", SPOT, PRICE)
	w:advance(10)
	eq(invited(w), 0, "paused: nobody invited")
	A.SetPaused(false)
	w:advance(4)
	eq(invited(w, EVE), 1, "after Resume")
	local hold = A.ServeHold
	A.ServeHold = function(n) return key(tostring(n)) == "dand miller" and 1 or hold(n) end
	B.Send("ASK", "Dand Miller", "", SPOT, PRICE)
	w:advance(6)
	eq(state(A, "Dand Miller"), "lead", "a rider she does not serve for now: listed")
	eq(invited(w, "Dand Miller"), 0, "not invited")
	for i, how in ipairs({ "public", "pub", "port" }) do
		local who = ("Dan%s Miller"):format(string.char(96 + i))
		A.opts().autoPublic, A.opts().answerPortals = false, true
		B.Send("ASK", who, how, SPOT, PRICE)
		w:advance(3)
		eq(invited(w, who), 0, how .. ": heard in public chat, not invited while that is off")
	end
	T.clean(w)
end)

test("296 crew asker: the fare in Bea's row counts as in every row of a crew Warlock, and makes no deal", function()
	local w, A, B = crew()
	B.Send("ASK", DAN, "", SPOT, 40000)
	w:advance(3)
	local c = A.customers[key(DAN)]
	eq(c.price, 40000, "the fare Bea's window told them")
	eq(c.agreed, nil, "no deal of mine")
	T.clean(w)
end)

test("296 crew asker: two captains with fares of their own: every window has the one fare for this rider", function()
	for _, bea in ipairs({ 40000, 60000 }) do
		for _, joins in ipairs({ false, true }) do
			local tag = bea .. (joins and ", in the group: " or ", invited: ")
			local w, A, B, c = crew({ two = true, joins = joins, beaPrice = bea })
			w:botWhisper(DAN, c[BEA], ASK)
			w:advance(6)
			eq(invited(w, DAN), 1, tag .. "setup: invited")
			local C = c[CAL].W.Drive
			for who, D in pairs({ Ana = A, Bea = B, Cal = C }) do
				local r = D.customers[key(DAN)]
				ok(r, tag .. "setup: " .. who .. "'s window has Dan")
				eq(r.price, bea, tag .. "the fare in " .. who .. "'s window")
			end
			T.clean(w)
		end
	end
end)

test("296 crew asker: a crew member somebody asks for is not taken for a free ride", function()
	local w, A, B = crew()
	w:leave(CAL)
	w:advance(3)
	B.Send("ASK", CAL, "", SPOT, PRICE)
	w:advance(5)
	eq(invited(w, CAL), 0, "not invited by itself")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- A turned-away invite that may not go out again
---------------------------------------------------------------------------

-- Bob's box is open at Fay's, so the game turns Ana's invites away. Fay's Wuber says nothing more, so all of Ana's tries run.
local function boxed()
	local w = H.NewWorld({})
	local real = w.invite
	local tries = { n = 0 }
	w.invite = function(self, client, name)
		local p = self:player((name:gsub("%-", " ")))
		if client.player.name == ANA then tries.n = tries.n + 1 end
		if p and p.pendingInvite then
			self:after(0.2, function() client:fire("CHAT_MSG_SYSTEM", ("%s is already in a group."):format(p.name)) end, client, "invite answer")
			return
		end
		real(self, client, name)
	end
	local ana = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = { captain = "", wizard = true,
		crew = { { name = BEA, role = "lock", app = true } } } } } } })
	local bea = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(BEA)] = { captain = ANA, wizard = true,
		crew = { { name = ANA, role = "lock", app = true } } } } } } })
	w:group({ ANA, BEA })
	local bob = w:addClient(BOB, { spot = "Orgrimmar", class = "MAGE" })
	local r = w:addClient(FAY, { spot = "Orgrimmar", class = "WARRIOR", money = 90000000 })
	w:advance(15)
	local A = ana.W.Drive
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(10)
	ok(r.W.RequestRide(key(ANA)), "setup: requested")
	r.W.ride.askedTimes = 99
	w:invite(bob, FAY)
	w:advance(3)
	eq(tries.n, 1, "setup: one invite") eq(state(A, FAY), "invited", "setup: turned away, tried again in a moment")
	return w, A, ana, r, tries, bea
end

local STOPS = {
	{ "Close", over = true, set = function(A) A.SetOpen(false) end },
	{ "Pause", set = function(A) A.SetPaused(true) end },
	{ "away, on a flight or in an instance", set = function(A) A.AutoPauseReason = function() return "away" end end },
	{ "somebody else leads", over = true, set = function(_, w, ana) ana.env.C_PartyInfo.PromoteToLeader(BEA) w:advance(0.5) end },
	{ "raid summons", over = true, set = function(A) A.char().mode = "raid" end },
	{ "my own switch is off", over = true, set = function(A) A.opts().autoInvite = false end },
	{ "Don't serve again until", over = true, set = function(A) A.ServeHold = function() return 1 end end },
	{ "another place", over = true, set = function(A) A.PlaceOK = function() return false end end },
	{ "a hearth on its way", set = function(A) A.Travelling = function() return true end end },
	{ "the rider logged off", set = function(A) A.customers[key(FAY)].offlineAt = 1e9 end },
	{ "the group is full", set = function(A) A.MaxGroup = function() return 2 end end },
}
test("296 crew asker: a turned-away invite does not go out again once this window invites nobody, and the row does not hang", function()
	local w, A, _, _, tries = boxed()
	w:advance(30)
	ok(tries.n >= 3, "control: it does while Ana is open: " .. tries.n)
	T.clean(w)
	for _, s in ipairs(STOPS) do
		local ana, r
		w, A, ana, r, tries = boxed()
		s.set(A, w, ana)
		w:advance(9)
		if s.over then ok(state(A, FAY) ~= "invited", s[1] .. ": the row is no invite any more: " .. state(A, FAY)) end
		w:advance(90)
		eq(tries.n, 1, s[1] .. ": no second invite")
		ok(state(A, FAY) == "gone" or state(A, FAY) == "lead", s[1] .. ": the row ends: " .. state(A, FAY))
		ok(not r.W.RideActive(), s[1] .. ": and so does Fay's wait: " .. tostring(r.W.ride and r.W.ride.state))
		T.clean(w)
	end
end)

test("296 crew asker: Pause and Resume while an invite waits for its next try: it goes out then", function()
	local w, A, _, _, tries = boxed()
	A.SetPaused(true)
	w:advance(8)
	eq(tries.n, 1, "none while paused")
	A.SetPaused(false)
	w:advance(25)
	ok(tries.n >= 2, "again after Resume: " .. tries.n)
	T.clean(w)
end)

test("296 crew asker: blocked while an invite waits: off the list, and no other", function()
	local w, A, _, _, tries = boxed()
	A.Blacklist(FAY, "rude")
	w:advance(60)
	eq(tries.n, 1, "no second invite")
	eq(state(A, FAY), "gone", "off the list")
	T.clean(w)
end)
