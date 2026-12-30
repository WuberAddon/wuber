-- 2.8.2: nobody has to pick a realm type. The game names no realm on WoW Forever; Wuber knows a server's realm type from
-- the player's pick, its memory, the founders' servers, the Wuber Helper's servers table (WuberHelperData.servers), what
-- 3 or more other Wuber players on the same server id said (D field 32, Q field 9), or the Helper's one list; only when
-- none knows it, a row on Ride home asks (3.0.0: never a card by itself). A guess is never sent on, never saved as
-- this character's or this server's own type, and never beats the player's own pick.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local newWorld, settle, clean = T.newWorld, T.settle, T.clean
local Row = assert(loadfile(T.dir .. "/ruleset/realm_row.lua"))()(T)

-- A client on server id `server` whose game names no realm. opts.driver: a Warlock; opts.db: the account's WuberDB.
local function add(w, name, server, opts)
	opts = opts or {}
	local c = w:addClient(name, { spot = opts.spot or "Orgrimmar", class = opts.driver and "WARLOCK" or "MAGE",
		money = 100000, realm = "", saved = opts.db and { Wuber = opts.db } or nil, allowMissing = true })
	local old = c.env.UnitGUID
	c.env.UnitGUID = function(unit)
		if unit == "player" then return "Player-" .. server .. "-0A1B2C3D" end
		return old(unit)
	end
	return c
end

-- n drivers on server who picked rs, beaconing
local function drivers(w, n, server, rs, first)
	local out = {}
	for i = 1, n do
		local d = add(w, (first or "Claim") .. " Driver" .. string.char(96 + i), server, { driver = true })
		out[i] = d
	end
	settle(w)
	for _, d in ipairs(out) do
		eq(d.W.SetRuleset(rs), true, "driver picks " .. rs)
		d.W.SetDriving(true)
	end
	return out
end

test("zero setup 282: three players on this server who know their type teach a new player (peers), never saved or sent on", function()
	local w = newWorld({ realm = "" })
	drivers(w, 3, 7101, "EU-PvP")
	local rider = add(w, "New Rider", 7101)
	settle(w)
	w:advance(90)
	rider.W.Ping()
	w:advance(30)
	eq(rider.W.Ruleset(), "EU-PvP", "learned from the three drivers")
	eq(rider.W.RulesetSource(), "peers")
	eq(rider.W.RulesetKnown(), nil, "a guess, not known")
	eq(rider.W.db.serverRulesetHeard[7101], "EU-PvP", "remembered for this server as heard")
	eq(rider.W.db.serverRuleset[7101], nil, "not as this server's own type")
	local me = rider.W.db.chars[rider.W.myKey]
	eq(me and me.ruleset, nil, "not saved as this character's type (the Helper reads it)")
	eq(rider.W.RealmClaimTag(), nil, "a guess is never claimed to others")
	eq(rider.W.OnFounderRuleset(), false, "a guess never lets the founders be whispered")
	clean(w)
end)

test("zero setup 282: two players are not enough, and another server's claims count for nothing", function()
	local w = newWorld({ realm = "" })
	drivers(w, 2, 7102, "EU-PvP")
	drivers(w, 3, 7199, "EU-RP", "Far")
	local rider = add(w, "Lone Rider", 7102)
	settle(w)
	w:advance(90)
	rider.W.Ping()
	w:advance(30)
	eq(rider.W.Ruleset(), nil, "two claims for this server, three for another: still not known")
	local W = rider.W
	eq(W.HeardRealmClaim("Third Claimer", "B7102"), true, "a third agreeing player on this server settles it")
	eq(W.Ruleset(), "EU-PvP")
	clean(w)
end)

