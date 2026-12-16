-- (2.7.2) Item 18: D field 29 carries the sender's W.Ruleset() (field 28 reserved for Item 4),
-- and beacons / second-hand relays from another ruleset are dropped while old clients
-- (missing/empty field 29) and old parsers (ignoring fields > 27) keep working.
-- lua5.1 tests/run.lua "beacon ruleset"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function pveClient()
	local w = T.newWorld()
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "CAMWOW EU5 Realm 5 PvE" })
	return w, r
end

local function makeBeaconFields(overrides)
	local f = {
		"Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "A",
		"2.7.1", "", "0", "0", "", "1",
	}
	if overrides then
		for k, v in pairs(overrides) do f[k] = v end
	end
	return f
end

test("beacon ruleset: PvP-tagged beacon (field 29) never lists on a PvE client and removes an already-listed driver", function()
	local w, r = pveClient()
	local W = r.W
	eq(W.Ruleset(), "EU-PvE", "rider is EU-PvE")
	local Beacons = W.Mod("Net.Beacons")
	local fb = W.Mod("Net.Base").fb

	local pvpName = "Pvp Driver"
	local pvpKey = W.Key(pvpName)
	local fPvp = makeBeaconFields({ [15] = "", [29] = "B" })
	Beacons.heardBeacon(pvpName, pvpName, pvpKey, fPvp, "2", "CHANNEL", false)
	eq(W.drivers[pvpKey], nil, "PvP-tagged driver is never listed on PvE client")
	eq(W.hiddenDrivers[pvpKey], nil, "PvP-tagged driver is not in hiddenDrivers")
	ok(fb.rejected[pvpKey] ~= nil, "PvP-tagged driver is marked rejected")

	-- Now test removing an already-listed driver when a PvP-tagged beacon arrives
	local flName = "Flip Driver"
	local flKey = W.Key(flName)
	Beacons.heardBeacon(flName, flName, flKey, makeBeaconFields({ [15] = "" }), "2", "CHANNEL", false)
	ok(W.drivers[flKey] ~= nil, "old-style beacon without field 29 lists initially")

	local fired = 0
	W.Listen("DRIVERS", function() fired = fired + 1 end)
	Beacons.heardBeacon(flName, flName, flKey, makeBeaconFields({ [15] = "", [29] = "B" }), "2", "CHANNEL", false)
	eq(W.drivers[flKey], nil, "already-listed driver is removed when PvP-tagged beacon arrives")
	eq(W.hiddenDrivers[flKey], nil, "already-listed driver is not in hiddenDrivers")
	ok(fired >= 1, "DRIVERS event fired on removal")
	ok(fb.rejected[flKey] ~= nil, "removed driver is marked rejected")
	for _, d in ipairs(W.DriversSorted()) do
		ok(d.key ~= flKey and d.key ~= pvpKey, "removed/rejected drivers absent from DriversSorted")
	end
	T.clean(w)
end)

test("beacon ruleset: second-hand driver carrying a different ruleset is dropped", function()
	local w, r = pveClient()
	local W = r.W
	eq(W.Ruleset(), "EU-PvE", "client is EU-PvE")
	local Discovery = W.Mod("Net.Discovery")
	local fb = W.Mod("Net.Base").fb

	-- 1. fb.direct entry with mismatched ruleset must not be gossiped in K
	local pvpName = "Gossip Pvp"
	local pvpKey = W.Key(pvpName)
	local pveName = "Gossip Pve"
	local pveKey = W.Key(pveName)
	local oldName = "Gossip Old"
	local oldKey = W.Key(oldName)
	local nowT = W.Mod("Net.Base").now()
	fb.direct[pvpKey] = { name = pvpName, at = nowT, ruleset = "EU-PvP" }
	fb.direct[pveKey] = { name = pveName, at = nowT, ruleset = "EU-PvE" }
	fb.direct[oldKey] = { name = oldName, at = nowT } -- nil ruleset (old behaviour)

	local names = Discovery.gossipNames(nil)
	local hasPvp, hasPve, hasOld = false, false, false
	for _, n in ipairs(names) do
		if n == pvpName then hasPvp = true end
		if n == pveName then hasPve = true end
		if n == oldName then hasOld = true end
	end
	eq(hasPvp, false, "gossipNames drops fb.direct entry with mismatched ruleset")
	eq(hasPve, true, "gossipNames keeps fb.direct entry with matching ruleset")
	eq(hasOld, true, "gossipNames keeps fb.direct entry with missing ruleset")

	-- 2. heardGossip must not add a driver known from seenDrivers to belong to another ruleset
	local seenPvpName = "Seen Pvp"
	local seenPvpKey = W.Key(seenPvpName)
	W.db.seenDrivers[seenPvpKey] = { name = seenPvpName, addr = seenPvpName, at = r.env.time() - 30, ruleset = "EU-PvP" }
	Discovery.heardGossip("somepeer", { seenPvpName, "Fresh Unknown" })
	eq(fb.unconfirmed[seenPvpKey], nil, "heardGossip drops driver with mismatched ruleset in seenDrivers")
	ok(fb.unconfirmed[W.Key("Fresh Unknown")] ~= nil, "heardGossip keeps unknown driver from K")

	-- 3. W.drivers entry with mismatched ruleset (if present) is excluded from DriversSorted / DriverList
	W.drivers[pvpKey] = { key = pvpKey, name = pvpName, addr = pvpName, dest = "Ratchet", price = 10000, state = "open", ruleset = "EU-PvP" }
	local sorted = W.DriversSorted()
	for _, d in ipairs(sorted) do
		ok(d.key ~= pvpKey, "DriversSorted excludes driver with mismatched ruleset")
	end
	local openFor = W.DriverList.OpenFor("Ratchet")
	for _, d in ipairs(openFor) do
		ok(d.key ~= pvpKey, "DriverList.OpenFor excludes driver with mismatched ruleset")
	end
	T.clean(w)
end)

