-- Tests for 2.6.3 step 17d: "how much?" from a landed rider -> next big-button click whispers the price reminder.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, DAN, EVE = "Ana Smith", "Bea Jones", "Cal Brown", "Dan Miller", "Eve Night"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function press(c)
	local b = c.env.WuberDriveButton
	ok(b, c.player.name .. ": no WuberDriveButton")
	ok(H.visible(b), c.player.name .. ": the big button is hidden")
	return c:clickOn(b)
end

-- Set up an open driver window with one landed, owing rider (Dan Miller, 50s).
local function setupLanded(opts)
	opts = opts or {}
	local w = H.NewWorld({})
	local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", shards = 10 })
	w:addBot(DAN, { spot = opts.botSpot or SPOT, acceptsInvites = true })
	if opts.inGroup ~= false then w:group({ ANA, DAN }) end
	w:advance(5)
	local DR = a.W.Drive
	ok(DR.SetOpen(true), "driver open")
	if opts.noAutoInvite then DR.opts().autoInvite = false end
	w:advance(2)
	local now = a.W.Now()
	local c = {
		name = DAN,
		key = key(DAN),
		state = opts.state or "arrived",
		price = opts.price or 5000,
		paid = opts.paid or 0,
		at = now,
		invitedAt = now,
		joinedAt = now,
		arrivedAt = now,
		caster = opts.caster or a.W.myKey,
		cashier = opts.cashier,
		short = opts.short,
		shortTold = opts.shortTold,
		reminded = opts.reminded,
		tries = opts.tries or 0,
		walked = opts.walked,
	}
	DR.customers[c.key] = c
	DR.Changed()
	w:advance(1)
	return w, a, DR, c
end

