-- tests/attacks/shown_place_test.lua: "Request summon, up to 1g 1s" never costs more than it says: the place's page and "Where to?",
-- in all four ways a click reaches the engine, and for the later drivers of the booking. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

for _, name in ipairs({ "place", "home" }) do
	local screen = SCREENS[name]
	for _, change in ipairs({ "price", "driver" }) do
		for _, way in ipairs(C.WAYS) do
			A.attack(("shown-%s-%s-%s"):format(screen.id, change, way),
				C.CHANGES[screen.kind][change].name .. " while " .. screen.name .. " shows the old offer; " .. C.WAY_NAME[way], function()
					C.shownIsBooked(screen, way, change)
				end)
		end
	end
	for _, way in ipairs({ "after", "stuck", "drawn" }) do
		A.attack(("favourite-%s-%s"):format(screen.id, way), "a favourite, first in line on " .. screen.name .. ", raised her price; " .. C.WAY_NAME[way], function()
			C.favouriteRaised(screen, way)
		end)
		A.attack(("unread-%s-%s"):format(screen.id, way), "the price went up 50 ms before the click on " .. screen.name .. "; " .. C.WAY_NAME[way], function()
			C.unread(screen, way)
		end)
		A.attack(("better-%s-%s"):format(screen.id, way), "another driver is first in line, within the price shown: the click books on "
			.. screen.name .. "; " .. C.WAY_NAME[way], function()
				C.betterStillBooks(screen, way)
			end)
	end
	A.attack("later-" .. screen.id, "a later driver of a booking from " .. screen.name .. " raised the price meanwhile", function()
		C.laterDriverKeepsPrice(screen)
	end)
end
