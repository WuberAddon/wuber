-- VIG status never changes the order of local or cross-place driver lists.
-- Keep proof handling, price, rank and count checks alongside the ordering checks.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR
local V = dofile(T.dir .. "/lib/vig.lua")

local BASE = {
	"D", "1", "Ratchet", "1413", "500", "500", "5000", "Svc", "open",
	"1", "4", "", "2.8.0", "", "0", "1", "", "1",
	"", "", "", "", "", "", "", "", "",
}

local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 31 do f[i] = BASE[i] or "" end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 5000)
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

test("vig_first: all drivers at one place share the same fare order regardless of VIG", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Norm Cheap", { dest = "Ratchet", price = 5000, state = "open", rank = 5 })
	beacon(w, "Norm Dear", { dest = "Ratchet", price = 6000, state = "open", rank = 12 })
	beacon(w, "Vig Dear", { dest = "Ratchet", price = 9500, state = "open", rank = 3, vig = "1" })
	beacon(w, "Vig Mid", { dest = "Ratchet", price = 8000, state = "open", rank = 8, vig = "1" })
	V.mark(W, "Vig Dear")
	V.mark(W, "Vig Mid")
	beacon(w, "Norm Paused", { dest = "Ratchet", price = 5500, state = "paused", vig = "" }) -- (a price of its own: at one price W.TieRank decides)
	beacon(w, "Vig Paused", { dest = "Ratchet", price = 9000, state = "paused", vig = "1" })
	V.mark(W, "Vig Paused")

	ok(W.IsVig("Vig Dear") and W.IsVig("Vig Mid") and W.IsVig("Vig Paused"), "all three marks are active")
	local open = "Norm Cheap,Norm Dear,Vig Mid,Vig Dear"
	local byState = open .. ",Norm Paused,Vig Paused"
	local byPrice = "Norm Cheap,Norm Paused,Norm Dear,Vig Mid,Vig Paused,Vig Dear"
	eq(names(W.DriverList.OpenFor("Ratchet")), open, "bookable drivers in fare order")
	eq(names(W.DriverList.Sorted("best")), byState, "best sorts by state then fare")
	eq(names(W.DriverList.Sorted("price")), byPrice, "price includes paused drivers at their fare")
	eq(names(W.DriversSorted()), byPrice, "all drivers in fare order")
	eq(names(W.DriverList.Sorted("ready")), byState, "ready sorts by state then fare")
	local uiAll = W.UI.Drivers()
	eq(names(uiAll), byState, "cards show the same order within each state")

	-- Price, trust (rank), and counts are untouched
	eq(#uiAll, 6, "count untouched")
	local byName = {}
	for _, d in ipairs(uiAll) do byName[d.name] = d end
	eq(byName["Vig Dear"].price, 9500, "VIG price untouched")
	eq(byName["Vig Dear"].rank, 3, "VIG rank untouched")
	eq(byName["Norm Cheap"].price, 5000, "non-VIG price untouched")
	eq(byName["Norm Cheap"].rank, 5, "non-VIG rank untouched")
	T.clean(w)
end)

test("vig_first: All list sorts by fare across places regardless of VIG", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Ratchet Cheap", { dest = "Ratchet", price = 5000, state = "open" })
	beacon(w, "Org Mid", { dest = "Orgrimmar", price = 6000, state = "open" })
	beacon(w, "Booty Vig", { dest = "Booty Bay", price = 9500, state = "open", vig = "1" })
	beacon(w, "Org Vig", { dest = "Orgrimmar", price = 8500, state = "open", vig = "1" })
	V.mark(W, "Booty Vig")
	V.mark(W, "Org Vig")

	local expected = "Ratchet Cheap,Org Mid,Org Vig,Booty Vig"
	eq(names(W.DriversSorted()), expected, "all places in fare order")
	eq(names(W.UI.Drivers()), expected, "cards across places in fare order")
	T.clean(w)
end)

test("vig_first: a VIG mark cannot break an equal-fare tie", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Twin One", { price = 5000 })
	beacon(w, "Twin Two", { price = 5000 })
	local list = W.DriversSorted()
	eq(#list, 2, "two equal fares")
	local expected = names(list)
	local second = list[2].name
	V.mark(W, second)
	ok(W.IsVig(second), "the second driver now has the mark")
	eq(names(W.DriversSorted()), expected, "price tie unchanged")
	eq(names(W.DriverList.OpenFor("Ratchet")), expected, "booking tie unchanged")
	eq(names(W.UI.Drivers()), expected, "card tie unchanged")
	T.clean(w)
end)

test("vig_first: driver whose VIG flag is unheard is not listed first", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Cheap Plain", { dest = "Ratchet", price = 5000, state = "open" })
	beacon(w, "Dear Unheard", { dest = "Ratchet", price = 8000, state = "open", vig = "" })
	beacon(w, "Dear Zero", { dest = "Ratchet", price = 9000, state = "open", vig = "0" })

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
	beacon(w, "Cheap Other", { dest = "Ratchet", price = 5000, state = "open", world = "A" })
	W.drivers[W.myKey] = {
		key = W.myKey, name = TESTCHAR, dest = "Ratchet", price = 9000,
		state = "open", heard = W.drivers[W.Key("Cheap Other")].heard, seats = 4, queue = 0,
	}
	eq(names(W.DriversSorted()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in DriversSorted")
	eq(names(W.UI.Drivers()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in UI.Drivers")

	W.VIG_REVOKED = {}
	T.clean(w)
end)
