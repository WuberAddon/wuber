-- Round 8 (Wuber 2.3.0), agent E (Net): two-client scenarios over the real wire.
-- D field 18 (PvP), bounty -> driver demand -> serve -> the rider's toast, the passphrase on
-- both sides, the live
-- portal tracker over G. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- a Net-only driver whose beacon carries a PvP level (beacon b.danger / b.dangerSecs, as the
-- engine's beacon will from Drive.Danger)
local function dangerDriver(w, level, secs, extra)
	local d = T.driver(w, ANITA, { netOnly = true })
	local W, env = d.W, d.env
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		local m = env.C_Map.GetBestMapForUnit("player")
		local pos = m and env.C_Map.GetPlayerMapPosition(m, "player")
		local b = { dest = "Ratchet", mapID = m, x = pos and pos.x, y = pos and pos.y, price = 5000,
			service = W.Me(), state = "open", team = 1, seats = 4, danger = level, dangerSecs = secs }
		for k, v in pairs(extra or {}) do b[k] = v end
		return b
	end)
	return d
end

local function lastD(w)
	local all = T.msgs(w, "D", ANITA)
	return all[#all]
end

-- (2.6.5 A6: every D also carries its order number in field 26, added after the beacon is built and fitted; with that
-- number taken off, the bytes are as before)
local function unnumbered(e) return e and { text = (e.text:gsub("~+%d+$", "")) } or e end

test("r8 E: D field 18: a hot drop reaches the rider (level, when); none or garbled -> 0; a quiet beacon is unchanged", function()
	local w = T.newWorld()
	local d = dangerDriver(w, 2, 40)
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	w:advance(3)
	local f = T.fields(unnumbered(lastD(w)))
	eq(#f, 20, "fields 1-18 after kind and proto")
	eq(f[19], "", "field 17: no summoner")
	eq(f[20], "2:40", "field 18: level 2, 40 s ago")
	local dr = r.W.drivers["anita lift"]
	ok(dr, "listed")
	eq(dr.danger, 2, "the rider's driver: danger 2")
	ok(dr.dangerAt and math.abs((dr.heard - dr.dangerAt) - 40) < 0.01, "when: 40 s before the beacon")
	eq(dr.dangerSecs, 40, "dangerSecs as sent (C's cards)")
	-- garbled
	w:inject(ANITA, "D~1~Ratchet~1413~627~370~5000~Anita Lift~open~1~4~H~2.3.0~~0~1~~1~~9:x", "CHANNEL")
	eq(r.W.drivers["anita lift"].danger, 0, "garbled: 0")
	w:inject(ANITA, "D~1~Ratchet~1413~627~370~5000~Anita Lift~open~1~4~H~2.3.0~~0~1~~1~~7:30", "CHANNEL")
	eq(r.W.drivers["anita lift"].danger, 2, "a level over 2 is 2")
	w:inject(ANITA, "D~1~Ratchet~1413~627~370~5000~Anita Lift~open~1~4~H~2.2.3~~0~1~~1", "CHANNEL")
	eq(r.W.drivers["anita lift"].danger, 0, "absent (an older driver): 0")
	T.clean(w)
	-- no danger: the beacon is the 2.2 one (16 fields; no 17 without a summoner, no 18)
	local w2 = T.newWorld()
	local d2 = dangerDriver(w2, 0, 0)
	local r2 = T.rider(w2)
	T.settle(w2)
	T.goOnline(d2)
	w2:advance(3)
	eq(#T.fields(unnumbered(lastD(w2))), 18, "a quiet beacon: fields 1-16 only")
	eq(r2.W.drivers["anita lift"].danger, 0, "danger 0")
	T.clean(w2)
end)

test("r8 E: the worst-case D (32-byte dest, 24-letter service, long summoner and realm) stays <= 250 bytes with field 18", function()
	local w = T.newWorld()
	local d = dangerDriver(w, 1, 3600, { dest = string.rep("Q", 40), summoner = "Bartholomewsy Longsurnamexyz",
		service = string.rep("S", 30), queue = 40 })
	d.realm = "CAMWOW EU5 Realm 5 PvE With A Much Longer Name Than Usual"
	local r = T.rider(w)
	T.settle(w)
	d.W.Char().price = 99999999
	T.goOnline(d)
	w:advance(3)
	local e = lastD(w)
	ok(e, "a beacon")
	ok(#e.text <= 250, "D <= 250 bytes: " .. #e.text)
	local f = T.fields(e)
	eq(f[20], "1:3600", "field 18 intact")
	eq(f[19], "Bartholomewsy Longsurnamexyz", "field 17 intact")
	T.clean(w)
end)

test("r8 E: bounty -> driver demand -> the driver opens there -> the rider's bounty ends and the watch toast says so", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Gadgetzan" })
	local r = T.rider(w)
	T.settle(w)
	eq(r.W.Bounty.Pin("Gadgetzan", 15000), true, "Wuber pins a bounty")
	w:advance(2)
	local dem = d.W.Bounty.Demand()
	eq(#dem, 1, "Anita sees the demand")
	eq(dem[1].place, "Gadgetzan", "for Gadgetzan")
	eq(dem[1].riders, 1, "one rider")
	eq(dem[1].low, 15000, "1g 50s")
	local hits, ends = {}, {}
	r.W.Listen("WATCH_HIT", function(drv) hits[#hits + 1] = drv and drv.name end)
	r.W.Listen("BOUNTY", function(kind, b, why, who) if why then ends[#ends + 1] = why .. ":" .. tostring(who) end end)
	w:advance(60)
	T.goOnline(d)
	w:advance(5)
	eq(r.W.Bounty.Mine(), nil, "the bounty is over")
	eq(ends[1], "served:Anita Lift", "served, by Anita")
	ok(#hits >= 1, "the watch toast (WATCH_HIT) fires for the place")
	w:advance(2)
	eq(#d.W.Bounty.Demand(), 0, "the driver's demand clears (copper 0)")
	T.clean(w)
end)

test("r8 E: the passphrase is the same on both sides of a real ride", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	local inc = d.W.incoming[1]
	ok(inc and inc.id == ride.id, "the driver has the request")
	local mine = r.W.Passphrase(r.W.ride.id, r.W.myKey or "wuber testcharacter")
	local theirs = d.W.Passphrase(inc.id, inc.buyerKey)
	ok(mine and mine:match("^%u%l+ %u%l+$"), "two words: " .. tostring(mine))
	eq(theirs, mine, "the driver sees the same words")
	T.clean(w)
end)

test("r8 E: the live tracker over G: phases from the driver's window reach the rider in order", function()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { netOnly = true })
	local r = T.rider(w)
	r.W.VERSION = "2.3.0"
	T.settle(w)
	T.goOnline(d)
	local ride = r.W.RequestRide("anita lift")
	w:advance(1)
	d.W.AcceptRequest(ride.id, 5)
	w:advance(1)
	local seen = {}
	r.W.Listen("RITUAL", function(rit) seen[#seen + 1] = rit.phase .. rit.tapped end)
	for _, p in ipairs({ { "q", 0 }, { "t", 0 }, { "c", 0 }, { "h", 1 }, { "h", 2 }, { "s", 2 } }) do
		d.W.SendRitual(ride.id, TESTCHAR, p[1], p[2], 2, ANITA, 0)
		w:advance(2)
	end
	eq(table.concat(seen, ","), "q0,t0,c0,h1,h2,s2", "every phase, in order")
	T.clean(w)
end)
