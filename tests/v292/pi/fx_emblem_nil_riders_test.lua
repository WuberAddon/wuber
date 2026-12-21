local T = ...
local test, eq = T.test, T.eq

test("v292 pi FX.Emblem: listsEmpty sees drivers when riders is nil", function()
	local w = T.newWorld()
	local c = w:addClient("Anita Lift", { spot = "Orgrimmar", class = "WARLOCK" })
	local W = c.W
	W.PIONEERS = { riders = nil, drivers = { EU = { "Anita Lift" } } }
	eq(W.Emblem.Active(), true, "emblem system should be active when drivers list is non-empty")
	T.clean(w)
end)
