-- tests/attacks/fight_words_ride_test.lua: as fight_words_test.lua, for Cancel while a driver is looked for and on the ride's page.
-- Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local eq = T.eq

local function cancelled(S) return #C.sent(S).cancels == 1 and not S.r.W.RideActive() end

for _, loc in ipairs({ "deDE", "ruRU" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		local tail = loc:sub(1, 2) .. "-" .. way
		A.attack("words-finding-" .. tail, "the page that looks for a driver: one more driver said no", function()
			local S = C.booked(SCREENS.place, C.language(loc))
			C.holdsStill(S, S.r.W.UI.state.screens.finding.cancel, S.r.env.WuberCancelButton, way, function()
				C.declineNow(S, T.ANITA)
				eq(S.r.W.ride.driverKey, S.bkey, "control: the second driver is asked")
			end, cancelled)
		end)

		A.attack("words-ride-" .. tail, "the ride's page: enemies near the driver", function()
			local S = C.booked(SCREENS.confirm, C.language(loc))
			C.accepted(S)
			C.holdsStill(S, S.r.W.UI.state.screens.found.cancel, S.r.env.WuberCancelButton, way, function()
				S.a.offer.danger = 2
				C.waitFor(S, "the danger", function() return S.r.W.drivers[S.akey].danger == 2 end)
			end, cancelled)
		end)

		A.attack("words-joined-" .. tail, "the ride's page: the driver invites and the rider joins the group", function()
			local S = C.booked(SCREENS.confirm, C.language(loc))
			C.accepted(S)
			C.holdsStill(S, S.r.W.UI.state.screens.found.cancel, S.r.env.WuberCancelButton, way, function()
				C.stage(S, "invited")
				C.joined(S)
			end, cancelled)
		end)
	end
end
