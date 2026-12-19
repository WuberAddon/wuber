local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("pi282 DR.Crew reports local warlock without ritual as helper", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = c.W.Drive

	-- Make Ritual of Summoning unknown to the local warlock.
	c.env.C_Spell = c.env.C_Spell or {}
	c.env.C_Spell.GetSpellInfo = function() return nil end
	-- Advance past the 10s login spellbook wait so CantSummon is certain.
	w:advance(11)

	eq(DR.IsWarlock(), true, "client is a warlock")
	eq(DR.CantSummon(c.W.myKey), true, "local warlock without ritual cannot summon")

	local crew = DR.Crew()
	ok(crew[1] and crew[1].me, "first crew entry is me")
	eq(crew[1].warlock, true, "local warlock still has warlock = true")
	eq(crew[1].role, "helper", "local warlock who cannot summon should have role = helper")
	eq(crew[1].shards, nil, "a helper row carries no shard count, as the crew's own rows for a helper do")

	T.clean(w)
end)
