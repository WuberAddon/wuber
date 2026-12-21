local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local E = dofile(T.dir .. "/eats/lib.lua")(T)

test("v292 pi Eats.Items: rank swap at same total fires EATS stock", function()
	local w = T.newWorld()
	local m = E.mage(w, "Anita Lift")
	T.settle(w)

	local bags = { [8078] = 20 } -- 20 Rank 6 water
	local function fakeCount(id) return bags[id] or 0 end
	if type(m.env.C_Item) == "table" and m.env.C_Item.GetItemCount then
		m.env.C_Item.GetItemCount = fakeCount
	end
	m.env.GetItemCount = fakeCount

	local n0 = E.fired(m, "EATS")
	m:setBag(12345, 1) -- trigger BAG_UPDATE_DELAYED
	w:advance(1)
	ok(E.fired(m, "EATS") > n0, "baseline bag update fired EATS stock")
	eq(m.W.Eats.Stock().rows[1].id, 8078, "rank 6 water in stock")

	local unchanged = E.fired(m, "EATS")
	m:setBag(12345, 2) -- no conjured stock change
	w:advance(1)
	eq(E.fired(m, "EATS"), unchanged, "unchanged stock does not fire EATS stock")

	local before = E.fired(m, "EATS")
	bags = { [8079] = 20 } -- replaced with 20 Rank 7 water (same water total)
	m:setBag(12345, 3) -- trigger BAG_UPDATE_DELAYED
	w:advance(1)
	eq(m.W.Eats.Stock().rows[1].id, 8079, "rank 7 water in stock")
	ok(E.fired(m, "EATS") > before, "EATS stock fired when water rank changed at same total")
	T.clean(w)
end)