test("beacon ruleset: missing or empty field 29 (old client) still decodes and lists as today", function()
	local w, r = pveClient()
	local W = r.W
	local Beacons = W.Mod("Net.Beacons")

	local nilName = "Old Nil"
	local nilKey = W.Key(nilName)
	Beacons.heardBeacon(nilName, nilName, nilKey, makeBeaconFields({ [15] = "" }), "2", "CHANNEL", false)
	ok(W.drivers[nilKey] ~= nil, "missing field 29 still lists")

	local emptyName = "Old Empty"
	local emptyKey = W.Key(emptyName)
	local fEmpty = makeBeaconFields({ [15] = "" })
	for i = 17, 29 do fEmpty[i] = "" end
	Beacons.heardBeacon(emptyName, emptyName, emptyKey, fEmpty, "2", "CHANNEL", false)
	ok(W.drivers[emptyKey] ~= nil, "empty field 29 still lists")
	T.clean(w)
end)

test("beacon ruleset: beaconArgs puts W.Ruleset() at field 29 with field 28 reserved empty, and old 27-field parser decodes cleanly", function()
	local w, r = pveClient()
	local W = r.W
	local Beacons = W.Mod("Net.Beacons")

	local b = { dest = "Ratchet", mapID = 1413, x = 0.62, y = 0.38, price = 10000, service = "", state = "open", team = 1, seats = 3, badge = "", queue = 0 }
	local args = { Beacons.beaconArgs(b) }
	eq(args[28], "", "D field 28 is reserved as empty string")
	eq(type(args[29]) == "string" and #args[29] == 1, true, "D field 29 is a 1-letter ruleset code")

	local wire = W.Encode("D", unpack(args))
	ok(#wire <= 250, "29-field beacon fits within 250 bytes (" .. #wire .. ")")
	local kind, _, decoded = W.Decode(wire)
	eq(kind, "D", "decodes as D")
	eq(decoded[28], "", "decoded field 28 is empty")
	eq(type(decoded[29]) == "string" and #decoded[29] == 1, true, "decoded field 29 is a 1-letter code")

	-- Old-client parser ignoring trailing fields > 27 still decodes a 29-field beacon cleanly
	local oldFields = {}
	for i = 1, 27 do oldFields[i] = decoded[i] end
	local oldName = "Modern Driver"
	local oldKey = W.Key(oldName)
	Beacons.heardBeacon(oldName, oldName, oldKey, oldFields, "2", "CHANNEL", false)
	local d = W.drivers[oldKey]
	ok(d ~= nil, "old-client 27-field slice still lists driver")
	eq(d.dest, "Ratchet", "dest decoded cleanly")
	eq(d.price, 10000, "price decoded cleanly")
	eq(d.state, "open", "state decoded cleanly")
	T.clean(w)

	-- Client with unknown ruleset (nil) omits fields 28 and 29
	local w2 = T.newWorld()
	local r2 = T.rider(w2, "Unknown Realmchar", { faction = "Alliance", realm = "" })
	eq(r2.W.Ruleset(), nil, "unknown ruleset is nil")
	local args2 = { r2.W.Mod("Net.Beacons").beaconArgs(b) }
	eq(args2[28], nil, "field 28 omitted when ruleset is nil")
	eq(args2[29], nil, "field 29 omitted when ruleset is nil")
	T.clean(w2)
end)

test("beacon ruleset: all 10 rulesets encode as distinct 1-letter codes and decode back, unknown code keeps today's behaviour", function()
	local cases = {
		{ realm = "CAMWOW EU5 Realm 5 PvE", rs = "EU-PvE" },
		{ realm = "CAMWOW EU5 Realm 5 PvP", rs = "EU-PvP" },
		{ realm = "CAMWOW EU5 Realm 5 RP", rs = "EU-RP" },
		{ realm = "CAMWOW EU5 Realm 5 RP-PvP", rs = "EU-RPPvP" },
		{ realm = "CAMWOW EU5 Realm 5 Hardcore", rs = "EU-HC" },
		{ realm = "CAMWOW US2 Realm 1 PvE", rs = "US-PvE" },
		{ realm = "CAMWOW US2 Realm 1 PvP", rs = "US-PvP" },
		{ realm = "CAMWOW US2 Realm 1 RP", rs = "US-RP" },
		{ realm = "CAMWOW US2 Realm 1 RP-PvP", rs = "US-RPPvP" },
		{ realm = "CAMWOW US2 Realm 1 Hardcore", rs = "US-HC" },
	}
	local seenCodes = {}
	for i, c in ipairs(cases) do
		local w = T.newWorld()
		local sender = T.rider(w, "Sender" .. i .. " Char", { faction = "Alliance", realm = c.realm })
		eq(sender.W.Ruleset(), c.rs, "sender ruleset " .. c.rs)
		local b = { dest = "Ratchet", mapID = 1413, x = 0.62, y = 0.38, price = 10000, service = "", state = "open", team = 1, seats = 3, badge = "", queue = 0 }
		local args = { sender.W.Mod("Net.Beacons").beaconArgs(b) }
		local code = args[29]
		eq(type(code) == "string" and #code == 1, true, c.rs .. " encodes as 1-letter code")
		ok(not seenCodes[code], c.rs .. " code " .. tostring(code) .. " is unique")
		seenCodes[code] = true

		-- Receive on a matching-ruleset client with empty f[15]: decoded d.ruleset == c.rs
		local recv = T.rider(w, "Recv" .. i .. " Char", { faction = "Alliance", realm = c.realm })
		local f = makeBeaconFields({ [15] = "", [29] = code })
		local dname = "Code Driver" .. i
		local dkey = recv.W.Key(dname)
		recv.W.Mod("Net.Beacons").heardBeacon(dname, dname, dkey, f, "2", "CHANNEL", false)
		ok(recv.W.drivers[dkey] ~= nil, c.rs .. " accepted on matching client")
		eq(recv.W.drivers[dkey].ruleset, c.rs, c.rs .. " decoded from 1-letter code")

		-- Receive on a different-ruleset client with empty f[15]: dropped
		local otherRealm = c.rs == "EU-PvE" and "CAMWOW EU5 Realm 5 PvP" or "CAMWOW EU5 Realm 5 PvE"
		local other = T.rider(w, "Other" .. i .. " Char", { faction = "Alliance", realm = otherRealm })
		other.W.Mod("Net.Beacons").heardBeacon(dname, dname, dkey, f, "2", "CHANNEL", false)
		eq(other.W.drivers[dkey], nil, c.rs .. " dropped on mismatched client")
		T.clean(w)
	end

	-- Unknown 1-letter code keeps today's behaviour (lists normally)
	local w, r = pveClient()
	local unkName = "Unknown Code"
	local unkKey = r.W.Key(unkName)
	r.W.Mod("Net.Beacons").heardBeacon(unkName, unkName, unkKey, makeBeaconFields({ [15] = "", [29] = "Z" }), "2", "CHANNEL", false)
	ok(r.W.drivers[unkKey] ~= nil, "unknown 1-letter code in field 29 keeps today's behaviour")
	T.clean(w)
end)

test("beacon ruleset: longest beacon still encodes under 255 bytes with every field intact", function()
	local w, r = pveClient()
	local W = r.W
	local Beacons = W.Mod("Net.Beacons")
	local DL = W.DriverList
	W.Char().driverNote = "Fast summon at Booty Bay dock!!" -- 31-byte valid note

	local b = {
		dest = "Booty Bay",
		mapID = 1434,
		x = 0.275,
		y = 0.775,
		price = 999999,
		service = "Fast safe summon with two clickers ready",
		state = "open",
		team = 3,
		seats = 39,
		badge = "pioneer",
		queue = 12,
		unlisted = true,
		summoner = "Summoner Longname",
		danger = 2,
		dangerSecs = 3600,
		showPass = true,
		avgSummon = 900,
		rank = 99999,
		onCall = true,
	}
	local args = { Beacons.beaconArgs(b) }
	local wire = W.Encode("D", unpack(args))
	ok(#wire < 255, "longest beacon encodes under 255 bytes (got " .. #wire .. ")")
	local kind, _, decoded = W.Decode(wire)
	eq(kind, "D", "longest beacon decodes as D")
	eq(decoded[1], "Booty Bay", "dest intact")
	eq(decoded[17], "Summoner Longname", "summoner intact")
	eq(decoded[18], "2:3600", "danger intact")
	eq(decoded[19], "1", "showPass intact")
	eq(decoded[21], "900", "avgSummon intact")
	eq(decoded[22], "99999", "rank intact")
	eq(decoded[24], "1", "onCall intact")
	eq(decoded[28], "", "field 28 reserved empty")
	eq(type(decoded[29]) == "string" and #decoded[29] == 1, true, "field 29 1-letter ruleset code intact")
	eq(DL.Note() ~= nil, true, "driverNote was configured")
	T.clean(w)
end)
