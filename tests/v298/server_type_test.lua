-- 2.9.8: a driver who tapped the wrong realm type (the question "Which server type are you on?") is not hidden for it. One server
-- has one type, so when players of the driver's own server (the number in their claim) say another one, the driver's pick stays
-- out of what they send: riders on every version list them. A driver of another type, on a server of their own, stays hidden.
-- Riders run 2.9.5, 2.9.7 and this version. Loaded by tests/run.lua with its helper table T; lua tests/run.lua "298 server type"
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local release = dofile(T.dir .. "/lib/release_dir.lua")(T)
local Swarm = dofile(T.dir .. "/lib/swarm.lua")(H)
local SERVER, OTHER = 7401, 7402
local RIGHT, WRONG = "US-PvE", "US-PvP"
local ANA = "Ana Smith"
local OLD = {}
for _, v in ipairs({ "2.9.5", "2.9.7" }) do OLD[v] = release("v" .. v) or false end
local VERSIONS = { "2.9.5", "2.9.7", "now" }

local function world(seed)
	local w = T.newWorld({ realm = "", seed = seed or 3 })
	Swarm.fastClock(w)
	w.channelCycle, w.channelSlots, w.channelLimit = true, true, 20
	return w
end
-- A client on server `server` whose game names no realm. o: driver, ver ("now" or a release), pick (their type), db.
local function add(w, name, server, o)
	o = o or {}
	local ver = o.ver or "now"
	local at = { spot = o.driver and "Ratchet" or "Orgrimmar", class = o.driver and "WARLOCK" or "WARRIOR", light = not o.driver,
		realm = "", saved = o.db and { Wuber = o.db } or nil }
	if ver ~= "now" then at.addonDirs, at.version = { Wuber = OLD[ver] }, ver end
	local c = Swarm.addClient(w, name, at)
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
		return old(unit)
	end
	w:advance(2)
	if o.pick then ok(c.W.SetRuleset(o.pick), name .. " picks " .. o.pick) end
	return c
end
local function drive(w, c)
	c.player.shards = 28
	ok(c.W.SetDriving(true), "drives")
	w:advance(10)
end
local function lists(c, d) return c.W.drivers[d.W.myKey] ~= nil end
local function field(d, n, to)
	local B = d.W.Mod("Net.Beacons")
	local v = select(n, B.beaconArgs(B.beaconFor(nil), to))
	return v ~= "" and v or nil
