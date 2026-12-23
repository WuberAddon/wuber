-- 2.9.8, Wuber Eats: picking a Mage on her row agrees to the fee that row has had long enough to be read, as the Order button
-- does (tests/v2961/mage_fee_test.lua). A fee that rose as the row was tapped is not ordered at by a press half a second later:
-- the sheet says so, and the next press orders. A fee that has been there, and a lower one, order at the first press.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "2961 mage row"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA
if not T.HAVE_UI then return end

-- a buyer with the list of Mages open: one Mage at 50s
local function list()
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR", level = 37 })
	T.settle(w)
	local map = b.env.C_Map.GetBestMapForUnit("player")
	local c = { w = w, b = b, L = b.W.L }
	function c.fee(copper)
		b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~" .. copper .. "~" .. tostring(map) .. "~0", "CHANNEL", MAGE)
	end
	c.fee(5000)
	w:advance(1)
	c.card = E.card(b, 320)
	c.card.open(true)
	w:advance(3)
	local sh = c.card.shop
	ok(E.text(sh.rows[1].label):find("50s", 1, true), "setup: the row says 50s: " .. E.text(sh.rows[1].label))
	function c.pick()
		b:clickOn(sh.rows[1])
		if sh.total() == 0 then b:clickOn(sh.addWater) end
		w:advance(0.5)
	end
	function c.press() b:clickOn(sh.order) w:advance(0.05) end
	function c.live()
		local o = b.W.Eats.MyOrder()
		return o and o.state == "waiting" and o.fee or nil
	end
	return c
end

for _, drawn in ipairs({ false, true }) do
	test("2961 mage row: a fee that rose as the row was tapped" .. (drawn and ", drawn already," or "") .. " orders nothing, is told, and the next press orders", function()
		local c = list()
		c.fee(99900)
		if drawn then c.b.W.Eats.RefreshCard() c.w:advance(0.3) end
		c.pick()
		ok(E.text(c.card.shop.order.label):find("9g", 1, true), "setup: the button says the new fee")
		c.press()
		eq(c.live(), nil, "nothing is ordered")
		ok(E.says(c.card, c.L["Their price has just changed."]), "the buyer is told")
		c.w:advance(0.7)
		c.press()
		eq(c.live(), 99900, "the next press orders")
		T.clean(c.w)
	end)
end

test("2961 mage row: a fee that rose while the row was there to read orders at the first press", function()
	local c = list()
	c.fee(9000)
	c.b.W.Eats.RefreshCard()
	c.w:advance(2.5)
	c.pick()
	c.press()
	eq(c.live(), 9000, "ordered")
	T.clean(c.w)
end)

test("2961 mage row: a fee that has just gone down orders at the first press", function()
	local c = list()
	c.fee(3000)
	c.pick()
	c.press()
	eq(c.live(), 3000, "ordered")
	T.clean(c.w)
end)
