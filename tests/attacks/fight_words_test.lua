-- tests/attacks/fight_words_test.lua: in German and Russian, measured with the game's own fonts, words that take another line in a
-- fight never push a Request or Cancel button away from the click (or from the invisible button stuck over it).
-- Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)
local H, eq, ok = T.H, T.eq, T.ok

local function language(loc)
	H.textMetrics = dofile(T.dir .. "/../tools/preview/textlayout.lua") -- (the runner takes it back after each test)
	return { locale = loc, languageOn = true }
end
local function asked(S) return #C.sent(S).asks == 1 end
local function cancelled(S) return #C.sent(S).cancels == 1 and not S.r.W.RideActive() end
local function until_(S, what, cond)
	for _ = 1, 120 do
		if cond() then return end
		S.w:advance(0.5)
	end
	error("control: " .. what .. " never reached the rider", 2)
end

for _, loc in ipairs({ "deDE", "ruRU" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		local tail = loc:sub(1, 2) .. "-" .. way
		A.attack("words-request-" .. tail, "the driver's page: enemies near the driver and a longer price", function()
			local S = C.scene({ rider = language(loc) })
			local b = C.open(S, SCREENS.confirm)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.a.offer.price, S.a.offer.danger = 98765, 2
				until_(S, "the news", function() return S.r.W.drivers[S.akey].price == 98765 end)
			end, asked)
		end)

		A.attack("words-finding-" .. tail, "the page that looks for a driver: one more driver said no", function()
			local S = C.booked(SCREENS.place, language(loc))
			C.holdsStill(S, S.r.W.UI.state.screens.finding.cancel, S.r.env.WuberCancelButton, way, function()
				C.declineNow(S, T.ANITA)
				eq(S.r.W.ride.driverKey, S.bkey, "control: the second driver is asked")
			end, cancelled)
		end)

		A.attack("words-ride-" .. tail, "the ride's page: enemies near the driver", function()
			local S = C.booked(SCREENS.confirm, language(loc))
			C.accepted(S)
			C.holdsStill(S, S.r.W.UI.state.screens.found.cancel, S.r.env.WuberCancelButton, way, function()
				S.a.offer.danger = 2
				until_(S, "the danger", function() return S.r.W.drivers[S.akey].danger == 2 end)
			end, cancelled)
		end)

		A.attack("words-home-" .. tail, "Where to?: a second driver opens and the tiles wrap otherwise", function()
			local S = C.scene({ rider = language(loc), second = { price = 5200, state = "busy", spot = loc == "deDE" and "Blackrock Mountain" or "Orgrimmar" } })
			local b = C.open(S, SCREENS.home)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.b.offer.state = "open"
				until_(S, "the second driver", function() local d = S.r.W.drivers[S.bkey] return d and d.state == "open" end)
			end, asked)
		end)
	end
end