local function countPayWhispers(w, target, substr)
	local out = {}
	for _, x in ipairs(w:whispersTo(target)) do
		if not substr or (x.text and x.text:find(substr, 1, true)) then
			out[#out + 1] = x
		end
	end
	return out
end

test("drive.price_reminder: landed owing rider whispers 'how much?' -> nothing sent before click, big button macro has one /w pay line, sent on click and not owed again", function()
	local w, a, DR, c = setupLanded()
	local before = #w:whispersTo(DAN)
	w:botWhisper(DAN, a, "how much?")
	w:advance(2)
	-- Nothing sent before the click
	eq(#w:whispersTo(DAN), before, "nothing whispered before click")
	-- Pending has exactly one pay entry for Dan
	local pend = DR.Pending()
	eq(#pend, 1, "one pending whisper")
	eq(pend[1].kind, "pay", "kind is pay")
	eq(pend[1].c, c, "for Dan")
	-- Next plan of the big button holds exactly one /w to Dan with the pay line and the price
	local plan = DR.Plan()
	ok(type(plan.macrotext) == "string", "plan has macrotext")
	local expected = DR.Text("pay", c)
	ok(expected:find("50s", 1, true), "pay line includes price")
	local count = 0
	for line in plan.macrotext:gmatch("[^\n]+") do
		if line:find("^/w ") then count = count + 1 end
	end
	eq(count, 1, "exactly one /w line in macro: " .. tostring(plan.macrotext))
	ok(plan.macrotext:find(expected, 1, true), "macro holds the pay line: " .. tostring(plan.macrotext))
	-- Click the big button: sends once via macro, then no longer owed
	press(a)
	w:advance(1)
	local sent = countPayWhispers(w, DAN, "50s")
	eq(#sent, 1, "one price whisper sent on click")
	eq(sent[1].how, "macro", "sent from the secure macro")
	eq(#DR.Pending(), 0, "not owed again after click")
	T.clean(w)
end)

test("drive.price_reminder: party chat and raid chat ('how much?') trigger the reminder on next click", function()
	for _, ev in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER" }) do
		local w, a, DR, c = setupLanded()
		local before = #w:whispersTo(DAN)
		a:fire(ev, "how much?", DAN)
		w:advance(1)
		eq(#w:whispersTo(DAN), before, ev .. ": nothing sent before click")
		local pend = DR.Pending()
		eq(#pend, 1, ev .. ": one pending whisper")
		eq(pend[1].kind, "pay", ev .. ": kind is pay")
		eq(pend[1].c, c, ev .. ": for Dan")
		press(a)
		w:advance(1)
		local sent = countPayWhispers(w, DAN, "50s")
		eq(#sent, 1, ev .. ": one whisper sent on click")
		eq(#DR.Pending(), 0, ev .. ": cleared after click")
		T.clean(w)
	end
end)

test("drive.price_reminder: already reminded earlier in the ride (c.reminded) and remindPay off -> asking still gets one more", function()
	local w, a, DR, c = setupLanded({ reminded = true, tries = 0 })
	DR.opts().remindPay = false
	eq(#DR.Pending(), 0, "not owed before asking")
	w:botWhisper(DAN, a, "what is the price?")
	w:advance(1)
	local pend = DR.Pending()
	eq(#pend, 1, "owed even when c.reminded and remindPay == false")
	eq(pend[1].kind, "pay", "kind is pay")
	press(a)
	w:advance(1)
	eq(#countPayWhispers(w, DAN, "50s"), 1, "sent on click")
	eq(#DR.Pending(), 0, "not owed again after click")
	T.clean(w)
end)

test("drive.price_reminder: paid part (c.short, even after c.shortTold) -> short line with remaining amount due", function()
	local w, a, DR, c = setupLanded({
		price = 5000,
		paid = 2000,
		short = 3000,
		shortTold = true,
	})
	c.cashier = a.W.myKey
	eq(#DR.Pending(), 0, "short already told, not owed before asking")
	w:botWhisper(DAN, a, "how much?")
	w:advance(1)
	local pend = DR.Pending()
	eq(#pend, 1, "owed after asking")
	eq(pend[1].kind, "short", "kind is short")
	local plan = DR.Plan()
	local expected = DR.Text("short", c)
	ok(expected:find("30s", 1, true), "short line includes remaining 30s: " .. tostring(expected))
	ok(plan.macrotext and plan.macrotext:find(expected, 1, true), "macro holds short line")
	press(a)
	w:advance(1)
	local sent = countPayWhispers(w, DAN, "30s")
	eq(#sent, 1, "one short whisper sent on click")
	eq(#DR.Pending(), 0, "cleared after click")
	T.clean(w)
end)

test("drive.price_reminder: asked three times in 5s -> one reminder; within 20s after click -> none; 25s after click -> one more", function()
	local w, a, DR = setupLanded()
	w:botWhisper(DAN, a, "how much?")
	w:advance(2)
	a:fire("CHAT_MSG_PARTY", "price?", DAN)
	w:advance(2)
	w:botWhisper(DAN, a, "cost?")
	w:advance(1)
	eq(#w:whispersTo(DAN), 0, "nothing sent before click")
	eq(#DR.Pending(), 1, "still only one pending reminder after 3 asks in 5s")
	press(a)
	w:advance(1)
	eq(#countPayWhispers(w, DAN, "50s"), 1, "first click sends one reminder")
	eq(#DR.Pending(), 0, "not owed right after click")

	-- Asked again 10 s after the reminder (< 20 s cooldown): nothing owed
	w:advance(10)
	w:botWhisper(DAN, a, "how much?")
	w:advance(1)
	eq(#DR.Pending(), 0, "cooldown blocks repeat within 20s")

	-- Asked again 25 s after the reminder (10 + 1 + 15 = 26 s since click): one more on a new click
	w:advance(15)
	a:fire("CHAT_MSG_PARTY", "how much?", DAN)
	w:advance(1)
	eq(#DR.Pending(), 1, "owed again 25s+ after reminder")
	eq(#countPayWhispers(w, DAN, "50s"), 1, "still nothing sent before second click")
	press(a)
	w:advance(1)
	eq(#countPayWhispers(w, DAN, "50s"), 2, "second click sends one more reminder")
	eq(#DR.Pending(), 0, "cleared after second click")
	T.clean(w)
end)

test("drive.price_reminder: nothing for paid rider, not-yet-landed rider, lead, unknown player, clicker window, closed driver, non-price text, or non-speaking window", function()
	-- 1. Rider who has paid (and "the price of gold lol")
	do
		local w, a, DR, c = setupLanded({ state = "paid", price = 5000, paid = 5000 })
		c.thanked = true
		w:botWhisper(DAN, a, "how much?")
		a:fire("CHAT_MSG_PARTY", "the price of gold lol", DAN)
		w:advance(1)
		eq(#DR.Pending(), 0, "paid rider: nothing owed")
		T.clean(w)
	end

	-- 2. Arrived rider who owes 0 (paid == price)
	do
		local w, a, DR = setupLanded({ state = "arrived", price = 5000, paid = 5000 })
		a:fire("CHAT_MSG_PARTY", "the price of gold lol", DAN)
		w:advance(1)
		eq(#DR.Pending(), 0, "arrived with 0 due: nothing owed")
		T.clean(w)
	end

	-- 3. Not yet landed (joined, queued, invited)
	for _, st in ipairs({ "joined", "queued", "invited" }) do
		local w, a, DR, c = setupLanded({ state = st, botSpot = "Orgrimmar", inGroup = (st == "joined"), noAutoInvite = true })
		eq(c.state, st, st .. ": still in expected state")
		a:fire("CHAT_MSG_PARTY", "how much?", DAN)
		w:advance(1)
		eq(#DR.Pending(), 0, st .. ": nothing owed")
		T.clean(w)
	end

	-- 4. Lead in party chat: DR.PriceAsked does not mark pay owed
	do
		local w, a, DR, c = setupLanded({ state = "lead", botSpot = "Orgrimmar", inGroup = false })
		eq(c.state, "lead", "still a lead")
		a:fire("CHAT_MSG_PARTY", "how much?", DAN)
		w:advance(1)
		eq(c.wantsPrice, nil, "lead in party chat: wantsPrice not set")
		for _, p in ipairs(DR.Pending()) do
			ok(p.kind ~= "pay" and p.kind ~= "short", "lead in party chat: no pay/short owed")
		end
		T.clean(w)
	end

	-- 5. Someone not on the list
	do
		local w, a, DR = setupLanded()
		a:fire("CHAT_MSG_PARTY", "how much?", EVE)
		w:advance(1)
		eq(#DR.Pending(), 0, "unknown player: nothing owed")
		T.clean(w)
	end

	-- 6. Non-price text from a landed owing rider
	do
		local w, a, DR = setupLanded()
		a:fire("CHAT_MSG_PARTY", "thanks, opening trade now", DAN)
		w:advance(1)
		eq(#DR.Pending(), 0, "non-price text: nothing owed")
		T.clean(w)
	end

	-- 7. Closed driver window
	do
		local w, a, DR = setupLanded()
		DR.SetOpen(false)
		w:advance(1)
		a:fire("CHAT_MSG_PARTY", "how much?", DAN)
		w:advance(1)
		eq(#DR.Pending(), 0, "closed driver: nothing owed")
		T.clean(w)
	end

	-- 8. Clicker window (helper role)
	do
		local w = H.NewWorld({})
		local helperSaved = { chars = { [key(BEA)] = { captain = ANA, crew = { { name = ANA, role = "lock", app = true } }, wizard = true } } }
		local b = w:addClient(BEA, { spot = SPOT, class = "WARRIOR", saved = { Wuber = helperSaved } })
		w:advance(5)
		local DR = b.W.Drive
		eq(DR.Role(), "helper", "clicker has helper role")
		DR.crewOpen = true
		local c = { name = DAN, key = key(DAN), state = "arrived", price = 5000, paid = 0, arrivedAt = b.W.Now() }
		DR.customers[c.key] = c
		b:fire("CHAT_MSG_PARTY", "how much?", DAN)
		w:advance(1)
		eq(c.wantsPrice, nil, "clicker window ignores price ask")
		eq(#DR.Pending(), 0, "clicker window owes nothing")
		T.clean(w)
	end

	-- 9. Driver window that does not speak to this rider (another crew Warlock with Wuber cast them and is in group)
	do
		local w = H.NewWorld({})
		local crewA = { chars = { [key(ANA)] = { crew = { { name = BEA, role = "lock", app = true } }, captain = "", wizard = true } } }
		local crewB = { chars = { [key(BEA)] = { crew = { { name = ANA, role = "lock", app = true } }, captain = ANA, wizard = true } } }
		local a = w:addClient(ANA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewA } })
		local b = w:addClient(BEA, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewB } })
		w:addBot(DAN, { spot = SPOT })
		w:group({ ANA, BEA, DAN })
		w:advance(5)
		a.W.Drive.SetOpen(true)
		w:advance(2)
		-- Bea cast Dan; Ana does not speak for Bea's rider while Bea is in the group
		local cA = { name = DAN, key = key(DAN), state = "arrived", price = 5000, paid = 0, arrivedAt = a.W.Now(), caster = b.W.myKey }
		a.W.Drive.customers[cA.key] = cA
		a:fire("CHAT_MSG_WHISPER", "how much?", DAN)
		w:advance(1)
		eq(#a.W.Drive.Pending(), 0, "non-speaking driver window owes nothing")
		T.clean(w)
	end
end)

test("drive.price_reminder: walked rider (c.walked) asking 'how much?' gets no reminder and nothing queued", function()
	local w, a, DR, c = setupLanded({ walked = true, price = 5000, paid = 0 })
	local before = #w:whispersTo(DAN)
	eq(DR.PriceAsked("how much?", DAN), false, "walked rider: DR.PriceAsked returns false")
	w:botWhisper(DAN, a, "how much?")
	a:fire("CHAT_MSG_PARTY", "how much?", DAN)
	w:advance(1)
	eq(c.wantsPrice, nil, "walked rider: wantsPrice not set")
	eq(#DR.Pending(), 0, "walked rider: nothing queued")
	eq(#w:whispersTo(DAN), before, "walked rider: nothing whispered")
	-- Even if wantsPrice was already set before walking in, DR.Pending must not queue pay/short
	c.wantsPrice = true
	c.priceTold = nil
	eq(#DR.Pending(), 0, "walked rider with wantsPrice set: DR.Pending queues nothing")
	T.clean(w)
end)

test("drive.price_reminder: source guard - Wuber/Drive/Chat.lua has no SendChatMessage", function()
	local f = assert(io.open("Wuber/Drive/Chat.lua", "rb"), "cannot open Wuber/Drive/Chat.lua")
	local src = f:read("*a")
	f:close()
	ok(not src:find("SendChatMessage", 1, true), "Wuber/Drive/Chat.lua must never call SendChatMessage")
end)
