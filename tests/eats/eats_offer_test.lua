-- Tests of the Wuber Eats offer cards (2.7.7): the card that offers food or water to a player who would want it while a
-- Mage is open for Wuber Eats (the main moment: sitting down to eat or drink bought or looted food; the second: a fight
-- ends with health or mana under about half and nothing to eat or drink in the bags), the "Wuber Eats is here" card
-- (the first time a Mage is open, then at most once a day when a Mage newly opens, 3 times in all, never after an order),
-- the Wuber Eats mark beside the minimap button, the shared limits (one Eats card an hour, "Not now" quiets them all for
-- the session, an order ends them), the two settings, Order opening the right screen, nothing sent, never in a fight, an
-- instance, a ride, over the window or another card, and every card saying "Wuber Eats" with the mark.
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats offer"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local HOUR, DAY = 3600, 86400
local SIT = 4 -- seconds after sitting down before the card comes

local function offer(c) return c.W.Mod("UI.Eats.Offer") end
local function card(c)
	local m = offer(c)
	return type(m) == "table" and type(m.Card) == "function" and m.Card() or nil
end
local function up(c)
	local f = card(c)
	return f ~= nil and H.visible(f)
end
local function mark(c)
	local m = offer(c)
	return type(m) == "table" and type(m.Mark) == "function" and m.Mark() or nil
end
local function markUp(c)
	local f = mark(c)
	return f ~= nil and H.visible(f)
end

-- the other things that open by themselves at login are out of the way (the Helper's card waits in front of every card)
local function quiet(c)
	if c.W.db then c.W.db.helperNudgeOff = true end
end

-- no "Wuber Eats is here" card (it comes the first time a Mage is open): for the tests of the food and water card
local function seenHello(c)
	local d = c.W.Char()
	d.eatsOffer = d.eatsOffer or {}
	d.eatsOffer.ordered = true
end

-- a Mage who delivers (water and food in the bags unless opts say other), heard by the buyer
local function openMage(w, m, opts)
	opts = opts or {}
	if opts.water ~= false then m:setBag(5350, 40) end
	if opts.food ~= false then m:setBag(5349, 20) end
	local Em = m.W.Eats
	Em.SignUp()
	Em.SetDelivering(true)
	w:advance(3)
end

-- a world with a Mage (open unless opts.closed) and a buyer (opts.class, default a Warrior); the buyer has seen the
-- hello card unless opts.hello
local function world(opts)
	opts = opts or {}
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = opts.class or "WARRIOR", locale = opts.locale, screenW = opts.screenW, screenH = opts.screenH })
	quiet(m)
	quiet(b)
	if not opts.hello then seenHello(b) end
	T.settle(w)
	if not opts.closed then openMage(w, m, opts) end
	w:advance(5)
	return w, m, b
end

local function sit(b, what)
	b.player.buffs = { { name = what or "Food", spellId = (what == "Drink") and 430 or 433 } }
	b:fire("UNIT_AURA", "player")
end
local function stand(b)
	b.player.buffs = {}
	b:fire("UNIT_AURA", "player")
end

local function overlaps(a, b)
	local al, ar, at, ab = a:GetLeft(), a:GetRight(), a:GetTop(), a:GetBottom()
	local bl, br, bt, bb = b:GetLeft(), b:GetRight(), b:GetTop(), b:GetBottom()
	if not (al and bl) then return false end
	return al < br and bl < ar and ab < bt and bb < at
end

-- the Ride home Eats card of a client (inside the window)
local function homeCard(c)
	for _, fr in ipairs(c.frames) do
		if type(fr.wuberEatsCard) == "table" and fr.wuberEatsCard.onHome then return fr.wuberEatsCard end
	end
	return nil
end

