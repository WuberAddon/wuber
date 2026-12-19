local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("CopyName: returns nil for nil, non-table, or empty name", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	eq(D.CopyName(nil), nil, "nil input returns nil")
	eq(D.CopyName("Anita Lift"), nil, "non-table input returns nil")
	eq(D.CopyName({}), nil, "missing name returns nil")
	eq(D.CopyName({ name = "" }), nil, "empty name returns nil")

	T.clean(w)
end)

test("CopyName: shows copy frame with rider name and updates on reuse", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	local f = D.CopyName({ name = "Anita Lift" })
	ok(f ~= nil, "returns copy frame")
	eq(f.copyText, "Anita Lift", "sets copyText to rider name")
	eq(f.edit:GetText(), "Anita Lift", "sets edit box text to rider name")
	ok(f:IsShown(), "shows copy frame")

	local f2 = D.CopyName({ name = "Testchar" })
	eq(f2, f, "reuses the same copy frame")
	eq(f2.copyText, "Testchar", "updates copyText on reuse")
	eq(f2.edit:GetText(), "Testchar", "updates edit box text on reuse")

	T.clean(w)
end)

test("CopyName: returns nil when streaming mode is active", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local D = c.W.Driver

	c.W.StreamOn = function() return true end
	eq(D.CopyName({ name = "Anita Lift" }), nil, "returns nil while StreamOn is true")

	T.clean(w)
end)
