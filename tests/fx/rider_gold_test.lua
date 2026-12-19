-- Tests of FX.RiderGold in Wuber/FX/Moments.lua.
local T = ...
local test, eq = T.test, T.eq

test("FX.RiderGold returns false for an ordinary player and true for VIG or Creator", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = "testchar"
	W.IsVig = function() return false end
	W.IsCreator = function() return false end
	eq(W.FX.RiderGold(), false, "ordinary player is not rider gold")

	W.IsVig = function(k) return k == "testchar" end
	eq(W.FX.RiderGold(), true, "VIG player is rider gold")

	W.IsVig = function() return false end
	W.IsCreator = function(k) return k == "testchar" end
	eq(W.FX.RiderGold(), true, "Creator player is rider gold")

	T.clean(w)
end)

test("FX.RiderGold falls back to W.Me when W.myKey is nil and returns false when both are nil", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = nil
	W.Me = function() return "anita lift" end
	W.IsVig = function(k) return k == "anita lift" end
	W.IsCreator = function() return false end
	eq(W.FX.RiderGold(), true, "uses W.Me() when W.myKey is nil")

	W.Me = function() return nil end
	eq(W.FX.RiderGold(), false, "returns false when W.myKey and W.Me() are nil")

	W.Me = nil
	eq(W.FX.RiderGold(), false, "returns false when W.myKey and W.Me are nil")

	T.clean(w)
end)

test("FX.RiderGold handles errors, missing predicates, and non-boolean truthy returns", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W

	W.myKey = "testchar"
	W.IsVig = function() error("boom") end
	W.IsCreator = function() return true end
	eq(W.FX.RiderGold(), true, "continues to IsCreator when IsVig errors")

	W.IsVig = nil
	W.IsCreator = function() return "yes" end
	eq(W.FX.RiderGold(), false, "requires strict true rather than a truthy string")

	W.IsCreator = nil
	eq(W.FX.RiderGold(), false, "returns false when neither predicate is a function")

	T.clean(w)
end)
