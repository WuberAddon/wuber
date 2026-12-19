local T = ...
local test, ok, eq = T.test, T.ok, T.eq

test("syncField returns nil when codes are off or key is not a string", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local R = c.W.Mod("Net.RingRider")
	local RL = c.W.Mod("Net.RingList")
	local real = RL.codesOn

	RL.codesOn = function() return false end
	eq(R.syncField("Anita Lift"), nil, "nil when codesOn is false")

	RL.codesOn = function() return true end
	eq(R.syncField(nil), nil, "nil key returns nil")
	eq(R.syncField(42), nil, "number key returns nil")
	eq(R.syncField({}), nil, "table key returns nil")
	eq(R.syncField(true), nil, "boolean key returns nil")

	RL.codesOn = real
	T.clean(w)
end)

test("syncField returns a stable string per key and distinct strings across keys", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local R = c.W.Mod("Net.RingRider")
	local RL = c.W.Mod("Net.RingList")
	local real = RL.codesOn
	RL.codesOn = function() return true end

	local a1 = R.syncField("Anita Lift")
	ok(type(a1) == "string" and #a1 > 0, "returns non-empty string for string key")

	w:advance(1)
	local a2 = R.syncField("Anita Lift")
	eq(a2, a1, "same key returns the same sync field")

	local b1 = R.syncField("Testchar")
	ok(type(b1) == "string" and #b1 > 0, "returns non-empty string for second key")
	ok(b1 ~= a1, "distinct keys get distinct sync fields")

	local e1 = R.syncField("")
	ok(type(e1) == "string" and #e1 > 0, "empty string key is accepted")

	RL.codesOn = real
	T.clean(w)
end)
