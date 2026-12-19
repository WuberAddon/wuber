local T = ...
local test, eq = T.test, T.eq

test("CasterBusy returns false for nil or false key", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = c.W.Drive

	eq(DR.CasterBusy(nil), false, "nil key is not busy")
	eq(DR.CasterBusy(false), false, "false key is not busy")

	T.clean(w)
end)

test("CasterBusy reflects own DR.cast state when TakesNext is on", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = c.W.Drive
	DR.TakesNext = function() return true end

	DR.cast = nil
	eq(DR.CasterBusy(c.W.myKey), false, "not busy when DR.cast is nil")

	DR.cast = { target = "Testchar" }
	eq(DR.CasterBusy(c.W.myKey), true, "busy when DR.cast is set")

	T.clean(w)
end)

test("CasterBusy checks DR.customers for another caster", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local DR = c.W.Drive
	DR.TakesNext = function() return true end
	local other = "Testchar"

	DR.customers = {}
	eq(DR.CasterBusy(other), false, "not busy with no customers")

	DR.customers = { { state = "waiting", caster = other } }
	eq(DR.CasterBusy(other), false, "not busy when customer is waiting")

	DR.customers = { { state = "summoning", caster = other } }
	eq(DR.CasterBusy(other), true, "busy when customer is summoning for this caster")

	T.clean(w)
end)
