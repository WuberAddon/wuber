-- Drivers of another ruleset never reach a rider: WuberDB is account-wide, so a Roleplay character must skip the
-- drivers its PvP alt heard (whispers do not cross rulesets), and Roleplay realm names must read as such.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local newWorld, clean, msgs = T.newWorld, T.clean, T.msgs

local RP_REALM = "CAMWOW EU1 Realm 3 RP"

local function rider(w, name, opts)
	opts = opts or {}
	return w:addClient(name, {
		spot = "Orgrimmar", class = "MAGE", faction = "Horde", allowMissing = true,
		realm = opts.realm, saved = opts.db and { Wuber = opts.db } or nil,
	})
end

-- WuberDB is account-wide: a driver heard by this account's PvP alt sits in seenDrivers tagged "EU-PvP"
local function heardOnPvp(c)
	c.W.db.seenDrivers["pvp lock"] = { name = "Pvp Lock", addr = "Pvp Lock", at = c.env.time() - 3600, ruleset = "EU-PvP" }
end

local function knows(c, key)
	for _, e in ipairs(c.W.KnownDrivers()) do
		if e.key == key then return true end
	end
	return false
end

test("rp ruleset: a Roleplay rider does not ask a driver its account heard on PvP (realm named)", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	eq(c.W.Ruleset(), "EU-RP", "the rider knows it is on EU-RP")
	heardOnPvp(c)
	ok(not knows(c, "pvp lock"), "a driver saved with ruleset EU-PvP is not in an EU-RP rider's KnownDrivers")
	clean(w)
end)

test("rp ruleset: a Roleplay rider whispers no Q to a driver its account heard on PvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	heardOnPvp(c)
	c.W.WhisperRound("full", true)
	w:advance(10)
	local asked = 0
	for _, m in ipairs(msgs(w, "Q", c.player.name, "WHISPER")) do
		if m.target == "Pvp Lock" then asked = asked + 1 end
	end
	eq(asked, 0, "no Q whispered to the PvP driver (it can never answer from another ruleset)")
	clean(w)
end)

test("rp ruleset: same, on today's build (no realm name, the remembered EU-RP)", function()
	local w = newWorld({ realm = false })
	local c = rider(w, "Rp Rider", { realm = false, db = { chars = { ["rp rider"] = { ruleset = "EU-RP" } } } })
	w:advance(1)
	eq(c.W.Ruleset(), "EU-RP", "the remembered ruleset is used while the game names no realm")
	heardOnPvp(c)
	ok(not knows(c, "pvp lock"), "a driver saved with ruleset EU-PvP is not in an EU-RP rider's KnownDrivers")
	clean(w)
end)

test("rp ruleset: Roleplay spelled out: CAMWOW EU1 Realm 3 Roleplay reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU1 Realm 3 Roleplay"), "EU-RP", "2a Roleplay spelled out")
	clean(w)
end)

test("rp ruleset: Roleplay normalised: CAMWOWEU1Realm3Roleplay reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOWEU1Realm3Roleplay"), "EU-RP", "2b Roleplay normalised")
	clean(w)
end)

test("rp ruleset: RP PvP with a space: CAMWOW EU4 Realm 7 RP PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 RP PvP"), "EU-RPPvP", "2c RP PvP with a space")
	clean(w)
end)

test("rp ruleset: Roleplay PvP: CAMWOW EU4 Realm 7 Roleplay PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 Roleplay PvP"), "EU-RPPvP", "2d Roleplay PvP")
	clean(w)
end)

test("rp ruleset: RP-PvP: CAMWOW EU4 Realm 7 RP-PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 RP-PvP"), "EU-RPPvP", "2e RP-PvP")
	clean(w)
end)

test("rp ruleset: RP: CAMWOW EU1 Realm 3 RP reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU1 Realm 3 RP"), "EU-RP", "2f RP")
	clean(w)
end)

