-- Round 8 (Wuber 2.3.0), agent F (engine): two-client scenarios over the real wire.
-- A rider with the app and a 3-window crew: the live portal tracker (G from the engine's facts),
-- the passphrase in a crew window (ST field 9), the PvP warning from a crew window's fight (HI
-- field 11 -> beacon D field 18 -> the rider's driver list).
-- Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local ANA, BEA, CAL, TESTCHAR = "Ana Smith", "Bea Jones", "Cal Brown", "Wuber TestCharacter"
local SPOT = "Undercity"

local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function crewSaved(me, names, captain)
	local crew = {}
	for _, n in ipairs(names) do
		if n ~= me then crew[#crew + 1] = { name = n, role = "lock", app = true } end
	end
	return { chars = { [key(me)] = { crew = crew, captain = (me == captain) and "" or captain, wizard = true } } }
end

-- the crew (open) and a rider whose app is 2.3.0 (riderVersion) at Orgrimmar
local function crewAndRider(riderVersion)
	local w = H.NewWorld({})
	local names = { ANA, BEA, CAL }
	local cs = {}
	for i, name in ipairs(names) do
		cs[i] = w:addClient(name, { spot = SPOT, class = "WARLOCK", saved = { Wuber = crewSaved(name, names, ANA) } })
	end
	local r = w:addClient(TESTCHAR, { spot = "Orgrimmar", class = "MAGE", money = 1000000 })
	if riderVersion then r.W.VERSION = riderVersion end
	w:group(names)
	w:advance(15)
	cs[1].W.Drive.SetOpen(true)
	w:advance(8)
	return w, cs[1], cs[2], cs[3], r
end

local function gs(w)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBER" and e.from == ANA and e.text:match("^G~") then out[#out + 1] = e.text end
	end
	return out
end

test("r8 F: the live portal tracker: the crew's facts reach a 2.3.0 rider as G, in order; an older rider gets none", function()
	local w, ana, bea, cal, r = crewAndRider("2.3.0")
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	local c = ana.W.Drive.customers[key(TESTCHAR)]
	ok(c and c.wuberRide and c.state == "joined", "Wuber joined Ana's group")
	eq(c.wuberVer, "2.3.0", "R field 6 reached the engine")
	ana.W.Drive.CastWatch = function() end -- stub: (the facts are said by hand: a CAST with no real cast would be taken back)
	local id = c.wuberRide
	local seen = {}
	r.W.Listen("RITUAL", function(rit) seen[#seen + 1] = rit and rit.phase end)
	ana.W.Drive.Do("GR", TESTCHAR)
	w:advance(2)
	ana.W.Drive.Do("CAST", TESTCHAR)
	w:advance(2)
	bea.W.Drive.Do("HELP", TESTCHAR)
	w:advance(2)
	cal.W.Drive.Do("HELP", TESTCHAR)
	w:advance(2)
	ana.W.Drive.Do("END", TESTCHAR, 1)
	w:advance(2)
	local list = gs(w)
	ok(#list >= 5, "G sent: " .. table.concat(list, " | "))
	for _, g in ipairs(list) do
		ok(#g <= 45, "G <= 45 bytes: " .. g)
		ok(g:find("~" .. id .. "~", 1, true), "the ride id")
	end
	local rit = r.W.ride and r.W.ride.ritual
	ok(rit, "the rider has W.ride.ritual")
	eq(rit.phase, "s", "summon sent")
	eq(rit.tapped, 2) eq(rit.need, 2)
	eq(table.concat(seen, " "):match("c h h s$") ~= nil, true, "the rider saw c h h s: " .. table.concat(seen, " "))
	T.clean(w)

	-- an older rider (2.2.3: the test clients are 2.3.0 now, so say so): no G at all
	w, ana, bea, cal, r = crewAndRider("2.2.3")
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	ana.W.Drive.Do("CAST", TESTCHAR)
	w:advance(2)
	ana.W.Drive.Do("END", TESTCHAR, 1)
	w:advance(2)
	eq(#gs(w), 0, "no G for a rider without a 2.3.0 R")
	T.clean(w)
end)

test("r8 F: the live portal tracker lives on after the driver's /reload (c.wuberVer back in Net's ride versions)", function()
	local w, ana, bea, cal, r = crewAndRider("2.3.0")
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	local c = ana.W.Drive.customers[key(TESTCHAR)]
	ok(c and c.wuberRide and c.state == "joined", "Wuber joined Ana's group")
	local id = c.wuberRide
	local ana2 = w:reload(ana)
	w:advance(5)
	local c2 = ana2.W.Drive.customers[key(TESTCHAR)]
	ok(c2 and c2.wuberRide == id, "the ride is back after the /reload")
	eq(c2.wuberVer, "2.3.0", "with the rider's version")
	local before = #gs(w)
	local seen = {}
	r.W.Listen("RITUAL", function(rit) seen[#seen + 1] = rit and rit.phase end)
	ana2.W.Drive.Do("GR", TESTCHAR)
	w:advance(2)
	ana2.W.Drive.Do("CAST", TESTCHAR)
	w:advance(2)
	local list = gs(w)
	ok(#list > before, "G sent after the /reload: " .. table.concat(list, " | "))
	for i = before + 1, #list do ok(list[i]:find("~" .. id .. "~", 1, true), "the ride id: " .. list[i]) end
	ok(#seen > 0, "the rider heard it")
	eq(seen[#seen], "c", "casting")
	-- an old rider's restored ride still gets none
	eq(ana2.W.SendRitual(id, "Bob Stone", "c", 0, 2, ANA, 0), false, "never to another rider under that ride id")
	T.clean(w)
end)

test("r8 F: the passphrase: a crew window learns the ride id from ST and shows the rider's words", function()
	local w, ana, bea, cal, r = crewAndRider("2.3.0")
	ok(r.W.RequestRide(key(ANA)), "requested")
	w:advance(9)
	local c = ana.W.Drive.customers[key(TESTCHAR)]
	local cb = bea.W.Drive.customers[key(TESTCHAR)]
	ok(cb, "Bea lists Wuber")
	eq(cb.rideId, c.wuberRide, "Bea knows the ride id (ST field 9)")
	eq(cb.wuberRide, nil, "Bea doesn't take the ride over")
	local words = bea.W.Passphrase(cb.rideId, key(TESTCHAR))
	ok(words and words:find(" "), "two words: " .. tostring(words))
	eq(words, r.W.Passphrase(r.W.ride.id, key(TESTCHAR)), "the rider's words are the same")
	T.clean(w)
end)

-- (2.6.5 A6: every D also carries its order number in field 26, added after the beacon is built and fitted; with that
-- number taken off, the bytes are as before)
local function unnumbered(e) return e and { text = (e.text:gsub("~+%d+$", "")) } or e end

test("r8 F: PvP: Cal fights an enemy player, the crew's beacon carries it, the rider's list warns", function()
	local w, ana, bea, cal, r = crewAndRider("2.3.0")
	w:addBot("Ally Foe", { faction = "Alliance", spot = SPOT })
	w:advance(1)
	eq((r.W.drivers[key(ANA)] or {}).danger or 0, 0, "calm at first")
	w:pvpFight(cal, "Ally Foe")
	w:advance(8)
	local d = r.W.drivers[key(ANA)]
	ok(d, "Ana listed")
	eq(d.danger, 2, "the rider sees a hot drop")
	local last
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBER" and e.from == ANA and e.text:match("^D~") then last = e.text end
	end
	local bare = last and unnumbered({ text = last }).text
	ok(bare and bare:find("~2:%d+$") and #bare <= 250 and #last <= 255, "D ends with field 18 (its order number aside): " .. tostring(last))
	T.clean(w)
end)

