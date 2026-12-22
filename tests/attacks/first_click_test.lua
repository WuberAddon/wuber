-- tests/attacks/first_click_test.lua: whatever moved, scaled or raised the window, the invisible Request or Cancel button lies exactly
-- on the drawn one and the first click works. The bugs players had here (2.9.1, 2.9.3) all left it beside or behind.
-- Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

for _, name in ipairs({ "confirm", "place", "home" }) do
	local screen = SCREENS[name]
	A.attack("reach-" .. screen.id, "Request on " .. screen.name .. " after everything that moves or covers it", function()
		local S = C.scene({ second = C.rival(screen) })
		C.firstClickReaches(S, C.open(S, screen), S.r.env[screen.overlay], function(_, button)
			C.mark(S)
			S.r:clickOn(button)
			S.w:advance(0.5)
			C.oneRequest(S, C.sent(S), "after", { to = T.ANITA, place = C.PLACE, price = C.SHOWN }, "the first click")
		end)
	end)
end

for _, name in ipairs({ "finding", "found" }) do
	A.attack("reach-cancel-" .. name, "Cancel on the " .. (name == "found" and "ride's page" or "page that looks for a driver")
		.. " after everything that moves or covers it", function()
			local S = C.booked(SCREENS.confirm)
			if name == "found" then C.accepted(S) end
			C.firstClickReaches(S, S.r.W.UI.state.screens[name].cancel, S.r.env.WuberCancelButton, function(_, button)
				C.cancels(S, button, T.ANITA, "after")
			end)
		end)
end
