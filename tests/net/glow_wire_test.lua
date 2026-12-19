-- 2.9.0 GLOW UP, the wire (Net/Beacons.lua, Drive/Net.lua): one character in D field 30, no new message kind.
-- lua5.1 tests/run.lua "glow wire"
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, TESTCHAR = T.ANITA, T.TESTCHAR

-- a solo driver, open, nothing lit; d.ds lists every D it put on the channel (its fields)
local function solo()
	local w = T.newWorld()
	local d = T.driver(w, ANITA, { spot = "Orgrimmar" })
	T.settle(w)
	d.W.Drive.SetPrice(10000)
	d.W.Char().glow = nil
	d.W.Mod("Drive.Glow").reset()
	T.goOnline(d)
	w:advance(1)
	d.ds = {}
	local send = d.W.SendChannel
	d.W.SendChannel = function(kind, ...)
		if kind == "D" then d.ds[#d.ds + 1] = { n = select("#", ...), ... } end
		return send(kind, ...)
	end
	return w, d, d.W.Drive
end

local function args(d)
	local b = d.W.DriverBeacon()
	ok(b, "the driver has a beacon")
	return { d.W.Mod("Net.Beacons").beaconArgs(b) }, b
end

local function setBars(d, n)
	local G = d.W.GLOW
	d.W.Char().glow = { bars = n, road = 0, seen = d.env.time(), top = d.W.GlowTier(n), novas = 0, nova = n >= G.MAX and G.NOVA_SECS or nil }
end

-- the fields of a D as a rider hears them (field 30 last, or not at all); faction: the hearer's ("A" / "H")
local faction
local function fields(over, n)
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", faction or "A",
		"2.9.0", "", "0", "0", "", "1" }
	for i = 17, (n or 29) do f[i] = "" end
	for k, v in pairs(over or {}) do f[k] = v end
	return f
end