test("zero setup 282: conflicting claims need a clear majority", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Judge Rider", 7103)
	settle(w)
	local W = c.W
	for _, k in ipairs({ "Pve One", "Pve Two" }) do W.HeardRealmClaim(k, "A7103") end
	for _, k in ipairs({ "Pvp One", "Pvp Two", "Pvp Three" }) do W.HeardRealmClaim(k, "B7103") end
	eq(W.Ruleset(), nil, "3 against 2: no type taken")
	W.HeardRealmClaim("Pvp Four", "B7103")
	W.HeardRealmClaim("Pvp Five", "B7103")
	eq(W.Ruleset(), "EU-PvP", "5 against 2: taken")
	-- one player saying it twice is still one player; garbage is ignored
	W.ResetRealmClaims()
	W.db.serverRulesetHeard = {}
	for _ = 1, 5 do W.HeardRealmClaim("Same Player", "C7103") end
	eq(W.HeardRealmClaim("Junk", "Z7103"), false, "an unknown code")
	eq(W.HeardRealmClaim("Junk", "B"), false, "no server id")
	eq(W.HeardRealmClaim("Junk", "B7103x"), false, "not a claim")
	eq(W.Ruleset(), nil, "one player five times is not three players")
	clean(w)
end)

test("zero setup 282: the player's own pick is never overridden by claims or the Helper", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Picky Rider", 7104)
	settle(w)
	local W = c.W
	eq(W.SetRuleset("EU-PvE"), true)
	eq(W.RealmClaimTag(), "A7104", "a pick is claimed to others, with this server id")
	c.env.WuberHelperData = { v = 1, made = 1, servers = { [7104] = "EU-HC" } }
	for _, k in ipairs({ "A One", "A Two", "A Three", "A Four" }) do W.HeardRealmClaim(k, "B7104") end
	eq(W.Ruleset(), "EU-PvE", "the pick stands")
	eq(W.RulesetSource(), "chosen")
	eq(W.RealmClaimTag(), nil, "(2.9.8) but not told on while the others say another type (W.RulesetDoubt)")
	clean(w)
end)

test("zero setup 282: the founders' servers are known and claimed; the Helper's servers table and one list are guesses", function()
	local w = newWorld({ realm = "" })
	local f = add(w, "Founder Server Rider", 6945)
	settle(w)
	eq(f.W.Ruleset(), "EU-PvE")
	eq(f.W.RulesetSource(), "founders")
	eq(f.W.RealmClaimTag(), "A6945")

	local h = add(w, "Helper Rider", 7201)
	settle(w)
	h.env.WuberHelperData = { v = 1, made = 1, servers = { [7201] = "US-RP" } }
	h.W.db.serverRulesetHeard = { [7201] = "EU-PvP" }
	eq(h.W.Ruleset(), "US-RP", "the Helper's servers table (3+ installs agree) goes before players heard")
	eq(h.W.RulesetSource(), "helper")
	eq(h.W.RulesetKnown(), nil)
	eq(h.W.RealmClaimTag(), nil, "never claimed to others")
	h.env.WuberHelperData = { v = 1, made = 1 }
	eq(h.W.Ruleset(), "EU-PvP", "with no Helper entry: the players heard")

	local l = add(w, "List Rider", 7202)
	settle(w)
	l.env.WuberHelperData = { v = 1, made = 1, ["EU-PvP"] = { A = {} } }
	eq(l.W.Ruleset(), "EU-PvP", "the Helper's one list: the player's own pick in the Helper")
	eq(l.W.RulesetSource(), "helperlist")
	l.env.WuberHelperData = { v = 1, made = 1, ["EU-PvP"] = { A = {} }, ["EU-PvE"] = { H = {} } }
	eq(l.W.Ruleset(), nil, "lists for two types: no guess")
	l.env.WuberHelperData = { v = 1, made = 1, servers = { [7202] = "EU-Mythic" } }
	eq(l.W.Ruleset(), nil, "a value that is no realm type counts for nothing")
	clean(w)
end)

