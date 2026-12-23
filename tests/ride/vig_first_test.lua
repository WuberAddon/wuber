-- VIG drivers first for a place (and the "All" list): usual order inside each group;
-- revoked code or unheard flag not first; price, trust and counts untouched.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR

local BASE = {
	"D", "1", "Ratchet", "1413", "500", "500", "15000", "Svc", "open",
	"1", "4", "", "2.8.0", "", "0", "1", "", "1",
	"", "", "", "", "", "", "", "", "",
}

local function beacon(w, name, o)
	o = o or {}
	local f = {}
	for i = 1, 27 do f[i] = BASE[i] or "" end
	f[3] = o.dest or f[3]
	f[7] = tostring(o.price or 15000)
	f[9] = o.state or "open"
	f[11] = tostring(o.seats or 4)
	f[15] = tostring(o.queue or 0)
	f[18] = o.starter or "1"
	f[24] = o.rank and tostring(o.rank) or ""
	f[27] = o.vig or ""
	w:inject(name, table.concat(f, "~"), "CHANNEL")
	w:advance(0.5)
end

local function names(list)
	local out = {}
	for i, d in ipairs(list) do out[i] = d.name end
	return table.concat(out, ",")
end

local function vigHash(code)
	local norm = code:upper():gsub("[^A-Z0-9]", "")
	local s = "wuber-vig:" .. norm
	local h1, h2 = 0, 0
	for i = 1, #s do
		local b = s:byte(i)
		h1 = (h1 * 131 + b) % 2147483647
		h2 = (h2 * 137 + b) % 2147483629
	end
	return h1, h2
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
	beacon(w, "Norm Cheap", { dest = "Ratchet", price = 15000, state = "open", rank = 5 })
	beacon(w, "Norm Dear", { dest = "Ratchet", price = 16000, state = "open", rank = 12 })
	beacon(w, "Vig Dear", { dest = "Ratchet", price = 19500, state = "open", rank = 3, vig = "1" })
	beacon(w, "Vig Mid", { dest = "Ratchet", price = 18000, state = "open", rank = 8, vig = "1" })
	beacon(w, "Norm Paused", { dest = "Ratchet", price = 15000, state = "paused", vig = "" })
	beacon(w, "Vig Paused", { dest = "Ratchet", price = 19000, state = "paused", vig = "1" })

	-- OpenFor(place) uses "best": VIG first, then usual best order inside each group
	local open = W.DriverList.OpenFor("Ratchet")
	eq(names(open), "Vig Mid,Vig Dear,Norm Dear,Norm Cheap", "OpenFor puts VIG first, usual order inside each group (3.0.0: more summons before the lower fare)")

	-- Sorted(price) and W.DriversSorted(): VIG first, cheaper first (then name) inside each group
	eq(names(W.DriverList.Sorted("price")), "Vig Mid,Vig Paused,Vig Dear,Norm Cheap,Norm Paused,Norm Dear", "Sorted(price) puts VIG first, price order inside each group")
	eq(names(W.DriversSorted()), "Vig Mid,Vig Paused,Vig Dear,Norm Cheap,Norm Paused,Norm Dear", "DriversSorted puts VIG first, price order inside each group")

	-- Sorted(ready): VIG first, open->busy->paused and price inside each group
	eq(names(W.DriverList.Sorted("ready")), "Vig Mid,Vig Dear,Vig Paused,Norm Cheap,Norm Dear,Norm Paused", "Sorted(ready) puts VIG first, ready order inside each group")

	-- UI.Drivers() by price: VIG first, open->paused and price inside each group
	local uiAll = W.UI.Drivers(nil, "price")
	eq(names(uiAll), "Vig Mid,Vig Dear,Vig Paused,Norm Cheap,Norm Dear,Norm Paused", "UI.Drivers puts VIG first, state+price order inside each group")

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

test("vig_first: All list puts VIG drivers first across places", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Ratchet Cheap", { dest = "Ratchet", price = 15000, state = "open" })
	beacon(w, "Org Mid", { dest = "Orgrimmar", price = 16000, state = "open" })
	beacon(w, "Booty Vig", { dest = "Booty Bay", price = 19500, state = "open", vig = "1" })
	beacon(w, "Org Vig", { dest = "Orgrimmar", price = 18500, state = "open", vig = "1" })

	eq(names(W.DriversSorted()), "Org Vig,Booty Vig,Ratchet Cheap,Org Mid", "All list (DriversSorted) puts VIG first across places")
	eq(names(W.UI.Drivers()), "Org Vig,Booty Vig,Ratchet Cheap,Org Mid", "All list (UI.Drivers) puts VIG first across places")
	T.clean(w)
end)

test("vig_first: driver whose VIG flag is unheard is not listed first", function()
	local w, r = rider()
	local W = r.W
	beacon(w, "Cheap Plain", { dest = "Ratchet", price = 15000, state = "open" })
	beacon(w, "Dear Unheard", { dest = "Ratchet", price = 18000, state = "open", vig = "" })
	beacon(w, "Dear Zero", { dest = "Ratchet", price = 19000, state = "open", vig = "0" })

	eq(W.IsVig(W.Key("Dear Unheard")), false, "unheard flag is not VIG")
	eq(W.IsVig(W.Key("Dear Zero")), false, "zero flag is not VIG")
	eq(names(W.DriverList.OpenFor("Ratchet")), "Cheap Plain,Dear Unheard,Dear Zero", "unheard drivers stay in normal order")
	eq(names(W.DriversSorted()), "Cheap Plain,Dear Unheard,Dear Zero", "DriversSorted keeps unheard drivers in normal order")
	eq(names(W.UI.Drivers()), "Cheap Plain,Dear Unheard,Dear Zero", "UI.Drivers keeps unheard drivers in normal order")
	T.clean(w)
end)

test("vig_first: revoked code (W.VIG_REVOKED) is cleared and not listed first", function()
	local w, r = rider()
	local W = r.W
	local savedCodes, savedRevoked = W.VIG_CODES, W.VIG_REVOKED
	local h1, h2 = vigHash("FAKE-REVOKED-42")
	W.VIG_CODES = { [42] = { h1, h2 } }
	W.VIG_REVOKED = { [42] = true }

	eq(W.UnlockVig("FAKE-REVOKED-42"), false, "revoked code cannot unlock")
	W.db.vig = true
	W.db.vigNo = 42
	W.InitDB()
	eq(W.db.vig, nil, "InitDB clears revoked db.vig")
	eq(W.IsVig(W.myKey), false, "revoked self is not VIG")

	-- Put self in W.drivers as a dear driver alongside a cheaper non-VIG driver
	beacon(w, "Cheap Other", { dest = "Ratchet", price = 15000, state = "open" })
	W.drivers[W.myKey] = {
		key = W.myKey, name = TESTCHAR, dest = "Ratchet", price = 19000,
		state = "open", heard = W.drivers[W.Key("Cheap Other")].heard, seats = 4, queue = 0,
	}
	eq(names(W.DriversSorted()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in DriversSorted")
	eq(names(W.UI.Drivers()), "Cheap Other," .. TESTCHAR, "revoked self is not listed first in UI.Drivers")

	W.VIG_CODES, W.VIG_REVOKED = savedCodes, savedRevoked
	T.clean(w)
end)
