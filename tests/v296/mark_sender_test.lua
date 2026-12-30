-- 2.9.6, the VIG mark: whose proof it is (Core/Proof.lua, Net/Vig.lua, Core/Base.lua). A proof is made for one character of
-- one world, counts for the row of exactly that name and for the sender who showed it, and whatever is not certain (the world,
-- the spelling, two senders under one name) costs the gold at most: nobody is left out of the lists for it.
-- Loaded by tests/run.lua with its helper table T; lua tests/run.lua "296 mark"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local V = dofile(T.dir .. "/lib/vig.lua")
local GOLD, OTHER, THIRD = "Vig Lock", "Pop Lock", "Bob Stone"
local CLAIM = { flag = "1", held = "1" }

local function rider(world, name)
	local w = T.newWorld()
	local r = T.rider(w, name or "Gold Rider")
	r.W.VERSION = "2.9.6"
	T.settle(w)
	V.use(r.W)
	if world then ok(r.W.SetRuleset(world), world) end
	return w, r
end
local function listed(r, key)
	for _, d in ipairs(r.W.DriversSorted()) do if d.key == key then return true end end
	return false
end
-- the name claims the mark and shows this proof; then they are heard once more
local function claim(w, r, name, proof, o)
	V.hear(w, r, name, CLAIM)
	V.prove(w, r, name, proof, o)
	w:advance(12)
	V.hear(w, r, name, CLAIM)
	local key = r.W.Key(name)
	return r.W.IsVig(key), listed(r, key)
end
-- somebody whose plain name has a wrong proof: no gold, and known as wrong (the check itself works here), but listed (3.0.1)
local function works(w, r)
	local gold, there = claim(w, r, "Cy Plain", (V.proof(OTHER)))
	eq(gold, false)
	eq(there, true, "listed like everybody")
	eq(r.W.Mod("Net.Vig").marks()[r.W.Key("Cy Plain")].wrong, true, "and the proof was found wrong")
end

test("296 mark: a proof counts in the world it was made for and in no other", function()
	local proof = V.proof(GOLD)
	for _, world in ipairs({ "EU-PvE", "US-PvP", "EU-RP" }) do
		local w, r = rider(world)
		eq(claim(w, r, GOLD, proof), world == "EU-PvE", world .. ": gold")
		T.clean(w)
	end
	-- my own: neither taken nor claimed in another world
	local w, r = rider("US-PvP", GOLD)
	eq(r.W.UnlockVig(proof), false, "not taken in another world")
	r.W.db.vigProofs[r.W.myKey] = proof
	eq(r.W.VigFlag(), nil, "nor claimed from the saved file")
	ok(r.W.SetRuleset("EU-PvE"))
	eq(r.W.VigFlag(), "1", "claimed once the right world is known")
	ok(r.W.SetRuleset("US-PvP"))
	eq(r.W.VigFlag(), nil, "and no longer than that")
	T.clean(w)
end)

test("296 mark: a sender who takes another world for theirs is not left out: their stamp says so", function()
	local w, r = rider("US-PvP")
	works(w, r)
	local known = r.W.RulesetKnown
	r.W.RulesetKnown = function() return "EU-PvE" end
	local theirs = r.W.Mod("Net.Vig").stamp(V.proof(GOLD), r.W.Key(GOLD))
	r.W.RulesetKnown = known
	local gold, there = claim(w, r, GOLD, V.proof(GOLD), { stamp = theirs })
	eq(gold, false, "no gold")
	eq(there, true, "listed")
	T.clean(w)
end)

