local T = ...
local test, eq = T.test, T.eq

local NAME = "Anita Lift"
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

test("pitrickle atLogin clears youDecideHeld when setup is no longer due", function()
	local w = T.newWorld()
	local char = {
		captain = "",
		wizard = true,
		frontDoor = true,
		youDecide = 1,
		youDecideHeld = true,
	}
	local a = w:addClient(NAME, {
		spot = "Orgrimmar",
		class = "WARLOCK",
		saved = { Wuber = { chars = { [key(NAME)] = char } } },
	})
	T.settle(w)
	eq(a.W.Char().youDecideHeld, nil, "youDecideHeld should be cleared at login when setup is already done")
	T.clean(w)
end)
