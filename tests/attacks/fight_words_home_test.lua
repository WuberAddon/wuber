-- tests/attacks/fight_words_home_test.lua: as fight_words_test.lua, for "Where to?" and its Summon me button under the place tiles.
-- Run through tests/run.lua.
local T = ...
local A = dofile(T.dir .. "/lib/attacks.lua")(T)
local C = dofile(T.dir .. "/attacks/contracts.lua")(T, A)
local SCREENS = dofile(T.dir .. "/attacks/screens.lua")(T)

local function asked(S) return #C.sent(S).asks == 1 end

for _, loc in ipairs({ "deDE", "ruRU" }) do
	for _, way in ipairs({ "stuck", "drawn" }) do
		local tail = loc:sub(1, 2) .. "-" .. way
		local function opens(spot, faction, swap)
			local S = C.scene({ rider = C.language(loc), faction = faction, second = { price = 10200, state = "busy", spot = spot } })
			local b = C.open(S, SCREENS.home)
			C.holdsStill(S, b, S.r.env.WuberRequestButton, way, function()
				S.b.offer.state = "open"
				C.waitFor(S, "the second driver", function() local d = S.r.W.drivers[S.bkey] return d and d.state == "open" end)
			end, asked, swap)
		end
		A.attack("words-home-" .. tail, "Where to?: a driver opens at a place whose name takes two lines", function() opens(C.LONG_SPOT, "Alliance") end)
		A.attack("words-tiles-" .. tail, "Where to?: a driver opens at a place with a short name, the tiles change places", function() opens("Orgrimmar", nil, true) end)
	end
end