test("296 mark: while my world is not known there is no gold and nobody is left out; the proofs heard then count once it is", function()
	local w, r = rider()
	local W, known, now = r.W, r.W.RulesetKnown, nil
	W.RulesetKnown = function() return now end
	V.hear(w, r, GOLD, CLAIM)
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	V.hear(w, r, "Cy Plain", CLAIM)
	V.prove(w, r, "Cy Plain", (V.proof(OTHER)))
	w:advance(30)
	eq(W.IsVig(GOLD), false, "no gold")
	eq(listed(r, "cy plain"), true, "a wrong proof: listed")
	eq(listed(r, "vig lock"), true)
	W.db.vigProofs[W.myKey] = V.proof("Gold Rider")
	eq(W.VigFlag(), nil, "I claim nothing either")
	now = "EU-PvE"
	w:advance(20)
	V.hear(w, r, GOLD, CLAIM)
	V.hear(w, r, "Cy Plain", CLAIM)
	eq(W.IsVig(GOLD), true, "gold")
	eq(W.IsVig("Cy Plain"), false, "and the wrong one has none")
	eq(listed(r, "cy plain"), true, "but is listed")
	eq(W.VigFlag(), "1")
	-- another world is picked (a wrong pick put right): what was judged in the old one counts no more
	now = "US-RP"
	w:advance(3)
	local there = { flag = "1", held = "1", rs = "H" } -- (the drivers of that world: a driver of another one is no driver for us)
	V.hear(w, r, GOLD, there)
	V.hear(w, r, "Cy Plain", there)
	eq(W.IsVig(GOLD), false)
	eq(listed(r, "cy plain"), true, "nobody stays left out from there")
	W.RulesetKnown = known
	T.clean(w)
end)

test("296 mark: a claimer dropped from the full table while their proof waits stops nobody else's check", function()
	local w, r = rider()
	local W = r.W
	works(w, r)
	V.hear(w, r, "Busy Lock", CLAIM)
	V.prove(w, r, "Busy Lock", (V.proof(OTHER)))
	local marks = W.Mod("Net.Vig").marks()
	ok(marks["busy lock"] and marks["busy lock"].queued, "their proof waits for its second check")
	for i = 1, W.Mod("Net.Base").NETK.VIG_MARKS do
		local name = "Claim" .. i .. " Lock"
		W.VigHeard(name, "1", { via = "CHANNEL", ver = "2.9.6", addr = name, key = W.Key(name) }, "1")
	end
	eq(marks["busy lock"], nil, "dropped: the oldest goes first")
	V.hear(w, r, "Busy Lock", CLAIM)
	V.hear(w, r, GOLD, CLAIM)
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	w:advance(20)
	eq(W.lastError, nil, "no error")
	eq(W.IsVig(GOLD), true, "the next proof is checked")
	T.clean(w)
end)

test("296 mark: a proof lights only the row of its own name; an odd name has no gold from another and is never left out", function()
	local w, r = rider()
	local W = r.W
	works(w, r)
	for _, c in ipairs({
		{ "Bob-Stone", "Bob" }, { "Dan-Faerlina", "Dan-CAMWOWEU4Realm7PvE" }, { "Vig-Lock-Evil", GOLD }, { "Ana-Smith-Jones", "Ana Smith" },
		{ "Rita Rider-Moss", "Rita Rider" }, -- (one row in our lists, but not the name the proof was made for)
	}) do
		local key = W.Key(c[1])
		local gold, there = claim(w, r, c[1], (V.proof(c[2])))
		eq(gold, false, c[1] .. ": no gold from the proof of " .. c[2])
		eq(W.IsVig(c[2]), false, c[2] .. " has shown nothing")
		eq(there, true, c[1] .. ": listed")
	end
	-- a proof for the first name's row does not light a longer name's row beside it
	eq(claim(w, r, "Ana Smith", (V.proof("Ana Smith"))), true)
	V.hear(w, r, "Ana Smith-Jones-Realm5", {})
	ok(W.drivers["ana smith-jones"], "a row of its own")
	eq(W.IsVig("ana smith-jones"), false)
	T.clean(w)
end)

-- One name, two senders: a realm behind the name is dropped from the key, so both are one row.
local TWIN = GOLD .. "-CAMWOW EU4 Realm 3"

