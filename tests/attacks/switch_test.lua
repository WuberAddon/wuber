-- tests/attacks/switch_test.lua: the player changes his mind, out of a fight and in one: the click asks for the driver, place and
-- price drawn now, never for the one before. And the words of a place's button name the most its booking can cost.
-- Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	for _, way in ipairs({ "after", "stuck", "drawn" }) do
		A.attack(("switch-%s-%s"):format(screen.id, way), "another offer is picked on " .. screen.name .. "; " .. C.WAY_NAME[way], function()
			C.switched(screen, way)
		end)
	end
	if screen.kind == "place" then
		A.attack("limit-" .. screen.id, "the first driver says no and the dearer one is asked: " .. screen.name .. " had said that price", function()
			C.wordsAreTheLimit(screen)
		end)
	end
end
