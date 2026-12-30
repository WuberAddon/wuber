-- Wuber Eats E5: when a kind disappears from the order sheet (e.g. a 2.6.0 Mage runs out of water),
-- any stacks already selected for that kind are zeroed so they are not ordered unseen.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats sheet stale"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

test("eats sheet stale: stacks of a kind the Mage no longer offers are zeroed and not ordered unseen", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "PRIEST", level = 37 })
	T.settle(w)
	local mapID = b.env.C_Map.GetBestMapForUnit("player")
	-- 2.6.0 Mage beacon: 40 water, 40 food (no rank fields -> cannot make to order when bags hit 0)
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w:advance(1)
	local card = E.card(b, 320)
	card.open(true)
	w:advance(0.5)
	ok(card.shop.rows[1] and T.H.visible(card.shop.rows[1]), "Mage row")
	b:clickOn(card.shop.rows[1]) -- (3.0.0: one stack of water is chosen)
	b:clickOn(card.shop.addWater)
	eq(card.shop.st.water, 2, "2 water stacks picked")
	-- Mage runs out of water (0 water, 40 food)
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~0~40~6000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w:advance(1)
	b.W.Eats.RefreshCard()
	eq(card.shop.st.water, 0, "water stacks zeroed when water is no longer offered")
	local sawWater = false
	for _, s in ipairs(E.words(card)) do if s == b.W.L["Water"] then sawWater = true end end
	eq(sawWater, false, "the water section is gone from the sheet")
	eq(T.H.visible(card.shop.order), false, "Order button hides when no stacks remain")
	-- Also add 1 food stack and place the order: only food is sent, no stale water
	w:advance(2.2) -- (2.9.9: her fee went up with that beacon; long enough to read it, tests/v2961/mage_fee_test.lua)
	b:clickOn(card.shop.addFood)
	b:clickOn(card.shop.order)
	w:advance(1)
	local o = b.W.Eats.MyOrder()
	ok(o ~= nil, "order placed with remaining food stack")
	if o then
		eq(#o.rows, 1, "only one row sent")
		eq(b.W.Eats.IsConjured(o.rows[1].item), "food", "sent row is food, not stale water")
		eq(o.rows[1].stacks, 1, "1 stack of food")
	end
	T.clean(w)
end)

test("eats sheet stale: dropping food while at 6 total stacks immediately re-enables water +", function()
	if not T.HAVE_UI then return end
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR", level = 37 })
	T.settle(w)
	local mapID = b.env.C_Map.GetBestMapForUnit("player")
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~40~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w:advance(1)
	local card = E.card(b, 320)
	card.open(true)
	b:clickOn(card.shop.rows[1])
	for _ = 1, 3 do b:clickOn(card.shop.addWater) end
	for _ = 1, 3 do b:clickOn(card.shop.addFood) end
	eq(card.shop.total(), 6, "at 6 stacks")
	eq(card.shop.addWater.inactive, true, "water + inactive at 6 stacks")
	-- Food disappears from the Mage's beacon
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~40~0~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	eq(card.shop.st.food, 0, "food stacks zeroed")
	eq(card.shop.addWater.inactive, false, "water + immediately active again on the same draw")
	T.clean(w)
end)
