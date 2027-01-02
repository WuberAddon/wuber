-- The usual order of a rider's drivers, for a place and in the "All" list: open before paused, then the price. Nothing else a driver says of
-- themselves moves them: releases 2.6.3 to 4.2.0 may claim a gold mark and a proof of it (fields 25 and 34 of a D), and it puts nobody first.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local BASE = {
	"D", "1", "Ratchet", "1413", "500", "500", "15000", "Svc", "open",
	"1", "4", "", "3.0.3", "", "0", "1", "", "1",
	"", "", "", "", "", "", "", "", "",
}

local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 36 do f[i] = BASE[i] or "" end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 15000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	f[24] = o.rank and tostring(o.rank) or ""
	f[27], f[36] = o.mark or "", o.proof or ""
	f[31] = o.world or ""
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end

local function rider()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	return w, r
end

test("price order: the drivers for a place stand in the usual order in every list, and their fares and counts are as they said, whatever mark they claim", function()
	local offer
	for _, mark in ipairs({ "", "1" }) do
		local w, r = rider()
		local W = r.W
		beacon(w, "Norm Cheap", { price = 15000, rank = 5 })
		beacon(w, "Norm Dear", { price = 16000, rank = 12 })
		beacon(w, "Gold Dear", { price = 19500, rank = 3, mark = mark, proof = mark })
		beacon(w, "Gold Mid", { price = 18000, rank = 8, mark = mark, proof = mark })
		beacon(w, "Norm Paused", { price = 15500, state = "paused" }) -- (a price of its own: at one price W.TieRank decides)
		beacon(w, "Gold Paused", { price = 19000, state = "paused", mark = mark, proof = mark })

		-- OpenFor(place): close fares share, so W.TieRank says who is first (tests/v2961/close_fares_test.lua): the same with the claims as without
		offer = offer or names(W.DriverList.OpenFor("Ratchet"))
		eq(names(W.DriverList.OpenFor("Ratchet")), offer, "OpenFor is the same with the claims")
		eq(names(W.DriverList.Sorted("best")):match("^[^,]+,[^,]+,[^,]+,[^,]+"), "Norm Cheap,Norm Dear,Gold Mid,Gold Dear", "the list \"best\": price order")

		-- Sorted(price) and W.DriversSorted(): the cheaper first
		eq(names(W.DriverList.Sorted("price")), "Norm Cheap,Norm Paused,Norm Dear,Gold Mid,Gold Paused,Gold Dear", "Sorted(price) goes by the price")
		eq(names(W.DriversSorted()), "Norm Cheap,Norm Paused,Norm Dear,Gold Mid,Gold Paused,Gold Dear", "DriversSorted goes by the price")

		-- Sorted(ready): open->busy->paused, price inside each
		eq(names(W.DriverList.Sorted("ready")), "Norm Cheap,Norm Dear,Gold Mid,Gold Dear,Norm Paused,Gold Paused", "Sorted(ready): price order among drivers in the same state")

		-- UI.Drivers() by price: open->paused, price inside each
		local uiAll = W.UI.Drivers(nil, "price")
		eq(names(uiAll), "Norm Cheap,Norm Dear,Gold Mid,Gold Dear,Norm Paused,Gold Paused", "UI.Drivers: price order among drivers in the same state")

		-- fares and counts as said
		eq(#uiAll, 6)
		local byName = {}
		for _, d in ipairs(uiAll) do byName[d.name] = d end
		eq(byName["Gold Dear"].price, 19500)
		eq(byName["Gold Dear"].rank, 3)
		eq(byName["Norm Cheap"].price, 15000)
		eq(byName["Norm Cheap"].rank, 5)
		T.clean(w)
	end
end)

test("price order: the All list goes by the price across places, whatever mark a driver claims", function()
	for _, mark in ipairs({ "", "1" }) do
		local w, r = rider()
		local W = r.W
		beacon(w, "Ratchet Cheap", { dest = "Ratchet", price = 15000 })
		beacon(w, "Org Mid", { dest = "Orgrimmar", price = 16000 })
		beacon(w, "Booty Gold", { dest = "Booty Bay", price = 19500, mark = mark, proof = mark })
		beacon(w, "Org Gold", { dest = "Orgrimmar", price = 18500, mark = mark })
		eq(names(W.DriversSorted()), "Ratchet Cheap,Org Mid,Org Gold,Booty Gold", "All list (DriversSorted)")
		eq(names(W.UI.Drivers(nil, "price")), "Ratchet Cheap,Org Mid,Org Gold,Booty Gold", "All list (UI.Drivers)")
		eq(names(W.UI.Drivers()), "Ratchet Cheap,Org Mid,Org Gold,Booty Gold", "the rider's own order, Best, too")
		T.clean(w)
	end
end)

test("price order: whatever stands in the fields of the mark, a dearer driver is not first", function()
	for _, c in ipairs({ { "1", "" }, { "", "1" }, { "0", "0" }, { "x", "\194\160" }, { ("9"):rep(40), ("z"):rep(40) } }) do
		local w, r = rider()
		local W = r.W
		beacon(w, "Cheap Plain", { price = 15000 })
		beacon(w, "Dear One", { price = 24000, mark = c[1], proof = c[2] })
		beacon(w, "Dear Two", { price = 25000, mark = c[2], proof = c[1] })
		for _, list in ipairs({ W.DriverList.OpenFor("Ratchet"), W.DriversSorted(), W.UI.Drivers() }) do
			eq(names(list), "Cheap Plain,Dear One,Dear Two", "'" .. c[1] .. "', '" .. c[2] .. "'")
		end
		T.clean(w)
	end
end)
