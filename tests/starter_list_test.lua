-- Starter list (W.SEEDS) ranking and caps:
--   - founders 1, favourites/club 2, heard/rode 3, pure seeds 4
--   - at most NETK.SEEDS_KNOWN (8) pure seeds kept in KnownDrivers
--   - at most NETK.SEEDS_PER_ROUND (2) pure seeds asked in one WhisperRound; 2.6.5: while the rider lists no driver at all,
--     every kept seed (the round's own cap NETK.ROUND_MAX still holds)
--   - 2.6.5: the kept seeds are the list's first 8 (it is built newest-seen first), each client in its own order; a name that
--     bounced or stayed silent goes to the back, so the whole list is walked 8 at a time
--   - a driver who is both a seed and a favourite ranks as a favourite
--   - simulated clients start with an empty W.SEEDS unless opts.seeds is passed

local T = ...
local H, test, eq, ok, newWorld, clean = T.H, T.test, T.eq, T.ok, T.newWorld, T.clean
local TESTCHAR = T.TESTCHAR

local function makeSeeds(n)
	local out = {}
	for i = 1, n do
		out[i] = string.format("Seed%02d Lock", i)
	end
	return out
end

local function indexMap(kd)
	local idx = {}
	for i, e in ipairs(kd) do idx[e.key] = i end
	return idx
end

test("starter list: 30 EU-PvE seeds + favs + heard -> favs & heard before seeds, <= 8 seeds kept, <= 2 per round", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local thirty = makeSeeds(30)
	local r = w:addClient(TESTCHAR, {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = thirty },
	})
	local t0 = r.env.time()
	for i = 1, 3 do
		r.W.db.favs[string.format("fav%02d lock", i)] = true
	end
	for i = 1, 5 do
		r.W.db.seenDrivers[string.format("heard%02d lock", i)] = {
			name = string.format("Heard%02d Lock", i),
			at = t0 - i * 10,
		}
	end

	local kd = r.W.KnownDrivers()
	local idx = indexMap(kd)

	-- 4 founders first
	for i, fk in ipairs({ "anita lift", "farra way", "hayley cab", "wuber rocks" }) do
		eq(kd[i].key, fk, "founder " .. fk .. " at slot " .. i)
		eq(kd[i].founder, true, fk .. " marked founder")
	end

	-- 3 favs before all 5 heard, and all heard before all seeds
	local maxFav, minHeard, maxHeard, minSeed = 0, 999, 0, 999
	for i = 1, 3 do
		local k = string.format("fav%02d lock", i)
		ok(idx[k], k .. " kept")
		if idx[k] > maxFav then maxFav = idx[k] end
	end
	for i = 1, 5 do
		local k = string.format("heard%02d lock", i)
		ok(idx[k], k .. " kept")
		if idx[k] < minHeard then minHeard = idx[k] end
		if idx[k] > maxHeard then maxHeard = idx[k] end
	end
	local pureSeeds = 0
	for _, e in ipairs(kd) do
		if e.seed and not e.founder and not e.fav and not e.club and not e.seen and not e.trip then
			pureSeeds = pureSeeds + 1
			if idx[e.key] < minSeed then minSeed = idx[e.key] end
		end
	end
	ok(maxFav < minHeard, "all favourites rank before heard drivers")
	ok(maxHeard < minSeed, "all heard drivers rank before seeds")
	eq(pureSeeds, 8, "at most NETK.SEEDS_KNOWN (8) pure seeds kept when 30 are given")
	for i = 1, 5 do -- (2.6.5: the list's first 5, newest seen first, while none of them bounced or stayed silent)
		ok(idx[string.format("seed%02d lock", i)], "the kept seeds hold the first 5 of the list: seed " .. i)
	end
	local own = 0 -- (2.6.5 T2: and NETK.SEEDS_OWN from the client's own place past the list's first 8)
	for i = 9, 30 do
		if idx[string.format("seed%02d lock", i)] then own = own + 1 end
	end
	eq(own, 3, "3 kept seeds of the client's own past the list's first 8")

	-- WhisperRound cap: with 1 fav + 1 heard + 30 seeds (and founders already asked), listing no driver yet (2.6.5): every kept
	-- seed, up to the round's own cap NETK.ROUND_MAX (8)
	local r2 = w:addClient("Rider Two", {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = thirty },
	})
	for _, fk in ipairs({ "anita lift", "farra way", "hayley cab", "wuber rocks" }) do
		r2.W.fallback.offlineUntil[fk] = r2.env.time() + 1800
	end
	r2.W.db.favs["fav01 lock"] = true
	r2.W.db.seenDrivers["heard01 lock"] = { name = "Heard01 Lock", at = r2.env.time() - 5 }
	local n = r2.W.WhisperRound("full", true)
	local qAt = r2.W.fallback.qAt
	ok(qAt["fav01 lock"], "favourite was asked in this round")
	ok(qAt["heard01 lock"], "heard driver was asked in this round")
	local seedCount = 0
	for k in pairs(qAt) do
		if k:match("^seed%d%d lock$") then seedCount = seedCount + 1 end
	end
	eq(n, 8, "asked 1 fav + 1 heard + 6 seeds = the round's cap of 8")
	eq(seedCount, 6, "while listing nobody, seeds fill the round (was NETK.SEEDS_PER_ROUND, 2)")

	-- Cap not reached: 1 seed on US-PvP -> 1 kept, 1 asked
	local r3 = w:addClient("Rider Three", {
		spot = "Orgrimmar",
		class = "MAGE",
		realm = "CAMWOW US2 Realm 1 PvP",
		allowMissing = true,
		seeds = { ["US-PvP"] = { "Solo Seed" } },
	})
	local kd3 = r3.W.KnownDrivers()
	eq(#kd3, 1, "single seed kept when under cap")
	eq(kd3[1].key, "solo seed")
	local n3 = r3.W.WhisperRound("full", true)
	eq(n3, 1, "single seed asked when under per-round cap")
	clean(w)
end)

test("starter list: no seeds -> exact order (founders, favourites, heard)", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", allowMissing = true })
	local t0 = r.env.time()
	r.W.db.favs["fav b"] = true
	r.W.db.favs["fav a"] = true
	r.W.db.seenDrivers["heard old"] = { name = "Heard Old", at = t0 - 100 }
	r.W.db.seenDrivers["heard new"] = { name = "Heard New", at = t0 - 10 }

	local kd = r.W.KnownDrivers()
	local keys = {}
	for i, e in ipairs(kd) do keys[i] = e.key end
	local expected = {
		"anita lift", "farra way", "hayley cab", "wuber rocks",
		"fav a", "fav b",
		"heard new", "heard old",
	}
	eq(#keys, #expected, "no extra seeds in default test client")
	for i, exp in ipairs(expected) do
		eq(keys[i], exp, "slot " .. i .. " is " .. exp)
	end
	clean(w)
end)

test("starter list: a driver who is both a seed and a favourite ranks as a favourite", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local thirty = makeSeeds(30)
	local r = w:addClient(TESTCHAR, {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = thirty },
	})
	-- Seed25 would be trimmed past SEEDS_KNOWN = 8 if ranked as a pure seed
	r.W.db.favs["seed25 lock"] = true
	r.W.db.seenDrivers["heard01 lock"] = { name = "Heard01 Lock", at = r.env.time() - 10 }

	local kd = r.W.KnownDrivers()
	local idx = indexMap(kd)
	ok(idx["seed25 lock"], "seed+fav is kept despite 8-seed cap")
	ok(idx["seed25 lock"] < idx["heard01 lock"], "seed+fav ranks before heard drivers")
	eq(kd[idx["seed25 lock"]].fav, true)
	eq(kd[idx["seed25 lock"]].seed, true)

	-- Still keeps 8 OTHER pure seeds
	local pureSeeds = 0
	for _, e in ipairs(kd) do
		if e.seed and not e.founder and not e.fav and not e.club and not e.seen and not e.trip then
			pureSeeds = pureSeeds + 1
		end
	end
	eq(pureSeeds, 8, "seed+fav does not consume one of the 8 pure-seed slots")
	clean(w)
end)

test("starter list: founders rank first on EU-PvE and are excluded off founder ruleset", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local thirty = makeSeeds(30)
	local eu = w:addClient("Eu Rider", {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = thirty },
	})
	local kdEu = eu.W.KnownDrivers()
	for i, fk in ipairs({ "anita lift", "farra way", "hayley cab", "wuber rocks" }) do
		eq(kdEu[i].key, fk, "EU-PvE founder " .. fk .. " at " .. i)
	end

	local us = w:addClient("Us Rider", {
		spot = "Orgrimmar",
		class = "MAGE",
		realm = "CAMWOW US2 Realm 1 PvP",
		allowMissing = true,
		seeds = { ["US-PvP"] = thirty },
	})
	us.W.db.favs["us fav"] = true
	local kdUs = us.W.KnownDrivers()
	eq(kdUs[1].key, "us fav", "US-PvP favourite ranks first")
	for _, e in ipairs(kdUs) do
		ok(not us.W.CREATOR[e.key], "founders not in US-PvP KnownDrivers")
	end
	clean(w)
end)

