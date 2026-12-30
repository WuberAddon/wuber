-- (3.0.0) A VIG mark puts nobody first, for a place or in the "All" list: proven, revoked, claimed without a proof or unheard, each
-- goes by the usual order; price, trust and counts untouched.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR
local V = dofile(T.dir .. "/lib/vig.lua")

local BASE = {
	"D", "1", "Ratchet", "1413", "500", "500", "15000", "Svc", "open",
	"1", "4", "", "2.8.0", "", "0", "1", "", "1",
	"", "", "", "", "", "", "", "", "",
}

local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 31 do f[i] = BASE[i] or "" end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 15000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	f[24] = o.rank and tostring(o.rank) or ""
	f[27] = o.vig or ""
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

test("vig_first: VIG drivers stand in the usual order for a place", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Norm Cheap", { dest = "Ratchet", price = 15000, state = "open", rank = 5 })
	beacon(w, "Norm Dear", { dest = "Ratchet", price = 16000, state = "open", rank = 12 })
	beacon(w, "Vig Dear", { dest = "Ratchet", price = 19500, state = "open", rank = 3, vig = "1" })
	beacon(w, "Vig Mid", { dest = "Ratchet", price = 18000, state = "open", rank = 8, vig = "1" })
	V.mark(W, "Vig Dear")
	V.mark(W, "Vig Mid")
	beacon(w, "Norm Paused", { dest = "Ratchet", price = 15500, state = "paused", vig = "" }) -- (a price of its own: at one price W.TieRank decides)
	beacon(w, "Vig Paused", { dest = "Ratchet", price = 19000, state = "paused", vig = "1" })
	V.mark(W, "Vig Paused")

	-- OpenFor(place): close fares share, so W.TieRank says who is first (tests/v2961/close_fares_test.lua): the same with no mark at all
	local offer, real = names(W.DriverList.OpenFor("Ratchet")), W.IsVig
	W.IsVig = function() return false end
	eq(offer, names(W.DriverList.OpenFor("Ratchet")), "OpenFor is the same without the marks")
	W.IsVig = real
	eq(names(W.DriverList.Sorted("best")):match("^[^,]+,[^,]+,[^,]+,[^,]+"), "Norm Cheap,Norm Dear,Vig Mid,Vig Dear", "the list \"best\": price order")

	-- Sorted(price) and W.DriversSorted(): the cheaper first
	eq(names(W.DriverList.Sorted("price")), "Norm Cheap,Norm Paused,Norm Dear,Vig Mid,Vig Paused,Vig Dear", "Sorted(price) goes by the price")
	eq(names(W.DriversSorted()), "Norm Cheap,Norm Paused,Norm Dear,Vig Mid,Vig Paused,Vig Dear", "DriversSorted goes by the price")

	-- Sorted(ready): open->busy->paused, price inside each
	eq(names(W.DriverList.Sorted("ready")), "Norm Cheap,Norm Dear,Vig Mid,Vig Dear,Norm Paused,Vig Paused", "Sorted(ready): price order among drivers in the same state")

	-- UI.Drivers() by price: open->paused, price inside each
	local uiAll = W.UI.Drivers(nil, "price")
	eq(names(uiAll), "Norm Cheap,Norm Dear,Vig Mid,Vig Dear,Norm Paused,Vig Paused", "UI.Drivers: price order among drivers in the same state")

	-- Price, trust (rank), and counts are untouched
	eq(#uiAll, 6, "count untouched")
	local byName = {}
	for _, d in ipairs(uiAll) do byName[d.name] = d end
	eq(byName["Vig Dear"].price, 19500, "VIG price untouched")
	eq(byName["Vig Dear"].rank, 3, "VIG rank untouched")
	eq(byName["Norm Cheap"].price, 15000, "non-VIG price untouched")
	eq(byName["Norm Cheap"].rank, 5, "non-VIG rank untouched")
	T.clean(w)
end)

test("vig_first: All list goes by the price across places, VIG or not", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Ratchet Cheap", { dest = "Ratchet", price = 15000, state = "open" })
	beacon(w, "Org Mid", { dest = "Orgrimmar", price = 16000, state = "open" })
	beacon(w, "Booty Vig", { dest = "Booty Bay", price = 19500, state = "open", vig = "1" })
	beacon(w, "Org Vig", { dest = "Orgrimmar", price = 18500, state = "open", vig = "1" })
	V.mark(W, "Booty Vig")
	V.mark(W, "Org Vig")

	eq(names(W.DriversSorted()), "Ratchet Cheap,Org Mid,Org Vig,Booty Vig", "All list (DriversSorted)")
	eq(names(W.UI.Drivers(nil, "price")), "Ratchet Cheap,Org Mid,Org Vig,Booty Vig", "All list (UI.Drivers)")
	eq(names(W.UI.Drivers()), "Ratchet Cheap,Org Mid,Org Vig,Booty Vig", "the rider's own order, Best, too")
	T.clean(w)
end)

test("vig_first: driver whose VIG flag is unheard is not listed first", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Cheap Plain", { dest = "Ratchet", price = 15000, state = "open" })
	beacon(w, "Dear Unheard", { dest = "Ratchet", price = 24000, state = "open", vig = "" })
	beacon(w, "Dear Zero", { dest = "Ratchet", price = 25000, state = "open", vig = "0" })

	eq(W.IsVig(W.Key("Dear Unheard")), false, "unheard flag is not VIG")
	eq(W.IsVig(W.Key("Dear Zero")), false, "zero flag is not VIG")
	eq(names(W.DriverList.OpenFor("Ratchet")), "Cheap Plain,Dear Unheard,Dear Zero", "unheard drivers stay in normal order")
	eq(names(W.DriversSorted()), "Cheap Plain,Dear Unheard,Dear Zero", "DriversSorted keeps unheard drivers in normal order")
	eq(names(W.UI.Drivers()), "Cheap Plain,Dear Unheard,Dear Zero", "UI.Drivers keeps unheard drivers in normal order")
	T.clean(w)
end)

test("vig_first: a claim without a proof is listed by its price, not first", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Cheap Plain", { dest = "Ratchet", price = 5000, state = "open" })
	beacon(w, "Dear Claim", { dest = "Ratchet", price = 8000, state = "open", vig = "1" })
	eq(W.IsVig(W.Key("Dear Claim")), false, "a claim alone is not VIG")
	eq(names(W.DriverList.OpenFor("Ratchet")), "Cheap Plain,Dear Claim", "OpenFor")
	eq(names(W.DriversSorted()), "Cheap Plain,Dear Claim", "DriversSorted")
	eq(names(W.UI.Drivers()), "Cheap Plain,Dear Claim", "UI.Drivers")
	T.clean(w)
end)

test("vig_first: a revoked proof (W.VIG_REVOKED) counts no more and is not listed first", function()
	local w, r = rider()
	local W = r.W
	V.use(W)
	local text, serial = V.proof(TESTCHAR)
	W.VIG_REVOKED = { [serial] = true }

	eq(W.UnlockVig(text), false, "revoked proof cannot unlock")
	W.db.vig = true
	W.db.vigProofs = { [W.myKey] = text }
	W.InitDB()
	eq(W.VigFlag(), nil, "a revoked proof in the saved data claims nothing")
	eq(W.IsVig(W.myKey), false, "revoked self is not VIG")

	-- Put self in W.drivers as a dear driver alongside a cheaper non-VIG driver
	beacon(w, "Cheap Other", { dest = "Ratchet", price = 15000, state = "open", world = "A" })
	W.drivers[W.myKey] = {
		key = W.myKey, name = TESTCHAR, dest = "Ratchet", price = 19000,
		state = "open", heard = W.drivers[W.Key("Cheap Other")].heard, seats = 4, queue = 0,
	}
	eq(names(W.DriversSorted()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in DriversSorted")
	eq(names(W.UI.Drivers()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in UI.Drivers")

	W.VIG_REVOKED = {}
	T.clean(w)
end)
