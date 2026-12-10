-- Probe for a player report (10 Dec 2026): "I only get suggested drivers from the PvP ruleset, but I'm on
-- Roleplay so requesting a ride always fails." Each test below is one way a driver from another ruleset reaches
-- a Roleplay rider's list or Qs. They FAIL on purpose until the fix lands (report only, no fix in this branch).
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

test("rp probe: cause 1: a Roleplay rider does not ask a driver its account heard on PvP (realm named)", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	w:advance(1)
	eq(c.W.Ruleset(), "EU-RP", "the rider knows it is on EU-RP")
	heardOnPvp(c)
	ok(not knows(c, "pvp lock"), "a driver saved with ruleset EU-PvP is not in an EU-RP rider's KnownDrivers")
	clean(w)
end)

test("rp probe: cause 1c: a Roleplay rider whispers no Q to a driver its account heard on PvP", function()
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

test("rp probe: cause 1b: same, on today's build (no realm name, the remembered EU-RP)", function()
	local w = newWorld({ realm = false })
	local c = rider(w, "Rp Rider", { realm = false, db = { chars = { ["rp rider"] = { ruleset = "EU-RP" } } } })
	w:advance(1)
	eq(c.W.Ruleset(), "EU-RP", "the remembered ruleset is used while the game names no realm")
	heardOnPvp(c)
	ok(not knows(c, "pvp lock"), "a driver saved with ruleset EU-PvP is not in an EU-RP rider's KnownDrivers")
	clean(w)
end)

test("rp probe: cause 2a Roleplay spelled out: CAMWOW EU1 Realm 3 Roleplay reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU1 Realm 3 Roleplay"), "EU-RP", "2a Roleplay spelled out")
	clean(w)
end)

test("rp probe: cause 2b Roleplay normalised: CAMWOWEU1Realm3Roleplay reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOWEU1Realm3Roleplay"), "EU-RP", "2b Roleplay normalised")
	clean(w)
end)

test("rp probe: cause 2c RP PvP with a space: CAMWOW EU4 Realm 7 RP PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 RP PvP"), "EU-RPPvP", "2c RP PvP with a space")
	clean(w)
end)

test("rp probe: cause 2d Roleplay PvP: CAMWOW EU4 Realm 7 Roleplay PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 Roleplay PvP"), "EU-RPPvP", "2d Roleplay PvP")
	clean(w)
end)

test("rp probe: cause 2e RP-PvP (control): CAMWOW EU4 Realm 7 RP-PvP reads as EU-RPPvP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU4 Realm 7 RP-PvP"), "EU-RPPvP", "2e RP-PvP (control)")
	clean(w)
end)

test("rp probe: cause 2f RP (control): CAMWOW EU1 Realm 3 RP reads as EU-RP", function()
	local w = newWorld({ realm = RP_REALM })
	local c = rider(w, "Rp Rider", { realm = RP_REALM })
	eq(c.W.RulesetOf("CAMWOW EU1 Realm 3 RP"), "EU-RP", "2f RP (control)")
	clean(w)
end)
