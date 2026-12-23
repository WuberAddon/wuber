-- VIG drivers first for a place (and the "All" list): usual order inside each group;
-- a revoked proof, a claim without one or an unheard flag not first; price, trust and counts untouched.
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

test("vig_first: VIG drivers list first for a place, usual order kept inside each group", function()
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

	-- OpenFor(place) uses "best", what a booking asks by itself: VIG first (2.9.8: also a dearer one)
	-- (inside each group close fares share, so W.TieRank says which of the two is first: tests/v2961/close_fares_test.lua)
	local offer = names(W.DriverList.OpenFor("Ratchet"))
	local vigs, norms = offer:match("^(Vig %a+,Vig %a+),(Norm %a+,Norm %a+)$")
	ok(vigs and norms, "OpenFor puts both VIGs first: " .. offer)
	eq(names(W.DriverList.Sorted("best")):match("^[^,]+,[^,]+,[^,]+,[^,]+"), "Vig Mid,Vig Dear,Norm Cheap,Norm Dear", "the list \"best\": price order inside each group")

	-- Sorted(price) and W.DriversSorted(): VIG first, cheaper first (then name) inside each group
	eq(names(W.DriverList.Sorted("price")), "Vig Mid,Vig Paused,Vig Dear,Norm Cheap,Norm Paused,Norm Dear", "Sorted(price) puts VIG first, price order inside each group")
	eq(names(W.DriversSorted()), "Vig Mid,Vig Paused,Vig Dear,Norm Cheap,Norm Paused,Norm Dear", "DriversSorted puts VIG first, price order inside each group")

	-- Sorted(ready): open->busy->paused, VIG first and price inside each
	eq(names(W.DriverList.Sorted("ready")), "Vig Mid,Vig Dear,Norm Cheap,Norm Dear,Vig Paused,Norm Paused", "Sorted(ready) puts VIG first among drivers in the same state")

	-- UI.Drivers(): open->paused, VIG first and price inside each
	local uiAll = W.UI.Drivers()
	eq(names(uiAll), "Vig Mid,Vig Dear,Norm Cheap,Norm Dear,Vig Paused,Norm Paused", "UI.Drivers puts VIG first among drivers in the same state")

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

test("vig_first: All list puts VIG drivers first across places", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Ratchet Cheap", { dest = "Ratchet", price = 5000, state = "open" })
	beacon(w, "Org Mid", { dest = "Orgrimmar", price = 6000, state = "open" })
	beacon(w, "Booty Vig", { dest = "Booty Bay", price = 9500, state = "open", vig = "1" })
	beacon(w, "Org Vig", { dest = "Orgrimmar", price = 8500, state = "open", vig = "1" })
	V.mark(W, "Booty Vig")
	V.mark(W, "Org Vig")

	eq(names(W.DriversSorted()), "Org Vig,Booty Vig,Ratchet Cheap,Org Mid", "All list (DriversSorted) puts VIG first across places")
	eq(names(W.UI.Drivers()), "Org Vig,Booty Vig,Ratchet Cheap,Org Mid", "All list (UI.Drivers) puts VIG first across places")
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