test("eats offer: a Warrior sitting down to eat bought food gets the food card a few seconds later; it goes when they stand", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	local L = b.W.L
	ok(type(offer(b).Try) == "function", "UI.Eats.Offer is there")
	sit(b, "Food")
	w:advance(1)
	ok(not up(b), "not the moment they sit down")
	w:advance(SIT)
	ok(up(b), "comes a few seconds after sitting down")
	local c = card(b)
	if not c then T.clean(w) return end
	eq(E.text(c.title), L["Hungry? A Mage can bring you food."], "the food title")
	eq(E.text(c.line), b.W.Plural(1, "%d Mage delivering", "%d Mages delivering"), "how many Mages deliver (the Eats card's words)")
	eq(E.text(c.brand), "Wuber Eats", "it says Wuber Eats at the top")
	ok(c.mark and H.visible(c.mark), "with the Wuber Eats mark")
	eq(E.text(c.order.label), L["Order"], "Order")
	eq(E.text(c.notNow.label), L["Not now"], "Not now")
	ok(c.x and H.visible(c.x), "an x")
	-- standing up takes it away, and that is not a Not now
	stand(b)
	w:advance(0.5)
	ok(not up(b), "goes when they stand up")
	eq(offer(b).Why("eat"), "hour", "the next one waits for the hour, not for the session")
	w:advance(HOUR + 5)
	sit(b, "Food")
	w:advance(SIT + 1)
	ok(up(b), "an hour later: again (standing up was not a Not now)")
	eq(#w.errors, 0, "no Lua errors")
	T.clean(w)
end)

test("eats offer: water only for players with mana; both when both fit; never a Warrior's water", function()
	if not T.HAVE_UI then return end
	-- a Priest with nothing conjured: food and water
	do
		local w, m, b = world({ class = "PRIEST" })
		sit(b, "Drink")
		w:advance(SIT + 1)
		ok(up(b), "a Priest drinking gets the card")
		eq(E.text(card(b).title), b.W.L["A Mage can bring you food and water."], "both")
		T.clean(w)
	end
	-- a Priest who carries conjured food: water only
	do
		local w, m, b = world({ class = "PRIEST" })
		b:setBag(5349, 10)
		sit(b, "Drink")
		w:advance(SIT + 1)
		ok(up(b), "shown")
		eq(E.text(card(b).title), b.W.L["Thirsty? A Mage can bring you water."], "water only")
		T.clean(w)
	end
	-- a Warrior and a Mage with only water: nothing
	do
		local w, m, b = world({ food = false })
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "a Warrior is never offered water")
		eq(offer(b).Kinds("eat"), nil, "nothing to offer a Warrior when the Mage has only water")
		T.clean(w)
	end
	-- a Rogue: food
	do
		local w, m, b = world({ class = "ROGUE" })
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(up(b), "rogues eat too")
		eq(E.text(card(b).title), b.W.L["Hungry? A Mage can bring you food."], "food")
		T.clean(w)
	end
end)

test("eats offer: never with conjured food in the bags, never for eating conjured food, never for a Mage, never with no Mage open", function()
	if not T.HAVE_UI then return end
	do
		local w, m, b = world()
		b:setBag(5349, 5)
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "conjured food in the bags: no food card")
		T.clean(w)
	end
	do
		local w, m, b = world()
		b:setBag(5349, 1)
		w:advance(1)
		b:setBag(5349, 0) -- the last conjured muffin is eaten as they sit down
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "eating conjured food: no card")
		T.clean(w)
	end
	do
		local w = T.newWorld()
		local m = E.mage(w, MAGE)
		local m2 = E.mage(w, BUYER)
		quiet(m)
		quiet(m2)
		seenHello(m2)
		T.settle(w)
		openMage(w, m)
		sit(m2, "Drink")
		w:advance(SIT + 1)
		ok(not up(m2), "never for a Mage")
		T.clean(w)
	end
	do
		local w, m, b = world({ closed = true })
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "no Mage open: no card")
		eq(offer(b).Why("eat"), "no mage", "the reason")
		T.clean(w)
	end
end)

