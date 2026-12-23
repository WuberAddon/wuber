-- 2.9.6: what a crew window may change at the captain's window. Settings, message texts and the block list come only from the
-- player's own windows ("My own window" on the Crew page, DR.SteerKey). A rider any crew window heard is invited by the captain's
-- own switches (2.9.8: tests/v2961/clicker_asks_test.lua). What a ride costs (its fare, a gift, a raincheck, paid by hand)
-- counts from those and from the crew's Warlocks (DR.GoldKey). Every crew member is still seen, summons, clicks and follows the
-- captain as before. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, DAN, EVE = "Ana Smith", "Bea Jones", "Dan Miller", "Eve Moss"
local SPOT = "Undercity"
local PRICE = 50000

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

-- Ana is the captain and drives; Bea is in her crew. o.own: Ana marked Bea's window as her own.
local function crew(o)
	o = o or {}
	local class = o.class or "WARLOCK"
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10, saved = { Wuber = { chars = { [key(ANA)] = {
		crew = { { name = BEA, role = class == "WARLOCK" and "lock" or "helper", app = true } }, captain = "", wizard = true,
		bookOwn = o.own and { [key(BEA)] = true } or nil } } } } })
	local b = w:addClient(BEA, { spot = SPOT, class = class, shards = 10, saved = { Wuber = { chars = { [key(BEA)] = {
		crew = { { name = ANA, role = "lock", app = true } }, captain = ANA, wizard = true } } } } })
	for _, n in ipairs({ DAN, EVE }) do w:addBot(n, { spot = "Orgrimmar", class = "WARRIOR", acceptsInvites = false }) end
	if o.lead then w:group(o.lead) end
	w:advance(15)
	local A, B = a.W.Drive, b.W.Drive
	local said = {}
	local print = a.W.Print
	a.W.Print = function(text, ...) said[#said + 1] = tostring(text) return print(text, ...) end
	local function lines()
		local n = 0
		for _, t in ipairs(said) do if t:find("is not marked as your own window", 1, true) then n = n + 1 end end
		return n
	end
	A.SetPrice(PRICE)
	ok(A.SetOpen(true), "setup: Ana opens")
	w:advance(5)
	return w, a, b, A, B, lines
end

local function invited(w, who)
	local n = 0
	for _, i in ipairs(w.invites) do if key(i.to) == key(who) then n = n + 1 end end
	return n
end

local function whispered(w, who)
	local n = 0
	for _, x in ipairs(w.whispers) do if x.from == ANA and key(tostring(x.to)) == key(who) then n = n + 1 end end
	return n
end

local CFG = { 1, 6000, 9, 0, "off", "Orgrimmar", "", "sell", 0, 0, 0 }

test("own windows 296: a crew member's group invite waits for a click, one from my own window is accepted", function()
	local w, a, b, _, _, lines = crew()
	b.env.C_PartyInfo.InviteUnit(ANA)
	w:advance(3)
	eq(a.W.InGroup(), false, "not marked: not accepted by itself")
	eq(lines(), 1, "and the reason is said")
	a.env.AcceptGroup()
	w:advance(2)
	eq(a.W.InGroup(), true, "a click accepts it as always")
	T.clean(w)
	w, a, b, _, _, lines = crew({ own = true })
	b.env.C_PartyInfo.InviteUnit(ANA)
	w:advance(3)
	eq(a.W.InGroup(), true, "marked: accepted by itself")
	eq(lines(), 0, "nothing to say")
	T.clean(w)
end)

test("own windows 296: the captain's invite is still accepted by itself in a crew member's window", function()
	local w, a, b = crew()
	a.env.C_PartyInfo.InviteUnit(BEA)
	w:advance(3)
	eq(b.W.InGroup(), true, "a member follows the captain, no mark needed")
	T.clean(w)
end)

test("own windows 296: settings and message texts come only from the player's own windows", function()
	for _, own in ipairs({ false, true }) do
		local w, a, b, A, B, lines = crew({ own = own, lead = { BEA, ANA } })
		local ch, service = A.char(), A.char().service
		B.Send("CFG", unpack(CFG))
		B.Send("SVC", "Moonlit Rides", "taxi", "-", "")
		B.Send("TPL", "thanks", "Thank you and see you soon")
		w:advance(8)
		if own then
			eq(ch.price, 6000, "marked: the price follows")
			eq(ch.service, "Moonlit Rides", "marked: the service name follows")
			eq(A.db.templates.thanks, "Thank you and see you soon", "marked: the text follows")
			eq(lines(), 0, "marked: nothing to say")
		else
			eq(ch.price, PRICE, "not marked: my price stays")
			eq(ch.service, service, "my service name stays")
			ok(A.opts().whisperMode ~= "off", "my whisper setting stays")
			eq(A.db.templates.thanks, nil, "my text stays")
			B.Send("CFG", 0, unpack(CFG, 2))
			w:advance(4)
			eq(ch.drive, true, "I stay open")
			eq(lines(), 1, "said once, however much comes")
		end
		T.clean(w)
	end
end)

test("own windows 296: a crew member still follows the captain's settings and texts without any mark", function()
	local w, a, b, A, B, lines = crew({ lead = { ANA, BEA } })
	A.SetPrice(70000)
	A.SendConfig()
	A.SetTemplate("thanks", "Thank you and see you soon")
	A.Blacklist(DAN, "rude")
	w:advance(8)
	eq(B.char().price, 70000, "the price")
	eq(B.db.templates.thanks, "Thank you and see you soon", "the text")
	ok(B.db.blocklist[key(DAN)], "the block list")
	eq(lines(), 0, "nothing is said")
	T.clean(w)
end)

test("own windows 296: a crew Warlock's Pause stops the invites, and their Resume ends only their own pause", function()
	local w, a, b, A, B = crew({ lead = { ANA, BEA } })
	B.SetPaused(true)
	w:advance(3)
	eq(A.char().paused, true, "their pause counts")
	B.SetPaused(false)
	w:advance(3)
	eq(A.char().paused, false, "and they end it")
	B.SetPaused(true)
	w:advance(3)
	A.SetPaused(false)
	eq(A.char().paused, false, "one click of mine ends it too")
	A.SetPaused(true)
	w:advance(3)
	B.Send("PAU", 0)
	w:advance(3)
	eq(A.char().paused, true, "my own pause is mine to end")
	T.clean(w)
	w, a, b, A, B = crew({ lead = { ANA, BEA }, own = true })
	A.SetPaused(true)
	w:advance(3)
	B.SetPaused(false)
	w:advance(3)
	eq(A.char().paused, false, "my own window ends it")
	T.clean(w)
end)

test("own windows 296: the block list changes only from the player's own windows", function()
	for _, own in ipairs({ false, true }) do
		local w, a, b, A, B, lines = crew({ own = own, lead = { ANA, BEA } })
		A.Blacklist(EVE, "rude")
		w:advance(3)
		B.Blacklist(DAN, "rude")
		B.Unblacklist(EVE)
		w:advance(5)
		eq(A.db.blocklist[key(DAN)] ~= nil, own, "a block from the crew, marked " .. tostring(own))
		eq(A.db.blocklist[key(EVE)] == nil, own, "an unblock from the crew, marked " .. tostring(own))
		eq(lines(), own and 0 or 1, "said once at most")
		T.clean(w)
	end
end)

test("own windows 296: a rider the crew's Warlock blocks for leaving unpaid stays in sight for the captain", function()
	local w, a, b, A, B = crew({ lead = { ANA, BEA, DAN } })
	A.Do("ADD", DAN)
	w:advance(2)
	B.Do("CAST", DAN)
	w:advance(2)
	B.Do("END", DAN, 1)
	w:advance(2)
	ok(A.customers[key(DAN)] and A.customers[key(DAN)].caster == key(BEA), "setup: Bea summoned Dan")
	w:leave(DAN)
	w:advance(2)
	B.Send("BLK", key(DAN), "left without paying", "")
	w:advance(3)
	eq(A.db.blocklist[key(DAN)], nil, "not blocked by itself")
	ok(A.leftUnpaid[key(DAN)], "listed as left unpaid: one click blocks them")
	T.clean(w)
end)

test("own windows 296: a player only another's crew window heard is invited by my own switches, at my own fare", function()
	for _, how in ipairs({ "", "public", "pub", "port" }) do
		local w, a, b, A, B, lines = crew({ lead = { ANA, BEA }, class = "ROGUE" })
		A.opts().autoPublic = how ~= "public" -- (off: a public buyer is listed)
		A.opts().answerPortals = true
		B.Send("ASK", DAN, how, SPOT, 6000, SPOT)
		w:advance(20)
		local c = A.customers[key(DAN)]
		local tag = "ask '" .. how .. "': "
		eq(c and c.state, how == "public" and "lead" or "invited", tag .. "the row")
		eq(invited(w, DAN), how == "public" and 0 or 1, tag .. "invites by itself")
		eq(whispered(w, DAN), (how == "public" or how == "port") and 1 or 0, tag .. "whispered back as when I hear them")
		eq(lines(), 0, tag .. "a rider is no setting: nothing is said")
		if how == "public" then A.Invite(c) w:advance(3) end
		eq(invited(w, DAN), 1, tag .. "one click invites the listed one")
		eq(A.customers[key(DAN)].price, PRICE, tag .. "at my own fare")
		T.clean(w)
	end
end)

test("own windows 296: a player my own second window heard is invited at once", function()
	local w, a, b, A, B, lines = crew({ lead = { ANA, BEA }, own = true })
	B.Send("ASK", DAN, "", SPOT, PRICE)
	w:advance(5)
	eq(invited(w, DAN), 1, "invited as before")
	eq(lines(), 0, "nothing to say")
	T.clean(w)
end)

-- who may say what a ride costs: a crew Warlock, my own window; not another crew window of another class
local GOLD = { { class = "ROGUE", own = false, counts = false }, { class = "ROGUE", own = true, counts = true }, { class = "WARLOCK", own = false, counts = true } }

local function rider(o, state)
	local w, a, b, A, B, lines = crew({ class = o.class, own = o.own, lead = { ANA, BEA, DAN } })
	A.Do("ADD", DAN)
	w:advance(2)
	local c = A.customers[key(DAN)]
	if state then
		A.Do("CAST", DAN)
		w:advance(1)
		A.Do("END", DAN, 1)
		w:advance(1)
		A.SetState(c, state)
	end
	eq(A.Due(c), PRICE, "setup: owes my fare")
	return w, a, b, A, B, lines, c, o.class .. (o.own and ", my own window: " or ": ")
end

test("own windows 296: a higher fare, a gift and a raincheck's fare in a row count from my own windows and the crew's Warlocks", function()
	for _, o in ipairs(GOLD) do
		local w, a, b, A, B, lines, c, tag = rider(o)
		B.Send("ST", DAN, "joined", "", 0, "", "", "", 90000)
		w:advance(2)
		eq(c.price, o.counts and 90000 or PRICE, tag .. "a higher fare")
		c.price = PRICE
		B.Send("ST", DAN, "joined", "", 0, "", "", "", 40000)
		w:advance(2)
		eq(c.price, o.counts and 40000 or PRICE, tag .. "a lower one, also for a rider known only from the group (2.9.9)")
		c.price = PRICE
		eq(lines(), 0, tag .. "fares are said in every row: no line")
		B.Send("ST", DAN, "joined", "", 0, "", "v", "", 1000, "ridean")
		w:advance(2)
		eq(c.price, o.counts and 1000 or PRICE, tag .. "a raincheck's fare")
		c.price = PRICE
		B.Send("ST", DAN, "joined", "", 0, "", "G", "", PRICE)
		w:advance(2)
		eq(c.gifted == true, o.counts, tag .. "a gift")
		eq(lines(), o.counts and 0 or 1, tag .. "said once at most")
		T.clean(w)
	end
end)

test("own windows 296: paid by hand counts from my own windows and the crew's Warlocks, gold in a trade from every crew window", function()
	for _, o in ipairs(GOLD) do
		local w, a, b, A, B, lines, c, tag = rider(o, "arrived")
		B.Send("PAID", DAN, 0, "m")
		w:advance(2)
		eq(c.state == "paid", o.counts, tag .. "by hand")
		eq(lines(), o.counts and 0 or 1, tag .. "the driver is told why")
		if not o.counts then
			B.Send("PAID", DAN, 0)
			B.Send("ST", DAN, "paid", "", 0, "", "s", "", PRICE)
			w:advance(2)
			eq(c.state, "arrived", tag .. "a row that says paid with no gold")
			B.Send("PAID", DAN, PRICE)
			w:advance(2)
			eq(c.state, "paid", tag .. "a trade they took counts as before")
		end
		T.clean(w)
	end
end)

test("own windows 296: a rider a crew window calls paid is never blocked or chased by itself, the driver decides", function()
	local w, a, b, A, B, _, c = rider(GOLD[1], "arrived")
	eq(A.opts().autoBlock, true, "setup: block riders who leave without paying is on")
	B.Send("PAID", DAN, 0, "m")
	w:advance(35)
	for _, p in ipairs(A.Pending()) do ok(p.kind ~= "pay", "no reminder to pay") end
	w:leave(DAN)
	w:advance(20)
	eq(A.BlockEntry(key(DAN)), nil, "not blocked by itself")
	ok(A.leftUnpaid[key(DAN)], "listed for one click")
	T.clean(w)
	-- (nobody spoke for the rider) Bea only clicks and was about: they may have paid her, so it is the driver's click too, and
	-- the driver is told; with Bea as my own window or as a crew Warlock the rider is blocked by itself, as before
	for _, o in ipairs(GOLD) do
		local tag
		w, a, b, A, B, _, c, tag = rider(o, "arrived")
		local alerts = {}
		a.W.Listen("DRIVE_ALERT", function(text) alerts[#alerts + 1] = tostring(text) end)
		w:leave(DAN)
		w:advance(20)
		local said = table.concat(alerts, " | ")
		eq(A.BlockEntry(key(DAN)) ~= nil, o.counts, tag .. "blocked by itself")
		eq(A.leftUnpaid[key(DAN)] ~= nil, not o.counts, tag .. "the row with Block and Dismiss")
		eq(said:find("left without paying", 1, true) ~= nil and said:find("Ask " .. BEA .. " if they paid.", 1, true) ~= nil, not o.counts,
			tag .. "whom to ask: " .. said)
		if not o.counts then
			eq(A.BlockLeftUnpaid(key(DAN)), true, tag .. "the driver's click")
			ok(A.BlockEntry(key(DAN)), tag .. "blocks")
		end
		T.clean(w)
	end
end)

test("own windows 296: what a ride costs counts as before while the game does not give the class", function()
	local w, a, b, A, B, _, c = rider(GOLD[1], "arrived")
	local old = A.UnitClassKey
	A.UnitClassKey = function(k) if k == key(BEA) then return nil end return old(k) end
	B.Send("PAID", DAN, 0, "m")
	w:advance(2)
	eq(c.state, "paid", "believed")
	T.clean(w)
end)

test("own windows 296: the crew's Warlocks and my own windows give a row back after a reload", function()
	for _, o in ipairs({ GOLD[2], GOLD[3] }) do
		local w, a, b, A, B, _, c, tag = rider(o)
		A.customers[key(DAN)] = nil
		B.Send("ST", DAN, "arrived", key(ANA), 20000, key(ANA), "sg", "", 90000)
		w:advance(2)
		c = A.customers[key(DAN)]
		eq(c and c.price, 90000, tag .. "the fare")
		eq(c and c.paid, 20000, tag .. "what they paid")
		eq(c and c.state, "arrived", tag .. "where they are")
		T.clean(w)
	end
end)

test("own windows 296: a raincheck is kept from my own windows and the crew's Warlocks", function()
	for _, o in ipairs(GOLD) do
		local w, a, b, A, B, lines = crew({ class = o.class, own = o.own, lead = { ANA, BEA } })
		local till = string.format("%d", a.env.time() + 6 * 86400)
		B.Send("IOU", "i", "abcd1234", key(DAN), 5000, till, "ridean")
		B.Send("IOU", "a", "abcd1234", key(DAN), 5000, till, "ridean")
		w:advance(4)
		eq((A.db.iou or {}).abcd1234 ~= nil, o.counts, o.class .. ", in the book, marked " .. tostring(o.own))
		eq(lines(), o.counts and 0 or 1, "said once at most")
		T.clean(w)
	end
end)

test("own windows 296: only a Warlock casts a summon, by the class the game shows", function()
	for _, class in ipairs({ "MAGE", "WARLOCK" }) do
		local w, a, b, A, B = crew({ class = class, lead = { ANA, BEA, DAN } })
		A.Do("ADD", DAN)
		w:advance(2)
		local c = A.customers[key(DAN)]
		B.Send("CAST", DAN)
		w:advance(2)
		eq(c.caster == key(BEA), class == "WARLOCK", class .. ": a cast")
		eq(c.state == "summoning", class == "WARLOCK", class .. ": the ride's step")
		c.caster = nil
		A.SetState(c, "joined")
		B.Send("CU", DAN)
		w:advance(2)
		eq(c.caster == key(BEA), class == "WARLOCK", class .. ": a portal that is up")
		eq(A.Payee(DAN) == key(BEA), class == "WARLOCK", class .. ": who the rider pays")
		T.clean(w)
	end
end)

test("own windows 296: a class the game does not give leaves a cast as the message says", function()
	local w, a, b, A, B = crew({ lead = { ANA, BEA, DAN } })
	A.Do("ADD", DAN)
	w:advance(2)
	local old = A.UnitClassKey
	A.UnitClassKey = function(k) if k == key(BEA) then return nil end return old(k) end
	B.Send("CAST", DAN)
	w:advance(2)
	eq(A.customers[key(DAN)].caster, key(BEA), "believed")
	T.clean(w)
end)

test("own windows 296: a crew member's role follows the class the game shows", function()
	local w, a, b, A, B = crew({ class = "MAGE", lead = { ANA, BEA } })
	B.Send("HI", "2.9.6", 5, 0, 0, 0, "L", "WARLOCK", SPOT, "", "", "", "1")
	w:advance(1)
	eq(A.CrewEntry(key(BEA)).role, "helper", "the crew list")
	eq(A.peers[key(BEA)].role, "H", "the window heard")
	A.char().crew = {}
	A.offers[key(BEA)] = { name = BEA, at = a.env.GetTime(), state = "waiting" }
	b.env.C_ChatInfo.SendAddonMessage("WUBERT", "TY~1~L", "WHISPER", ANA)
	w:advance(2)
	eq(A.CrewEntry(key(BEA)) and A.CrewEntry(key(BEA)).role, "helper", "an offer they said yes to")
	T.clean(w)
end)
