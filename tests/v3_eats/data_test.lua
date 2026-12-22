-- Version 3, the part "eats": Mod.Data of the Ride home card, of the offers and of an order's map, for every state they have, asked of
-- real Mages and real orders in the fake game. No window is built. Loaded by tests/run.lua.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
local WATER, FOOD = 5350, 5349

-- a rider, and mages (0 to 3) who deliver what opts.bags holds (water and food)
local function world(opts)
	opts = opts or {}
	local w, ms = T.newWorld({ tradeOrder = "real" }), {}
	for i, name in ipairs({ MAGE, "Cara Lee", "Dov Mars" }) do
		if i <= (opts.mages or 1) then ms[i] = E.mage(w, name, { spells = opts.spells or { 5504, 587 }, spot = opts.spot }) end
	end
	local b = T.rider(w, BUYER, { class = opts.class or "PRIEST" })
	T.settle(w)
	for _, m in ipairs(ms) do
		for item, n in pairs(opts.bags or { [WATER] = 40, [FOOD] = 20 }) do m:setBag(item, n) end
		m.W.Eats.SignUp()
		m.W.Eats.SetDelivering(true)
	end
	w:advance(5)
	return w, b, ms
end
local function card(c, arg, out) return c.W.Mod("UI.Eats.Card").Data(arg, out) end
local function offer(c, arg, out) return c.W.Mod("UI.Eats.Offer").Data(arg, out) end
local function track(c, role, out) return c.W.Mod("UI.Eats.Tracker").Data({ role = role }, out) end
local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

test("v3 eats data: no Mage, no order: no card", function()
	local w, b = world({ mages = 0 })
	eq(card(b).view, nil)
	done(w)
end)

test("v3 eats data: the first look names what a Mage brings and how many there are", function()
	local w, b = world({ mages = 2 })
	local d = card(b, { card = 4 })
	eq(d.view, "first")
	eq(d.line, "A Mage can bring you food and water.")
	eq(d.count, "2 Mages delivering") eq(d.all.label, "See all") eq(d.all.act, "all")
	eq(d.water.label, "Order water")
	eq(d.food.label, "Order food")
	eq(d.water.act, "order")
	eq(d.water.arg.card, 4, "a click knows its card")
	eq(d.water.arg.water, true) eq(d.water.arg.food, nil)
	eq(d.food.arg.food, true) eq(d.food.arg.water, nil)
	eq(d.back, nil) eq(d.start, nil) eq(d.trouble, nil) eq(d.note, nil)
	done(w)
end)

test("v3 eats data: one Mage with water only: no Order food", function()
	local w, b = world({ bags = { [WATER] = 40 }, spells = { 5504 } })
	local d = card(b)
	eq(d.count, "Ana Smith \194\183 In your zone \194\183 50s", "the one Mage by name") eq(d.all, nil)
	ok(d.water, "Order water")
	eq(d.food, nil)
	done(w)
end)

test("v3 eats data: the order screen has a way back, an order on its way has none, one put away gives the first look", function()
	local w, b, ms = world()
	eq(card(b, { open = true }).view, "order")
	eq(card(b, { open = true }).back.act, "back")
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	local d = card(b)
	eq(d.view, "order", "waiting") eq(d.back, nil, "waiting: nothing to go back to")
	ms[1].W.Eats.DeclineOrder(id)
	w:advance(1)
	d = card(b, {}, d)
	eq(d.view, "order", "declined: its card stays until it is put away")
	eq(d.back.label, "Back")
	d = card(b, { dismissed = id }, d)
	eq(d.view, "first", "put away")
	eq(d.back, nil, "a field that no longer applies is gone from the same table")
	done(w)
end)

test("v3 eats data: orders that are not getting through are said, with what the login check found behind it", function()
	local w, b = world({ mages = 0 })
	b.W.Eats.SilentText = function() return "silent" end
	local d = card(b)
	eq(d.view, "first") eq(d.trouble, "silent")
	ok(type(d.troubleTip) == "string" and d.troubleTip ~= "", "the check's answers")
	eq(d.count, nil, "no Mage is counted") eq(d.water, nil)
	b.W.Eats.probe = nil
	eq(card(b, nil, d).troubleTip, nil, "no check, no answers")
	done(w)
end)

test("v3 eats data: a ride, the card setting and Eats switched off each take the card away", function()
	local w, b = world()
	eq(card(b).view, "first")
	b.W.db.eatsCard = false
	eq(card(b).view, nil, "the card setting")
	b.W.db.eatsCard = nil
	b.W.db.eatsOff = true
	eq(card(b).view, nil, "Eats off")
	b.W.db.eatsOff = nil
	local kit = b.W.Mod("UI.Kit")
	kit.rideActive = function() return true end
	eq(card(b).view, nil, "a ride")
	done(w)
end)