test("starter list: WhisperRound core skips pure seeds, full whispers every kept seed while listing nobody", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local thirty = makeSeeds(30)
	local r = w:addClient(TESTCHAR, {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = thirty },
	})
	for _, fk in ipairs({ "anita lift", "farra way", "hayley cab", "wuber rocks" }) do
		r.W.fallback.offlineUntil[fk] = r.env.time() + 1800
	end
	r.W.db.favs["fav01 lock"] = true
	-- Seed25 is also a fav, so it is not a pure seed and should still be whispered in core
	r.W.db.favs["seed25 lock"] = true

	local nCore = r.W.WhisperRound("core", true)
	eq(nCore, 2, "core round whispers favs (including seed+fav) but skips pure seeds")
	local qAt = r.W.fallback.qAt
	ok(qAt["fav01 lock"], "favourite whispered in core round")
	ok(qAt["seed25 lock"], "seed+fav whispered in core round")
	for i = 1, 30 do
		local sk = string.format("seed%02d lock", i)
		if sk ~= "seed25 lock" then
			eq(qAt[sk], nil, "pure seed " .. sk .. " skipped in core round")
		end
	end

	-- (2.6.5, pre-mortem T1: a question to her own driver this fresh makes the starter names wait NETK.OWN_WAIT s)
	w:advance(r.W.Mod("Net.Base").NETK.OWN_WAIT + 1)
	local nFull = r.W.WhisperRound("full", true)
	eq(nFull, 8, "full round, listing nobody yet (2.6.5): every kept pure seed (NETK.SEEDS_KNOWN, 8)")
	local pureAsked = 0
	for k in pairs(r.W.fallback.qAt) do
		if k:match("^seed%d%d lock$") and k ~= "seed25 lock" then
			pureAsked = pureAsked + 1
		end
	end
	eq(pureAsked, 8, "exactly the 8 kept pure seeds whispered in full round")
	clean(w)
