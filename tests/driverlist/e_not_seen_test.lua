-- Diagnosis: "my Warlock is open and waiting, but my second account does not list him".
-- One player, two accounts: the Warlock driver (open, sell mode, the crew rule off as in older tests) and the
-- second account as a rider who heard him before. Four cases: in the Warlock's group or not, and on the same copy
-- of the Wuber channel (the same internal realm / layer) or another copy (only addon whispers cross).
-- Promise: a rider who has heard an open driver before lists him while the Wuber window is open, in every case.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local TESTCHAR = T.TESTCHAR
local LOCK = "Bea Jones" -- an ordinary driver (T.ANITA is a founder: never whispered on a world that names no realm)
local DKEY = "bea jones"

-- the second account first hears the Warlock on the shared channel (so he is in its seenDrivers), then the
-- case is set up: grouped with the Warlock or not, moved to another copy of the channel or not.
local function scene(grouped, split)
	local w = T.newWorld()
	local d = T.driver(w, LOCK, { spot = "Undercity", shards = 10 })
	local r = T.rider(w, TESTCHAR, { spot = "Orgrimmar" })
	T.settle(w)
	T.goOnline(d)
	w:advance(5)
	ok(r.W.drivers[DKEY] ~= nil, "control: the rider hears the open Warlock on the shared channel")
	ok(type(r.W.db.seenDrivers) == "table" and r.W.db.seenDrivers[DKEY] ~= nil, "control: the rider remembers him (seenDrivers)")
	if grouped then w:group({ LOCK, TESTCHAR }) w:advance(2) end
	if split then w:splitChannel(r, "other layer") end
	return w, d, r
end

local function listed(r)
	if r.W.drivers[DKEY] == nil then return false end
	for _, v in ipairs(r.W.UI.Drivers()) do if v.key == DKEY then return true end end
	return false
end

for _, c in ipairs({
	{ grouped = false, split = false, name = "not grouped, same layer" },
	{ grouped = true, split = false, name = "in his group, same layer" },
	{ grouped = false, split = true, name = "not grouped, other layer" },
	{ grouped = true, split = true, name = "in his group, other layer" },
}) do
	test("driver not seen: own second account lists the open Warlock (" .. c.name .. ")", function()
		local w, d, r = scene(c.grouped, c.split)
		ok(d.W.DriverBeacon() ~= nil, "the Warlock is open (beaconing)")
		-- the player looks at the second account's Wuber window a few minutes later
		w:advance(170)
		r.W.UI.Show()
		w:advance(10)
		ok(listed(r), "the open Warlock is on the rider's list (" .. c.name .. ")")
		-- and stays there while the window is open
		w:advance(200)
		ok(listed(r), "still listed 200 s later (" .. c.name .. ")")
		T.clean(w)
	end)
end

-- A grouped rider who HAS an accepted ride with the Warlock gets no answer to a whispered Q (the ride check stays).
test("driver not seen: a grouped rider with an accepted ride gets no answer (other layer)", function()
	local w, d, r = scene(true, true)
	ok(d.W.DriverBeacon() ~= nil, "the Warlock is open (beaconing)")
	local rkey = d.W.Key(TESTCHAR)
	d.W.incoming[#d.W.incoming + 1] = { id = "ns1", buyer = TESTCHAR, buyerKey = rkey, state = "accepted", at = d.W.Now() }
	w:advance(170)
	ok(not listed(r), "control: the channel D has expired on the other layer")
	r.W.UI.Show()
	w:advance(10)
	ok(not listed(r), "no whispered answer to a rider with an accepted ride")
	w:advance(200)
	ok(not listed(r), "and no pushes either")
	T.clean(w)
end)