test("eats offer: after a fight with health under half and no food in the bags; mana under half for water", function()
	if not T.HAVE_UI then return end
	local function fight(b, w)
		b:fire("PLAYER_REGEN_DISABLED")
		w:advance(1)
		b:fire("PLAYER_REGEN_ENABLED")
		w:advance(4)
	end
	do
		local w, m, b = world()
		b.player.health, b.player.healthMax = 30, 100
		fight(b, w)
		ok(up(b), "low health after a fight, no food: the food card")
		eq(E.text(card(b).title), b.W.L["Hungry? A Mage can bring you food."], "food")
		T.clean(w)
	end
	do
		local w, m, b = world()
		b.player.health, b.player.healthMax = 30, 100
		b:setBag(4540, 5) -- bread from a vendor
		fight(b, w)
		ok(not up(b), "food in the bags: nothing")
		T.clean(w)
	end
	do
		local w, m, b = world()
		b.player.health, b.player.healthMax = 80, 100
		fight(b, w)
		ok(not up(b), "health above half: nothing")
		T.clean(w)
	end
	do
		local w, m, b = world({ class = "PRIEST" })
		b.player.mana, b.player.manaMax = 20, 100
		fight(b, w)
		ok(up(b), "low mana after a fight, no drink: the card")
		eq(E.text(card(b).title), b.W.L["Thirsty? A Mage can bring you water."], "water")
		T.clean(w)
	end
	do
		local w, m, b = world({ class = "PRIEST" })
		b.player.mana, b.player.manaMax = 20, 100
		b:setBag(159, 5) -- water from a vendor
		fight(b, w)
		ok(not up(b), "drink in the bags: nothing")
		T.clean(w)
	end
end)

test("eats offer: one Eats card an hour (also after a reload); Not now or the x quiets them all for the session", function()
	if not T.HAVE_UI then return end
	do
		local w, m, b = world()
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(up(b), "shown")
		b:clickOn(card(b).notNow)
		w:advance(0.5)
		ok(not up(b), "Not now closes it")
		stand(b)
		w:advance(HOUR * 2)
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "not again this session after Not now")
		eq(offer(b).Why("eat"), "not now", "the reason")
		eq(offer(b).Why("hello"), "not now", "it quiets the Wuber Eats is here card too")
		-- the next session: again
		b = w:reload(b)
		quiet(b)
		T.settle(w)
		w:advance(90) -- (the Mage's next beacon)
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(up(b), "the next session: again")
		T.clean(w)
	end
	do
		local w, m, b = world()
		sit(b, "Food")
		w:advance(SIT + 1)
		b:clickOn(card(b).x)
		w:advance(0.5)
		ok(not up(b), "the x closes it")
		eq(offer(b).Why("eat"), "not now", "the x is a Not now")
		T.clean(w)
	end
	do
		local w, m, b = world()
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(up(b), "shown")
		stand(b)
		w:advance(600)
		b = w:reload(b)
		quiet(b)
		T.settle(w)
		w:advance(90) -- (the Mage's next beacon)
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "within the hour after a reload: no")
		eq(offer(b).Why("eat"), "hour", "the hour is saved")
		T.clean(w)
	end
end)

test("eats offer: Order opens the Eats order screen on the Mage with the stack chosen; an order ends the cards", function()
	if not T.HAVE_UI then return end
	local w, m, b = world({ class = "PRIEST" })
	b:setBag(5349, 10) -- conjured food: water only
	sit(b, "Drink")
	w:advance(SIT + 1)
	local c = card(b)
	ok(c and up(b), "shown")
	if not c then T.clean(w) return end
	b:clickOn(c.order)
	w:advance(0.5)
	ok(not up(b), "the card goes")
	ok(b.W.UI.IsShown(), "the Wuber window is open")
	local hc = homeCard(b)
	ok(hc and hc.isOpen == true, "the Eats card on Ride home is open")
	local st = hc and hc.shop and hc.shop.st
	ok(st and st.mode == "sheet", "on the order sheet")
	eq(st and st.mage, b.W.Key(m.player.name), "of the Mage who delivers")
	eq(st and st.water, 1, "one stack of water chosen")
	eq(st and st.food, 0, "no food")
	-- an order on the go: no card until it is done
	b.W.UI.Toggle(false)
	local id = b.W.Eats.PlaceOrder(b.W.Key(m.player.name), { { item = "w", stacks = 1 } })
	w:advance(1)
	ok(id ~= nil, "an order is placed")
	eq(offer(b).Why("eat", true), "order", "no card while an order runs")
	eq(offer(b).Why("hello", true), "order", "nor the hello card")
	ok(b.W.Char().eatsOffer and b.W.Char().eatsOffer.ordered == true, "ordering: the hello card never again")
	T.clean(w)
end)

