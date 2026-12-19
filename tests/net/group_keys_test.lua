local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function countKeys(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function stubUnits(c, units)
	local orig = c.W.UnitName
	c.W.UnitName = function(unit)
		if units[unit] ~= nil then return units[unit] end
		return orig(unit)
	end
end

test("GroupKeys: returns empty table when solo", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local got = c.W.GroupKeys()
	eq(countKeys(got), 0, "solo player has no group keys")
	T.clean(w)
end)

test("GroupKeys: collects party members and skips except", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	stubUnits(c, {
		party1 = "Testchar",
		party2 = "Bess Driver",
	})

	local all = c.W.GroupKeys()
	eq(countKeys(all), 2, "both party members included when except is nil")
	ok(all[c.W.Key("Testchar")], "party1 key present")
	ok(all[c.W.Key("Bess Driver")], "party2 key present")

	local filtered = c.W.GroupKeys(c.W.Key("Testchar"))
	eq(countKeys(filtered), 1, "excluded party member omitted")
	ok(not filtered[c.W.Key("Testchar")], "except key absent")
	ok(filtered[c.W.Key("Bess Driver")], "non-excluded party member kept")
	T.clean(w)
end)

test("GroupKeys: collects raid members while excluding self and except", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	stubUnits(c, {
		raid1 = "Anita Lift",
		raid2 = "Testchar",
		raid3 = "Carl Rider",
	})

	local got = c.W.GroupKeys(c.W.Key("Carl Rider"))
	eq(countKeys(got), 1, "only non-self, non-excluded raid member included")
	ok(got[c.W.Key("Testchar")], "other raid member included")
	ok(not got[c.W.Key("Anita Lift")], "self excluded from raid keys")
	ok(not got[c.W.Key("Carl Rider")], "except key excluded from raid keys")
	T.clean(w)
end)
