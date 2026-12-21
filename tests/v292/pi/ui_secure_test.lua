local T = ...

T.test("pitrickle requestMacro rejects a whisper macro over 255 bytes", function()
	local w = T.newWorld()
	local c = w:addClient("Testchar", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	local Sec = W.Mod("UI.Secure")
	local target = string.rep("A", 60)
	local line = string.rep("x", 200)
	local orig = W.RequestMacro
	W.RequestMacro = function()
		return "/w " .. target .. " " .. line
	end
	local got = Sec.requestMacro("anita", { key = "anita", name = "Anita Lift", dest = "Orgrimmar", price = 10000 })
	W.RequestMacro = orig
	T.eq(got, nil, "checkMacro must reject macros longer than 255 bytes")
	T.clean(w)
end)
