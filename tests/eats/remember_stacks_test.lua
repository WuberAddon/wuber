-- Wuber Eats next (#1052 item 2): Remember buyer's last stack counts on the order sheet
-- (counts only in WuberDB, no names/positions; clamped to EATS.MAX_STACKS and what the chosen Mage offers).
-- Loaded by tests/run.lua with its helper table T; lua5.1 tests/run.lua "eats remember stacks"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE1, MAGE2, BUYER = T.ANA, T.CAL, T.BEA

local function setupWorld(saved)
	local w = T.newWorld()
	local m1 = E.mage(w, MAGE1, { level = 60, spells = { 5504, 587 } })
	local m2 = E.mage(w, MAGE2, { level = 60, spells = { 5504 } })
	local b = T.rider(w, BUYER, { class = "WARRIOR", saved = saved and { Wuber = saved } or nil })
	T.settle(w)
	b.W.db.helperNudgeOff = true -- (the card about the Helper comes after a while and would lie over the card of Eats)
	m1:setBag(5350, 40)
	m1:setBag(5349, 40)
	m1.W.Eats.SignUp()
	m1.W.Eats.SetDelivering(true)
	m2:setBag(5350, 40)
	m2.W.Eats.SignUp()
	m2.W.Eats.SetDelivering(true)
	w:advance(3)
	return w, m1, m2, b
end

local function openSheetFor(w, b, card, mageKey)
	if not card.isOpen then
		card.open(true) -- (2.8.0, the V4 design: no hidden tap on the card; its open does what the tap did)
		w:advance(0.1)
	end
	local sh = card.shop
	for i, c in ipairs(sh.shownMages or {}) do
		if c.key == mageKey then
			b:clickOn(sh.rows[i])
			w:advance(0.1)
			return sh
		end
	end
	return sh
end

test("eats remember stacks: order sheet pre-fills last ordered counts (counts only, persists across reload)", function()
	if not T.HAVE_UI then return end
	local w, m1, _, b = setupWorld()
	local card = E.card(b, 320)
	local sh = openSheetFor(w, b, card, b.W.Key(MAGE1))
	eq(sh.st.mode, "sheet", "opened order sheet")
	eq(sh.st.water, 1, "fresh sheet starts at 1 water (3.0.0: one stack, so Order is there at once)")
	eq(sh.st.food, 0, "fresh sheet starts at 0 food")

	-- Buyer clicks +1 water and +1 food, then Orders
	b:clickOn(sh.addWater)
	b:clickOn(sh.addFood)
	b:clickOn(sh.order)
	w:advance(0.5)
	ok(b.W.Eats.MyOrder() ~= nil, "order placed")

	-- SavedVariables stores counts only (no names or positions)
	local saved = b.env.WuberDB and b.env.WuberDB.eatsLastStacks
	ok(type(saved) == "table", "WuberDB.eatsLastStacks saved")
	eq(saved.waterStacks, 2, "saved waterStacks = 2")
	eq(saved.foodStacks, 1, "saved foodStacks = 1")
	local nKeys = 0
	for k in pairs(saved) do
		nKeys = nKeys + 1
		ok(k == "waterStacks" or k == "foodStacks", "only waterStacks and foodStacks stored: " .. tostring(k))
	end
	eq(nKeys, 2, "exactly 2 keys stored")

	-- Reload buyer, wait for Mage beacons, open sheet for MAGE1 again -> pre-filled 2 water, 1 food, Order button visible
	b = w:reload(b)
	T.settle(w)
	w:advance(65)
	local card2 = E.card(b, 320)
	local sh2 = openSheetFor(w, b, card2, b.W.Key(MAGE1))
	eq(sh2.st.water, 2, "pre-filled water = 2 after reload")
	eq(sh2.st.food, 1, "pre-filled food = 1 after reload")
	ok(H.visible(sh2.order), "Order button immediately visible when pre-filled > 0")

	-- Open sheet for MAGE2 who only offers water -> water = 2, food = 0
	b:clickOn(card2.back) -- (2.8.0, the V4 design: Back is the small one at the top of the card)
	w:advance(0.1)
	local sh3 = openSheetFor(w, b, card2, b.W.Key(MAGE2))
	eq(sh3.st.water, 2, "water = 2 for water-only Mage")
	eq(sh3.st.food, 0, "food = 0 for water-only Mage")
	T.clean(w)
end)

test("eats remember stacks: corrupted or over-cap saved counts are clamped safely", function()
	if not T.HAVE_UI then return end
	local w, _, _, b = setupWorld({ eatsLastStacks = { waterStacks = 99, foodStacks = 5 } })
	local card = E.card(b, 320)
	local sh = openSheetFor(w, b, card, b.W.Key(MAGE1))
	ok(sh.st.water >= 0 and sh.st.food >= 0, "non-negative counts")
	ok(sh.st.water + sh.st.food <= b.W.Eats.EATS.MAX_STACKS, "clamped to MAX_STACKS (6)")
	eq(sh.st.water, 6, "water clamped to 6")
	eq(sh.st.food, 0, "food clamped to 0 when water already fills cap")

	b:clickOn(card.back) -- (2.8.0, the V4 design: Back is the small one at the top of the card)
	w:advance(0.1)
	b.env.WuberDB.eatsLastStacks = { waterStacks = -4, foodStacks = "bad" }
	local sh2 = openSheetFor(w, b, card, b.W.Key(MAGE1))
	eq(sh2.st.water, 1, "negative water is nothing saved: the one stack every sheet starts with")
	eq(sh2.st.food, 0, "non-numeric food clamped to 0")
	T.clean(w)
end)