test("rp ruleset: other spellings and spacings of Roleplay and RP-PvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	local of = c.W.RulesetOf
	eq(of("CAMWOW EU4 Realm 7 RP  -  PvP"), "EU-RPPvP", "spaces and a hyphen")
	eq(of("CAMWOW US4 Realm 7 Roleplay-PvP"), "US-RPPvP", "Roleplay-PvP")
	eq(of("CAMWOWEU4Realm7RPPvP"), "EU-RPPvP", "normalised RPPvP")
	eq(of("CAMWOWEU4Realm7RoleplayPvP"), "EU-RPPvP", "normalised RoleplayPvP")
	eq(of("CAMWOWEU4Realm7RP-PvP"), "EU-RPPvP", "normalised with a hyphen")
	eq(of("CAMWOW EU4 Realm 7 PvP"), "EU-PvP", "plain PvP is still PvP")
	eq(of("CAMWOW EU4 Sharp PvP"), "EU-PvP", "a word that only ends in rp is not RP")
	eq(of("CAMWOW EU4 Realm 7 Normal"), "EU-PvE", "Normal is still PvE")
	clean(w)
end)

-- one seen driver each: this ruleset's, another's, and an old entry saved without a ruleset
local function seed(c)
	local list, at = c.W.db.seenDrivers, c.env.time()
	list["rp lock"] = { name = "Rp Lock", addr = "Rp Lock", at = at - 7200, ruleset = "EU-RP", place = "Orgrimmar" }
	list["old lock"] = { name = "Old Lock", addr = "Old Lock", at = at - 10800, place = "Orgrimmar" }
	list["pvp lock"] = { name = "Pvp Lock", addr = "Pvp Lock", at = at - 60, ruleset = "EU-PvP", place = "Thunder Bluff" }
	list["pvp alt"] = { name = "Pvp Alt", addr = "Pvp Alt", at = at - 60, ruleset = "EU-PvP", place = "Thunder Bluff" }
end

test("rp ruleset: its own ruleset's drivers and old untagged ones are still asked", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	seed(c)
	ok(knows(c, "rp lock"), "same ruleset: known")
	ok(knows(c, "old lock"), "untagged: known")
	ok(not knows(c, "pvp lock"), "other ruleset: not known")
	clean(w)
end)

test("rp ruleset: a character that does not know its ruleset asks only untagged drivers", function()
	local w = newWorld({ realm = false })
	local c = rider(w, "Rp Rider", { realm = false })
	w:advance(1)
	eq(c.W.Ruleset(), nil, "nothing named, nothing remembered")
	seed(c)
	ok(knows(c, "old lock"), "untagged: known")
	ok(not knows(c, "rp lock"), "tagged EU-RP: not known")
	ok(not knows(c, "pvp lock"), "tagged EU-PvP: not known")
	clean(w)
end)

test("rp ruleset: recent places and Home's last heard count only this ruleset's drivers", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	seed(c)
	local places = c.W.DriverList.RecentPlaces(c.env.time())
	eq(#places, 1, "only one place: the PvP pair does not count")
	eq(places[1].place, "Orgrimmar", "the RP and the untagged driver")
	eq(places[1].count, 2, "both counted")
	local last = c.W.Mod("UI.Rider.Home").lastSeenDriver
	eq(last(), c.W.Ago(7200), "the newer PvP sighting is not the last heard")
	clean(w)
end)

test("rp ruleset: usual hours of a driver on another ruleset are not used", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	seed(c)
	local list, today = c.W.db.seenDrivers, c.W.DayInfo(c.env.time())
	for _, key in ipairs({ "rp lock", "pvp lock" }) do
		list[key].hours, list[key].hoursFade = string.rep("5", 24), today
	end
	eq(c.W.DriverUsuallyOn("rp lock", c.env.time()), true, "same ruleset")
	eq(c.W.DriverUsuallyOn("pvp lock", c.env.time()), false, "other ruleset")
	clean(w)
end)