test("zero setup 282: the wire carries a known type only; older clients read the new fields as nothing", function()
	local w = newWorld({ realm = "" })
	local known = drivers(w, 1, 7301, "EU-PvP", "Known")[1]
	local guess = add(w, "Guess Driver", 7302, { driver = true })
	settle(w)
	guess.env.WuberHelperData = { v = 1, made = 1, servers = { [7302] = "EU-PvP" } }
	guess.W.SetDriving(true)
	w:advance(10)
	local B = known.W.Mod("Net.Beacons")
	local f = { B.beaconArgs(B.beaconFor(nil)) }
	eq(f[29], "B", "field 29: the known type's code")
	eq(f[32], "B7301", "field 32: code and server id")
	ok(f[30] == nil or f[30] == "", "field 30 stays GLOW UP's: no claim there")
	local text = known.W.Encode("D", B.beaconArgs(B.beaconFor(nil)))
	ok(#text <= 250, "the D still fits in 250 bytes")
	local GB = guess.W.Mod("Net.Beacons")
	local g = { GB.beaconArgs(GB.beaconFor(nil)) }
	ok(g[29] == nil or g[29] == "", "a guess puts no type in field 29")
	ok(g[32] == nil or g[32] == "", "nor a claim in field 32")
	-- the question: field 8 stays empty (no cold-ask id), the claim is field 9
	local q = B.qArgs("")
	eq(q[7], known.W.VERSION, "field 7: the version as before")
	eq(q[8], "", "field 8 empty")
	eq(q[9], "B7301", "field 9: the claim")
	local slots = known.W.Mod("Net.ChannelSlots")
	eq(slots.coldHeard("Asker", "Asker", q, nil, nil), false, "a plain question with a claim is no cold ask")
	-- an older client's D (no field 32) and Q (no field 9) teach nothing and break nothing
	local r = add(w, "Old Peer Rider", 7301)
	settle(w)
	local short = { B.beaconArgs(B.beaconFor(nil)) }
	short[32] = nil
	r.W.Mod("Net.Beacons").heardBeacon("Known Drivera", "Known Drivera", r.W.Key("Known Drivera"), short, 1, "CHANNEL")
	ok(r.W.drivers[r.W.Key("Known Drivera")] ~= nil, "the driver is listed from an old-style beacon")
	eq(r.W.Ruleset(), nil, "and nothing is learned from it")
	clean(w)
end)

test("zero setup 282: a click and two taps answer the row on Ride home, and it is never shown once known", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Asked Rider", 7401)
	settle(w)
	c.W.db.coach = true -- (the first-open tips were read)
	c.W.UI.Toggle(true)
	w:advance(5)
	eq(Row.shows(c), false, "not in the first minute (other players may say it)")
	w:advance(60)
	eq(Row.shows(c), true, "the question stands there once the window is open after the first minute")
	Row.tap(w, c, "EU") -- (2.9.9: no region is lit before; tests/v2961/server_type_test.lua)
	Row.tap(w, c, "PvP")
	w:advance(1)
	eq(c.W.Ruleset(), "EU-PvP", "set for this server")
	eq(c.W.RulesetChosen(), true, "as the player's own pick")
	eq(Row.shows(c), false, "the row is gone")
	c.W.UI.Toggle(false)
	w:advance(1)
	c.W.UI.Toggle(true)
	w:advance(5)
	eq(Row.shows(c), false, "never again once known")

	local u = add(w, "Us Rider", 7402)
	settle(w)
	w:advance(61)
	u.W.UI.Toggle(true)
	w:advance(2)
	Row.tap(w, u, "US")
	Row.tap(w, u, "RP")
	w:advance(1)
	eq(u.W.Ruleset(), "US-RP")

	-- a rider who lists drivers is not asked (it does not matter yet)
	local d = drivers(w, 1, 7403, "EU-PvP", "Listed")[1]
	local m = add(w, "Served Rider", 7403)
	settle(w)
	m.W.db.coach = true
	w:advance(61)
	m.W.Ping()
	w:advance(10)
	ok(#m.W.DriversSorted() > 0, "a driver is listed")
	m.W.UI.Toggle(true)
	w:advance(2)
	eq(Row.shows(m), false, "not asked while drivers are listed")
	ok(d ~= nil)

	local k = add(w, "Known Rider", 6945)
	settle(w)
	w:advance(61)
	k.W.UI.Toggle(true)
	w:advance(2)
	eq(Row.shows(k), false, "a known realm type is never asked")
	clean(w)
end)

test("zero setup 282: Not now counts for that character on that server; not in the first minute", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Once Rider", 7501)
	settle(w)
	c.W.db.coach = true
	local Bird = c.W.Mod("UI.Bird")
	c.W.UI.Toggle(true)
	eq(Bird.RealmAskWhy(), "login", "not in the first minute")
	w:advance(62)
	eq(Row.shows(c), true, "asked")
	Row.tap(w, c, "Not now")
	w:advance(1)
	eq(Row.shows(c), false, "put away")
	eq(c.W.Ruleset(), nil, "still not known")
	eq(Bird.RealmAskWhy(true), "asked here")
	-- another character of this account on the same server has the row, and its answer is the answer for the first one too
	local s = add(w, "Twin Rider", 7501, { db = c.W.db })
	settle(w)
	s.W.db.coach = true
	w:advance(61)
	s.W.UI.Toggle(true)
	w:advance(2)
	Row.tap(w, s, "EU")
	Row.tap(w, s, "PvE")
	eq(s.W.Ruleset(), "EU-PvE", "answered there")
	local db = s.W.db
	w:logout(c)
	c = add(w, "Once Rider", 7501, { db = db })
	settle(w)
	eq(c.W.Mod("UI.Bird").RealmAskWhy(true), "known", "so nobody of this account is asked on this server")
	-- on another server the question is a new one
	local o = add(w, "Other Rider", 7502, { db = db })
	settle(w)
	o.W.db.coach = true
	w:advance(61)
	o.W.UI.Toggle(true)
	w:advance(2)
	eq(Row.shows(o), true, "asked on another server")
	clean(w)
end)

test("zero setup 282: the question is no card: nothing comes over the game for it, and nothing waits for it", function()
	local w = newWorld({ realm = "" })
	local c = add(w, "Toast Rider", 7701)
	settle(w)
	c.W.db.coach = true
	local function onScreen()
		local n = 0
		for _, kid in ipairs({ c.env.UIParent:GetChildren() }) do if T.H.visible(kid) then n = n + 1 end end
		return n
	end
	local before = onScreen()
	for _ = 1, 12 do
		w:advance(10)
		eq(onScreen(), before, "nothing comes by itself, whatever nobody knows")
	end
	c.W.UI.Toggle(true)
	w:advance(2)
	eq(Row.shows(c), true, "it is on Ride home")
	local open = onScreen()
	Row.unfold(w, c)
	eq(onScreen(), open, "nor does the click bring a card")
	for _, what in ipairs({ "toast", "weekly" }) do
		local may, why, who = c.W.UI.MayOpen(what)
		eq(may, true, what .. " does not wait for the question: " .. tostring(why) .. " " .. tostring(who))
	end
	clean(w)
end)

test("zero setup 282: when the game names the realm again, the name decides and the guesses step aside", function()
	local w = newWorld({ realm = "" })
	drivers(w, 3, 7601, "EU-PvP")
	local r = add(w, "Named Rider", 7601)
	settle(w)
	w:advance(90)
	r.W.Ping()
	w:advance(30)
	eq(r.W.RulesetSource(), "peers", "a guess while the game names nothing")
	r.env.GetRealmName = function() return "Wuber EU PvE" end
	eq(r.W.Ruleset(), "EU-PvE", "the name decides")
	eq(r.W.RulesetSource(), "named")
	eq(r.W.RulesetKnown(), "EU-PvE", "known")
	local tag = r.W.RealmClaimTag()
	ok(tag ~= nil and tag:match("^%u7601$") ~= nil, "and claimed to others: " .. tostring(tag))
	eq(r.W.HeardRealmClaim("Someone", "B7601"), false, "nothing more is learned")
	eq(r.W.Mod("UI.Bird").RealmAskWhy(true), "known", "never asked")
	clean(w)
end)
