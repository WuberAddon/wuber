-- W.IsSeed: seed drivers are matched by name or key, on the ruleset that lists them only.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("is_seed: false for nil, empty and non-seed names", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	eq(c.W.IsSeed(nil), false, "nil is not a seed")
	eq(c.W.IsSeed(""), false, "empty string is not a seed")
	eq(c.W.IsSeed("Testchar"), false, "non-seed player name returns false")
	T.clean(w)
end)

test("is_seed: matches every name of the ruleset's seed list by name, key and lower case", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local seeds = c.W.SeedList()
	ok(#seeds > 0, "the founders' ruleset has seeds")
	eq(seeds[1], T.ANITA, "founders come first")
	for _, name in ipairs(seeds) do
		eq(c.W.IsSeed(name), true, name .. ": recognised by name")
		eq(c.W.IsSeed(c.W.Key(name)), true, name .. ": recognised by key")
		eq(c.W.IsSeed(string.lower(name)), true, name .. ": recognised in lower case")
	end
	T.clean(w)
end)

test("is_seed: a seed name is no seed on another ruleset or where the realm names none", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local us = w:addClient("Usa Rider", { spot = "Orgrimmar", class = "MAGE", realm = "CAMWOW US2 Realm 1 PvP", allowMissing = true })
	eq(us.W.IsSeed(T.ANITA), false, "the founders' name is no seed on a US PvP realm")
	T.clean(w)

	local w2 = T.newWorld()
	local none = w2:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	eq(none.W.IsSeed(T.ANITA), false, "no ruleset, no seeds")
	T.clean(w2)
end)
