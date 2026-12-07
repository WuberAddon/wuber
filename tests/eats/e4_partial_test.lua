-- E4 (job 4909): a Mage with 1-19 water/food (or all stock reserved) must not be listed as having stock ready
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE, BUYER = T.ANA, T.BEA

test("zz4909 partial: a Mage with 1-19 water (or all stock reserved) is not listed as having stock ready", function()
	if not T.HAVE_UI then return end
	-- 2.6.0 Mage (no maxWater/maxFood) with 19 water is not listed on the buyer's list or card
	local w = T.newWorld()
	local b = T.rider(w, BUYER, { class = "WARRIOR", level = 60 })
	T.settle(w)
	local mapID = b.env.C_Map.GetBestMapForUnit("player")
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~19~0~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w:advance(1)
	local Shop = b.W.Mod("UI.Eats.Shop")
	eq(#Shop.listed(), 0, "19 water (under 1 stack of 20): not listed")
	local card = E.card(b, 300)
	ok(not (card and card:IsShown()), "19 water: card does not show")
	-- 20 water (1 full stack): now listed
	b:fire("CHAT_MSG_ADDON", b.W.PREFIX, "E~1~e1~1~H~20~0~5000~" .. tostring(mapID) .. "~0", "CHANNEL", MAGE)
	w:advance(1)
	eq(#Shop.listed(), 1, "20 water (1 full stack): listed")
	T.clean(w)

	-- Mage with 20 water and 1 accepted 1-stack order (20 reserved) beacons 0 available water and readyWater = 0
	local w2 = T.newWorld()
	local m2 = E.mage(w2, MAGE, { level = 60, spells = { 10140, 28612 } })
	local b2 = T.rider(w2, BUYER, { class = "WARRIOR", level = 60 })
	T.settle(w2)
	m2:setBag(5350, 20)
	m2.W.Eats.SignUp()
	m2.W.Eats.SetDelivering(true)
	w2:advance(3)
	eq((b2.W.Eats.Couriers()[1] or {}).water, 20, "before accept: beacon reports 20 available water")
	local id = b2.W.Eats.PlaceOrder(b2.W.Key(MAGE), { { item = 5350, stacks = 1 } })
	w2:advance(1)
	ok(m2.W.Eats.AcceptOrder(id), "accepted 1-stack order (reserves 20 water)")
	w2:advance(m2.W.Eats.EATS.BEACON_EVERY + 2)
	local c2 = b2.W.Eats.Couriers()[1]
	eq(c2 and c2.water, 0, "after reserving 20 of 20 water: beacon reports 0 available water")
	eq(c2 and c2.readyWater, 0, "after reserving 20 of 20 water: readyWater bitmask is 0")
	T.clean(w2)
end)
