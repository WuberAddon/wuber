-- tests/attacks/unread_test.lua: a click is never taken for an offer that the player can't have read, or did not choose: a button that
-- came on or went on to another town by itself, a dearer driver who opened just now, the second half of a double-click. What he picked
-- himself counts at once. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

for _, way in ipairs({ "after", "stuck", "drawn" }) do
	local how = C.WAY_NAME[way]
	for _, name in ipairs({ "confirm", "place", "home" }) do
		local screen = SCREENS[name]
		A.attack(("came-%s-%s"):format(screen.id, way), "the button of " .. screen.name .. " asked nobody, and asks at 8g since 50 ms; " .. how, function()
			C.cameOn(screen, way)
		end)
		if way ~= "stuck" then -- (nothing is stuck there: no invisible button was ever laid)
			A.attack(("first-%s-%s"):format(screen.id, way), "the page opened with a button that asks nobody, then the offer came; " .. how, function()
				C.firstOffer(screen, way)
			end)
		end
		if screen.id ~= "home" or way == "stuck" then -- (after "Where to?" Cancel lies elsewhere; only a stuck button takes the second half)
			A.attack(("double-%s-%s"):format(screen.id, way), "a double-click on Request on " .. screen.name .. "; " .. how, function()
				C.doubleClick(screen, way)
			end)
		end
	end
	for _, name in ipairs({ "place", "home" }) do
		local screen = SCREENS[name]
		A.attack(("dearer-%s-%s"):format(screen.id, way), "a dearer favourite opened 50 ms before the click on " .. screen.name .. "; " .. how, function()
			C.dearerOpened(screen, way)
		end)
	end
	for _, change in ipairs({ "place", "house", "cover" }) do
		A.attack(("unread-page-%s-%s"):format(change, way), (C.CHANGES.driver[change] or C.LESS[change]).name .. " 50 ms before the click; " .. how, function()
			C.unread(SCREENS.confirm, way, change)
		end)
	end
	for _, last in ipairs({ "double", "held" }) do
		A.attack(("moved-%s-%s"):format(last, way), "Where to? went on to another town by itself, under a click that is " .. last .. "; " .. how, function()
			C.movedOn(SCREENS.home, way, last)
		end)
	end
	for _, name in ipairs({ "confirm", "home" }) do
		local screen = SCREENS[name]
		A.attack(("pick-%s-%s"):format(screen.id, way), "the player picks another offer on " .. screen.name .. " and clicks at once; " .. how, function()
			C.pickCounts(screen, way)
		end)
	end
	for _, when in ipairs({ "off", "switch" }) do
		A.attack(("raincheck-%s-%s"):format(when, way), "the player does not use his raincheck (" .. when .. "); " .. how, function()
			C.raincheckOff(SCREENS.confirm, way, when)
		end)
	end
end

A.attack("moved-tapped-home", "the driver to the town the player tapped on Where to? goes, and comes back", function()
	C.staysWithTap(SCREENS.home)
end)
for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	A.attack("drag-" .. screen.id, "a window drag of the fight never ended; Request on " .. screen.name .. " is stuck", function()
		C.dragInFight(screen)
	end)
end