test("glow wire: field 30 is absent (not lit), 1..9 (bars), X (SUPERNOVA), 0 (switched off)", function()
	local w, d, DR = solo()
	local a = args(d)
	ok(#a < 30, "not lit: no field 30 (" .. #a .. " fields)")
	for n = 1, 9 do
		setBars(d, n)
		a = args(d)
		eq(#a, 30, n .. " bars: 30 fields")
		eq(a[30], tostring(n), n .. " bars: field 30 is " .. n)
	end
	setBars(d, 10)
	a = args(d)
	eq(a[30], "X", "SUPERNOVA: X")
	d.W.db.glowMine = false
	a = args(d)
	eq(a[30], "0", "Show my GLOW UP off: 0")
	d.W.Char().glow = nil
	a = args(d)
	eq(a[30], "0", "off and never lit: still 0 (the setting)")
	d.W.db.glowMine = true
	setBars(d, 0)
	a = args(d)
	ok(#a < 30, "0 bars: nothing")
	T.clean(w)
end)

test("glow wire: with the glow off the D is byte for byte the 2.8.2 D (and Drive.Glow missing after a /reload sends none)", function()
	local w, d, DR = solo()
	local a = table.concat(args(d), "~")
	local wire = DR.GlowWire
	DR.GlowWire = nil -- (an old file list after a /reload: Drive/Glow.lua not loaded)
	local b = table.concat(args(d), "~")
	eq(a, b, "not lit: the same bytes as without GLOW UP")
	ok(a:sub(-1) ~= "~", "no trailing separator")
	setBars(d, 5)
	local c = table.concat(args(d), "~")
	eq(c, b, "Drive.Glow missing: lit bars are never sent (no field 30)")
	DR.GlowWire = wire
	local e = table.concat(args(d), "~")
	eq(e, b .. ("~"):rep(30 - select(2, b:gsub("~", "")) - 1) .. "5", "lit: the same D plus field 30 only")
	eq(#d.W.GLOW.VER > 0, true, "W.GLOW.VER is set")
	eq(d.W.GLOW.VER, "2.9.0", "W.GLOW.VER is the release GLOW UP ships in (riders on an older number see no glow)")
	T.clean(w)
end)

test("glow wire: a D with a 200-byte note and the glow on fits 250 bytes: the note goes, the glow stays", function()
	local w, d, DR = solo()
	local B = d.W.Mod("Net.Beacons")
	local was = B.noteWire
	B.noteWire = function() return ("n"):rep(200) end
	setBars(d, 10)
	local a = args(d)
	local size = 1 + 1 + #tostring(d.W.PROTO)
	for _, v in ipairs(a) do size = size + 1 + #tostring(v) end
	ok(size <= 250, "fits 250 bytes (" .. size .. ")")
	eq(a[23], "", "the note is dropped")
	eq(a[30], "X", "the glow is kept")
	eq(B.noteFull, true, "and the note is marked as left out")
	B.noteWire = function() return "short note" end
	a = args(d)
	eq(a[23], "short note", "a short note stays with the glow")
	eq(a[30], "X", "glow too")
	B.noteWire = was
	T.clean(w)
end)

local riderN = 0
local function tip(d, copper)
	riderN = riderN + 1
	local name = "Wire" .. string.char(96 + riderN % 26 + 1) .. string.char(96 + math.floor(riderN / 26) % 26 + 1) .. "rider"
	-- (the payment fact alone, no ride row: a row going arrived -> paid changes busy/open on the beacon by itself)
	d.W.Fire("DRIVE_PAID", name, 10000 + (copper or 1000), copper or 1000, d.W.myKey, true, "t", 10000)
	d.W.Drive.Changed()
end

test("glow wire: a tier change sends one beacon inside the 5 s gap and no second; a new bar inside a tier sends none early", function()
	local w, d, DR = solo()
	setBars(d, 1)
	DR.NetCheck()
	w:advance(8)
	-- warm-up: a rider row of each name exists before counting (a new row may change the beacon itself)
	w:advance(1)
	local n0 = #d.ds
	tip(d) -- 2 bars: LIT still
	w:advance(6)
	eq(#d.ds, n0, "a new bar inside LIT: no early beacon")
	tip(d) -- 3 bars: GLOWING
	w:advance(5.5)
	local seen = {}
	for i = n0 + 1, #d.ds do seen[#seen + 1] = table.concat(d.ds[i], "~", 1, d.ds[i].n) end
	for i = math.max(1, n0 - 1), n0 do seen[#seen + 1] = "before: " .. table.concat(d.ds[i], "~", 1, d.ds[i].n) end
	eq(#d.ds, n0 + 1, "the tier change: one beacon within the 5 s gap [" .. table.concat(seen, " | ") .. "]")
	local last = d.ds[#d.ds]
	eq(last and last[30], "3", "carrying 3 bars")
	w:advance(10)
	eq(#d.ds, n0 + 1, "and no second one")
	T.clean(w)
end)

test("glow wire: a 2.8.2-shaped D (29 fields) decodes with d.glow nil; garbage in field 30 is nil; good values decode once", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR)
	T.settle(w)
	local W = r.W
	local B = W.Mod("Net.Beacons")
	faction = W.Faction()
	local name = "Glow Driver"
	local key = W.Key(name)
	B.heardBeacon(name, name, key, fields(nil, 29), "2", "CHANNEL", false)
	local d = W.drivers[key]
	ok(d, "a 29-field D lists")
	eq(d and d.glow, nil, "29 fields: no glow")
	eq(d and d.glowTier, nil, "and no tier")
	eq(W.GlowOf(key), 0, "W.GlowOf: 0")
	for _, bad in ipairs({ "x", "11", "Y", " ", "", "-1", "1.5" }) do
		B.heardBeacon(name, name, key, fields({ [30] = bad }, 29), "2", "CHANNEL", false)
		eq(W.drivers[key].glow, nil, "garbage '" .. bad .. "' in field 30: nil")
	end
	local want = { ["1"] = 1, ["2"] = 1, ["3"] = 2, ["5"] = 2, ["6"] = 3, ["9"] = 3, X = 4, ["0"] = 0 }
	for v, tier in pairs(want) do
		B.heardBeacon(name, name, key, fields({ [30] = v }, 29), "2", "CHANNEL", false)
		eq(W.drivers[key].glow, v, "field 30 '" .. v .. "' kept")
		eq(W.drivers[key].glowTier, tier, "'" .. v .. "' is tier " .. tier)
		eq((W.GlowOf(key)), tier, "W.GlowOf '" .. v .. "'")
	end
	B.heardBeacon(name, name, key, fields({ [11] = "2.8.2", [30] = "5" }, 29), "2", "CHANNEL", false)
	eq((W.GlowOf(key)), 0, "a driver under 2.9.0 shows no glow whatever field 30 says")
	B.heardBeacon(name, name, key, fields(nil, 29), "2", "CHANNEL", false)
	eq(W.drivers[key].glow, nil, "the next D without field 30: the glow goes")
	T.clean(w)
end)

test("glow wire: no new message kind, nothing added to the S stage message or the packed driver tables", function()
	local function read(p)
		local f = io.open(p, "rb")
		local s = f and f:read("*a") or ""
		if f then f:close() end
		return s
	end
	local glow = read("Wuber/Drive/Glow.lua")
	ok(#glow > 0, "Drive/Glow.lua read")
	for _, bad in ipairs({ "SendChannel", "SendTo", "SendWhisper", "W.Send", "SendAddonMessage", "RegisterKind", "CX.send" }) do
		ok(not glow:find(bad, 1, true), "Drive/Glow.lua sends nothing (" .. bad .. ")")
	end
	for _, p in ipairs({ "Wuber/Net/RingList.lua", "Wuber/Net/Rings.lua", "Wuber/Net/RingRider.lua" }) do
		ok(not read(p):find("glow", 1, true), p .. " carries no glow")
	end
end)
