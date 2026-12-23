-- 2.9.0, the driver's beacon (D) past field 28, against the releases players run. The field map (Net/Beacons.lua
-- beaconArgs): 29 the realm type's 1-letter code (2.7.2), 30 GLOW UP's one character (kept for it by 2.8.2), 31 "1" guild
-- rides on the house (2.8.2), 32 the realm claim, code and server id (2.9.0). What this file holds:
--   1. the map itself: this checkout's writer puts each value in its own field, and a D without the 2.9.0 values is field
--      for field the D with them, minus fields 30 and 32 (so a reader that stops at 31 reads the same either way);
--   2. the REAL code of 2.8.2, 2.8.1 and 2.8.0 (the release tags, as tests/lib/real_load.lua loads them) beside this
--      checkout, both ways, over the fake game's channel: an older rider builds the same row from a 2.9.0 D as from a
--      2.8.2 D; a 2.9.0 rider takes no glow and no claim from an older D; a claim is never read as a glow or a glow as a
--      claim, also when one stands in the other's field;
--   3. the size: a D with every field in use and the longest real values goes out whole, note included, under the 250
--      bytes Wuber keeps to; with every text field at its byte maximum the texts give way (the note first) and no flag,
--      number, glow or claim is cut.
-- The same file runs on a checkout that has only GLOW UP, only the realm claim, or both: it asks for what is there.
-- Part 2 needs the release tags in the clone: a shallow checkout without them prints SKIP.
-- WUBER_BEACON290_INFO=1 prints the measured sizes.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local H = T.H
local INFO = os.getenv("WUBER_BEACON290_INFO") == "1"