test("v3 eats data: a Mage starts, or reads why not, or has the console", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spells = { 5504 } })
	T.settle(w)
	local d = card(m)
	eq(d.view, "first") eq(d.picture, "mage")
	eq(d.line, "Deliver it with Wuber Eats: riders order from you, and you set your own fee.")
	eq(d.start.label, "Start delivering") eq(d.start.off, nil) eq(d.note, nil)
	eq(d.water, nil) eq(d.count, nil)
	eq(card(m, { mage = true }).view, "console", "opened from Settings")
	m.W.Eats.CanDeliver = function() return false, "spell" end
	d = card(m, nil, d)
	eq(d.start.off, "Learn Conjure Water or Conjure Food to deliver.")
	eq(d.note, d.start.off, "the reason can be read without a click")
	m.W.Eats.CanDeliver = function() return true end
	m:setBag(WATER, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	eq(card(m, nil, d).view, "console")
	done(w)
end)

test("v3 eats data: an offer says what is wanted, with its own picture and its own button", function()
	local w, b = world()
	local d = offer(b, { moment = "eat", kinds = { food = true } })
	eq(d.title, "Hungry? A Mage can bring you food.") eq(d.picture, "hungry") eq(d.order.label, "Order food") eq(d.line, "1 Mage delivering")
	d = offer(b, { moment = "fight", kinds = { water = true } }, d)
	eq(d.title, "Thirsty? A Mage can bring you water.") eq(d.picture, "thirsty") eq(d.order.label, "Order water")
	d = offer(b, { moment = "eat", kinds = { food = true, water = true } }, d)
	eq(d.title, "A Mage can bring you food and water.") eq(d.picture, "here") eq(d.order.label, "Order")
	d = offer(b, { moment = "hello" }, d)
	eq(d.title, "A Mage can bring you food and water.") eq(d.picture, "here") eq(d.order.label, "Order")
	eq(d.line, "Order from Wuber, and a Mage brings it wherever you are.")
	eq(d.order.act, "order") eq(d.notNow.act, "notNow") eq(d.notNow.label, "Not now")
	done(w)
end)

test("v3 eats data: the map of an order knows both sides, and nothing before the Mage said yes", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE, { spot = { mapID = 1454, x = 0.25, y = 0.75, zone = "Orgrimmar", sub = "" } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", spot = { mapID = 1454, x = 0.50, y = 0.50, zone = "Orgrimmar", sub = "" } })
	T.settle(w)
	m:setBag(WATER, 40)
	m.W.Eats.SignUp()
	m.W.Eats.SetDelivering(true)
	w:advance(3)
	eq(track(b, "buyer").id, nil, "no order")
	eq(track(m, "mage").id, nil)
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	eq(track(b, "buyer").id, nil, "still waiting")
	m.W.Eats.AcceptOrder(id)
	w:advance(3)
	local d = track(b, "buyer")
	eq(d.id, id)
	ok(d.name:find(MAGE, 1, true), "the Mage's name: " .. tostring(d.name))
	eq(d.pin and d.pin.map, 1454) eq(d.pin and d.pin.alpha, 1)
	ok(d.pin and math.abs(d.pin.x - 0.25) < 0.02 and math.abs(d.pin.y - 0.75) < 0.02, "where the Mage is")
	ok(tostring(d.estimate):find("^About %d+ yards%."), "how far: " .. tostring(d.estimate))
	d = track(m, "mage")
	eq(d.id, id)
	eq(d.pin and d.pin.map, 1454, "the Mage sees the buyer")
	eq(d.joke, nil, "jokes are the buyer's") eq(d.asking, nil)
	b.W.Eats.PinView = function() return { state = "zone", line = "elsewhere" } end
	d = track(b, "buyer")
	eq(d.pin, nil) eq(d.line, "elsewhere")
	b.W.Eats.MyOrder = function() return nil end
	d = track(b, "buyer", d)
	eq(d.id, nil) eq(d.line, nil) eq(d.name, nil)
	done(w)
end)

test("v3 eats data: a Mage waits a moment for the buyer's place, then reads that the game does not share it", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	local Eats, at = m.W.Eats, m.env.GetTime()
	Eats.ActiveOrder = function() return { id = "x", state = "accepted", buyerName = BUYER, acceptedAt = at } end
	Eats.PinView = function() return { state = "wait" } end
	local d = track(m, "mage")
	ok(d.asking and d.asking > 4, "asking: " .. tostring(d.asking)) eq(d.away, nil)
	w:advance(5)
	d = track(m, "mage", d)
	eq(d.asking, nil) eq(d.away, "Position not shared by the game here")
	done(w)
end)

-- the same question twice: the same answer, in the same table, and nothing sent or written
test("v3 eats data: asking changes nothing", function()
	local w, b, ms = world()
	local id = b.W.Eats.PlaceOrder(b.W.Key(MAGE), { { item = "w", stacks = 1 } })
	w:advance(1)
	ms[1].W.Eats.AcceptOrder(id)
	w:advance(2)
	local sent, saved = #b.fired, table.concat(E.keys(b.W.db), " ")
	for _ = 1, 3 do
		local out = card(b)
		eq(card(b, nil, out), out)
		out = track(b, "buyer")
		eq(track(b, "buyer", out), out)
		out = offer(b, { moment = "hello" })
		eq(offer(b, { moment = "hello" }, out), out)
	end
	eq(#b.fired, sent, "nothing was fired")
	eq(table.concat(E.keys(b.W.db), " "), saved, "nothing was saved")
	done(w)
end)
