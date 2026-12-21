local T = ...
local test, eq = T.test, T.eq

test("pitrickle HelperShiftEnded handles nil from CutRows", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "MAGE" })
	local D, DR = c.W.Driver, c.W.Drive
	DR.char().captain = "Anita Lift"
	eq(D.Role(), "helper", "client is a helper")
	local orig = D.CutRows
	D.CutRows = function() return nil end
	local okCall, res = pcall(D.HelperShiftEnded)
	D.CutRows = orig
	T.ok(okCall, "HelperShiftEnded should not error when CutRows returns nil")
	eq(res, nil, "no cut rows means no helper shift summary")
	T.clean(w)
end)
