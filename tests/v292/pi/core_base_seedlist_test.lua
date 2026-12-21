local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("v292 pi Core.Base: SeedList and IsSeed ignore a guessed ruleset", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local db = W.db or (W.InitDB and W.InitDB())

	c.env.GetRealmName = function() return "" end
	c.env.GetNormalizedRealmName = function() return "" end
	c.env.UnitFullName = function() return "Testchar", "" end
	c.env.UnitGUID = function() return "Player-" .. 9999 .. "-" .. string.format("%08X", 1) end
	c.env.WuberHelperData = { v = 1, servers = { [9999] = "EU-PvE" } }

	W.myKey = W.Key("Testchar")
	db.chars = db.chars or {}
	db.chars[W.myKey] = {}
	db.serverRuleset = {}
	db.serverRulesetChosen = {}
	db.serverRulesetHeard = {}

	eq(W.Ruleset(), "EU-PvE", "helper guess supplies EU-PvE")
	eq(W.RulesetSource(), "helper", "ruleset source is a guess")
	eq(W.RulesetKnown(), nil, "a guess is not a known ruleset")
	eq(W.OnFounderRuleset(), false, "a guess is not on the founder ruleset")

	eq(#W.SeedList(), 0, "SeedList must be empty when the ruleset is only a guess")
	eq(W.IsSeed("Anita Lift"), false, "founders must not count as seeds on a guessed ruleset")
	ok(#W.SeedList("EU-PvE") > 0, "explicit ruleset argument still returns its seeds")

	-- Peer guess is also not a known ruleset.
	c.env.WuberHelperData = nil
	db.serverRulesetHeard = { [9999] = "EU-PvE" }
	eq(W.RulesetSource(), "peers", "peer claim supplies guess")
	eq(W.RulesetKnown(), nil, "peer guess is not known")
	eq(#W.SeedList(), 0, "SeedList must be empty on a peer-guessed ruleset")

	T.clean(w)
end)
