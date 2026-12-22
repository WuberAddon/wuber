-- tests/attacks/fight_words_test.lua: in German and Russian, measured with the game's own fonts, words that take another line in a
-- fight never push a Request button away from the click (or from the invisible button stuck over it), and the first click asks.
-- The pages of a ride under way are in fight_words_ride_test.lua. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

local function asked(S) return #C.sent(S).asks == 1 end

for _, loc in ipairs({ "deDE", "ruRU" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		local tail = loc:sub(1, 2) .. "-" .. way
		A.attack("words-request-" .. tail, "the driver's page: enemies near the driver and a longer price", function()
			local S = C.scene({ rider = C.language(loc) })
			local b = C.open(S, SCREENS.confirm)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.a.offer.price, S.a.offer.danger = 98765, 2
				C.waitFor(S, "the news", function() return S.r.W.drivers[S.akey].price == 98765 end)
			end, asked)
		end)

		A.attack("words-moved-" .. tail, "the driver's page: the driver moves to a place with a long name", function()
			local S = C.scene({ rider = C.language(loc), faction = "Alliance" })
			local b = C.open(S, SCREENS.confirm)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.w:move(T.ANITA, C.LONG_SPOT)
				C.waitFor(S, "the move", function() return S.r.W.drivers[S.akey].dest == C.LONG_PLACE end)
			end, asked)
		end)

		A.attack("words-place-" .. tail, "the place's page: a second driver opens, one price becomes a range", function()
			local S = C.scene({ rider = C.language(loc), second = { price = 98765, state = "busy" } })
			local b = C.open(S, SCREENS.place)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.b.offer.state = "open"
				C.waitFor(S, "the second driver", function() local d = S.r.W.drivers[S.bkey] return d and d.state == "open" end)
			end, asked)
		end)
	end
end
