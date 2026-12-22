-- tests/attacks/shown_driver_test.lua: the driver, price and place on a driver's page at the click are what is asked for, in all
-- four ways a click reaches the engine (tests/attacks/contracts.lua, shownIsBooked). Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

local screen = SCREENS.confirm
for _, change in ipairs({ "price", "place" }) do
	for _, way in ipairs(C.WAYS) do
		A.attack(("shown-%s-%s-%s"):format(screen.id, change, way),
			C.CHANGES[screen.kind][change].name .. " while " .. screen.name .. " shows the old offer; " .. C.WAY_NAME[way], function()
				C.shownIsBooked(screen, way, change)
			end)
	end
end
for _, what in ipairs({ "house", "cover" }) do
	for _, way in ipairs(C.WAYS) do
		A.attack(("shown-%s-%s-%s"):format(screen.id, what, way), C.LESS[what].name .. " while " .. screen.name .. " still says so; " .. C.WAY_NAME[way], function()
			C.freeIsKept(screen, way, what)
		end)
	end
end
for _, way in ipairs({ "after", "stuck", "drawn" }) do
	A.attack(("unread-%s-%s"):format(screen.id, way), "the price went up 50 ms before the click on " .. screen.name .. "; " .. C.WAY_NAME[way], function()
		C.unread(screen, way)
	end)
	A.attack(("better-%s-%s"):format(screen.id, way), "the driver got cheaper: the click still books; " .. C.WAY_NAME[way], function()
		C.betterStillBooks(screen, way)
	end)
end
