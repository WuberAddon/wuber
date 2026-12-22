-- The big button in a fight: nothing can move, hide or lift it then, so the window has to go in front of it on another tab and behind it on Drive.
-- For each layer the world map can have (tests/lib/big_button.lua); out of a fight: big_button_test.lua.
local T = ...
local test = T.test
local B = assert(loadfile(T.dir .. "/lib/big_button.lua"))(T)
local red = dofile(T.dir .. "/lib/known_red.lua")(T)
local MAPS, setup = B.MAPS, B.setup

-- in a fight, the button's old place on another tab
local function DEAD(m)
	return { fails = m[1] .. ", in the fight, on Ride: the big button, left behind and clear, takes the click on",
		turns = "when a button that goes one layer up gets a low level there (Mod.OverMap in UI/Kit.lua leaves it at 10000, and nothing can go over that)" }
end
for _, m in ipairs(MAPS) do
	local f = function()
		local S = setup(m, nil, true)
		S.w:enterCombat(S.d)
		S.w:advance(1)
		S.front("in the fight")
		S.tab("Ride")
		S.gone("in the fight, on Ride")
		S.tab("Trips")
		S.gone("in the fight, on Trips")
		S.w:leaveCombat(S.d)
		S.w:advance(1.5)
		S.gone("after the fight, on Trips")
		S.tab("Drive")
		S.front("after the fight, back on Drive")
		S.done()
	end
	local name = "clicks big button: in a fight, " .. m[1] .. ": on another tab its old place clicks what is drawn there"
	if m[3] == 10000 then red(name, DEAD(m), f) else test(name, f) end
end

-- in a fight, to another tab and back
for _, m in ipairs(MAPS) do
	local f = function()
		local S = setup(m, nil, true)
		S.w:enterCombat(S.d)
		S.w:advance(1)
		S.tab("Ride")
		S.tab("Drive")
		S.front("in the fight, back on Drive")
		S.w:leaveCombat(S.d)
		S.w:advance(1.5)
		S.front("after the fight")
		S.done()
	end
	test("clicks big button: in a fight, " .. m[1] .. ": to another tab and back, it is in front of its slot again", f)
end