test("296 mark: a second sender under a proven name changes nothing: the gold, the row and its price stay the first one's", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(GOLD)
	eq(W.Key(TWIN), key, "one key")
	eq(claim(w, r, GOLD, (V.proof(GOLD))), true, "proven")
	for i, o in ipairs({ {}, { flag = "1", held = "1", price = 9000 }, { order = 999999999 } }) do
		V.hear(w, r, TWIN, o)
		eq(W.IsVig(key), true, "gold " .. i)
		eq(W.drivers[key].addr, GOLD, "the gold row leads to the first one " .. i)
		eq(W.drivers[key].price, 5000)
	end
	w:inject(TWIN, W.Encode("Q", "1", "", ""), "WHISPER", r)
	w:inject(TWIN, W.Encode("X"), "CHANNEL")
	w:advance(1)
	eq(W.IsVig(key), true, "nor a question without the claim")
	ok(W.drivers[key], "nor their signing off")
	V.hear(w, r, GOLD, { flag = "1", held = "1", price = 6000, order = 5 })
	eq(W.drivers[key].price, 6000, "the first one's own next word counts, whatever number the other one sent")
	-- the first one is gone: the other is a driver like everybody, without the gold
	w:advance(W.Mod("Net.Base").NETK.DRIVER_TTL + 20)
	V.hear(w, r, TWIN, CLAIM)
	eq(W.drivers[key].addr, TWIN, "listed")
	eq(W.IsVig(key), false, "without the gold")
	V.hear(w, r, GOLD, CLAIM)
	eq(W.IsVig(key), true, "and the first one back with it")
	T.clean(w)
end)

test("296 mark: a second sender's wrong proofs: nobody under that name is left out, and the right proof still counts", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(GOLD)
	works(w, r)
	V.hear(w, r, TWIN, CLAIM)
	for _, name in ipairs({ OTHER, THIRD, "Dan Miller", "Rita Rider", "Nora Frost", "Mia Runner" }) do
		V.prove(w, r, TWIN, (V.proof(name)))
		w:advance(12)
	end
	V.hear(w, r, TWIN, CLAIM)
	eq(listed(r, key), true, "one sender with wrong proofs: listed as well (3.0.1)")
	V.hear(w, r, GOLD, CLAIM)
	eq(listed(r, key), true, "a second sender: shown at once")
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	w:advance(5)
	eq(W.IsVig(key), true, "with the gold")
	T.clean(w)
end)

test("296 mark: two senders who show the same proof are both heard: neither keeps the other off the list", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(GOLD)
	eq(claim(w, r, TWIN, (V.proof(GOLD))), true, "whoever is heard first")
	V.hear(w, r, GOLD, CLAIM)
	V.prove(w, r, GOLD, (V.proof(GOLD)))
	V.hear(w, r, GOLD, { flag = "1", held = "1", price = 6000 })
	eq(W.drivers[key].addr, GOLD, "heard and listed")
	eq(W.drivers[key].price, 6000)
	T.clean(w)
end)

test("296 mark: a sender the game spells with a hyphen for the space is the same sender", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(GOLD)
	eq(claim(w, r, GOLD, (V.proof(GOLD))), true)
	V.hear(w, r, "Vig-Lock", { flag = "1", held = "1", price = 7000 })
	eq(W.IsVig(key), true)
	eq(W.drivers[key].price, 7000, "their word counts")
	V.hear(w, r, "Vig-Lock", { price = 7000 })
	eq(W.IsVig(key), false, "also when they take the claim back")
	T.clean(w)
end)

test("296 mark: the driver of my own ride is heard whatever name is proven", function()
	local w, r = rider()
	local W, key = r.W, r.W.Key(GOLD)
	eq(claim(w, r, GOLD, (V.proof(GOLD))), true)
	W.ride = { driverKey = key, driver = TWIN, addr = TWIN, state = "accepted" }
	V.hear(w, r, TWIN, { price = 8000 })
	eq(W.drivers[key].price, 8000, "their row is kept up to date")
	eq(W.IsVig(key), false, "without the other one's gold")
	W.ride = nil
	T.clean(w)
end)
