local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("PioneerLabel returns nil for nil, empty, or unknown kind", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	eq(Th.PioneerLabel(nil), nil, "nil nameOrKey without kind returns nil")
	eq(Th.PioneerLabel(""), nil, "empty nameOrKey without kind returns nil")
	eq(Th.PioneerLabel("Testchar", "not_a_pioneer_kind"), nil, "unknown explicit kind returns nil")
	eq(Th.PioneerLabel(nil, "not_a_pioneer_kind"), nil, "nil name with unknown kind returns nil")

	T.clean(w)
end)

test("PioneerLabel returns spec word for known pioneer kinds", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme

	ok(type(Th.PIONEER) == "table" and Th.PIONEER.driver ~= nil, "PIONEER.driver spec exists")
	eq(Th.PioneerLabel(nil, "driver"), Th.PIONEER.driver.word, "driver with nil name falls back to spec.word")

	for kind, spec in pairs(Th.PIONEER) do
		if kind ~= "driver" then
			eq(Th.PioneerLabel("Testchar", kind), spec.word, kind .. ": returns spec.word")
		end
	end

	T.clean(w)
end)

test("PioneerLabel formats driver number when PioneerNo returns positive", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local Th = c.W.Theme
	local origPioneerNo = c.W.PioneerNo

	c.W.PioneerNo = function(name)
		if name == "Anita Lift" then return 12 end
		if name == "Testchar" then return 0 end
		error("boom")
	end

	eq(Th.PioneerLabel("Anita Lift", "driver"), c.W.Lf("Pioneer Driver No. %d", 12), "positive PioneerNo formats driver number")
	eq(Th.PioneerLabel("Testchar", "driver"), Th.PIONEER.driver.word, "zero PioneerNo falls back to spec.word")
	eq(Th.PioneerLabel("Other", "driver"), Th.PIONEER.driver.word, "erroring PioneerNo falls back to spec.word")

	c.W.PioneerNo = origPioneerNo
	T.clean(w)
end)