test("eats offer: the settings under Wuber Eats, on by default; off: no card and no mark", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	b.W.UI.OpenSettings("eats")
	w:advance(0.5)
	local st = b.W.UI.settings
	local offers = st and st.controls and st.controls.eatsOffers
	local marks = st and st.controls and st.controls.eatsMark
	ok(offers ~= nil, "Food and water offers is in Settings")
	ok(marks ~= nil, "Show when Mages are delivering is in Settings")
	if not (offers and marks) then T.clean(w) return end
	local eatsSw = st.controls.eatsOff
	ok(eatsSw and offers:GetTop() <= eatsSw:GetBottom() and marks:GetTop() <= eatsSw:GetBottom(), "both under Wuber Eats")
	eq(offers.on, true, "offers on by default")
	eq(marks.on, true, "the mark on by default")
	b:scrollIntoView(offers)
	w:advance(0.2)
	b:clickOn(offers)
	w:advance(0.2)
	eq(b.W.db.eatsOffers, false, "offers off (saved)")
	b:scrollIntoView(marks)
	w:advance(0.2)
	b:clickOn(marks)
	w:advance(0.5)
	eq(b.W.db.eatsMark, false, "the mark off (saved)")
	b.W.UI.CloseSettings(true)
	b.W.UI.Toggle(false)
	w:advance(1)
	ok(not markUp(b), "no mark with its setting off")
	sit(b, "Food")
	w:advance(SIT + 1)
	ok(not up(b), "no card with offers off")
	eq(offer(b).Why("eat"), "setting", "the reason")
	T.clean(w)
end)

test("eats offer: never in a fight, an instance, a ride, a flight, a booking, over the window or another card; a fight takes it away", function()
	if not T.HAVE_UI then return end
	local function blocked(name, set)
		local w, m, b = world()
		set(b, w)
		sit(b, "Food")
		w:advance(SIT + 1)
		ok(not up(b), "never " .. name)
		T.clean(w)
	end
	blocked("in a fight", function(b)
		b.env.InCombatLockdown = function() return true end
		b.env.UnitAffectingCombat = function() return true end
	end)
	blocked("in an instance", function(b) b.player.instance = "party" end)
	blocked("during a ride", function(b)
		b.W.ride = { status = "requested", driver = "anita", driverName = "Anita", dest = "Stormwind", price = 5000 }
	end)
	blocked("on a flight", function(b) b.env.UnitOnTaxi = function() return true end end)
	blocked("with the Wuber window open", function(b) b.W.UI.Toggle(true) end)
	blocked("with another Wuber card up", function(b)
		local other = b.env.CreateFrame("Frame", "WuberNextStopCard", b.env.UIParent)
		other:SetSize(260, 90)
		other:SetPoint("TOP", b.env.UIParent, "TOP", 0, -140)
		other:Show()
	end)
	-- shown, then a fight: it goes
	local w, m, b = world()
	sit(b, "Food")
	w:advance(SIT + 1)
	ok(up(b), "shown")
	b.env.InCombatLockdown = function() return true end
	b.env.UnitAffectingCombat = function() return true end
	b:fire("PLAYER_REGEN_DISABLED")
	w:advance(0.5)
	ok(not up(b), "a fight takes it away")
	T.clean(w)
	-- shown, then the window: it goes
	w, m, b = world()
	sit(b, "Food")
	w:advance(SIT + 1)
	ok(up(b), "shown")
	b.W.UI.Toggle(true)
	w:advance(0.5)
	ok(not up(b), "the window takes it away")
	T.clean(w)
	-- the big round button where the card would go: clear of it
	w, m, b = world({ screenW = 1365, screenH = 768 })
	local big = b.env.CreateFrame("Button", "WuberDriveButton", b.env.UIParent)
	big:SetSize(120, 120)
	big:SetPoint("TOP", b.env.UIParent, "TOP", 0, -120)
	big:Show()
	sit(b, "Food")
	w:advance(SIT + 1)
	local c = card(b)
	ok(c and up(b), "shown")
	ok(c and not overlaps(c, big), "clear of the big round button")
	T.clean(w)
end)