end
-- riders of every version, n of each kind: who know their type and who do not
local function riders(w, pick, first)
	local out = {}
	for i, ver in ipairs(VERSIONS) do
		if OLD[ver] ~= false then
			for _, knows in ipairs({ true, false }) do
				local c = add(w, first .. (knows and " Knows" or " Asks") .. string.char(96 + i), SERVER, { ver = ver, pick = knows and pick or nil })
				out[#out + 1] = { c = c, what = ver .. (knows and ", type picked" or ", type not known") }
			end
		end
	end
	return out
end

test("298 server type: a driver who tapped the wrong type is listed by riders of every version; the right tap goes out as before", function()
	for _, pick in ipairs({ WRONG, RIGHT }) do
		local w = world()
		local rs = riders(w, RIGHT, "Rider")
		local d = add(w, ANA, SERVER, { driver = true, pick = pick })
		drive(w, d)
		for _, r in ipairs(rs) do Swarm.setWindow(r.c, true) end
		w:advance(120)
		for _, r in ipairs(rs) do ok(lists(r.c, d), pick .. " tapped: listed by the rider on " .. r.what) end
		eq(d.W.Ruleset(), pick, "the pick stays")
		eq(field(d, 29, ""), pick == RIGHT and "F" or nil, pick .. ": field 29 on the channel")
		eq(field(d, 32, ""), pick == RIGHT and "F7401" or nil, pick .. ": field 32 on the channel")
		T.clean(w)
	end
end)

test("298 server type: one rider who knows better is enough on this server's channel; the community's channel still gets the pick", function()
	local w = world()
	local r = add(w, "Lone Rider", SERVER, { pick = RIGHT })
	local d = add(w, ANA, SERVER, { driver = true, pick = WRONG })
	drive(w, d)
	Swarm.setWindow(r, true)
	w:advance(60)
	ok(lists(r, d), "listed")
	eq(field(d, 29, ""), nil, "not on the channel")
	eq(field(d, 29, r.W.myKey), nil, "not whispered to the rider who says another type")
	eq(field(d, 29, "somebody else"), nil, "nor to one who said none (a table question tells no type)")
	d.W.HeardRealmClaim("same a", "G7401")
	eq(field(d, 29, "somebody else"), "G", "as many say mine: whispered to anybody else")
	eq(field(d, 29, r.W.myKey), nil, "but not to the one who says another")
	eq(field(d, 29), "G", "and on the community's channel, which crosses worlds")
	eq(d.W.RulesetDoubt(), nil, "one player is no doubt about the pick")
	T.clean(w)
end)

test("298 server type: a rider who left the driver out before gets their beacon by whisper, not after 30 minutes, and once", function()
	for _, ver in ipairs(VERSIONS) do
		if OLD[ver] ~= false then
			local w = world()
			local d = add(w, ANA, SERVER, { driver = true, pick = WRONG })
			local r = add(w, "Early Rider", SERVER, { ver = ver })
			w:advance(20)
			drive(w, d)
			w:advance(60)
			local function whispers()
				local n = 0
				for _, m in ipairs(w.addonLog) do
					if m.from == ANA and m.target == r.player.name and tostring(m.text):match("^D~") then n = n + 1 end
				end
				return n
			end
			eq(field(d, 29, ""), "G", ver .. ": the pick goes out, nobody said another type yet")
			-- the rider's type becomes known, the driver's next beacon on the channel hides them
			r.W.SetRuleset(RIGHT)
			local B = r.W.Mod("Net.Base")
			B.fb.rejected[d.W.myKey] = B.now()
			r.W.drivers[d.W.myKey] = nil
			d.W.ResetRealmClaims()
			local before = whispers()
			d.W.HeardRealmClaim(r.W.myKey, "F7401", r.player.name) -- (their word, however it comes: here with no question to answer)
			w:advance(10)
			eq(whispers() - before, 1, ver .. ": one whisper, unasked")
			ok(lists(r, d), ver .. ": listed again")
			before = whispers()
			for _ = 1, 5 do d.W.HeardRealmClaim(r.W.myKey, "F7401", r.player.name) w:advance(5) end
			eq(whispers() - before, 0, ver .. ": and no second one for hearing them again")
			T.clean(w)
		end
	end
end)

test("298 server type: a driver whose server really is another type stays hidden from riders of every version", function()
	local w = world()
	local rs = riders(w, RIGHT, "Rider")
	-- (their own server's players say the same; the riders' claims are for another server and count for nothing)
	local d = add(w, ANA, OTHER, { driver = true, pick = WRONG })
	drive(w, d)
	for _, r in ipairs(rs) do Swarm.setWindow(r.c, true) end
	w:advance(120)
	eq(field(d, 29, ""), "G", "the type goes out")
	for _, r in ipairs(rs) do
		if r.what:find("picked") then eq(lists(r.c, d), false, "never listed by the rider on " .. r.what) end
	end
	T.clean(w)
end)

test("298 server type: three players who say another type put the pick in doubt: kept, saved, told to nobody, leaves nobody out", function()
	local w = world()
	local d = add(w, ANA, SERVER, { driver = true, pick = WRONG })
	local W = d.W
	local pve = add(w, "Pve Driver", SERVER, { driver = true, pick = RIGHT, ver = OLD["2.9.7"] and "2.9.7" or nil })
	drive(w, pve)
	eq(W.RulesetSure(), WRONG, "one other: the pick counts")
	for _, k in ipairs({ "pve one", "pve two", "pve three" }) do W.HeardRealmClaim(k, "F7401") end
	eq(W.RulesetDoubt(), RIGHT, "what the others say")
	eq(W.Ruleset(), WRONG, "the pick stays")
	eq(W.RulesetSource(), "chosen")
	eq(W.RulesetKnown(), WRONG, "the proofs still go by it")
	eq(W.RulesetSure(), nil, "told to nobody")
	eq(W.RealmClaimTag(), nil, "nor taught to others")
	drive(w, d)
	eq(field(d, 29), nil, "not on the community's channel either")
	w:advance(60)
	ok(lists(d, pve), "the driver of the right type, left out before, is listed")
	-- after a relog the first beacon is right already
	local db = W.db
	w:logout(d)
	d = add(w, ANA, SERVER, { driver = true, db = db })
	eq(d.W.RulesetDoubt(), RIGHT, "remembered")
	drive(w, d)
	eq(field(d, 29, ""), nil)
	-- the right pick ends it
	ok(d.W.SetRuleset(RIGHT))
	eq(d.W.RulesetDoubt(), nil)
	eq(d.W.RulesetSure(), RIGHT)
	eq(field(d, 29, ""), "F")
	T.clean(w)
end)

test("298 server type: a right pick is not put in doubt by few, by another server, or against as many who say the same", function()
	local w = world()
	local d = add(w, ANA, SERVER, { driver = true, pick = RIGHT })
	local W = d.W
	for i = 1, 9 do W.HeardRealmClaim("far " .. i, "G7402") end
	eq(W.RulesetDoubt(), nil, "nine of another server")
	W.HeardRealmClaim("same a", "F7401")
	W.HeardRealmClaim("same b", "F7401")
	for i = 1, 4 do W.HeardRealmClaim("liar " .. i, "G7401") end
	eq(W.RulesetDoubt(), nil, "four against two who say the same")
	eq(W.RulesetSure(), RIGHT)
	for _ = 1, 9 do W.HeardRealmClaim("liar 1", "G7401") end
	eq(W.RulesetDoubt(), nil, "one player many times is one player")
	-- a type the game, the founders' list or the memory of a named realm gives is never in doubt
	local f = add(w, "Founder Driver", 6945, { driver = true })
	for i = 1, 9 do f.W.HeardRealmClaim("liar " .. i, "G6945") end
	eq(f.W.RulesetSure(), "EU-PvE")
	-- the Helper's servers table is enough, its one list is not
	d.env.WuberHelperData = { v = 1, made = 1, [WRONG] = { A = {} } }
	eq(W.RulesetDoubt(), nil, "the Helper's one list")
	d.env.WuberHelperData = { v = 1, made = 1, servers = { [SERVER] = WRONG } }
	eq(W.RulesetDoubt(), WRONG, "the Helper's servers table")
	T.clean(w)
end)

test("298 server type: in doubt it is asked once more with their type marked, and the check page says it", function()
	local w = T.newWorld({ realm = "", seed = 5 })
	local function join(db)
		local c = w:addClient(ANA, { spot = "Ratchet", class = "WARLOCK", shards = 28, realm = "", saved = db and { Wuber = db } or nil })
		local old = c.env.UnitGUID
		c.env.UnitGUID = function(unit) if unit == "player" then return "Player-" .. SERVER .. "-0A1B2C3D" end return old(unit) end
		T.settle(w)
		c.W.db.coach = true
		return c
	end
	local c = join()
	local W, Bird = c.W, c.W.Mod("UI.Bird")
	local Row = assert(loadfile(T.dir .. "/ruleset/realm_row.lua"))()(T) -- (3.0.0) a row on Ride home
	local function card() return (Row.shows(c)) end
	ok(W.SetRuleset(WRONG), "the wrong tap")
	eq(Bird.RealmAskWhy(true), "known")
	w:advance(61)
	W.UI.Toggle(true)
	w:advance(3)
	eq(card(), false, "a pick nobody doubts is not asked about")
	local D = W.Driver
	eq(D.ReachFacts(w.time).saidType, nil)
	for _, k in ipairs({ "pve one", "pve two", "pve three" }) do W.HeardRealmClaim(k, "F7401") end
	w:advance(3)
	ok(card(), "asked again")
	eq(#c:findText("Which server type are you on?", false, true), 1, "the same question")
	local region, types = Row.lit(Row.unfold(w, c))
	eq(region, "US", "the region the others say is lit")
	eq(types, "PvE", "only the type the others say is marked")
	-- the same tap again stands and is not asked about a third time
	Row.tap(w, c, "PvP")
	w:advance(3)
	eq(card(), false)
	ok(Bird.RealmAskWhy(true) ~= nil, "nor asked again")
	eq(W.Char().realmRow, RIGHT, "remembered for the next session")
	eq(W.Ruleset(), WRONG)
	-- the check page: the last of its lines, as riders do see the driver
	local base = { open = true, listed = true, bstate = "open", seats = 7, price = 15000, age = 300, live = "WuberRideA", joinedLive = true,
		echoLive = true, echoOn = "WuberRideA", othersLive = 20 }
	eq(D.ReachState(0, base).key, "ok")
	base.saidType, base.myType = "US PvE", "US PvP"
	local s = D.ReachState(0, base)
	eq(s.key, "type")
	eq(s.level, "warn")
	eq(s.line, "Server type: US PvP")
	eq(s.todo, "Other players here say US PvE. If that's right, change Server type in Settings.")
	base.seats = 0
	eq(D.ReachState(0, base).key, "full", "anything that keeps riders away goes first")
	ok(W.SetRuleset(RIGHT))
	eq(Bird.RealmAskWhy(true), "known")
	T.clean(w)
end)
