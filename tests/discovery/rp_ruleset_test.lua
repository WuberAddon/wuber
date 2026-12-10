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

---------------------------------------------------------------------------
-- Gossip and "usually around": the two other readers of seenDrivers
---------------------------------------------------------------------------
local function rpRider()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	return w, c
end

local function joined(list) return table.concat(list, ",") end

test("rp ruleset: gossip never passes on a saved driver from another ruleset", function()
	local w, c = rpRider()
	seed(c)
	local names = joined(c.W.Mod("Net.Discovery").gossipNames(nil))
	ok(names:find("Rp Lock", 1, true), "this ruleset's driver is passed on (" .. names .. ")")
	ok(names:find("Old Lock", 1, true), "an old untagged one is passed on (" .. names .. ")")
	ok(not names:find("Pvp", 1, true), "no PvP driver in the names (" .. names .. ")")
	clean(w)
end)

test("rp ruleset: a directory name with a ruleset is not passed on while ours is unknown", function()
	local w = newWorld({ realm = false })
	local c = rider(w, "Rp Rider", { realm = false })
	w:advance(1)
	eq(c.W.Ruleset(), nil, "ruleset unknown")
	c.W.db.directory = {
		["pvp lock"] = { name = "Pvp Lock", lastSeen = c.env.time(), ruleset = "EU-PvP" },
		["old lock"] = { name = "Old Lock", lastSeen = c.env.time() - 60 },
	}
	eq(joined(c.W.DirectoryNames("x y")), "Old Lock", "untagged only")
	clean(w)
end)

-- six sightings at one hour on six days
local function sixDays(c, ruleset)
	local list = {}
	for i = 1, 6 do list[i] = { name = "Lock " .. i, at = c.env.time() - i * 86400, ruleset = ruleset } end
	return list
end

test("rp ruleset: usually-around hours count only this ruleset's sightings", function()
	local w, c = rpRider()
	local hours = c.W.Mod("UI.Rider.Home").usualHours
	c.W.db.rides = {}
	c.W.db.seenDrivers = sixDays(c, "EU-PvP")
	eq(hours(), nil, "sightings on PvP say nothing about this realm")
	c.W.db.seenDrivers = sixDays(c, "EU-RP")
	ok(hours() ~= nil, "this ruleset's sightings count")
	c.W.db.seenDrivers = sixDays(c, nil)
	ok(hours() ~= nil, "old untagged sightings count")
	c.W.db.seenDrivers = {}
	c.W.db.rides = sixDays(c, "EU-PvP")
	eq(hours(), nil, "trips on PvP say nothing either")
	c.W.db.rides = sixDays(c, "EU-RP")
	ok(hours() ~= nil, "this ruleset's trips count")
	clean(w)
end)

---------------------------------------------------------------------------
-- Whisper contacts, favourites and trip history
---------------------------------------------------------------------------
local function contactKeys(c)
	local out = {}
	for _, e in ipairs(c.W.Contacts()) do out[e.key] = true end
	return out
end

test("rp ruleset: a new contact is saved with the ruleset; an old untagged one stays untagged", function()
	local w, c = rpRider()
	local remember = c.W.Mod("Net.Discovery").rememberPeer
	remember("new pal", "New Pal", "New Pal")
	eq(c.W.db.peers["new pal"].ruleset, "EU-RP", "tagged")
	c.W.db.peers["old pal"] = { name = "Old Pal", addr = "Old Pal", at = c.env.time() - 60 }
	remember("old pal", "Old Pal", "Old Pal")
	eq(c.W.db.peers["old pal"].ruleset, nil, "an old entry is not tagged")
	clean(w)
end)

test("rp ruleset: a contact from another ruleset is not asked", function()
	local w, c = rpRider()
	local at = c.env.time() - 60
	c.W.db.peers = {
		["pvp pal"] = { name = "Pvp Pal", addr = "Pvp Pal", at = at, ruleset = "EU-PvP" },
		["rp pal"] = { name = "Rp Pal", addr = "Rp Pal", at = at, ruleset = "EU-RP" },
		["old pal"] = { name = "Old Pal", addr = "Old Pal", at = at },
	}
	local keys = contactKeys(c)
	ok(keys["rp pal"] and keys["old pal"], "same ruleset and untagged are contacts")
	ok(not keys["pvp pal"], "the PvP contact is not")
	ok(c.W.db.peers["pvp pal"], "but it stays saved for the PvP character")
	c.W.WhisperRound("full", true)
	w:advance(10)
	for _, m in ipairs(msgs(w, "Q", c.player.name, "WHISPER")) do
		ok(m.target ~= "Pvp Pal", "no Q to the PvP contact")
	end
	clean(w)
end)

test("rp ruleset: a favourite made on another ruleset is not asked", function()
	local w, c = rpRider()
	eq(c.W.ToggleFav("Rp Fav"), true)
	eq(c.W.db.favRuleset["rp fav"], "EU-RP", "a new favourite is tagged")
	c.W.db.favs["pvp fav"], c.W.db.favRuleset["pvp fav"] = true, "EU-PvP"
	c.W.db.favs["old fav"] = true
	ok(knows(c, "rp fav"), "same ruleset: asked")
	ok(knows(c, "old fav"), "old untagged favourite: asked")
	ok(not knows(c, "pvp fav"), "other ruleset: not asked")
	ok(c.W.IsFav("pvp fav"), "it is still a favourite")
	c.W.ToggleFav("Rp Fav")
	eq(c.W.db.favRuleset["rp fav"], nil, "the tag goes with the favourite")
	clean(w)
end)

local function trip(c, driver, dest, ruleset)
	return { at = c.env.time() - 3600, driver = driver, driverKey = driver:lower(), dest = dest, price = 5000, ruleset = ruleset }
end

test("rp ruleset: a new trip is saved with the ruleset", function()
	local w, c = rpRider()
	c.W.AddTrip({ at = c.env.time(), driver = "Rp Lock", driverKey = "rp lock", dest = "Ratchet", price = 5000 })
	eq(c.W.db.rides[#c.W.db.rides].ruleset, "EU-RP")
	clean(w)
end)

test("rp ruleset: drivers from trips on another ruleset are neither asked nor suggested, and the trips still count", function()
	local w, c = rpRider()
	c.W.AddTrip(trip(c, "Pvp Lock", "Undercity", "EU-PvP"))
	c.W.AddTrip(trip(c, "Pvp Lock", "Undercity", "EU-PvP"))
	c.W.AddTrip(trip(c, "Pvp Lock", "Undercity", "EU-PvP"))
	ok(not knows(c, "pvp lock"), "not asked")
	eq(c.W.Usual(), nil, "no usual driver from PvP trips")
	eq(c.W.Usual(true).dest, "Undercity", "the usual place still counts every trip")
	c.W.AddTrip(trip(c, "Rp Lock", "Ratchet", "EU-RP"))
	eq(c.W.Usual().driverKey, "rp lock", "the usual driver is the one on this ruleset")
	c.W.db.rides[#c.W.db.rides + 1] = trip(c, "Old Lock", "Gadgetzan")
	ok(knows(c, "rp lock") and knows(c, "old lock"), "same ruleset and untagged trips: asked")
	eq(c.W.Stats().rides, 4, "every added trip counts in the stats")
	clean(w)
end)