end)

test("starter list (spec A10): once the rider lists anybody, a full round asks 2 kept seeds (NETK.SEEDS_PER_ROUND)", function()
	local w = newWorld({ realm = H.FOUNDER_REALM })
	local r = w:addClient(TESTCHAR, {
		spot = "Orgrimmar",
		class = "MAGE",
		allowMissing = true,
		seeds = { ["EU-PvE"] = makeSeeds(30) },
	})
	for _, fk in ipairs({ "anita lift", "farra way", "hayley cab", "wuber rocks" }) do
		r.W.fallback.offlineUntil[fk] = r.env.time() + 1800
	end
	-- she lists one driver (not a seed)
	r.W.drivers["listed lock"] = { key = "listed lock", name = "Listed", addr = "Listed", dest = "Orgrimmar", price = 5000,
		state = "open", at = r.env.GetTime(), heardAt = r.env.GetTime() }
	r.W.WhisperRound("full", true)
	local pureAsked = 0
	for k in pairs(r.W.fallback.qAt) do
		if k:match("^seed%d%d lock$") then pureAsked = pureAsked + 1 end
	end
	eq(pureAsked, r.W.Mod("Net.Base").NETK.SEEDS_PER_ROUND, "2 kept seeds a round once she lists anybody")
	eq(r.W.Mod("Net.Base").NETK.SEEDS_PER_ROUND, 2, "(NETK.SEEDS_PER_ROUND is 2)")
	clean(w)
end)

test("starter list: pure seeds keep SeedList order (its first 5 in the client's own order, then her own further down), not sorted alphabetically", function()
	local w = newWorld({ realm = "CAMWOW US2 Realm 1 PvP" })
	local r = w:addClient(TESTCHAR, {
		spot = "Orgrimmar",
		class = "MAGE",
		realm = "CAMWOW US2 Realm 1 PvP",
		allowMissing = true,
		seeds = {
			["US-PvP"] = {
				"Zebra Lock", "Yankee Lock", "Xray Lock", "Whiskey Lock",
				"Victor Lock", "Uniform Lock", "Tango Lock", "Sierra Lock",
				"Alpha Lock", "Bravo Lock",
			},
		},
	})
	local kd = r.W.KnownDrivers()
	eq(#kd, 8, "kept 8 pure seeds")
	local pos = {}
	for i, n in ipairs({ "zebra lock", "yankee lock", "xray lock", "whiskey lock", "victor lock", "uniform lock", "tango lock",
		"sierra lock", "alpha lock", "bravo lock" }) do pos[n] = i end
	for i = 1, 5 do ok(pos[kd[i].key] <= 5, "seed " .. i .. " is one of the list's first 5: " .. kd[i].key) end
	local turns = 0 -- (the first 5 go round the SeedList's order from the client's own place: it wraps at most once)
	for i = 1, 4 do
		if pos[kd[i + 1].key] < pos[kd[i].key] then turns = turns + 1 end
	end
	ok(turns <= 1, "the first 5 in the SeedList's order, from the client's own place")
	-- (2.6.5 T2: then the names past the list's first 8, her own, then the head's oldest-seen)
	ok(pos[kd[6].key] > 8 and pos[kd[7].key] > 8, "then the names past the first 8: " .. kd[6].key .. ", " .. kd[7].key)
	eq(kd[8].key, "uniform lock", "then the list's 6th")
	clean(w)
end)
