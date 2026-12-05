-- Wuber Eats E2, the Mage's stock (Wuber/Eats/Items.lua): counted from the bags by the 14 conjured ids (never saved);
-- names come late (GET_ITEM_INFO_RECEIVED) and read "Conjured water" / "Conjured food" until then; when no id is ever
-- found in the bags the Mage sets Water ready / Food ready by hand and the menu says "Ready now", never a count (design
-- U1). Loaded by tests/run.lua with its helper table T; lua tests/run.lua "eats stock"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local E = dofile(T.dir .. "/eats/lib.lua")(T)
local MAGE = T.ANA

local WATER = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 }
local FOOD = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 }

local function one()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	return w, m
end

test("eats stock: contract (registered, deps, header, public names)", function()
	local W, w = T.contract("Eats.Items", "tests/eats/stock_test.lua", {
		["W.Eats.ITEMS"] = "table", ["W.Eats.Stock"] = "function", ["W.Eats.ItemName"] = "function",
		["W.Eats.SetReady"] = "function", ["W.Eats.StockText"] = "function", ["W.Eats.StockField"] = "function",
	})
	eq(#W.Eats.ITEMS.water, 7, "7 waters")
	eq(#W.Eats.ITEMS.food, 7, "7 foods")
	T.clean(w)
end)

test("eats stock: counts from the fake bag for the 14 ids", function()
	local w, m = one()
	local Eats = m.W.Eats
	if not (type(Eats) == "table" and type(Eats.Stock) == "function") then ok(false, "Eats.Stock is there") return end
	local s = Eats.Stock()
	eq(s.water, 0, "no water")
	eq(s.food, 0, "no food")
	local wantW, wantF = 0, 0
	for i, id in ipairs(WATER) do m:setBag(id, i * 2) wantW = wantW + i * 2 end
	for i, id in ipairs(FOOD) do m:setBag(id, i * 3) wantF = wantF + i * 3 end
	s = Eats.Stock()
	eq(s.water, wantW, "every water id counted")
	eq(s.food, wantF, "every food id counted")
	eq(#s.rows, 14, "one row per id in the bags")
	for _, r in ipairs(s.rows) do ok(r.count > 0 and (r.kind == "water" or r.kind == "food"), "row " .. tostring(r.id)) end
	eq(Eats.StockText("water"), tostring(wantW), "the menu shows the count")
	eq(Eats.StockField("water"), wantW, "the beacon carries the count")
	m:setBag(12345, 50) -- not conjured
	eq(Eats.Stock().water, wantW, "other items never count")
	T.clean(w)
end)

test("eats stock: names arrive late (GET_ITEM_INFO_RECEIVED); Conjured water / Conjured food until then", function()
	local w = T.newWorld()
	local m = E.mage(w, MAGE)
	T.settle(w)
	local Eats = m.W.Eats
	if not (type(Eats) == "table" and type(Eats.ItemName) == "function") then ok(false, "Eats.ItemName is there") return end
	local L = m.W.L
	local id = 8078 -- an id nothing asked about yet
	eq(Eats.ItemName(id), L["Conjured water"], "water: the fallback name first")
	eq(Eats.ItemName(8076), L["Conjured food"], "food: the fallback name first")
	local before = E.fired(m, "EATS")
	w:advance(1)
	eq(Eats.ItemName(id), "Conjured Sparkling Water", "the game's name once it arrived")
	eq(Eats.ItemName(8076), "Conjured Sweet Roll", "and the food's")
	ok(E.fired(m, "EATS") > before, "EATS fired so the console redraws")
	T.clean(w)
end)

test("eats stock: no id found = the by-hand toggles and Ready now; a found id hides them", function()
	local w, m = one()
	local Eats = m.W.Eats
	if not (type(Eats) == "table" and type(Eats.SetReady) == "function") then ok(false, "Eats.SetReady is there") return end
	local L = m.W.L
	local s = Eats.Stock()
	eq(s.byHand, true, "no conjured id in the bags: by hand")
	eq(Eats.StockText("water"), "", "nothing ready: no words")
	eq(Eats.StockField("water"), 0, "nothing ready: 0 on the beacon")
	eq(Eats.SetReady("water", true), true, "Water ready by hand")
	eq(Eats.StockText("water"), L["Ready now"], "Ready now, never a count")
	eq(Eats.StockField("water"), "r", "the beacon says ready")
	eq(Eats.StockText("food"), "", "food not ready")
	eq(Eats.SetReady("food", true), true, "Food ready by hand")
	eq(Eats.StockText("food"), L["Ready now"], "Ready now")
	Eats.SetReady("food", false)
	eq(Eats.StockField("food"), 0, "food off again")
	m:setBag(5350, 20)
	s = Eats.Stock()
	eq(s.byHand, false, "an id found: counts from the bags")
	eq(Eats.SetReady("water", true), false, "the toggles are gone")
	eq(Eats.StockText("water"), "20", "the count")
	m:setBag(5350, 0)
	eq(Eats.Stock().byHand, false, "once found, the bags count for the session (0 is 0, not by hand)")
	eq(Eats.StockField("water"), 0, "0 water")
	T.clean(w)
end)

test("eats stock: nothing about stock is saved", function()
	local w, m = one()
	local Eats = m.W.Eats
	if not (type(Eats) == "table" and type(Eats.SetReady) == "function") then ok(false, "Eats.SetReady is there") return end
	local before = {}
	for _, k in ipairs(E.keys(m.W.db)) do before[k] = true end
	Eats.SignUp()
	Eats.SetReady("water", true)
	Eats.SetDelivering(true)
	m:setBag(5350, 40)
	Eats.Stock()
	Eats.ItemName(5350)
	w:advance(65)
	for _, k in ipairs(E.keys(m.W.db)) do
		local low = before[k] and "" or k:lower() -- (only keys the Eats actions added)
		ok(not (low:find("stock", 1, true) or low:find("ready", 1, true) or low:find("bag", 1, true)
			or low:find("water", 1, true) or low:find("food", 1, true) or low:find("deliver", 1, true)), "saved key " .. k)
	end
	T.clean(w)
end)
