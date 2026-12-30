-- 2.9.9, Wuber Eats: an order asks at most the fee the buyer could read. A fee that has only just risen under the player's hand
-- orders nothing: the sheet says so and shows the new one, and the next press orders at it. "Order again" begins with the fee
-- just paid; a dearer one is told first. (3.0.0: its button always says the fee of now, so a dearer one that has stood there counts.)
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 mage fee"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, OTHER, BUYER = T.ANA, T.CAL, T.BEA
local ROWS = { { item = "w", stacks = 1 } }
local READ = 2.2
if not T.HAVE_UI then return end

-- a buyer with the order sheet of a Mage open, one stack picked
local function sheet()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR", level = 37 })
	T.settle(w)
	local map = b.env.C_Map.GetBestMapForUnit("player")
	local c = { w = w, b = b, W = b.W, L = b.W.L }
	function c.fee(copper, who)
		b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~" .. copper .. "~" .. tostring(map) .. "~0", "CHANNEL", who or MAGE)
		w:advance(0.1)
		if c.card then b.W.Eats.RefreshCard() end
	end
	c.fee(5000)
	w:advance(1)
	c.card = E.card(b, 320)
	c.card.open(true)
	w:advance(0.5)
	b:clickOn(c.card.shop.rows[1])
	b:clickOn(c.card.shop.addWater)
	function c.label() return E.text(c.card.shop.order.label) end
	function c.press() b:clickOn(c.card.shop.order) w:advance(0.05) end
	function c.live()
		local o = b.W.Eats.MyOrder()
		return o and o.state == "waiting" and o.fee or nil
	end
	w:advance(3)
	ok(c.label():find("50s", 1, true), "setup: the button says 50s: " .. c.label())
	return c
end

test("2961 mage fee: a fee that has just risen orders nothing, is told, and the next press orders at it", function()
	local c = sheet()
	c.fee(99900)
	c.press()
	eq(c.live(), nil, "nothing is ordered")
	ok(E.says(c.card, c.L["Their price has just changed."]), "the buyer is told")
	ok(c.label():find("9g", 1, true), "the button says the new fee: " .. c.label())
	c.press()
	eq(c.live(), nil, "a double-click orders nothing either")
	ok(E.says(c.card, c.L["Their price has just changed."]), "and the words stay")
	c.w:advance(0.7)
	c.press()
	eq(c.live(), 99900, "the second look orders")
	T.clean(c.w)
end)

test("2961 mage fee: a rise that has been there to read orders at the first press", function()
	local c = sheet()
	c.fee(6000)
	c.w:advance(READ)
	c.press()
	eq(c.live(), 6000, "ordered")
	T.clean(c.w)
end)

test("2961 mage fee: a fee that has just gone down orders at the first press", function()
	local c = sheet()
	c.fee(3000)
	c.press()
	eq(c.live(), 3000, "ordered")
	T.clean(c.w)
end)

test("2961 mage fee: a fee that rises again after it was told is told again", function()
	local c = sheet()
	c.fee(6000)
	c.press()
	eq(c.live(), nil, "setup: told once")
	c.w:advance(0.5)
	c.fee(99900)
	c.w:advance(0.3)
	c.press()
	eq(c.live(), nil, "nothing is ordered")
	T.clean(c.w)
end)

test("2961 mage fee: another Mage the buyer picks, dearer than the first, takes the order at the first press", function()
	local c = sheet()
	c.fee(9000, OTHER)
	local sh = c.card.shop
	sh.goBack()
	c.W.Eats.RefreshCard()
	local row
	for i, m in ipairs(sh.shownMages) do if m.id == c.W.Key(OTHER) then row = sh.rows[i] end end
	c.b:clickOn(row)
	if sh.total() == 0 then c.b:clickOn(sh.addWater) end
	ok(c.label():find("90s", 1, true), "setup: the other Mage's sheet: " .. c.label())
	c.w:advance(0.5) -- (3.0.0: sooner it is the second press of a double-click on the name)
	c.press()
	eq(c.live(), 9000, "ordered")
	T.clean(c.w)
end)

-- a buyer who has just been served at 50s: the strip with the stars and Order again
local function served()
	local w, m, b, id = E.accepted()
	E.trade(w, m, b)
	local c = { w = w, m = m, b = b, L = b.W.L, first = id }
	c.paid = b.W.Eats.Order(id).fee
	c.card = E.card(b, 320)
	w:advance(0.5)
	c.again = nil
	local function find(f)
		for _, kid in ipairs({ f:GetChildren() }) do
			if kid.wuberStrip then c.again = kid.wuberStrip.again end
			find(kid)
		end
		if f.wuberStrip then c.again = f.wuberStrip.again end
	end
	find(c.card)
	ok(c.again and T.H.visible(c.again), "setup: Order again shows")
	m:setBag(5350, 40)
	m:setBag(5349, 20)
	function c.fee(copper)
		m.W.Eats.SetFee(copper)
		for _ = 1, 700 do -- (3.0.0: up to the moment it is heard; the button says it from then on)
			for _, x in ipairs(b.W.Eats.Couriers()) do if x.key == b.W.Key(MAGE) and x.fee == copper then return b.W.Eats.RefreshCard() end end
			w:advance(0.05)
		end
		error("setup: her fee is not heard")
	end
	function c.press() b:clickOn(c.again) w:advance(0.05) end
	function c.live()
		local o = b.W.Eats.MyOrder()
		return o and o.id ~= id and o.state == "waiting" and o.fee or nil
	end
	return c
end

test("2961 mage fee: Order again at the fee just paid goes at the first press", function()
	local c = served()
	c.fee(c.paid)
	c.press()
	eq(c.live(), c.paid, "ordered")
	T.clean(c.w)
end)

test("2961 mage fee: Order again when her fee has gone up: told first, then on the button, then ordered", function()
	local c = served()
	c.fee(c.paid + 90000)
	c.press()
	eq(c.live(), nil, "nothing is ordered")
	ok(E.says(c.card, c.L["Their price has just changed."]), "the buyer is told")
	ok(E.text(c.again.label):find(c.b.W.Money(c.paid + 90000), 1, true), "the button says the fee: " .. E.text(c.again.label))
	c.press()
	eq(c.live(), nil, "a double-click orders nothing")
	c.w:advance(0.7)
	c.press()
	eq(c.live(), c.paid + 90000, "the next press orders")
	T.clean(c.w)
end)

test("2961 mage fee: Order again when the dearer fee has been on the button long enough to be read orders at the first press (3.0.0)", function()
	local c = served()
	c.fee(c.paid + 90000)
	c.w:advance(READ)
	c.press()
	eq(c.live(), c.paid + 90000, "ordered")
	T.clean(c.w)
end)

test("2961 mage fee: Order again when her fee has gone down goes at the first press", function()
	local c = served()
	c.fee(100)
	c.press()
	eq(c.live(), 100, "ordered")
	T.clean(c.w)
end)

test("2961 mage fee: an order placed with a limit is refused above it, and one without a limit is as before", function()
	local c = sheet()
	local Eb, key = c.b.W.Eats, c.b.W.Key(MAGE)
	c.fee(6000)
	local id, why, fee = Eb.PlaceOrder(key, ROWS, 5000)
	eq(id, nil, "refused") eq(why, "fee", "why") eq(fee, 6000, "the fee of now")
	ok(Eb.PlaceOrder(key, ROWS), "no limit given: ordered")
	T.clean(c.w)
end)