local SERVER = 7411 -- (no founders' server)
local RS, CODE = "EU-PvP", "B"

local function libs()
	local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
	return dofile(T.dir .. "/lib/real_load.lua")(H, Swarm), Swarm
end

-- the fields of a wire text: parts[1] the kind, parts[2] the protocol, field i is parts[i + 2]
local function split(text)
	local out = {}
	for f in (text .. "~"):gmatch("(.-)~") do out[#out + 1] = f end
	return out
end
local function fieldOf(text, i) return split(text)[i + 2] end

-- the game names no realm; the character's GUID carries the server id
local function onServer(c, id)
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. id .. "-0A1B2C3D" end
		return old(unit)
	end
end

-- every field a driver's own beacon can fill (Net.Beacons normaliseBeacon reads them by name)
local FULL = { dest = "Ratchet", mapID = 1413, x = 0.62, y = 0.38, price = 123400, service = "Summons while you wait", state = "open",
	team = 3, seats = 4, queue = 2, summoner = "Beatrix Kiddowell", danger = 2, dangerSecs = 600, showPass = true, avgSummon = 95,
	rank = 1234, onCall = true, ahead = 2, guildHouse = true }
local NOTE = "Quick and friendly"

-- A Warlock driven by the network code alone (a light client: Core and Net), whose beacon is FULL plus extra. dir: the
-- Wuber folder of a release (nil: this checkout). The driver knows her realm type (her own pick), so field 29 is sent.
local function driver(Swarm, w, name, dir, extra)
	local c = Swarm.addClient(w, name, { light = true, driver = true, addonDirs = dir and { Wuber = dir } or nil })
	onServer(c, SERVER)
	local W = c.W
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		local b = {}
		for k, v in pairs(FULL) do b[k] = v end
		for k, v in pairs(extra or {}) do b[k] = v end
		return b
	end)
	return c
end

local function rider(Swarm, w, name, dir)
	local c = Swarm.addClient(w, name, { light = true, addonDirs = dir and { Wuber = dir } or nil })
	onServer(c, SERVER)
	return c
end

local function open(w, c)
	eq(c.W.SetRuleset(RS), true, c.player.name .. " picks " .. RS)
	c.W.Char().driverNote = NOTE
	ok(c.W.SetDriving(true) ~= false, c.player.name .. " goes online")
end

-- her newest D on a channel, as it left (the real bytes)
local function lastD(w, c)
	local all = w:messages("D", c.player.name, "CHANNEL")
	return all[#all] and all[#all].text or nil
end

-- what a row says, apart from who said it and when
local CONTENT = { "dest", "destWire", "mapID", "x", "y", "price", "service", "state", "team", "seats", "faction", "badge", "queue",
	"realm", "unlisted", "summoner", "danger", "dangerSecs", "showPass", "avgSummon", "rank", "note", "onCall", "ahead", "ruleset" }
local function content(d, also)
	local out = {}
	for _, k in ipairs(CONTENT) do out[#out + 1] = k .. "=" .. tostring(d[k]) end
	for _, k in ipairs(also or {}) do out[#out + 1] = k .. "=" .. tostring(d[k]) end
	return table.concat(out, " ")
end

local function rowOf(c, name) return c.W.drivers[c.W.Key(name)] or (c.W.hiddenDrivers and c.W.hiddenDrivers[c.W.Key(name)]) end

-- what this checkout has
local function has(c)
	return type(c.W.GlowTier) == "function", type(c.W.RealmClaimTag) == "function"
end

---------------------------------------------------------------------------
-- 1. The map
---------------------------------------------------------------------------

test("beacon 290 fields: 29 the realm code, 30 GLOW UP, 31 the guild flag, 32 the realm claim, each in its own field", function()
	local _, Swarm = libs()
	local w = T.newWorld({ realm = "" })
	local d = driver(Swarm, w, "Map Drivera", nil, { glow = "X" })
	T.settle(w)
	open(w, d)
	w:advance(5)
	local GLOW, CLAIM = has(d)
	local B = d.W.Mod("Net.Beacons")
	local f = { B.beaconArgs(d.W.DriverBeacon()) }
	eq(f[28], 2, "field 28: riders ahead")
	eq(f[29], CODE, "field 29: the realm type's code")
	if GLOW then eq(f[30], "X", "field 30: GLOW UP") else ok(f[30] == nil or f[30] == "", "field 30 is GLOW UP's: nothing else is written there") end
	eq(f[31], "1", "field 31: guild rides on the house")
	if CLAIM then
		eq(f[32], CODE .. SERVER, "field 32: the realm claim")
		eq(#f, 32, "32 fields")
		eq(d.W.RealmClaimTag(), CODE .. SERVER)
	else
		eq(#f, 31, "no field past 31")
	end
	-- the same driver with no glow and no guild flag: nothing is left behind in 30 or 31, and no separator trails
	d.W.SetLocalDriver(function()
		local b = {}
		for k, v in pairs(FULL) do b[k] = v end
		b.guildHouse = nil
		return b
	end)
	local g = { B.beaconArgs(d.W.DriverBeacon()) }
	if CLAIM then
		eq(#g, 32, "the claim alone still stands in field 32")
		eq(g[30], "", "field 30 empty") eq(g[31], "", "field 31 empty") eq(g[32], CODE .. SERVER)
	else
		eq(#g, 29, "not lit, no guild flag: the D ends at field 29, as 2.8.2's")
	end
	-- a D without the 2.9.0 values is the D with them, minus fields 30 and 32: a reader that stops at 31 reads the same
	for i = 1, 31 do
		if i ~= 30 then eq(tostring(g[i] == nil and "" or g[i]), tostring(i == 31 and "" or (f[i] == nil and "" or f[i])), "field " .. i .. " does not move") end
	end
	-- on the wire: the real bytes of her D, the order number in field 26 (Net.Transport), nothing after the last field
	w:advance(90)
	local text = lastD(w, d)
	ok(text, "her D went out on the channel")
	ok(#text <= 250, "under 250 bytes (" .. #text .. ")")
	ok((fieldOf(text, 26) or ""):match("^%d+$"), "field 26: the order number")
	eq(fieldOf(text, 29), CODE)
	if CLAIM then eq(fieldOf(text, 32), CODE .. SERVER, "the claim on the wire") end
	ok(text:sub(-1) ~= "~", "no trailing separator")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 2. Against the releases
---------------------------------------------------------------------------

local OLD = { "2.8.2", "2.8.1", "2.8.0" }
local function releases(RL)
	local dirs = {}
	for _, ver in ipairs(OLD) do
		local dir, why = RL.release(T.dir .. "/..", "v" .. ver)
		if not dir then return nil, why end
		dirs[ver] = dir
	end
	return dirs
end

test("beacon 290 fields: riders on 2.8.2, 2.8.1 and 2.8.0 build the same row from a 2.9.0 D as from a 2.8.2 D", function()
	local RL, Swarm = libs()
	local dirs, why = releases(RL)
	if not dirs then
		print("SKIP beacon 290 fields (older riders): " .. tostring(why))
		return
	end
	local w = T.newWorld({ realm = "" })
	local new = driver(Swarm, w, "New Drivera", nil, { glow = "X" })
	local old = driver(Swarm, w, "Old Driverb", dirs["2.8.2"])
	local riders = {}
	for i, ver in ipairs(OLD) do riders[ver] = rider(Swarm, w, "Rider Old" .. string.char(96 + i), dirs[ver]) end
	T.settle(w)
	eq(old.W.VERSION, "2.8.2", "the older driver runs the released code")
	open(w, new)
	open(w, old)
	w:advance(120)
	local GLOW, CLAIM = has(new)
	local nd, od = lastD(w, new), lastD(w, old)
	ok(nd and od, "both beacons went out on the channel")
	-- what each put on the wire: 2.8.2 ends at field 31 with field 30 empty
	eq(#split(od) - 2, 31, "the 2.8.2 D has 31 fields")
	eq(fieldOf(od, 30), "", "and its field 30 is empty")
	eq(fieldOf(od, 31), "1")
	eq(#split(nd) - 2, CLAIM and 32 or 31, "the 2.9.0 D")
	if GLOW then eq(fieldOf(nd, 30), "X") end
	if CLAIM then eq(fieldOf(nd, 32), CODE .. SERVER) end
	for _, ver in ipairs(OLD) do
		local r = riders[ver]
		eq(r.W.VERSION, ver, "the rider runs " .. ver)
		local a, b = rowOf(r, "New Drivera"), rowOf(r, "Old Driverb")
		ok(a, ver .. " lists the 2.9.0 driver")
		ok(b, ver .. " lists the 2.8.2 driver")
		if a and b then
			local also = ver == "2.8.2" and { "guildHouse" } or nil
			eq(content(a, also), content(b, also), ver .. ": the same row from both")
			eq(a.ruleset, RS, ver .. ": the realm type from field 29")
			eq(a.ahead, 2) eq(a.onCall, true) eq(a.rank, 1234) eq(a.note, NOTE)
			if ver == "2.8.2" then eq(a.guildHouse, true, "2.8.2 reads field 31 with fields 30 and 32 around it") end
		end
		eq(r.W.Ruleset(), nil, ver .. ": the rider's own realm type is untouched")
	end
	T.clean(w)
end)

test("beacon 290 fields: a 2.9.0 rider takes no glow and no claim from a 2.8.2, 2.8.1 or 2.8.0 D", function()
	local RL, Swarm = libs()
	local dirs, why = releases(RL)
	if not dirs then
		print("SKIP beacon 290 fields (older drivers): " .. tostring(why))
		return
	end
	local w = T.newWorld({ realm = "" })
	local r = rider(Swarm, w, "New Ridera")
	local ds = {}
	for i, ver in ipairs(OLD) do ds[ver] = driver(Swarm, w, "Past Driver" .. string.char(96 + i), dirs[ver]) end
	T.settle(w)
	for _, ver in ipairs(OLD) do open(w, ds[ver]) end
	w:advance(120)
	local GLOW, CLAIM = has(r)
	for _, ver in ipairs(OLD) do
		local name = ds[ver].player.name
		local text = lastD(w, ds[ver])
		ok(text, ver .. ": her D went out")
		ok(#split(text) - 2 <= 31, ver .. ": no field past 31")
		local d = rowOf(r, name)
		ok(d, "the 2.9.0 rider lists the " .. ver .. " driver")
		if d then
			eq(d.ruleset, RS) eq(d.onCall, true) eq(d.rank, 1234) eq(d.note, NOTE) eq(d.price, 123400)
			-- (2.8.0 never sent a Net-only driver's riders ahead: its normaliseBeacon dropped the value)
			eq(d.ahead, ver ~= "2.8.0" and 2 or nil, ver .. ": riders ahead")
			eq(d.guildHouse, ver == "2.8.2" or nil, ver .. ": the guild flag")
			eq(d.glow, nil, ver .. ": no glow")
			eq(d.glowTier, nil)
			if GLOW then eq((r.W.GlowOf(r.W.Key(name))), 0, ver .. ": tier 0") end
		end
	end
	if CLAIM then
		eq(next(r.W.RealmClaims()), nil, "no claim heard from an older D")
		eq(r.W.RulesetKnown(), nil)
		ok(type(r.W.db.serverRulesetHeard) ~= "table" or r.W.db.serverRulesetHeard[SERVER] == nil, "nothing learned")
	end
	T.clean(w)
end)

test("beacon 290 fields: a claim is never read as a glow, nor a glow as a claim, also in each other's field", function()
	local _, Swarm = libs()
	local w = T.newWorld({ realm = "" })
	local d = driver(Swarm, w, "Real Drivera", nil, { glow = "7" })
	local r = rider(Swarm, w, "Odd Ridera")
	T.settle(w)
	open(w, d)
	w:advance(120)
	local GLOW, CLAIM = has(r)
	local text = lastD(w, d)
	ok(text, "her D went out")
	local row = rowOf(r, "Real Drivera")
	ok(row, "listed")
	local key = r.W.Key("Real Drivera")
	if GLOW and row then eq(row.glow, "7", "her glow from field 30") eq(row.glowTier, r.W.GlowTier(7)) end
	if CLAIM then eq(r.W.RealmClaims()[key], RS, "her claim from field 32") end
	-- other drivers' Ds, made from her real bytes with fields 30 and 32 changed
	local function heard(name, f30, f32)
		w:addBot(name, { spot = "Ratchet" })
		local p = split(text)
		p[32], p[33], p[34] = f30, "", f32
		if f32 == nil then p[34] = nil end
		w:inject(name, table.concat(p, "~"), "CHANNEL")
		w:advance(2)
		return rowOf(r, name), r.W.Key(name)
	end
	-- (the claim where GLOW UP's character belongs, as a first draft of 2.9.0 wrote it: no glow, and no claim either)
	local a, ka = heard("Swap Driverb", CODE .. SERVER, nil)
	ok(a, "a D with a claim in field 30 still lists its driver")
	if a then eq(a.glow, nil, "a claim in field 30 is no glow") eq(a.glowTier, nil) end
	if CLAIM then eq(r.W.RealmClaims()[ka], nil, "and field 30 is never read as a claim") end
	-- (GLOW UP's characters where the claim belongs)
	for i, ch in ipairs({ "X", "5", "0" }) do
		local b, kb = heard("Glow Driver" .. string.char(98 + i), "", ch)
		ok(b, "a D with " .. ch .. " in field 32 still lists its driver")
		if b then eq(b.glow, nil, "field 32 is never read as a glow") end
		if CLAIM then eq(r.W.RealmClaims()[kb], nil, ch .. " in field 32 is no claim") end
	end
	-- (both, each in its own field)
	local c, kc = heard("Both Driverf", "X", CODE .. SERVER)
	if GLOW and c then eq(c.glow, "X") eq(c.glowTier, 4) end
	if CLAIM then
		eq(r.W.RealmClaims()[kc], RS)
		-- (junk in field 32 teaches nothing)
		local _, kj = heard("Junk Driverg", "", "B74x1")
		eq(r.W.RealmClaims()[kj], nil)
		eq(r.W.RulesetKnown(), nil, "what was heard is a guess, never this client's own type")
	end
	T.clean(w)
end)

test("beacon 290 fields: a 2.8.2 driver answers a 2.9.0 question (field 9, the claim) as a plain question", function()
	local RL, Swarm = libs()
	local dirs, why = releases(RL)
	if not dirs then
		print("SKIP beacon 290 fields (the question): " .. tostring(why))
		return
	end
	local w = T.newWorld({ realm = "" })
	local old = driver(Swarm, w, "Asked Drivera", dirs["2.8.2"])
	local r = rider(Swarm, w, "Asking Riderb")
	T.settle(w)
	eq(r.W.SetRuleset(RS), true, "the asker knows her realm type")
	open(w, old)
	w:advance(30)
	local _, CLAIM = has(r)
	local q = r.W.Mod("Net.Beacons").qArgs()
	if CLAIM then eq(q[9], CODE .. SERVER, "field 9: the claim") eq(q[8], "") else eq(#q, 7, "seven fields") end
	local before = #w:messages("Q", "Asked Drivera")
	local dBefore = #w:messages("D", "Asked Drivera", "WHISPER")
	w:inject("Asking Riderb", r.W.Encode("Q", unpack(q, 1, #q)), "WHISPER", old)
	w:advance(30)
	local answered = false
	local all = w:messages("D", "Asked Drivera", "WHISPER")
	for i = dBefore + 1, #all do if all[i].target == "Asking Riderb" then answered = true end end
	ok(answered, "the 2.8.2 driver answers with her D")
	eq(#w:messages("Q", "Asked Drivera") - before, 0, "and asks nobody because of field 9 (it is no list question's name)")
	T.clean(w)
end)

---------------------------------------------------------------------------
-- 3. The size
---------------------------------------------------------------------------

-- the longest place name Wuber knows
local function longestPlace(W)
	local best = "Ratchet"
	for _, p in ipairs(W.PLACES or {}) do
		if type(p.name) == "string" and #p.name > #best and W.CleanDest(p.name) == p.name then best = p.name end
	end
	return best
end

-- A driver with every field of the D in use. o.realm, o.summoner, o.service, o.dest, o.note, o.version, o.server.
local function fullDriver(Swarm, w, name, o)
	local c = Swarm.addClient(w, name, { light = true, driver = true })
	onServer(c, o.server)
	local W = c.W
	local B = W.Mod("Net.Beacons")
	W.SetLocalDriver(function()
		if W.Char().drive ~= true then return nil end
		return { dest = o.dest, mapID = 1413, x = 1, y = 1, price = o.price, service = o.service, state = "open", team = 3, seats = 40,
			queue = 40, summoner = o.summoner, danger = 2, dangerSecs = 3600, showPass = true, avgSummon = 900, rank = 99999, onCall = true,
			ahead = 2, guildHouse = true, glow = "X", badge = o.badge }
	end)
	W.RealmHere = function() return W.CleanRealm(o.realm) end
	W.EmblemFlag = function() return "0" end
	W.VigFlag = function() return "1" end
	W.VigProof = function() return "a proof" end
	if o.version then W.WireVersion = function() return o.version end end
	B.scaleWire = function() return "400" end
	eq(W.SetRuleset("EU-RPPvP"), true)
	W.Char().driverNote = o.note
	ok(W.SetDriving(true) ~= false, "online")
	return c, B
end

test("beacon 290 fields: every field in use with the longest real values goes out whole, note included, with room to spare", function()
	local _, Swarm = libs()
	local w = T.newWorld({ realm = "" })
	local probe = Swarm.addClient(w, "Size Probe", { light = true })
	local DL = probe.W.DriverList
	local note = ("Fast and friendly, tips welcome, just ask"):sub(1, DL.NOTE_MAX)
	local place = longestPlace(probe.W)
	-- two 12-letter names, the game's longest; the realm as the game has named them ("CAMWOW EU4 Realm 7"), with room for
	-- two more digits; the longest service line Wuber keeps (24 bytes); a fare of 9999 gold; a 5-digit server id (today's
	-- have 4)
	local o = { dest = place, service = "Summons anywhere anytime", summoner = "Abcdefghijkl Mnopqrstuvwx", realm = "CAMWOW EU44 Realm 77",
		note = note, price = 99990000, server = 99999 }
	eq(#o.service, 24)
	local c, B = fullDriver(Swarm, w, "Long Drivername", o)
	local r = rider(Swarm, w, "Size Ridera")
	onServer(r, o.server)
	T.settle(w)
	w:advance(120)
	local GLOW, CLAIM = has(c)
	local text = lastD(w, c)
	ok(text, "her D went out")
	local f = split(text)
	if INFO then print(string.format("INFO beacon 290: longest real values: %d bytes of 250, %d fields, place %q (%d), note %d bytes, glow %s, claim %s: %s",
		#text, #f - 2, place, #place, #note, tostring(GLOW), tostring(CLAIM), text)) end
	ok(#text <= 250, "under 250 bytes (" .. #text .. ")")
	eq(B.noteFull, nil, "the note was not left out")
	eq(f[1 + 2], c.W.PlaceWire and c.W.PlaceWire(place, true) or place, "the place whole")
	eq(f[6 + 2], o.service, "the service line whole")
	eq(f[15 + 2], o.realm, "the realm whole")
	eq(f[17 + 2], c.W.CleanName(o.summoner), "the summoner whole")
	eq(f[23 + 2], note, "the note whole")
	eq(f[18 + 2], "2:3600") eq(f[19 + 2], "1") eq(f[20 + 2], "0") eq(f[21 + 2], "900") eq(f[22 + 2], "99999")
	eq(f[24 + 2], "1") eq(f[25 + 2], "1") ok(f[26 + 2]:match("^%d+$"), "the order number") eq(f[27 + 2], "400") eq(f[28 + 2], "2")
	eq(f[29 + 2], "D")
	if GLOW then eq(f[30 + 2], "X") end
	eq(f[31 + 2], "1")
	if CLAIM then eq(f[32 + 2], "D" .. o.server) end
	eq(f[34 + 2], "1", "says that she holds the proof of her mark (2.9.6)")
	-- room to spare for both 2.9.0 values together (GLOW UP's character, and the claim with its two separators), whichever
	-- of them this checkout sends: the merged D is at most this much longer
	local spare = 250 - #text - (GLOW and 0 or 1) - (CLAIM and 0 or (1 + 1 + #tostring(o.server)))
	if INFO then print("INFO beacon 290: bytes to spare with both 2.9.0 values: " .. spare) end
	ok(spare >= 12, "at least 12 bytes to spare with GLOW UP and the claim both in it (" .. spare .. ")")
	-- and the rider reads it all back
	local d = rowOf(r, "Long Drivername")
	ok(d, "the rider lists her")
	if d then
		eq(d.note, note) eq(d.guildHouse, true) eq(d.ahead, 2) eq(d.rank, 99999) eq(d.avgSummon, 900) eq(d.ruleset, "EU-RPPvP")
		if GLOW then eq(d.glow, "X") end
	end
	if CLAIM then eq(r.W.RealmClaims()[r.W.Key("Long Drivername")], "EU-RPPvP") end
	T.clean(w)
end)

test("beacon 290 fields: with every text at its byte maximum the texts give way, never a flag, a number, the glow or the claim", function()
	local _, Swarm = libs()
	local w = T.newWorld({ realm = "" })
	local probe = Swarm.addClient(w, "Max Probe", { light = true })
	local DL = probe.W.DriverList
	-- the cleaners' own limits: place 32 bytes, service 24, realm 32, a name 48 (two-byte letters), the note NOTE_MAX, the
	-- version 12, the price 8 digits, a 7-digit server id
	local o = { dest = ("Aaaa Bbbb Cccc Dddd Eeee Ffff Gggg Hhhh"):sub(1, 32), service = "Summons anywhere anytime",
		summoner = ("\195\132"):rep(12) .. " " .. ("\195\150"):rep(11), realm = ("Realm Name That Is Long As Can Be 99"):sub(1, 32),
		note = ("Fast and friendly, tips welcome, just ask"):sub(1, DL.NOTE_MAX), version = "2.10.10-rc12", price = 99999999, server = 9999999 }
	local c, B = fullDriver(Swarm, w, "Maxi Drivername", o)
	local r = rider(Swarm, w, "Max Ridera")
	onServer(r, o.server)
	T.settle(w)
	w:advance(120)
	local GLOW, CLAIM = has(c)
	local text = lastD(w, c)
	ok(text, "her D went out")
	local f = split(text)
	if INFO then print(string.format("INFO beacon 290: byte maximum: %d bytes, %d fields, note left out %s: %s", #text, #f - 2, tostring(B.noteFull), text)) end
	ok(#text <= 250, "never over 250 bytes (" .. #text .. ")")
	-- what never gives way
	eq(f[2 + 2], "1413") eq(f[3 + 2], "1000") eq(f[4 + 2], "1000") eq(f[5 + 2], "99999999") eq(f[7 + 2], "open") eq(f[8 + 2], "3")
	eq(f[9 + 2], "40") eq(f[11 + 2], o.version) eq(f[13 + 2], "40") eq(f[16 + 2], "1")
	eq(f[18 + 2], "2:3600") eq(f[19 + 2], "1") eq(f[20 + 2], "0") eq(f[21 + 2], "900") eq(f[22 + 2], "99999")
	eq(f[24 + 2], "1") eq(f[25 + 2], "1") ok(f[26 + 2]:match("^%d+$"), "the order number") eq(f[27 + 2], "400") eq(f[28 + 2], "2")
	eq(f[29 + 2], "D")
	if GLOW then eq(f[30 + 2], "X", "the glow whole") end
	eq(f[31 + 2], "1", "the guild flag whole")
	if CLAIM then eq(f[32 + 2], "D" .. o.server, "the claim whole") end
	eq(f[34 + 2], "1", "that she holds the proof of her mark: without it a rider could take her for a false one")
	eq(#f - 2, 34, "no field lost")
	-- what gave way: the note first (left out, "beacon full"), then the summoner, the place and the realm, each to a whole letter
	eq(B.noteFull, true, "the note is left out of a D this full")
	eq(f[23 + 2], "", "field 23 empty")
	ok(#f[17 + 2] <= 48 and not f[17 + 2]:find("[\192-\255]$"), "the summoner ends on a whole letter")
	if INFO then print(string.format("INFO beacon 290: byte maximum kept: place %d of %d, service %d of %d, realm %d of %d, summoner %d of %d",
		#f[1 + 2], #o.dest, #f[6 + 2], #o.service, #f[15 + 2], #o.realm, #f[17 + 2], #c.W.CleanName(o.summoner))) end
	local d = rowOf(r, "Maxi Drivername")
	ok(d, "the rider still lists her")
	if d then
		eq(d.guildHouse, true) eq(d.ahead, 2) eq(d.ruleset, "EU-RPPvP") eq(d.price, 99999999)
		if GLOW then eq(d.glow, "X") end
	end
	if CLAIM then eq(r.W.RealmClaims()[r.W.Key("Maxi Drivername")], "EU-RPPvP", "the claim arrives from the fullest D") end
	T.clean(w)
end)