test("eats offer: nothing is sent to anyone, no chat line, no whisper, no sound", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	local sends, sounds = 0, 0
	local env = b.env
	local CLICK = 856 -- the game's own button click, played on the player's own click of any Wuber button
	local function wrap(tbl, name, sound)
		if type(tbl) == "table" and type(tbl[name]) == "function" then
			local o = tbl[name]
			tbl[name] = function(...)
				if not sound then sends = sends + 1 elseif (...) ~= CLICK then sounds = sounds + 1 end
				return o(...)
			end
		end
	end
	wrap(env.C_ChatInfo, "SendAddonMessage")
	wrap(env, "SendAddonMessage")
	wrap(env, "SendChatMessage")
	wrap(env, "PlaySound", true)
	wrap(env, "PlaySoundFile", true)
	local whispers0, chat0 = #w.whispers, #(w.chatPosts or {})
	-- shown and closed in one frame, so nothing else of Wuber's runs in between
	ok(offer(b).Try("eat", true), "shown")
	eq(sounds, 0, "showing makes no sound")
	b:clickOn(card(b).notNow)
	eq(sends, 0, "no addon message or chat line")
	eq(sounds, 0, "no sound but the game's own button click")
	eq(#w.whispers, whispers0, "no whisper")
	eq(#(w.chatPosts or {}), chat0, "no chat post")
	T.clean(w)
end)

test("eats offer: Wuber Eats is here: the first time a Mage is open, then once a day on a new opening, 3 times in all, never after an order", function()
	if not T.HAVE_UI then return end
	local L
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	local b = T.rider(w, BUYER, { class = "WARRIOR" })
	quiet(m)
	quiet(b)
	T.settle(w)
	w:advance(30)
	ok(not up(b), "no Mage open: no card")
	openMage(w, m)
	w:advance(10)
	ok(up(b), "the first time a Mage is open: the hello card")
	local c = card(b)
	if not c then T.clean(w) return end
	L = b.W.L
	eq(E.text(c.title), L["Wuber Eats: a Mage delivers food and water to you."], "the hello title")
	eq(E.text(c.line), L["Order from Wuber, and a Mage brings it wherever you are."], "the hello line")
	eq(E.text(c.brand), "Wuber Eats", "Wuber Eats at the top")
	eq(E.text(c.order.label), L["Order"], "Order")
	eq(E.text(c.notNow.label), L["Not now"], "Not now")
	eq(b.W.Char().eatsOffer.hello, 1, "counted once")
	b:clickOn(c.notNow)
	w:advance(1)
	-- the Mage stops and opens again the same day: no
	m.W.Eats.SetDelivering(false)
	w:advance(200)
	b = w:reload(b)
	quiet(b)
	T.settle(w)
	m.W.Eats.SetDelivering(true)
	w:advance(30)
	ok(not up(b), "not again the same day")
	-- a day later, a Mage newly opens: the second time
	local d = b.W.Char().eatsOffer
	d.helloAt, d.at = d.helloAt - DAY - 5, d.at - DAY - 5
	m.W.Eats.SetDelivering(false)
	w:advance(200)
	ok(not up(b), "nothing when the Mage stops")
	m.W.Eats.SetDelivering(true)
	w:advance(30)
	ok(up(b), "a day later, a Mage newly open: again")
	eq(b.W.Char().eatsOffer.hello, 2, "two times")
	b:clickOn(card(b).x)
	-- the third time, then never a fourth
	for i = 3, 4 do
		d = b.W.Char().eatsOffer
		d.helloAt, d.at = d.helloAt - DAY - 5, d.at - DAY - 5
		b = w:reload(b)
		quiet(b)
		T.settle(w)
		m.W.Eats.SetDelivering(false)
		w:advance(200)
		m.W.Eats.SetDelivering(true)
		w:advance(30)
		if i == 3 then
			ok(up(b), "a third time")
			b:clickOn(card(b).x)
		else
			ok(not up(b), "never a fourth time")
			eq(offer(b).Why("hello", true), "hello done", "3 times in all")
		end
	end
	T.clean(w)
	-- Order on the hello card: the order screen (the Mages' list), and never the hello card again
	do
		local w2 = T.newWorld()
		local m2 = E.mage(w2, MAGE)
		local b2 = T.rider(w2, BUYER, { class = "WARRIOR" })
		quiet(m2)
		quiet(b2)
		T.settle(w2)
		openMage(w2, m2)
		w2:advance(10)
		ok(up(b2), "shown")
		b2:clickOn(card(b2).order)
		w2:advance(0.5)
		ok(b2.W.UI.IsShown(), "the window is open")
		local hc = homeCard(b2)
		ok(hc and hc.isOpen == true, "on the Eats card's order screen")
		eq(b2.W.Char().eatsOffer.ordered, true, "they ordered: never again")
		T.clean(w2)
	end
	-- never for a Mage
	do
		local w3 = T.newWorld()
		local m3 = E.mage(w3, MAGE)
		local m4 = E.mage(w3, BUYER)
		quiet(m3)
		quiet(m4)
		T.settle(w3)
		openMage(w3, m3)
		w3:advance(30)
		ok(not up(m4), "never for a Mage")
		T.clean(w3)
	end
end)

test("eats offer: the Wuber Eats mark beside the minimap button while a Mage is open, with its count, tip and click", function()
	if not T.HAVE_UI then return end
	local w, m, b = world({ closed = true })
	w:advance(2)
	ok(not markUp(b), "no mark with no Mage open")
	openMage(w, m)
	w:advance(2)
	ok(markUp(b), "the mark while a Mage is open")
	local mk = mark(b)
	if not mk then T.clean(w) return end
	eq(E.text(mk.count), "1", "the number of Mages")
	local btn = b.env.WuberMinimapButton
	local mm = b.env.Minimap
	ok(btn and H.visible(btn), "the minimap button shows")
	ok(not overlaps(mk, btn), "beside the button, not over it")
	-- never over the minimap (its round face)
	local mx, my = mm:GetCenter()
	local kx, ky = mk:GetCenter()
	local r = mm:GetWidth() / 2
	local d = math.sqrt((kx - mx) ^ 2 + (ky - my) ^ 2)
	ok(d >= r + mk:GetWidth() / 2 - 0.5, "never over the minimap")
	ok(math.abs(kx) < 1e6 and kx - mk:GetWidth() / 2 >= 0 and kx + mk:GetWidth() / 2 <= b.env.UIParent:GetWidth() + 0.5, "on the screen")
	-- the tip
	eq(offer(b).MarkTip(), b.W.Plural(1, "Wuber Eats: %d Mage delivering. Click to order.", "Wuber Eats: %d Mages delivering. Click to order."), "its tip")
	-- a click opens the order screen
	b:clickOn(mk)
	w:advance(0.5)
	ok(b.W.UI.IsShown(), "a click opens the window")
	local hc = homeCard(b)
	ok(hc and hc.isOpen == true, "on the Eats order screen")
	-- the Mage stops: it goes
	m.W.Eats.SetDelivering(false)
	w:advance(200)
	ok(not markUp(b), "gone when no Mage is open")
	T.clean(w)
end)

test("eats offer: the mark keeps clear of another addon's minimap button", function()
	if not T.HAVE_UI then return end
	local w, m, b = world()
	w:advance(2)
	local mk = mark(b)
	ok(mk and markUp(b), "shown")
	if not mk then T.clean(w) return end
	-- another addon's button exactly where the mark is
	local other = b.env.CreateFrame("Button", "LibDBIcon10_Other", b.env.Minimap)
	other:SetSize(31, 31)
	local x, y = mk:GetCenter()
	local mx, my = b.env.Minimap:GetCenter()
	other:SetPoint("CENTER", b.env.Minimap, "CENTER", x - mx, y - my)
	other:Show()
	offer(b).RefreshMark()
	w:advance(1)
	ok(not (H.visible(mk) and overlaps(mk, other)), "never over another addon's button")
	T.clean(w)
end)

test("eats offer: the card fits its words in English, German and Korean at the smallest and largest window", function()
	if not T.HAVE_UI then return end
	for _, loc in ipairs({ "enUS", "deDE", "koKR" }) do
		for _, size in ipairs({ { 1024, 768 }, { 2560, 1440 } }) do
			for _, who in ipairs({ { "WARRIOR", "Food" }, { "PRIEST", "Drink" } }) do
				local w, m, b = world({ locale = loc, screenW = size[1], screenH = size[2], class = who[1] })
				sit(b, who[2])
				w:advance(SIT + 1)
				local c = card(b)
				ok(c and up(b), loc .. " shown")
				if c then
					local top, bottom = c:GetTop(), c:GetBottom()
					for _, part in ipairs({ c.brand, c.mark, c.title, c.line, c.order, c.notNow, c.x }) do
						if H.visible(part) then
							ok(part:GetTop() <= top + 0.5 and part:GetBottom() >= bottom - 0.5, loc .. ": a part stays inside the card")
							ok(part:GetLeft() >= c:GetLeft() - 0.5 and part:GetRight() <= c:GetRight() + 0.5, loc .. ": inside the card's width")
						end
					end
					ok(not overlaps(c.order, c.notNow), loc .. ": the buttons do not overlap")
					ok(not overlaps(c.title, c.x), loc .. ": the title clear of the x")
					ok(c:GetLeft() >= 0 and c:GetTop() <= b.env.UIParent:GetHeight() + 0.5, loc .. ": on screen")
				end
				T.clean(w)
			end
		end
	end
end)

test("eats offer: never the word free, in any language", function()
	local keys = { "Hungry? A Mage can bring you food.", "Thirsty? A Mage can bring you water.", "A Mage can bring you food and water.",
		"Wuber Eats: a Mage delivers food and water to you.", "Order from Wuber, and a Mage brings it wherever you are.",
		"Food and water offers", "Show when Mages are delivering", "Wuber Eats: %d Mage delivering. Click to order.",
		"Wuber Eats: %d Mages delivering. Click to order." }
	local FREE = { enUS = "free", deDE = "kostenlos", frFR = "gratuit", esES = "gratis", esMX = "gratis", ptBR = "grátis", ruRU = "бесплат",
		koKR = "무료", zhCN = "免费", zhTW = "免費" }
	for _, k in ipairs(keys) do ok(not k:lower():find("free", 1, true), "no free in " .. k) end
	for _, loc in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local f = io.open(H.root .. "/Wuber/Locales/" .. loc .. ".lua", "rb")
		local text = f and f:read("*a") or ""
		if f then f:close() end
		for _, k in ipairs(keys) do
			local esc = k:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
			local v = text:match('\nL%["' .. esc .. '"%] = "([^\n]*)"')
			ok(v ~= nil, loc .. " has " .. k)
			if v then ok(not v:lower():find(FREE[loc], 1, true), loc .. ": never free in " .. k) end
		end
	end
end)
