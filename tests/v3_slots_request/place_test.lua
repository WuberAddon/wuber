-- tests/v3_slots_request/place_test.lua: the button keeps its place. In a fight the invisible button stays where it was, so a word that
-- grows a line may not push the drawn one away from under it.
-- Run through tests/run.lua.
local T = ...
local test = T.test
local X = dofile(T.dir .. "/v3_slots_request/setup.lua")(T)
local C = X.C

-- what makes words on the page take more room: at the driver's page a warning comes, elsewhere a driver to a place with a long name
local function grow(page, S)
	if page.kind == "driver" then
		S.a.offer.danger = 2
		C.waitFor(S, "her warning", function() local d = S.W.drivers[S.akey] return d and tonumber(tostring(d.danger):match("%d")) == 2 end)
	else
		S.b.offer.state = "open"
		C.waitFor(S, "the second driver", function() local d = S.W.drivers[S.bkey] return d and d.state == "open" end)
	end
end

for _, page in ipairs(X.PAGES) do
	for _, loc in ipairs({ "deDE", "ruRU" }) do
		for _, way in ipairs({ "stuck", "drawn" }) do
			local name = ("slots-request place: %s, %s, %s: Request keeps its place when words change in a fight, and the first click works"):format(page.id, loc, way)
			local function body()
				local S = X.scene({ rider = C.language(loc), faction = page.tiles and "Alliance" or nil,
					second = { price = 10200, state = "busy", spot = page.tiles and C.LONG_SPOT or nil } })
				page.open(S)
				-- (the place's page only says another price: its words change and none grows)
				C.holdsStill(S, X.button(S), S.env.WuberRequestButton, way, function() grow(page, S) end, function() return #C.sent(S).asks == 1 end, page.id == "place")
			end
			test(name, body)
		end
	end
end
