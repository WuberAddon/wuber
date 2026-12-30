-- tests/attacks/fight_words_test.lua: in German and Russian, measured with the game's own fonts, words that take another line in a
-- fight never push a Request button away from the click (or from the invisible button stuck over it), and the first click asks.
-- The pages of a ride under way are in fight_words_ride_test.lua. Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

local function asked(S) return #C.sent(S).asks == 1 end
-- (2.9.12: the click after the driver's move asks nobody and says so in the rider's language, tests/v3_live_mends/card_place_test.lua;
-- the button is as alive as before: the next click on it asks for the new place)
local function toldThenAsked(S, b)
	local sent, words = C.sent(S), S.r.W.L["They have just moved to another place."]
	if #sent.asks + #sent.whispers > 0 or S.toasts[#S.toasts] ~= words then return false end
	S.w:advance(0.5)
	S.r:clickOn(b)
	S.w:advance(0.3)
	sent = C.sent(S)
	return #sent.asks == 1 and sent.asks[1].place == C.LONG_PLACE
end

for _, loc in ipairs({ "deDE", "ruRU" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		local tail = loc:sub(1, 2) .. "-" .. way
		A.attack("words-request-" .. tail, "the driver's page: enemies near the driver and a longer price", function()
			-- (longer to read, and no dearer: since 2.9.6 the first click at a dearer price asks nobody and says so, tests/v296/card_price_test.lua)
			local S = C.scene({ rider = C.language(loc), price = 100000 })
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
			end, function() return toldThenAsked(S, b) end)
		end)

		A.attack("words-place-" .. tail, "the place's page: a second driver opens, one price becomes a range", function()
			local S = C.scene({ rider = C.language(loc), second = { price = 98765, state = "busy" } })
			local b = C.open(S, SCREENS.place)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.b.offer.state = "open"
				C.waitFor(S, "the second driver", function() local d = S.r.W.drivers[S.bkey] return d and d.state == "open" end)
			end, asked, loc == "ruRU") -- (3.0.0: in Russian the words change and none needs another line, the sentence about the pick has its own)
		end)
	end
end
